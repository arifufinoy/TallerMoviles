import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/clay_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/clay.dart';
import '../../../history/presentation/widgets/save_session_card.dart';
import '../cubit/step_counter_cubit.dart';

/// Contador de pasos (sensors_plus).
class StepsPage extends StatelessWidget {
  const StepsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<StepCounterCubit>(),
      child: const _StepsView(),
    );
  }
}

class _StepsView extends StatelessWidget {
  const _StepsView();

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<StepCounterCubit, StepCounterState>(
      listenWhen: (a, b) => a.status != b.status,
      listener: (context, state) {
        if (state.status == StepStatus.permissionDenied) {
          showClaySnack(
            context,
            'Necesitamos el permiso de actividad física para contar pasos.',
            error: true,
          );
        }
      },
      builder: (context, state) {
        final cubit = context.read<StepCounterCubit>();
        return ClayScaffold(
          title: 'Contador de pasos',
          subtitle: 'Acelerómetro con sensors_plus',
          actions: [
            ClayIconButton(
              icon: Icons.restart_alt_rounded,
              tooltip: 'Reiniciar',
              onPressed: state.steps > 0 ? cubit.reset : null,
            ),
          ],
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              _StepsDial(state: state),
              const SizedBox(height: 24),
              ClayContainer(
                color: ClayColors.surface,
                padding: const EdgeInsets.symmetric(
                  vertical: 20,
                  horizontal: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    ClayStat(
                      icon: Icons.speed_rounded,
                      value: state.cadence.round().toString(),
                      label: 'pasos/min',
                      color: ClayColors.primary,
                    ),
                    ClayStat(
                      icon: Icons.straighten_rounded,
                      value: Fmt.distance(state.distanceMeters),
                      label: 'distancia aprox.',
                      color: ClayColors.blue,
                    ),
                    ClayStat(
                      icon: Icons.timer_rounded,
                      value: Fmt.clock(state.elapsed),
                      label: 'tiempo',
                      color: ClayColors.green,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              ClayButton(
                label: state.isActive ? 'Detener' : 'Iniciar conteo',
                icon: state.isActive
                    ? Icons.stop_rounded
                    : Icons.play_arrow_rounded,
                color: state.isActive ? ClayColors.red : ClayColors.green,
                loading: state.status == StepStatus.starting,
                onPressed: state.isActive ? cubit.stop : cubit.start,
              ),
              if (state.canSave) ...[
                const SizedBox(height: 24),
                SaveSessionCard(draft: cubit.buildDraft(), onDone: cubit.reset),
              ],
              const SizedBox(height: 20),
              const Text(
                'Lleva el teléfono en el bolsillo o en la mano mientras caminas. '
                'El conteo filtra las vibraciones y el doble golpe talón/punta.',
                textAlign: TextAlign.center,
                style: TextStyle(color: ClayColors.inkSoft, fontSize: 12),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StepsDial extends StatelessWidget {
  final StepCounterState state;

  const _StepsDial({required this.state});

  @override
  Widget build(BuildContext context) {
    final running = state.paceLabel == 'Corriendo';
    final accent = running ? ClayColors.orange : ClayColors.primary;
    return Center(
      child: ClayContainer(
        color: running ? ClayColors.peach : ClayColors.lilac,
        radius: 130,
        width: 260,
        height: 260,
        padding: const EdgeInsets.all(26),
        child: ClayContainer(
          color: ClayColors.surface,
          radius: 110,
          depth: 0.6,
          padding: EdgeInsets.zero,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                running
                    ? Icons.directions_run_rounded
                    : Icons.directions_walk_rounded,
                color: accent,
                size: 34,
              ),
              Text(
                Fmt.thousands(state.steps),
                style: TextStyle(
                  fontSize: 48,
                  fontWeight: FontWeight.w900,
                  color: accent,
                ),
              ),
              const Text(
                'pasos',
                style: TextStyle(color: ClayColors.inkSoft, fontSize: 15),
              ),
              const SizedBox(height: 6),
              Text(
                state.paceLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: ClayColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
