import '../entities/activity_record.dart';

/// Contrato del historial (CRUD). La capa de presentación solo conoce esta
/// interfaz; la implementación con Supabase está en data/.
abstract class ActivityHistoryRepository {
  /// READ: todas las sesiones del deportista, de la más reciente a la más antigua.
  Future<List<ActivityRecord>> fetchAll();

  /// CREATE: devuelve el registro con su id y fechas asignadas por la BD.
  Future<ActivityRecord> create(ActivityRecord record);

  /// UPDATE
  Future<ActivityRecord> update(ActivityRecord record);

  /// DELETE
  Future<void> delete(String id);
}

/// Error del historial con un mensaje listo para mostrar al usuario.
class HistoryException implements Exception {
  final String message;
  const HistoryException(this.message);

  @override
  String toString() => message;
}
