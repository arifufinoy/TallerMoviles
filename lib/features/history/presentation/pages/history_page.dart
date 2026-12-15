import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/clay_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/clay.dart';
import '../../domain/entities/activity_record.dart';
import '../cubit/history_cubit.dart';
import '../widgets/delete_record_dialog.dart';
import '../widgets/record_card.dart';
import 'activity_form_page.dart';

/// Historial de actividad física (READ + accesos a CREATE/UPDATE/DELETE).
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  @override
  void initState() {
    super.initState();
    final cubit = context.read<HistoryCubit>();
    if (cubit.state.status != HistoryStatus.ready) cubit.load();
  }

  Future<void> _delete(ActivityRecord record) async {
    final cubit = context.read<HistoryCubit>();
    if (!await DeleteRecordDialog.confirm(context, record)) return;
    final error = await cubit.delete(record);
    if (!mounted) return;
    showClaySnack(context, error ?? 'Registro eliminado', error: error != null);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<HistoryCubit, HistoryState>(
      builder: (context, state) {
        final cubit = context.read<HistoryCubit>();
        return ClayScaffold(
          title: 'Historial',
          subtitle: 'Sincronizado con Supabase',
          actions: [
            ClayIconButton(
              icon: Icons.refresh_rounded,
              tooltip: 'Actualizar',
              onPressed: state.status == HistoryStatus.loading
                  ? null
                  : cubit.load,
            ),
          ],
          floatingActionButton: SizedBox(
            width: 190,
            child: ClayButton(
              label: 'Nuevo registro',
              icon: Icons.add_rounded,
              onPressed: () => ActivityFormPage.open(context),
            ),
          ),
          body: RefreshIndicator(
            color: ClayColors.primary,
            onRefresh: cubit.load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
              children: [
                _WeekSummary(summary: state.week),
                const SizedBox(height: 20),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  child: Row(
                    children: [
                      ClayChoiceChip(
                        label: 'Todas',
                        selected: state.filter == null,
                        onTap: () => cubit.setFilter(null),
                      ),
                      for (final t in ActivityType.values) ...[
                        const SizedBox(width: 10),
                        ClayChoiceChip(
                          label: t.label,
                          icon: t.icon,
                          selected: state.filter == t,
                          selectedColor: t.accent,
                          onTap: () => cubit.setFilter(t),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                ..._content(context, state),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _content(BuildContext context, HistoryState state) {
    switch (state.status) {
      case HistoryStatus.initial:
      case HistoryStatus.loading:
        if (state.records.isEmpty) {
          return const [
            SizedBox(height: 60),
            Center(child: CircularProgressIndicator()),
          ];
        }
        break;
      case HistoryStatus.failure:
        return [
          _Message(
            icon: Icons.cloud_off_rounded,
            color: ClayColors.rose,
            iconColor: ClayColors.red,
            title: 'No se pudo cargar el historial',
            text: state.errorMessage ?? '',
            action: ClayButton(
              label: 'Reintentar',
              icon: Icons.refresh_rounded,
              height: 48,
              onPressed: context.read<HistoryCubit>().load,
            ),
          ),
        ];
      case HistoryStatus.ready:
        break;
    }

    final items = state.visible;
    if (items.isEmpty) {
      return [
        _Message(
          icon: Icons.directions_run_rounded,
          color: ClayColors.lilac,
          iconColor: ClayColors.primary,
          title: state.filter == null
              ? 'Aún no hay actividades'
              : 'Sin actividades de tipo ${state.filter!.label}',
          text:
              'Termina una sesión de pasos, GPS o el detector y guárdala, '
              'o crea un registro manual con "Nuevo registro".',
        ),
      ];
    }
    return [
      for (final r in items) ...[
        RecordCard(
          key: ValueKey(r.id),
          record: r,
          onTap: () => ActivityFormPage.open(context, record: r),
          onDelete: () => _delete(r),
        ),
        const SizedBox(height: 18),
      ],
    ];
  }
}

class _WeekSummary extends StatelessWidget {
  final HistorySummary summary;
  const _WeekSummary({required this.summary});

  @override
  Widget build(BuildContext context) {
    return ClayContainer(
      color: ClayColors.primary,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Últimos 7 días',
            style: TextStyle(
              color: Colors.white70,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${summary.sessions} '
            '${summary.sessions == 1 ? 'sesión' : 'sesiones'} · '
            '${Fmt.duration(summary.duration)}',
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
                value: Fmt.thousands(summary.steps),
                label: 'pasos',
                color: Colors.white,
              ),
              ClayStat(
                value: Fmt.distance(summary.distanceMeters),
                label: 'distancia',
                color: Colors.white,
              ),
              ClayStat(
                value: '${summary.calories}',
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

class _Message extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color iconColor;
  final String title;
  final String text;
  final Widget? action;

  const _Message({
    required this.icon,
    required this.color,
    required this.iconColor,
    required this.title,
    required this.text,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return ClayContainer(
      color: color,
      child: Column(
        children: [
          ClayIconBadge(
            icon: icon,
            color: ClayColors.surface,
            iconColor: iconColor,
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: ClayColors.ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: ClayColors.inkSoft),
          ),
          if (action != null) ...[const SizedBox(height: 16), action!],
        ],
      ),
    );
  }
}
