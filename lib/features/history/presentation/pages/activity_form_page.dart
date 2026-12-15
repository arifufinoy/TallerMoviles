import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/clay_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/clay.dart';
import '../../domain/entities/activity_record.dart';
import '../../domain/services/calorie_estimator.dart';
import '../cubit/history_cubit.dart';
import '../widgets/delete_record_dialog.dart';

/// Crear o editar un registro del historial (CREATE / UPDATE / DELETE).
class ActivityFormPage extends StatefulWidget {
  /// null = registro nuevo vacío. Con id = edición. Sin id = borrador
  /// prellenado (por ejemplo, desde el contador de pasos).
  final ActivityRecord? record;

  const ActivityFormPage({super.key, this.record});

  /// Abre el formulario. Devuelve true si se guardó o borró algo.
  static Future<bool> open(
    BuildContext context, {
    ActivityRecord? record,
  }) async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ActivityFormPage(record: record)),
    );
    return result ?? false;
  }

  @override
  State<ActivityFormPage> createState() => _ActivityFormPageState();
}

class _ActivityFormPageState extends State<ActivityFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _minutes;
  late final TextEditingController _steps;
  late final TextEditingController _km;
  late final TextEditingController _calories;
  late final TextEditingController _notes;
  late ActivityType _type;
  late DateTime _startedAt;

  bool get _editing => widget.record?.id != null;

  @override
  void initState() {
    super.initState();
    final r = widget.record;
    _type = r?.type ?? ActivityType.walking;
    _startedAt = r?.startedAt ?? DateTime.now();
    _title = TextEditingController(text: r?.title ?? '');
    _minutes = TextEditingController(
      text: r == null ? '' : _formatMinutes(r.duration),
    );
    _steps = TextEditingController(
      text: r == null || r.steps == 0 ? '' : r.steps.toString(),
    );
    _km = TextEditingController(
      text: r == null || r.distanceMeters == 0
          ? ''
          : (r.distanceMeters / 1000).toStringAsFixed(2),
    );
    _calories = TextEditingController(text: r?.calories?.toString() ?? '');
    _notes = TextEditingController(text: r?.notes ?? '');
  }

  static String _formatMinutes(Duration d) {
    final m = d.inSeconds / 60;
    return m == m.roundToDouble() ? m.round().toString() : m.toStringAsFixed(1);
  }

  @override
  void dispose() {
    for (final c in [_title, _minutes, _steps, _km, _calories, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  static double? _num(String s) =>
      double.tryParse(s.trim().replaceAll(',', '.'));

  Duration get _duration =>
      Duration(seconds: ((_num(_minutes.text) ?? 0) * 60).round());

  void _estimateCalories() {
    if (_duration == Duration.zero) {
      showClaySnack(context, 'Primero escribe la duración.');
      return;
    }
    setState(() {
      _calories.text = CalorieEstimator.estimate(_type, _duration).toString();
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _startedAt.isAfter(now) ? now : _startedAt,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      helpText: 'Fecha de la actividad',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (d == null) return;
    setState(
      () => _startedAt = DateTime(
        d.year,
        d.month,
        d.day,
        _startedAt.hour,
        _startedAt.minute,
      ),
    );
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_startedAt),
      helpText: 'Hora de inicio',
      cancelText: 'Cancelar',
      confirmText: 'Aceptar',
    );
    if (t == null) return;
    setState(
      () => _startedAt = DateTime(
        _startedAt.year,
        _startedAt.month,
        _startedAt.day,
        t.hour,
        t.minute,
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_startedAt.isAfter(DateTime.now().add(const Duration(minutes: 1)))) {
      showClaySnack(
        context,
        'La fecha no puede estar en el futuro.',
        error: true,
      );
      return;
    }
    final base = widget.record;
    final record = ActivityRecord(
      id: base?.id,
      title: _title.text,
      type: _type,
      source: base?.source ?? RecordSource.manual,
      startedAt: _startedAt,
      duration: _duration,
      steps: int.tryParse(_steps.text.trim()) ?? 0,
      distanceMeters: ((_num(_km.text) ?? 0) * 1000).roundToDouble(),
      calories: int.tryParse(_calories.text.trim()),
      fallsDetected: base?.fallsDetected ?? 0,
      notes: _notes.text,
    );

    final error = await context.read<HistoryCubit>().save(record);
    if (!mounted) return;
    if (error != null) {
      showClaySnack(context, error, error: true);
      return;
    }
    showClaySnack(
      context,
      _editing ? 'Registro actualizado ✓' : 'Guardado en tu historial ✓',
    );
    Navigator.of(context).pop(true);
  }

  Future<void> _delete() async {
    final record = widget.record;
    if (record == null) return;
    final confirmed = await DeleteRecordDialog.confirm(context, record);
    if (!confirmed || !mounted) return;
    final error = await context.read<HistoryCubit>().delete(record);
    if (!mounted) return;
    if (error != null) {
      showClaySnack(context, error, error: true);
      return;
    }
    showClaySnack(context, 'Registro eliminado');
    Navigator.of(context).pop(true);
  }

  // ─── Validadores ───
  String? _required(String? v, {required double max, required String what}) {
    final n = _num(v ?? '');
    if (n == null) return 'Escribe $what';
    if (n <= 0) return 'Debe ser mayor que 0';
    if (n > max) return 'Máximo ${max.toStringAsFixed(0)}';
    return null;
  }

  String? _optional(String? v, {required double max, bool integer = false}) {
    if (v == null || v.trim().isEmpty) return null;
    final n = _num(v);
    if (n == null || (integer && n != n.roundToDouble())) {
      return 'Número no válido';
    }
    if (n < 0) return 'No puede ser negativo';
    if (n > max) return 'Máximo ${max.toStringAsFixed(0)}';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final saving = context.select((HistoryCubit c) => c.state.saving);
    final digits = [FilteringTextInputFormatter.digitsOnly];
    final decimal = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))];

    return ClayScaffold(
      title: _editing ? 'Editar actividad' : 'Nueva actividad',
      subtitle:
          widget.record?.source == null ||
              widget.record!.source == RecordSource.manual
          ? 'Registro manual'
          : 'Desde: ${widget.record!.source.label}',
      actions: [
        if (_editing)
          ClayIconButton(
            icon: Icons.delete_rounded,
            iconColor: ClayColors.red,
            tooltip: 'Eliminar',
            onPressed: saving ? null : _delete,
          ),
      ],
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
          children: [
            const _Label('Tipo de actividad'),
            Wrap(
              spacing: 10,
              runSpacing: 12,
              children: [
                for (final t in ActivityType.values)
                  ClayChoiceChip(
                    label: t.label,
                    icon: t.icon,
                    selected: _type == t,
                    selectedColor: t.accent,
                    onTap: () => setState(() => _type = t),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            ClayTextField(
              controller: _title,
              label: 'Título (opcional)',
              hint: 'Ej. Trote en el parque',
              icon: Icons.edit_rounded,
              maxLength: 80,
            ),
            const SizedBox(height: 18),
            const _Label('Fecha y hora de inicio'),
            Row(
              children: [
                Expanded(
                  child: _PickerTile(
                    icon: Icons.calendar_month_rounded,
                    text: Fmt.date(_startedAt),
                    onTap: _pickDate,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _PickerTile(
                    icon: Icons.schedule_rounded,
                    text: Fmt.time(_startedAt),
                    onTap: _pickTime,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            ClayTextField(
              controller: _minutes,
              label: 'Duración',
              suffix: 'min',
              icon: Icons.timer_rounded,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: decimal,
              validator: (v) =>
                  _required(v, max: 1440, what: 'la duración en minutos'),
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: ClayTextField(
                    controller: _steps,
                    label: 'Pasos',
                    icon: Icons.directions_walk_rounded,
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    validator: (v) => _optional(v, max: 200000, integer: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ClayTextField(
                    controller: _km,
                    label: 'Distancia',
                    suffix: 'km',
                    icon: Icons.route_rounded,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: decimal,
                    validator: (v) => _optional(v, max: 500),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: ClayTextField(
                    controller: _calories,
                    label: 'Calorías',
                    suffix: 'kcal',
                    icon: Icons.local_fire_department_rounded,
                    keyboardType: TextInputType.number,
                    inputFormatters: digits,
                    validator: (v) => _optional(v, max: 20000, integer: true),
                  ),
                ),
                const SizedBox(width: 12),
                ClayButton(
                  label: 'Calcular',
                  icon: Icons.auto_awesome_rounded,
                  expanded: false,
                  height: 52,
                  color: ClayColors.amber,
                  onPressed: _estimateCalories,
                ),
              ],
            ),
            const SizedBox(height: 18),
            ClayTextField(
              controller: _notes,
              label: 'Notas (opcional)',
              hint: '¿Cómo te sentiste?',
              icon: Icons.notes_rounded,
              maxLines: 3,
              maxLength: 500,
            ),
            if ((widget.record?.fallsDetected ?? 0) > 0) ...[
              const SizedBox(height: 18),
              ClayContainer(
                color: ClayColors.rose,
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      color: ClayColors.red,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Caídas detectadas en la sesión: '
                      '${widget.record!.fallsDetected}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 28),
            ClayButton(
              label: _editing ? 'Guardar cambios' : 'Guardar en historial',
              icon: Icons.cloud_upload_rounded,
              loading: saving,
              onPressed: _save,
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 8, bottom: 10),
    child: Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.w700,
        color: ClayColors.ink,
      ),
    ),
  );
}

class _PickerTile extends StatelessWidget {
  final IconData icon;
  final String text;
  final VoidCallback onTap;

  const _PickerTile({
    required this.icon,
    required this.text,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClayContainer(
        color: ClayColors.surface,
        radius: 20,
        depth: 0.4,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        child: Row(
          children: [
            Icon(icon, color: ClayColors.primary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: ClayColors.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
