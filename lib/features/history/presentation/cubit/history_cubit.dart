import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/activity_record.dart';
import '../../domain/repositories/activity_history_repository.dart';

enum HistoryStatus { initial, loading, ready, failure }

/// Totales para la tarjeta de resumen.
class HistorySummary extends Equatable {
  final int sessions;
  final Duration duration;
  final int steps;
  final double distanceMeters;
  final int calories;

  const HistorySummary({
    this.sessions = 0,
    this.duration = Duration.zero,
    this.steps = 0,
    this.distanceMeters = 0,
    this.calories = 0,
  });

  factory HistorySummary.of(Iterable<ActivityRecord> records) {
    var sessions = 0, seconds = 0, steps = 0, calories = 0;
    double meters = 0;
    for (final r in records) {
      sessions++;
      seconds += r.duration.inSeconds;
      steps += r.steps;
      meters += r.distanceMeters;
      calories += r.calories ?? 0;
    }
    return HistorySummary(
      sessions: sessions,
      duration: Duration(seconds: seconds),
      steps: steps,
      distanceMeters: meters,
      calories: calories,
    );
  }

  @override
  List<Object?> get props => [
    sessions,
    duration,
    steps,
    distanceMeters,
    calories,
  ];
}

class HistoryState extends Equatable {
  final HistoryStatus status;
  final List<ActivityRecord> records;
  final ActivityType? filter;
  final String? errorMessage;

  /// true mientras se guarda o borra (deshabilita botones).
  final bool saving;

  const HistoryState({
    this.status = HistoryStatus.initial,
    this.records = const [],
    this.filter,
    this.errorMessage,
    this.saving = false,
  });

  List<ActivityRecord> get visible => filter == null
      ? records
      : records.where((r) => r.type == filter).toList();

  /// Resumen de los últimos 7 días.
  HistorySummary get week {
    final from = DateTime.now().subtract(const Duration(days: 7));
    return HistorySummary.of(records.where((r) => r.startedAt.isAfter(from)));
  }

  /// Resumen de hoy.
  HistorySummary get today {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    return HistorySummary.of(
      records.where((r) => !r.startedAt.isBefore(start)),
    );
  }

  HistoryState copyWith({
    HistoryStatus? status,
    List<ActivityRecord>? records,
    ActivityType? filter,
    bool clearFilter = false,
    String? errorMessage,
    bool? saving,
  }) {
    return HistoryState(
      status: status ?? this.status,
      records: records ?? this.records,
      filter: clearFilter ? null : (filter ?? this.filter),
      errorMessage: errorMessage,
      saving: saving ?? this.saving,
    );
  }

  @override
  List<Object?> get props => [status, records, filter, errorMessage, saving];
}

/// CRUD del historial de actividad física.
class HistoryCubit extends Cubit<HistoryState> {
  final ActivityHistoryRepository repository;

  HistoryCubit(this.repository) : super(const HistoryState());

  /// READ
  Future<void> load() async {
    emit(state.copyWith(status: HistoryStatus.loading));
    try {
      final records = await repository.fetchAll();
      emit(state.copyWith(status: HistoryStatus.ready, records: records));
    } on HistoryException catch (e) {
      emit(
        state.copyWith(status: HistoryStatus.failure, errorMessage: e.message),
      );
    }
  }

  /// CREATE o UPDATE según si el registro ya tiene id.
  /// Devuelve null si salió bien, o el mensaje de error.
  Future<String?> save(ActivityRecord record) async {
    emit(state.copyWith(saving: true));
    try {
      if (record.isNew) {
        final created = await repository.create(record);
        emit(
          state.copyWith(
            saving: false,
            status: HistoryStatus.ready,
            records: _sorted([created, ...state.records]),
          ),
        );
      } else {
        final updated = await repository.update(record);
        emit(
          state.copyWith(
            saving: false,
            records: _sorted([
              for (final r in state.records) r.id == updated.id ? updated : r,
            ]),
          ),
        );
      }
      return null;
    } on HistoryException catch (e) {
      emit(state.copyWith(saving: false));
      return e.message;
    }
  }

  /// DELETE. Devuelve null si salió bien, o el mensaje de error.
  Future<String?> delete(ActivityRecord record) async {
    final id = record.id;
    if (id == null) return null;
    final previous = state.records;
    // Borrado optimista: desaparece de la lista al instante.
    emit(
      state.copyWith(
        saving: true,
        records: previous.where((r) => r.id != id).toList(),
      ),
    );
    try {
      await repository.delete(id);
      emit(state.copyWith(saving: false));
      return null;
    } on HistoryException catch (e) {
      emit(state.copyWith(saving: false, records: previous));
      return e.message;
    }
  }

  void setFilter(ActivityType? type) {
    emit(
      type == null
          ? state.copyWith(clearFilter: true)
          : state.copyWith(filter: type),
    );
  }

  static List<ActivityRecord> _sorted(List<ActivityRecord> list) =>
      [...list]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
}
