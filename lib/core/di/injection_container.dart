import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/activity_monitor/data/datasources/voice_datasource.dart';
import '../../features/activity_monitor/presentation/cubit/activity_monitor_cubit.dart';
import '../../features/auth/data/datasources/biometric_datasource.dart';
import '../../features/auth/domain/usecases/authenticate_user.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../../features/history/data/repositories/supabase_activity_history_repository.dart';
import '../../features/history/domain/repositories/activity_history_repository.dart';
import '../../features/history/presentation/cubit/history_cubit.dart';
import '../../features/steps/presentation/cubit/step_counter_cubit.dart';
import '../../features/tracking/data/datasources/gps_datasource.dart';
import '../../features/tracking/presentation/cubit/tracking_cubit.dart';
import '../platform/screen_service.dart';
import '../sensors/motion_sensor_datasource.dart';

/// Service locator (get_it).
final sl = GetIt.instance;

/// Registra todas las dependencias. Requiere que Supabase ya esté inicializado.
Future<void> initDependencies() async {
  // ─── Plataforma (Pigeon) ───
  sl.registerLazySingleton(() => ScreenService());

  // ─── Auth: biometría con Pigeon ───
  sl.registerLazySingleton<BiometricDataSource>(
    () => BiometricDataSourceImpl(),
  );
  sl.registerLazySingleton(() => AuthenticateUser(sl()));
  sl.registerFactory(() => AuthBloc(sl()));

  // ─── Sensores: sensors_plus ───
  sl.registerLazySingleton<MotionSensorDataSource>(
    () => MotionSensorDataSourceImpl(),
  );
  sl.registerFactory(() => StepCounterCubit(sl()));

  // ─── GPS: geolocator ───
  sl.registerLazySingleton<GpsDataSource>(() => GpsDataSourceImpl());
  sl.registerFactory(() => TrackingCubit(sl()));

  // ─── Reto: detector de actividad ───
  sl.registerLazySingleton<VoiceDataSource>(() => VoiceDataSourceImpl());
  sl.registerFactory(
    () => ActivityMonitorCubit(sensors: sl(), voice: sl(), screen: sl()),
  );

  // ─── Historial: Supabase ───
  sl.registerLazySingleton<SupabaseClient>(() => Supabase.instance.client);
  sl.registerLazySingleton<ActivityHistoryRepository>(
    () => SupabaseActivityHistoryRepository(sl()),
  );
  // Una sola instancia para toda la app: así lo que se guarda desde pasos,
  // GPS o el detector aparece al instante en el historial y en el inicio.
  sl.registerLazySingleton(() => HistoryCubit(sl()));
}
