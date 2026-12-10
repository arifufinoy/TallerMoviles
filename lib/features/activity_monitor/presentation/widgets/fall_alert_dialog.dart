import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Diálogo "¿Estás bien?" que aparece al detectar una caída.
///
/// Si en [reminderAfter] (15 s) el usuario no responde, aparece un mensaje
/// secundario que refuerza la solicitud y se llama a [onNoResponse]
/// (que repite el aviso por voz).
///
/// Devuelve `true` si el usuario está bien, `false` si pide ayuda.
class FallAlertDialog extends StatefulWidget {
  final VoidCallback onNoResponse;
  final Duration reminderAfter;

  const FallAlertDialog({
    super.key,
    required this.onNoResponse,
    this.reminderAfter = const Duration(seconds: 15),
  });

  static Future<bool?> show(
    BuildContext context, {
    required VoidCallback onNoResponse,
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false, // obliga a responder
      builder: (_) => PopScope(
        canPop: false,
        child: FallAlertDialog(onNoResponse: onNoResponse),
      ),
    );
  }

  @override
  State<FallAlertDialog> createState() => _FallAlertDialogState();
}

class _FallAlertDialogState extends State<FallAlertDialog> {
  Timer? _ticker;
  int _elapsed = 0;
  bool _showReminder = false;

  @override
  void initState() {
    super.initState();
    HapticFeedback.heavyImpact();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsed++);
      if (!_showReminder && _elapsed >= widget.reminderAfter.inSeconds) {
        setState(() => _showReminder = true);
        HapticFeedback.vibrate();
        widget.onNoResponse();
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = (widget.reminderAfter.inSeconds - _elapsed)
        .clamp(0, widget.reminderAfter.inSeconds);

    return AlertDialog(
      icon: const Icon(Icons.warning_amber_rounded,
          color: Colors.red, size: 56),
      title: const Text('¿Estás bien?', textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Detectamos una posible caída.\nConfirma cómo te encuentras.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          if (!_showReminder)
            Text(
              'Esperando respuesta… $remaining s',
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
          if (_showReminder)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.red),
              ),
              child: Text(
                'No hemos recibido respuesta en ${widget.reminderAfter.inSeconds} s.\n'
                'Por favor, toca un botón para confirmar que estás bien.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.spaceEvenly,
      actions: [
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pop(false),
          icon: const Icon(Icons.sos),
          label: const Text('Necesito ayuda'),
          style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(true),
          icon: const Icon(Icons.check),
          label: const Text('Estoy bien'),
          style: FilledButton.styleFrom(backgroundColor: Colors.green),
        ),
      ],
    );
  }
}
