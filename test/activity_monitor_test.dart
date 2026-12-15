import 'dart:math' as math;

import 'package:fitness_tracker/core/sensors/step_detector.dart';
import 'package:fitness_tracker/features/activity_monitor/domain/entities/detection_config.dart';
import 'package:fitness_tracker/features/activity_monitor/domain/entities/motion_activity.dart';
import 'package:fitness_tracker/features/activity_monitor/domain/services/activity_classifier.dart';
import 'package:fitness_tracker/features/activity_monitor/domain/services/fall_detector.dart';
import 'package:fitness_tracker/features/activity_monitor/domain/services/stable_state_debouncer.dart';
import 'package:flutter_test/flutter_test.dart';

/// Genera muestras sintéticas a 50 Hz.
/// [amplitude] = amplitud de la oscilación de |a| (m/s²) a [freqHz] pasos/s.
List<AccelSample> synth({
  required DateTime start,
  required int ms,
  double amplitude = 0,
  double freqHz = 2,
  List<double> gravity = const [0, 9.81, 0],
}) {
  final out = <AccelSample>[];
  for (var t = 0; t < ms; t += 20) {
    final osc = amplitude * math.sin(2 * math.pi * freqHz * t / 1000);
    // La oscilación se suma en la dirección de la gravedad
    final g = math.sqrt(
      gravity[0] * gravity[0] +
          gravity[1] * gravity[1] +
          gravity[2] * gravity[2],
    );
    final k = (g + osc) / g;
    out.add(
      AccelSample(
        start.add(Duration(milliseconds: t)),
        gravity[0] * k,
        gravity[1] * k,
        gravity[2] * k,
      ),
    );
  }
  return out;
}

