import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/clay_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/clay.dart';
import '../../../history/presentation/widgets/save_session_card.dart';
import '../../domain/entities/motion_activity.dart';
import '../cubit/activity_monitor_cubit.dart';
import '../cubit/activity_monitor_state.dart';
import '../widgets/calibration_sheet.dart';
import '../widgets/fall_alert_dialog.dart';

/// RETO: Detector de actividad física con aviso por voz y caídas.
class ActivityMonitorPage extends StatelessWidget {
  const ActivityMonitorPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<ActivityMonitorCubit>(),
      child: const _ActivityMonitorView(),
    );
  }
}

class _ActivityMonitorView extends StatefulWidget {
  const _ActivityMonitorView();

  @override
  State<_ActivityMonitorView> createState() => _ActivityMonitorViewState();
}

class _ActivityMonitorViewState extends State<_ActivityMonitorView> {
  bool _dialogOpen = false;

  Future<void> _showFallDialog(BuildContext context) async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    final cubit = context.read<ActivityMonitorCubit>();
    final ok = await FallAlertDialog.show(
      context,
      onNoResponse: cubit.fallNoResponse,
    );
    _dialogOpen = false;
    if (!mounted) return;
    cubit.resolveFall(isOk: ok ?? true);
    if (ok == false) {
      showClaySnack(
        this.context,
        'Pide ayuda a alguien cercano o llama al 911.',
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ActivityMonitorCubit, ActivityMonitorState>(
      listenWhen: (prev, curr) =>
          prev.pendingFall != curr.pendingFall ||
          prev.errorMessage != curr.errorMessage,
      listener: (context, state) {
        if (state.pendingFall != null) _showFallDialog(context);
        if (state.errorMessage != null) {
          showClaySnack(context, state.errorMessage!, error: true);
        }
      },
      builder: (context, state) {
        final cubit = context.read<ActivityMonitorCubit>();
        return ClayScaffold(
          title: 'Detector de actividad',
          subtitle: 'Reto · voz y detección de caídas',
          actions: [
            ClayIconButton(
              icon: Icons.tune_rounded,
              tooltip: 'Calibración',
              onPressed: () => CalibrationSheet.show(context),
            ),
          ],
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              _ActivityHero(state: state),
              const SizedBox(height: 20),
              if (state.isActive && !state.voiceReady) ...[
                const _VoiceWarning(),
                const SizedBox(height: 20),
              ],
              _SessionStats(state: state),
              const SizedBox(height: 20),
              ClayButton(
                label: state.isActive ? 'Detener' : 'Iniciar detector',
                icon: state.isActive
                    ? Icons.stop_rounded
                    : Icons.play_arrow_rounded,
                color: state.isActive ? ClayColors.red : ClayColors.green,
                loading: state.status == MonitorStatus.starting,
                onPressed: state.isActive ? cubit.stop : cubit.start,
              ),
              if (state.canSave) ...[
                const SizedBox(height: 20),
                SaveSessionCard(
                  draft: cubit.buildDraft(),
                  onDone: cubit.discardSession,
                ),
              ],
              const SizedBox(height: 20),
              _LiveMetrics(state: state),
              const SizedBox(height: 20),
              _LogCard(state: state),
            ],
          ),
        );
      },
    );
  }
}

class _ActivityHero extends StatelessWidget {
  final ActivityMonitorState state;

  const _ActivityHero({required this.state});

  @override
  Widget build(BuildContext context) {
    final activity = state.announced;
    final (Color surface, Color accent, IconData icon) = switch (activity) {
      MotionActivity.running => (
        ClayColors.peach,
        ClayColors.orange,
        Icons.directions_run_rounded,
      ),
      MotionActivity.walking => (
        ClayColors.sky,
        ClayColors.blue,
        Icons.directions_walk_rounded,
      ),
      MotionActivity.stationary => (
        ClayColors.mint,
        ClayColors.green,
        Icons.accessibility_new_rounded,
      ),
      null => (ClayColors.lilac, ClayColors.primary, Icons.sensors_rounded),
    };
    final title = !state.isActive
        ? 'Detector apagado'
        : (activity?.label ?? 'Detectando…');

    return ClayContainer(
      color: surface,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      child: Column(
        children: [
          ClayIconBadge(
            icon: icon,
            color: ClayColors.surface,
            iconColor: accent,
            size: 104,
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.w900,
              color: accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            state.isActive
                ? 'Último aviso por voz'
                : 'Presiona "Iniciar detector" y sube el volumen',
            style: const TextStyle(color: ClayColors.inkSoft),
          ),
        ],
      ),
    );
  }
}

