import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/supabase_config.dart';
import '../../domain/entities/activity_record.dart';
import '../../domain/repositories/activity_history_repository.dart';

/// Implementación del historial con Supabase (BaaS).
///
/// - Tabla: `public.activity_sessions` (ver supabase/schema.sql).
/// - Autenticación: inicio de sesión **anónimo** de Supabase. La primera vez
///   se crea un usuario anónimo para este teléfono y la sesión queda guardada,
///   así que el historial se mantiene entre aperturas de la app.
/// - Seguridad: Row Level Security; cada usuario solo ve/edita sus filas.
///   `user_id` lo rellena la BD con `auth.uid()`.
class SupabaseActivityHistoryRepository implements ActivityHistoryRepository {
  final SupabaseClient client;

  SupabaseActivityHistoryRepository(this.client);

  SupabaseQueryBuilder get _table => client.from(SupabaseConfig.sessionsTable);

  Future<void> _ensureSession() async {
    if (client.auth.currentSession != null) return;
    await client.auth.signInAnonymously();
  }

  @override
  Future<List<ActivityRecord>> fetchAll() => _guard(() async {
    await _ensureSession();
    final rows = await _table
        .select()
        .order('started_at', ascending: false)
        .limit(500);
    return rows.map(ActivityRecord.fromJson).toList();
  });

  @override
  Future<ActivityRecord> create(ActivityRecord record) => _guard(() async {
    await _ensureSession();
    final row = await _table.insert(record.toJson()).select().single();
    return ActivityRecord.fromJson(row);
  });

  @override
  Future<ActivityRecord> update(ActivityRecord record) => _guard(() async {
    final id = record.id;
    if (id == null) {
      throw const HistoryException('El registro aún no está guardado.');
    }
    await _ensureSession();
    final row = await _table
        .update(record.toJson())
        .eq('id', id)
        .select()
        .single();
    return ActivityRecord.fromJson(row);
  });

  @override
  Future<void> delete(String id) => _guard(() async {
    await _ensureSession();
    await _table.delete().eq('id', id);
  });

  /// Traduce los errores técnicos a mensajes claros en español.
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(const Duration(seconds: 15));
    } on HistoryException {
      rethrow;
    } on SocketException {
      throw const HistoryException(
        'Sin conexión a internet. Revisa tus datos o Wi-Fi.',
      );
    } on TimeoutException {
      throw const HistoryException(
        'El servidor tardó demasiado en responder. Inténtalo de nuevo.',
      );
    } on AuthException catch (e) {
      debugPrint('Supabase auth: ${e.message}');
      throw HistoryException(
        'No se pudo iniciar sesión en el historial (${e.message}).',
      );
    } on PostgrestException catch (e) {
      debugPrint('Supabase db: ${e.code} ${e.message}');
      if (e.code == 'PGRST116') {
        throw const HistoryException('El registro ya no existe.');
      }
      if (e.code == '23514') {
        throw const HistoryException('Algún dato no es válido.');
      }
      throw HistoryException('Error del servidor: ${e.message}');
    } catch (e) {
      debugPrint('Historial: $e');
      throw const HistoryException(
        'No se pudo conectar con el historial. Inténtalo de nuevo.',
      );
    }
  }
}
