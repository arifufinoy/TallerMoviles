import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/clay_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/clay.dart';
import '../../../activity_monitor/presentation/pages/activity_monitor_page.dart';
import '../../../history/presentation/cubit/history_cubit.dart';
import '../../../history/presentation/pages/history_page.dart';
import '../../../steps/presentation/pages/steps_page.dart';
import '../../../tracking/presentation/pages/tracking_page.dart';

/// Pantalla principal: resumen de hoy + accesos a cada módulo.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    // Carga el historial en segundo plano para el resumen de hoy
    context.read<HistoryCubit>().load();
  }

  void _open(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  static String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Buenos días';
    if (h < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  @override
  Widget build(BuildContext context) {
    return ClayScaffold(
      title: '${_greeting()} 👋',
      subtitle: '¿Qué vas a entrenar hoy?',
      showBack: false,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          BlocBuilder<HistoryCubit, HistoryState>(
            builder: (context, state) => _TodayCard(state: state),
          ),
          const SizedBox(height: 24),
          Text('Módulos', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 14),
          _FeatureTile(
            title: 'Detector de actividad',
            subtitle: 'Avisos por voz y detección de caídas',
            icon: Icons.record_voice_over_rounded,
            color: ClayColors.lilac,
            accent: ClayColors.primary,
            onTap: () => _open(const ActivityMonitorPage()),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _SquareTile(
                  title: 'Pasos',
                  icon: Icons.directions_walk_rounded,
                  color: ClayColors.peach,
                  accent: ClayColors.orange,
                  onTap: () => _open(const StepsPage()),
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: _SquareTile(
                  title: 'Ruta GPS',
                  icon: Icons.map_rounded,
                  color: ClayColors.sky,
                  accent: ClayColors.blue,
                  onTap: () => _open(const TrackingPage()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _FeatureTile(
            title: 'Historial',
            subtitle: 'Tus actividades guardadas en la nube',
            icon: Icons.history_rounded,
            color: ClayColors.mint,
            accent: ClayColors.green,
            onTap: () => _open(const HistoryPage()),
          ),
        ],
      ),
    );
  }
}

class _TodayCard extends StatelessWidget {
  final HistoryState state;
  const _TodayCard({required this.state});

  @override
  Widget build(BuildContext context) {
    final today = state.today;
    final loading =
        state.status == HistoryStatus.loading && state.records.isEmpty;
    final offline = state.status == HistoryStatus.failure;
    return ClayContainer(
      color: ClayColors.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Hoy',
                  style: TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (loading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
              if (offline)
                const Icon(
                  Icons.cloud_off_rounded,
                  color: Colors.white70,
                  size: 18,
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            today.sessions == 0
                ? 'Aún no registras actividad'
                : '${today.sessions} '
                      '${today.sessions == 1 ? 'actividad' : 'actividades'}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              ClayStat(
                value: Fmt.thousands(today.steps),
                label: 'pasos',
                color: Colors.white,
              ),
              ClayStat(
                value: '${today.duration.inMinutes}',
                label: 'minutos',
                color: Colors.white,
              ),
              ClayStat(
                value: Fmt.distance(today.distanceMeters),
                label: 'distancia',
                color: Colors.white,
              ),
              ClayStat(
                value: '${today.calories}',
                label: 'kcal',
                color: Colors.white,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FeatureTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color accent;
  final VoidCallback onTap;

  const _FeatureTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title,
      child: GestureDetector(
        onTap: onTap,
        child: ClayContainer(
          color: color,
          child: Row(
            children: [
              ClayIconBadge(
                icon: icon,
                color: ClayColors.surface,
                iconColor: accent,
                size: 60,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: ClayColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(color: ClayColors.inkSoft),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: accent, size: 30),
            ],
          ),
        ),
      ),
    );
  }
}

class _SquareTile extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final Color accent;
  final VoidCallback onTap;

  const _SquareTile({
    required this.title,
    required this.icon,
    required this.color,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: title,
      child: GestureDetector(
        onTap: onTap,
        child: AspectRatio(
          aspectRatio: 1,
          child: ClayContainer(
            color: color,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClayIconBadge(
                  icon: icon,
                  color: ClayColors.surface,
                  iconColor: accent,
                  size: 56,
                ),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: ClayColors.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
