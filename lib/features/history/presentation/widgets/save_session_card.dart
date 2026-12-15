import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/clay_theme.dart';
import '../../../../core/widgets/clay.dart';
import '../../domain/entities/activity_record.dart';
import '../pages/activity_form_page.dart';

/// Tarjeta que aparece al terminar una sesión (pasos, GPS o detector) para
/// guardarla en el historial de Supabase.
class SaveSessionCard extends StatelessWidget {
  final ActivityRecord draft;

  /// Se llama cuando el registro se guardó o el usuario lo descartó.
  final VoidCallback onDone;

  const SaveSessionCard({super.key, required this.draft, required this.onDone});

  @override
  Widget build(BuildContext context) {
    return ClayContainer(
      color: ClayColors.butter,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const ClayIconBadge(
                icon: Icons.flag_rounded,
                color: ClayColors.surface,
                iconColor: ClayColors.amber,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '¡Sesión terminada!',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: ClayColors.ink,
                      ),
                    ),
                    Text(
                      '${draft.type.label} · guárdala en tu historial',
                      style: const TextStyle(color: ClayColors.inkSoft),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ClayButton(
                  label: 'Descartar',
                  color: ClayColors.surface,
                  foreground: ClayColors.inkSoft,
                  height: 50,
                  onPressed: onDone,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ClayButton(
                  label: 'Guardar',
                  icon: Icons.cloud_upload_rounded,
                  height: 50,
                  onPressed: () async {
                    final saved = await ActivityFormPage.open(
                      context,
                      record: draft,
                    );
                    if (saved) onDone();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
