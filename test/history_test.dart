import 'package:fitness_tracker/features/history/domain/entities/activity_record.dart';
import 'package:fitness_tracker/features/history/domain/repositories/activity_history_repository.dart';
import 'package:fitness_tracker/features/history/domain/services/calorie_estimator.dart';
import 'package:fitness_tracker/features/history/presentation/cubit/history_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

/// Repositorio en memoria para probar el CRUD sin red.
class FakeRepository implements ActivityHistoryRepository {
  final List<ActivityRecord> rows = [];
  int _nextId = 1;
  bool fail = false;

  void _maybeFail() {
    if (fail) throw const HistoryException('Sin conexión');
  }

  @override
  Future<List<ActivityRecord>> fetchAll() async {
    _maybeFail();
    return [...rows]..sort((a, b) => b.startedAt.compareTo(a.startedAt));
  }

  @override
  Future<ActivityRecord> create(ActivityRecord record) async {
    _maybeFail();
    final saved = record.copyWith(id: 'id-${_nextId++}');
    rows.add(saved);
    return saved;
  }

  @override
  Future<ActivityRecord> update(ActivityRecord record) async {
    _maybeFail();
    final i = rows.indexWhere((r) => r.id == record.id);
    rows[i] = record;
    return record;
  }

  @override
  Future<void> delete(String id) async {
    _maybeFail();
    rows.removeWhere((r) => r.id == id);
  }
}

ActivityRecord sample({
  DateTime? at,
  ActivityType type = ActivityType.walking,
  int steps = 1000,
}) => ActivityRecord(
  title: 'Prueba',
  type: type,
  startedAt: at ?? DateTime.now().subtract(const Duration(hours: 1)),
  duration: const Duration(minutes: 30),
  steps: steps,
  distanceMeters: 2500,
  calories: 120,
);

void main() {
  group('ActivityRecord', () {
    test('toJson solo envía columnas que escribe la app', () {
      final json = sample().toJson();
      expect(json.containsKey('id'), isFalse);
      expect(json.containsKey('user_id'), isFalse);
      expect(json['activity_type'], 'walking');
      expect(json['duration_seconds'], 1800);
      expect((json['started_at'] as String).endsWith('Z'), isTrue);
      expect(json['notes'], isNull); // texto vacío → null
    });

    test('fromJson lee una fila de Supabase', () {
      final r = ActivityRecord.fromJson({
        'id': 'abc',
        'title': '',
        'activity_type': 'running',
        'source': 'gps',
        'started_at': '2026-12-14T10:00:00+00:00',
        'duration_seconds': 600,
        'steps': 0,
        'distance_meters': 1850.5,
        'calories': null,
        'falls_detected': 1,
        'notes': null,
        'created_at': '2026-12-14T10:11:00+00:00',
        'updated_at': '2026-12-14T10:11:00+00:00',
      });
      expect(r.id, 'abc');
      expect(r.type, ActivityType.running);
      expect(r.source, RecordSource.gps);
      expect(r.duration, const Duration(minutes: 10));
      expect(r.distanceMeters, 1850.5);
      expect(r.displayTitle, 'Carrera'); // título vacío → nombre del tipo
      expect(r.fallsDetected, 1);
    });

    test('valor desconocido cae en "otra"', () {
      expect(ActivityType.fromValue('flying'), ActivityType.other);
    });
  });

  group('CalorieEstimator', () {
    test('MET × peso × horas', () {
      // 3.5 MET × 70 kg × 1 h = 245 kcal
      expect(
        CalorieEstimator.estimate(
          ActivityType.walking,
          const Duration(hours: 1),
        ),
        245,
      );
      expect(
        CalorieEstimator.estimate(
          ActivityType.running,
          const Duration(minutes: 30),
        ),
        343,
      );
    });
  });

  group('HistoryCubit (CRUD)', () {
    late FakeRepository repo;
    late HistoryCubit cubit;

    setUp(() {
      repo = FakeRepository();
      cubit = HistoryCubit(repo);
    });

    tearDown(() => cubit.close());

    test('READ: carga los registros', () async {
      repo.rows.add(sample().copyWith(id: 'x'));
      await cubit.load();
      expect(cubit.state.status, HistoryStatus.ready);
      expect(cubit.state.records, hasLength(1));
    });

    test('READ con error muestra el mensaje', () async {
      repo.fail = true;
      await cubit.load();
      expect(cubit.state.status, HistoryStatus.failure);
      expect(cubit.state.errorMessage, 'Sin conexión');
    });

    test('CREATE: agrega y ordena por fecha', () async {
      await cubit.load();
      final old = sample(at: DateTime(2026, 1, 1));
      final recent = sample(at: DateTime(2026, 12, 1));
      expect(await cubit.save(old), isNull);
      expect(await cubit.save(recent), isNull);
      expect(cubit.state.records.first.startedAt, DateTime(2026, 12, 1));
      expect(cubit.state.records.every((r) => r.id != null), isTrue);
    });

    test('UPDATE: reemplaza el registro', () async {
      await cubit.save(sample());
      final saved = cubit.state.records.single;
      expect(await cubit.save(saved.copyWith(steps: 4321)), isNull);
      expect(cubit.state.records.single.steps, 4321);
      expect(repo.rows.single.steps, 4321);
    });

    test('DELETE: lo quita de la lista y del repositorio', () async {
      await cubit.save(sample());
      final saved = cubit.state.records.single;
      expect(await cubit.delete(saved), isNull);
      expect(cubit.state.records, isEmpty);
      expect(repo.rows, isEmpty);
    });

    test('DELETE con error restaura la lista', () async {
      await cubit.save(sample());
      final saved = cubit.state.records.single;
      repo.fail = true;
      expect(await cubit.delete(saved), 'Sin conexión');
      expect(cubit.state.records, hasLength(1));
    });

    test('filtro y resumen semanal', () async {
      await cubit.save(sample(type: ActivityType.walking, steps: 1000));
      await cubit.save(sample(type: ActivityType.running, steps: 3000));
      await cubit.save(
        sample(
          at: DateTime.now().subtract(const Duration(days: 30)),
          steps: 99,
        ),
      );
      cubit.setFilter(ActivityType.running);
      expect(cubit.state.visible, hasLength(1));
      cubit.setFilter(null);
      expect(cubit.state.visible, hasLength(3));
      expect(cubit.state.week.sessions, 2);
      expect(cubit.state.week.steps, 4000);
    });
  });
}
