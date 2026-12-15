import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/theme/clay_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/clay.dart';
import '../../../history/presentation/widgets/save_session_card.dart';
import '../../data/datasources/gps_datasource.dart';
import '../cubit/tracking_cubit.dart';
import '../widgets/route_painter.dart';

/// Ruta GPS (geolocator).
class TrackingPage extends StatelessWidget {
  const TrackingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<TrackingCubit>(),
      child: const _TrackingView(),
    );
  }
}

class _TrackingView extends StatelessWidget {
  const _TrackingView();

  static String _problemText(GpsReadiness? p) {
    switch (p) {
      case GpsReadiness.serviceDisabled:
        return 'La ubicación del teléfono está apagada.';
      case GpsReadiness.denied:
        return 'Necesitamos el permiso de ubicación para trazar la ruta.';
      case GpsReadiness.deniedForever:
        return 'El permiso de ubicación está bloqueado. Actívalo en Ajustes.';
      case GpsReadiness.ready:
      case null:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<TrackingCubit, TrackingState>(
      builder: (context, state) {
        final cubit = context.read<TrackingCubit>();
        return ClayScaffold(
          title: 'Ruta GPS',
          subtitle: 'Ubicación con geolocator',
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              ClayContainer(
                color: ClayColors.sky,
                padding: const EdgeInsets.all(14),
                child: ClayContainer(
                  color: ClayColors.surface,
                  inset: true,
                  radius: 22,
                  padding: EdgeInsets.zero,
                  height: 240,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: state.points.length < 2
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  state.isTracking
                                      ? Icons.satellite_alt_rounded
                                      : Icons.map_rounded,
                                  size: 48,
                                  color: ClayColors.blue,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  state.isTracking
                                      ? 'Buscando señal GPS… camina unos metros'
                                      : 'Inicia para dibujar tu ruta',
                                  style: const TextStyle(
                                    color: ClayColors.inkSoft,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : CustomPaint(
                            painter: RoutePainter(state.points),
                            size: Size.infinite,
                          ),
                  ),
                ),
              ),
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
                      icon: Icons.route_rounded,
                      value: Fmt.distance(state.distanceMeters),
                      label: 'distancia',
                      color: ClayColors.blue,
                    ),
                    ClayStat(
                      icon: Icons.timer_rounded,
                      value: Fmt.clock(state.elapsed),
                      label: 'tiempo',
                      color: ClayColors.green,
                    ),
                    ClayStat(
                      icon: Icons.speed_rounded,
                      value: (state.speed * 3.6).toStringAsFixed(1),
                      label: 'km/h',
                      color: ClayColors.orange,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  'Ritmo medio ${Fmt.pace(state.averageSpeed)} · '
                  '${state.points.length} puntos',
                  style: const TextStyle(color: ClayColors.inkSoft),
                ),
              ),
              if (state.status == TrackingStatus.blocked) ...[
                const SizedBox(height: 16),
                ClayContainer(
                  color: ClayColors.rose,
                  child: Column(
                    children: [
                      Text(
                        _problemText(state.problem),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: ClayColors.ink,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ClayButton(
                        label: 'Abrir ajustes',
                        icon: Icons.settings_rounded,
                        color: ClayColors.surface,
                        foreground: ClayColors.ink,
                        height: 48,
                        onPressed: cubit.openSettings,
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              ClayButton(
                label: state.isTracking ? 'Detener ruta' : 'Iniciar ruta',
                icon: state.isTracking
                    ? Icons.stop_rounded
                    : Icons.play_arrow_rounded,
                color: state.isTracking ? ClayColors.red : ClayColors.blue,
                loading: state.status == TrackingStatus.preparing,
                onPressed: state.isTracking ? cubit.stop : cubit.start,
              ),
              if (state.canSave) ...[
                const SizedBox(height: 24),
                SaveSessionCard(draft: cubit.buildDraft(), onDone: cubit.reset),
              ],
            ],
          ),
        );
      },
    );
  }
}
