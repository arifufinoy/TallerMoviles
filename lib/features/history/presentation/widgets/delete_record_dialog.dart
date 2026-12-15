import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/clay_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/clay.dart';
import '../../domain/entities/activity_record.dart';

/// Confirmación antes de borrar (DELETE es permanente).
class DeleteRecordDialog {
  DeleteRecordDialog._();

  static Future<bool> confirm(
    BuildContext context,
    ActivityRecord record,
  ) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const ClayIconBadge(
          icon: Icons.delete_rounded,
          color: ClayColors.rose,
          iconColor: ClayColors.red,
        ),
        title: const Text('¿Eliminar actividad?', textAlign: TextAlign.center),
        content: Text(
          '"${record.displayTitle}" del ${Fmt.dateTime(record.startedAt)} '
          'se borrará de tu historial. Esta acción no se puede deshacer.',
          textAlign: TextAlign.center,
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        actions: [
          Row(
            children: [
              Expanded(
                child: ClayButton(
                  label: 'Cancelar',
                  color: ClayColors.surface,
                  foreground: ClayColors.ink,
                  height: 48,
                  onPressed: () => Navigator.of(ctx).pop(false),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ClayButton(
                  label: 'Eliminar',
                  color: ClayColors.red,
                  height: 48,
                  onPressed: () => Navigator.of(ctx).pop(true),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    return result ?? false;
  }
}