class _SessionStats extends StatelessWidget {
  final ActivityMonitorState state;
  const _SessionStats({required this.state});

  @override
  Widget build(BuildContext context) {
    return ClayContainer(
      color: ClayColors.surface,
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          ClayStat(
            icon: Icons.directions_walk_rounded,
            value: Fmt.thousands(state.steps),
            label: 'pasos',
            color: ClayColors.primary,
          ),
          ClayStat(
            icon: Icons.speed_rounded,
            value: state.cadence.round().toString(),
            label: 'pasos/min',
            color: ClayColors.blue,
          ),
          ClayStat(
            icon: Icons.timer_rounded,
            value: Fmt.clock(state.sessionDuration),
            label: 'tiempo',
            color: ClayColors.green,
          ),
          ClayStat(
            icon: Icons.personal_injury_rounded,
            value: '${state.fallsDetected}',
            label: 'caídas',
            color: ClayColors.red,
          ),
        ],
      ),
    );
  }
}

class _LiveMetrics extends StatelessWidget {
  final ActivityMonitorState state;

  const _LiveMetrics({required this.state});

  @override
  Widget build(BuildContext context) {
    final r = state.reading;
    final debounce = state.config.debounceMs;
    final progress =
        state.candidate == null || state.candidate == state.announced
        ? 0.0
        : (state.candidateStableMs / debounce).clamp(0.0, 1.0);

    return ClayContainer(
      color: ClayColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sensor en vivo',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              ClayStat(value: r?.activity.label ?? '—', label: 'lectura'),
              ClayStat(
                value: r == null ? '—' : r.std.toStringAsFixed(2),
                label: 'desv. est.\nm/s²',
              ),
              ClayStat(
                value: r?.recentSteps?.toString() ?? '—',
                label: 'pasos en\n2 s',
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            progress > 0
                ? 'Confirmando "${state.candidate!.label}"… '
                      '${state.candidateStableMs} / $debounce ms'
                : 'Estado estable',
            style: const TextStyle(color: ClayColors.inkSoft, fontSize: 12),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(value: progress, minHeight: 8),
          ),
        ],
      ),
    );
  }
}

class _VoiceWarning extends StatelessWidget {
  const _VoiceWarning();

  @override
  Widget build(BuildContext context) {
    return const ClayContainer(
      color: ClayColors.butter,
      child: Row(
        children: [
          Icon(Icons.record_voice_over_rounded, color: ClayColors.amber),
          SizedBox(width: 12),
          Expanded(
            child: Text(
              'Voz en español no confirmada. Instálala en Ajustes › Sistema › '
              'Idioma › Salida de texto a voz.',
              style: TextStyle(color: ClayColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _LogCard extends StatelessWidget {
  final ActivityMonitorState state;

  const _LogCard({required this.state});

  static String _hhmmss(DateTime t) =>
      '${Fmt.two(t.hour)}:${Fmt.two(t.minute)}:${Fmt.two(t.second)}';

  @override
  Widget build(BuildContext context) {
    return ClayContainer(
      color: ClayColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Registro de eventos',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          if (state.log.isEmpty)
            const Text(
              'Sin eventos todavía',
              style: TextStyle(color: ClayColors.inkSoft),
            ),
          for (final e in state.log.take(15))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _hhmmss(e.time),
                    style: const TextStyle(color: ClayColors.inkSoft),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      e.message,
                      style: const TextStyle(color: ClayColors.ink),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
