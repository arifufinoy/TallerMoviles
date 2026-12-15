import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/clay_theme.dart';

/// Tipo de actividad del registro (columna `activity_type`).
enum ActivityType {
  walking(
    'walking',
    'Caminata',
    Icons.directions_walk_rounded,
    ClayColors.blue,
    ClayColors.sky,
  ),
  running(
    'running',
    'Carrera',
    Icons.directions_run_rounded,
    ClayColors.orange,
    ClayColors.peach,
  ),
  mixed(
    'mixed',
    'Mixta',
    Icons.sync_alt_rounded,
    ClayColors.primary,
    ClayColors.lilac,
  ),
  other(
    'other',
    'Otra',
    Icons.fitness_center_rounded,
    ClayColors.green,
    ClayColors.mint,
  );

  const ActivityType(
    this.value,
    this.label,
    this.icon,
    this.accent,
    this.surface,
  );

  final String value;
  final String label;
  final IconData icon;
  final Color accent;
  final Color surface;

  static ActivityType fromValue(String? v) => ActivityType.values.firstWhere(
    (t) => t.value == v,
    orElse: () => ActivityType.other,
  );
}

/// De dónde salió el registro (columna `source`).
enum RecordSource {
  manual('manual', 'Manual'),
  steps('steps', 'Contador de pasos'),
  gps('gps', 'Ruta GPS'),
  monitor('monitor', 'Detector de actividad');

  const RecordSource(this.value, this.label);

  final String value;
  final String label;

  static RecordSource fromValue(String? v) => RecordSource.values.firstWhere(
    (s) => s.value == v,
    orElse: () => RecordSource.manual,
  );
}

/// Una sesión de actividad física guardada en el historial.
class ActivityRecord extends Equatable {
  /// null mientras no se ha guardado en Supabase.
  final String? id;
  final String title;
  final ActivityType type;
  final RecordSource source;
  final DateTime startedAt;
  final Duration duration;
  final int steps;
  final double distanceMeters;
  final int? calories;
  final int fallsDetected;
  final String? notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ActivityRecord({
    this.id,
    required this.title,
    required this.type,
    this.source = RecordSource.manual,
    required this.startedAt,
    required this.duration,
    this.steps = 0,
    this.distanceMeters = 0,
    this.calories,
    this.fallsDetected = 0,
    this.notes,
    this.createdAt,
    this.updatedAt,
  });

  bool get isNew => id == null;

  /// Título a mostrar (si el usuario no puso uno).
  String get displayTitle => title.trim().isEmpty ? type.label : title.trim();

  /// Velocidad media en m/s (0 si no hay distancia).
  double get averageSpeed =>
      duration.inSeconds == 0 ? 0 : distanceMeters / duration.inSeconds;

  factory ActivityRecord.fromJson(Map<String, dynamic> json) {
    return ActivityRecord(
      id: json['id'] as String?,
      title: (json['title'] as String?) ?? '',
      type: ActivityType.fromValue(json['activity_type'] as String?),
      source: RecordSource.fromValue(json['source'] as String?),
      startedAt: DateTime.parse(json['started_at'] as String).toLocal(),
      duration: Duration(seconds: (json['duration_seconds'] as num).toInt()),
      steps: (json['steps'] as num?)?.toInt() ?? 0,
      distanceMeters: (json['distance_meters'] as num?)?.toDouble() ?? 0,
      calories: (json['calories'] as num?)?.toInt(),
      fallsDetected: (json['falls_detected'] as num?)?.toInt() ?? 0,
      notes: json['notes'] as String?,
      createdAt: json['created_at'] == null
          ? null
          : DateTime.parse(json['created_at'] as String).toLocal(),
      updatedAt: json['updated_at'] == null
          ? null
          : DateTime.parse(json['updated_at'] as String).toLocal(),
    );
  }

  /// Solo las columnas que la app escribe. `id`, `user_id`, `created_at` y
  /// `updated_at` los pone la base de datos.
  Map<String, dynamic> toJson() => {
    'title': title.trim(),
    'activity_type': type.value,
    'source': source.value,
    'started_at': startedAt.toUtc().toIso8601String(),
    'duration_seconds': duration.inSeconds,
    'steps': steps,
    'distance_meters': distanceMeters,
    'calories': calories,
    'falls_detected': fallsDetected,
    'notes': (notes == null || notes!.trim().isEmpty) ? null : notes!.trim(),
  };

  ActivityRecord copyWith({
    String? id,
    String? title,
    ActivityType? type,
    RecordSource? source,
    DateTime? startedAt,
    Duration? duration,
    int? steps,
    double? distanceMeters,
    int? calories,
    bool clearCalories = false,
    int? fallsDetected,
    String? notes,
  }) {
    return ActivityRecord(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type ?? this.type,
      source: source ?? this.source,
      startedAt: startedAt ?? this.startedAt,
      duration: duration ?? this.duration,
      steps: steps ?? this.steps,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      calories: clearCalories ? null : (calories ?? this.calories),
      fallsDetected: fallsDetected ?? this.fallsDetected,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    title,
    type,
    source,
    startedAt,
    duration,
    steps,
    distanceMeters,
    calories,
    fallsDetected,
    notes,
    createdAt,
    updatedAt,
  ];
}
