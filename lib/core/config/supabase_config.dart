/// Configuración del proyecto Supabase (BaaS del historial).
///
/// La "publishable key" es pública por diseño: puede ir en la app porque
/// la tabla tiene Row Level Security y cada usuario solo accede a sus
/// propias filas (ver supabase/schema.sql). NUNCA pongas aquí la secret key.
class SupabaseConfig {
  SupabaseConfig._();

  static const url = 'https://qglbihdjjagkmfsffakk.supabase.co';
  static const publishableKey =
      'sb_publishable_oEqRYhUm3c6ViwYdvyV7fg_lvH7GXIJ';

  static const sessionsTable = 'activity_sessions';
}