void main() {
  const config = DetectionConfig();
  final t0 = DateTime(2026, 12, 10, 8);

  group('ActivityClassifier', () {
    // std de una senoidal = amplitud / √2
    MotionActivity? classify(double amplitude) {
      final c = ActivityClassifier(config);
      final samples = synth(start: t0, ms: 2000, amplitude: amplitude);
      samples.forEach(c.addSample);
      return c.classify(samples.last.time)?.activity;
    }

    test('quieto con ruido mínimo', () {
      expect(classify(0.2), MotionActivity.stationary);
    });

    test('caminando con oscilación moderada', () {
      expect(classify(4), MotionActivity.walking); // std ≈ 2.8
    });

    test('corriendo con oscilación fuerte', () {
      expect(classify(12), MotionActivity.running); // std ≈ 8.5
    });

    test('v2: movimiento sin ritmo de pasos se considera quieto', () {
      final c = ActivityClassifier(config);
      final samples = synth(start: t0, ms: 2000, amplitude: 4);
      samples.forEach(c.addSample);
      // StepDetector sin pasos (p. ej. al girar el teléfono en la mano)
      final reading = c.classify(samples.last.time, steps: StepDetector());
      expect(reading?.activity, MotionActivity.stationary);
    });

    test('v2: con ritmo de pasos sí cuenta como caminar', () {
      final c = ActivityClassifier(config);
      final steps = StepDetector();
      final samples = synth(start: t0, ms: 3000, amplitude: 4);
      for (final s in samples) {
        c.addSample(s);
        steps.addSample(s);
      }
      final reading = c.classify(samples.last.time, steps: steps);
      expect(reading?.activity, MotionActivity.walking);
    });

    test('sin muestras suficientes devuelve null', () {
      final c = ActivityClassifier(config);
      c.addSample(AccelSample(t0, 0, 9.81, 0));
      expect(c.classify(t0), isNull);
    });
  });

  group('StableStateDebouncer', () {
    test('solo emite tras mantenerse estable el tiempo definido', () {
      final d = StableStateDebouncer<String>(
        const Duration(milliseconds: 1000),
      );
      expect(d.add('caminar', t0), isNull);
      expect(
        d.add('caminar', t0.add(const Duration(milliseconds: 600))),
        isNull,
      );
      expect(
        d.add('caminar', t0.add(const Duration(milliseconds: 1000))),
        'caminar',
      );
    });

    test('un pico corto no se anuncia y no repite el estado anunciado', () {
      final d = StableStateDebouncer<String>(
        const Duration(milliseconds: 1000),
      );
      d.add('caminar', t0);
      d.add('caminar', t0.add(const Duration(milliseconds: 1000))); // anunciado
      // Pico de 400 ms de "correr"
      expect(
        d.add('correr', t0.add(const Duration(milliseconds: 1200))),
        isNull,
      );
      expect(
        d.add('correr', t0.add(const Duration(milliseconds: 1600))),
        isNull,
      );
      // Vuelve a caminar: ya se anunció, no se repite
      for (var ms = 1800; ms <= 4000; ms += 200) {
        expect(d.add('caminar', t0.add(Duration(milliseconds: ms))), isNull);
      }
    });

    test('transformer de stream', () async {
      var now = t0;
      final stream =
          Stream.fromIterable([
                for (var i = 0; i < 10; i++) 'a',
                for (var i = 0; i < 2; i++) 'b',
                for (var i = 0; i < 10; i++) 'c',
              ])
              .map((s) {
                now = now.add(const Duration(milliseconds: 200));
                return s;
              })
              .transform(
                StableStateDebouncer.transformer(
                  const Duration(milliseconds: 1000),
                  clock: () => now,
                ),
              );
      expect(await stream.toList(), ['a', 'c']);
    });
  });

  group('Latencia (requisito ≤ 3 s)', () {
    test('caminar → correr se anuncia en menos de 3 s', () {
      final c = ActivityClassifier(config);
      final d = StableStateDebouncer<MotionActivity>(
        Duration(milliseconds: config.debounceMs),
      );

      final walk = synth(start: t0, ms: 5000, amplitude: 4);
      final changeAt = t0.add(const Duration(milliseconds: 5000));
      final run = synth(start: changeAt, ms: 5000, amplitude: 12, freqHz: 3);

      DateTime? announcedRunAt;
      var nextEval = t0;
      for (final s in [...walk, ...run]) {
        c.addSample(s);
        if (!s.time.isBefore(nextEval)) {
          nextEval = s.time.add(
            Duration(milliseconds: config.evaluationPeriodMs),
          );
          final r = c.classify(s.time);
          if (r == null) continue;
          final a = d.add(r.activity, s.time);
          if (a == MotionActivity.running) announcedRunAt ??= s.time;
        }
      }
      expect(announcedRunAt, isNotNull);
      final latency = announcedRunAt!.difference(changeAt);
      expect(latency.inMilliseconds, lessThanOrEqualTo(3000));
    });
  });

  group('FallDetector', () {
    List<AccelSample> fall({required List<double> after, double peak = 30}) {
      final pre = synth(start: t0, ms: 2000, amplitude: 0.3); // de pie
      final impactTime = t0.add(const Duration(milliseconds: 2000));
      final impact = AccelSample(impactTime, 0, peak, 0);
      final post = synth(
        start: impactTime.add(const Duration(milliseconds: 20)),
        ms: 2000,
        amplitude: 0.3,
        gravity: after,
      );
      return [...pre, impact, ...post];
    }

    FallEvent? run(List<AccelSample> samples) {
      final f = FallDetector(config);
      FallEvent? ev;
      for (final s in samples) {
        ev ??= f.addSample(s);
      }
      return ev;
    }

    test('impacto + cambio de postura + reposo = caída', () {
      final ev = run(fall(after: const [9.81, 0, 0])); // queda acostado (90°)
      expect(ev, isNotNull);
      expect(ev!.orientationChangeDeg, greaterThan(80));
    });

    test('impacto sin cambio de orientación (salto) no es caída', () {
      expect(run(fall(after: const [0, 9.81, 0])), isNull);
    });

    test('impacto por debajo del umbral no es caída', () {
      // 15 m/s² ≈ 1.5 g < 1.8 g y sin caída libre previa
      expect(run(fall(after: const [9.81, 0, 0], peak: 15)), isNull);
    });

    test('v2: caída libre + impacto suave (≥ 1.4 g) sí es caída', () {
      final pre = synth(start: t0, ms: 2000, amplitude: 0.3);
      final ffStart = t0.add(const Duration(milliseconds: 2000));
      final freeFall = [
        for (var ms = 0; ms < 160; ms += 20)
          AccelSample(ffStart.add(Duration(milliseconds: ms)), 0, 2.0, 0),
      ];
      final impactTime = ffStart.add(const Duration(milliseconds: 160));
      final post = synth(
        start: impactTime.add(const Duration(milliseconds: 20)),
        ms: 2000,
        amplitude: 0.3,
        gravity: const [9.81, 0, 0],
      );
      final ev = run([
        ...pre,
        ...freeFall,
        AccelSample(impactTime, 0, 15, 0),
        ...post,
      ]);
      expect(ev, isNotNull);
      expect(ev!.hadFreeFall, isTrue);
    });

    test('v2: deja el motivo cuando descarta un impacto', () {
      final f = FallDetector(config);
      for (final s in fall(after: const [0, 9.81, 0])) {
        f.addSample(s);
      }
      expect(f.lastRejection, contains('giro'));
    });

    test('impacto seguido de movimiento intenso (correr) no es caída', () {
      final pre = synth(start: t0, ms: 2000, amplitude: 0.3);
      final impactTime = t0.add(const Duration(milliseconds: 2000));
      final post = synth(
        start: impactTime.add(const Duration(milliseconds: 20)),
        ms: 2000,
        amplitude: 12,
        freqHz: 3,
        gravity: const [9.81, 0, 0],
      );
      expect(run([...pre, AccelSample(impactTime, 0, 30, 0), ...post]), isNull);
    });
  });
}
