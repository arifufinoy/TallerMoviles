import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/clay_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/clay.dart';
import '../../domain/entities/activity_record.dart';

/// Tarjeta clay de un registro del historial.
class RecordCard extends StatelessWidget {
  final ActivityRecord record;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const RecordCard({
    super.key,
    required this.record,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final t = record.type;
    final stats = <Widget>[
      _Pill(Icons.timer_rounded, Fmt.duration(record.duration)),
      if (record.steps > 0)
        _Pill(
          Icons.directions_walk_rounded,
          '${Fmt.thousands(record.steps)} pasos',
        ),
      if (record.distanceMeters > 0)
        _Pill(Icons.route_rounded, Fmt.distance(record.distanceMeters)),
      if (record.calories != null)
        _Pill(Icons.local_fire_department_rounded, '${record.calories} kcal'),
      if (record.fallsDetected > 0)
        _Pill(
          Icons.warning_amber_rounded,
          '${record.fallsDetected} caída${record.fallsDetected == 1 ? '' : 's'}',
          color: ClayColors.red,
        ),
    ];

    return Semantics(
      button: true,
      label: '${record.displayTitle}, ${Fmt.dateTime(record.startedAt)}',
      child: GestureDetector(
        onTap: onTap,
        child: ClayContainer(
          color: t.surface,
          padding: const EdgeInsets.fromLTRB(16, 16, 10, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClayIconBadge(
                    icon: t.icon,
                    color: ClayColors.surface,
                    iconColor: t.accent,
                    size: 48,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          record.displayTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: ClayColors.ink,
                          ),
                        ),
                        Text(
                          '${Fmt.dateTime(record.startedAt)} · ${t.label}',
                          style: const TextStyle(
                            color: ClayColors.inkSoft,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Eliminar',
                    onPressed: onDelete,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: ClayColors.inkSoft,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: stats),
              if (record.source != RecordSource.manual) ...[
                const SizedBox(height: 10),
                Text(
                  'Origen: ${record.source.label}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: ClayColors.inkSoft,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _Pill(this.icon, this.text, {this.color = ClayColors.ink});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
