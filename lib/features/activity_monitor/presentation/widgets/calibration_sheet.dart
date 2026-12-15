import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/clay_theme.dart';
import '../../../../core/widgets/clay.dart';
import '../../domain/entities/detection_config.dart';
import '../cubit/activity_monitor_cubit.dart';
import '../cubit/activity_monitor_state.dart';

/// Panel para ajustar los umbrales en el propio teléfono.
///
/// La sensibilidad del acelerómetro cambia entre modelos, así que un umbral
/// que funciona en un teléfono puede fallar en otro. Este panel muestra los
/// valores en vivo (desviación estándar) para calibrar en campo.
class CalibrationSheet extends StatelessWidget {
  const CalibrationSheet({super.key});

  static Future<void> show(BuildContext context) {
    final cubit = context.read<ActivityMonitorCubit>();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) =>
          BlocProvider.value(value: cubit, child: const CalibrationSheet()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ActivityMonitorCubit, ActivityMonitorState>(
      builder: (context, state) {
        final c = state.config;
        final cubit = context.read<ActivityMonitorCubit>();
        final std = state.reading?.std;

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Calibración',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  std == null
                      ? 'Inicia el detector para ver valores en vivo.'
                      : 'Desviación estándar actual: ${std.toStringAsFixed(2)} m/s²',
                  style: const TextStyle(color: ClayColors.inkSoft),
                ),
                const SizedBox(height: 12),
                _slider(
                  label: 'Quieto si std <',
                  value: c.stationaryStdMax,
                  min: 0.3,
                  max: 3.0,
                  unit: 'm/s²',
                  onChanged: (v) => cubit.updateConfig(
                    c.copyWith(
                      stationaryStdMax: v,
                      runningStdMin: c.runningStdMin <= v + 0.5
                          ? v + 0.5
                          : null,
                    ),
                  ),
                ),
                _slider(
                  label: 'Corriendo si std ≥',
                  value: c.runningStdMin,
                  min: 3.0,
                  max: 10.0,
                  unit: 'm/s²',
                  onChanged: (v) => cubit.updateConfig(
                    c.copyWith(
                      runningStdMin: v < c.stationaryStdMax + 0.5
                          ? c.stationaryStdMax + 0.5
                          : v,
                    ),
                  ),
                ),
                _slider(
                  label: 'Debounce (estado estable)',
                  value: c.debounceMs.toDouble(),
                  // Máx. 1400 ms para no superar los 3 s del reto
                  min: 500,
                  max: 1400,
                  divisions: 9,
                  unit: 'ms',
                  decimals: 0,
                  onChanged: (v) =>
                      cubit.updateConfig(c.copyWith(debounceMs: v.round())),
                ),
                _slider(
                  label: 'Impacto de caída ≥',
                  value: c.impactThreshold / DetectionConfig.g,
                  min: 1.4,
                  max: 4.0,
                  unit: 'g',
                  onChanged: (v) => cubit.updateConfig(
                    c.copyWith(impactThreshold: v * DetectionConfig.g),
                  ),
                ),
                _slider(
                  label: 'Cambio de orientación ≥',
                  value: c.orientationChangeDeg,
                  min: 20,
                  max: 80,
                  divisions: 12,
                  unit: '°',
                  decimals: 0,
                  onChanged: (v) =>
                      cubit.updateConfig(c.copyWith(orientationChangeDeg: v)),
                ),
                Text(
                  'Latencia máxima teórica del aviso: '
                  '${(c.worstCaseLatencyMs / 1000).toStringAsFixed(1)} s '
                  '(ventana ${c.windowMs} ms + debounce ${c.debounceMs} ms)',
                  style: const TextStyle(
                    color: ClayColors.inkSoft,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ClayButton(
                        label: 'Restaurar',
                        icon: Icons.settings_backup_restore_rounded,
                        color: ClayColors.surface,
                        foreground: ClayColors.ink,
                        height: 50,
                        onPressed: () =>
                            cubit.updateConfig(const DetectionConfig()),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ClayButton(
                        label: 'Probar diálogo',
                        icon: Icons.personal_injury_rounded,
                        color: ClayColors.peach,
                        foreground: ClayColors.ink,
                        height: 50,
                        onPressed: state.pendingFall == null
                            ? () {
                                Navigator.of(context).pop();
                                cubit.simulateFall();
                              }
                            : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _slider({
    required String label,
    required double value,
    required double min,
    required double max,
    required String unit,
    required ValueChanged<double> onChanged,
    int? divisions,
    int decimals = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label ${value.toStringAsFixed(decimals)} $unit',
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
