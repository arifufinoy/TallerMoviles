import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/di/injection_container.dart';
import '../../domain/entities/motion_activity.dart';
import '../cubit/activity_monitor_cubit.dart';
import '../cubit/activity_monitor_state.dart';
import '../widgets/calibration_sheet.dart';
import '../widgets/fall_alert_dialog.dart';

/// RETO: Detector de actividad física con aviso por voz.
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
      ScaffoldMessenger.of(this.context).showSnackBar(
        const SnackBar(
          content: Text('Pide ayuda a alguien cercano o llama al 911.'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 6),
        ),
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
        if (state.pendingFall != null) {
          _showFallDialog(context);
        }
        if (state.errorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.errorMessage!),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
      builder: (context, state) {
        final cubit = context.read<ActivityMonitorCubit>();
        return Scaffold(
          appBar: AppBar(
            title: const Text('Detector de actividad'),
            backgroundColor: const Color(0xFF6366F1),
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                tooltip: 'Calibración',
                icon: const Icon(Icons.tune),
                onPressed: () => CalibrationSheet.show(context),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _ActivityHero(state: state),
              const SizedBox(height: 16),
              if (state.isActive && !state.voiceReady) const _VoiceWarning(),
              _LiveMetrics(state: state),
              const SizedBox(height: 16),
              _LogCard(state: state),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: state.status == MonitorStatus.starting
                ? null
                : (state.isActive ? cubit.stop : cubit.start),
            backgroundColor: state.isActive ? Colors.red : Colors.green,
            foregroundColor: Colors.white,
            icon: Icon(state.isActive ? Icons.stop : Icons.play_arrow),
            label: Text(state.isActive ? 'Detener' : 'Iniciar detector'),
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
    final color = switch (activity) {
      MotionActivity.running => Colors.deepOrange,
      MotionActivity.walking => Colors.blue,
      MotionActivity.stationary => Colors.grey,
      null => const Color(0xFF6366F1),
    };
    final icon = switch (activity) {
      MotionActivity.running => Icons.directions_run,
      MotionActivity.walking => Icons.directions_walk,
      MotionActivity.stationary => Icons.accessibility_new,
      null => Icons.sensors,
    };
    final title = !state.isActive
        ? 'Detector apagado'
        : (activity?.label ?? 'Detectando…');

    return Card(
      elevation: 4,
      color: color,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
        child: Column(
          children: [
            Icon(icon, size: 96, color: Colors.white),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              state.isActive
                  ? 'Último aviso por voz'
                  : 'Presiona "Iniciar detector" y sube el volumen',
              style: const TextStyle(color: Colors.white70),
            ),
          ],
        ),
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
    final progress = state.candidate == null || state.candidate == state.announced
        ? 0.0
        : (state.candidateStableMs / debounce).clamp(0.0, 1.0);

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Sensor en vivo',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _metric('Lectura', r?.activity.label ?? '—'),
                _metric('Desv. est.',
                    r == null ? '—' : '${r.std.toStringAsFixed(2)} m/s²'),
                _metric('|a| media',
                    r == null ? '—' : '${r.meanMagnitude.toStringAsFixed(1)} m/s²'),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              progress > 0
                  ? 'Confirmando "${state.candidate!.label}"… '
                      '${state.candidateStableMs} / $debounce ms'
                  : 'Estado estable',
              style: TextStyle(color: Colors.grey[700], fontSize: 12),
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(value: progress),
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String value) {
    return Column(
      children: [
        Text(value,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
      ],
    );
  }
}

class _VoiceWarning extends StatelessWidget {
  const _VoiceWarning();

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.amber[100],
      child: const ListTile(
        leading: Icon(Icons.record_voice_over, color: Colors.orange),
        title: Text('Voz en español no confirmada'),
        subtitle: Text(
            'Instala la voz en español en Ajustes › Sistema › Idioma › '
            'Salida de texto a voz (Speech Services de Google).'),
      ),
    );
  }
}

class _LogCard extends StatelessWidget {
  final ActivityMonitorState state;

  const _LogCard({required this.state});

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Historial',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (state.log.isEmpty)
              Text('Sin eventos todavía',
                  style: TextStyle(color: Colors.grey[600])),
            for (final e in state.log.take(15))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_hhmmss(e.time),
                        style: TextStyle(color: Colors.grey[600])),
                    const SizedBox(width: 10),
                    Expanded(child: Text(e.message)),
                  ],
                ),
              ),
            const SizedBox(height: 60), // espacio para el FAB
          ],
        ),
      ),
    );
  }

  static String _hhmmss(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}:'
      '${t.second.toString().padLeft(2, '0')}';
}
