import 'dart:math' as math;

import 'package:fitness_tracker/core/sensors/accel_sample.dart';
import 'package:fitness_tracker/core/sensors/step_detector.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pisadas sintéticas realistas a 50 Hz: golpe de talón + rebote + impulso
/// de la punta ~200 ms después + balanceo + ruido. Es justo la forma de
/// señal que hacía que el método del taller contara el doble de pasos.
List<AccelSample> gait({
  required int steps,
  required double hz,
  required double heel,
  required double push,
  required double noise,
  double sway = 1.0,
  int seed = 1,
  double pad = 1.0,
}) {
  final rnd = math.Random(seed);
  double gauss() {
    // Box-Muller
    final u1 = rnd.nextDouble().clamp(1e-9, 1.0);
    final u2 = rnd.nextDouble();
    return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2);
  }

  final period = 1 / hz;
  final times = [
    for (var i = 0; i < steps; i++)
      pad + i * period * (1 + (rnd.nextDouble() * 0.12 - 0.06)),
  ];
  final total = pad + steps / hz + pad;
  final t0 = DateTime(2026, 12, 14, 8);
  final out = <AccelSample>[];
  for (var t = 0.0; t < total; t += 0.02) {
    var m = 9.81 + gauss() * noise;
    for (final s in times) {
      m +=
          heel * math.exp(-math.pow((t - s) / 0.035, 2)) -
          0.45 * heel * math.exp(-math.pow((t - s - 0.09) / 0.05, 2)) +
          push * math.exp(-math.pow((t - s - 0.2) / 0.045, 2));
    }
    if (t >= pad && t <= pad + steps / hz) {
      m += sway * math.sin(2 * math.pi * hz * t);
    }
    out.add(
      AccelSample(t0.add(Duration(microseconds: (t * 1e6).round())), 0, m, 0),
    );
  }
  return out;
}

int count(List<AccelSample> samples) {
  final d = StepDetector();
  samples.forEach(d.addSample);
  return d.count;
}

/// Método de la versión 1 del taller (cruce de 12 m/s²), para comparar.
int oldCount(List<AccelSample> samples) {
  var c = 0;
  var last = 0.0;
  for (final s in samples) {
    if (s.magnitude > 12 && last <= 12) c++;
    last = s.magnitude;
  }
  return c;
}

void main() {
  group('StepDetector', () {
    test('20 pasos caminando con el teléfono en el bolsillo', () {
      final s = gait(steps: 20, hz: 1.8, heel: 6, push: 3.5, noise: 0.5);
      expect(count(s), inInclusiveRange(18, 23));
    });

    test('el método del taller contaba de más con la misma señal', () {
      final s = gait(steps: 20, hz: 1.8, heel: 6, push: 3.5, noise: 0.5);
      expect(oldCount(s), greaterThan(28));
    });

    test('pasos suaves (teléfono en la mano)', () {
      final s = gait(
        steps: 20,
        hz: 1.7,
        heel: 3.5,
        push: 2,
        noise: 0.4,
        seed: 2,
      );
      expect(count(s), inInclusiveRange(18, 23));
    });

    test('30 pasos corriendo', () {
      final s = gait(
        steps: 30,
        hz: 2.8,
        heel: 14,
        push: 6,
        noise: 1,
        sway: 2,
        seed: 4,
      );
      expect(count(s), inInclusiveRange(27, 33));
    });

    test('teléfono quieto no cuenta pasos', () {
      final s = gait(steps: 0, hz: 1.8, heel: 0, push: 0, noise: 0.35, pad: 10);
      expect(count(s), 0);
    });

    test('cadencia y pasos recientes', () {
      final s = gait(steps: 20, hz: 2, heel: 6, push: 3.5, noise: 0.4);
      final d = StepDetector();
      // Solo la parte en movimiento (sin el último segundo de reposo)
      for (final x in s.where(
        (x) => x.time.isBefore(s.first.time.add(const Duration(seconds: 9))),
      )) {
        d.addSample(x);
      }
      final now = s.first.time.add(const Duration(seconds: 9));
      expect(
        d.stepsInLast(const Duration(seconds: 2), now),
        inInclusiveRange(3, 5),
      );
      expect(d.cadence(now), inInclusiveRange(100, 140));
    });
  });
}
