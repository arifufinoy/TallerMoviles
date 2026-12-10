import 'package:get_it/get_it.dart';

import '../../features/activity_monitor/data/datasources/motion_sensor_datasource.dart';
import '../../features/activity_monitor/data/datasources/voice_datasource.dart';
import '../../features/activity_monitor/presentation/cubit/activity_monitor_cubit.dart';
import '../../features/auth/data/datasources/biometric_datasource.dart';
import '../../features/auth/domain/usecases/authenticate_user.dart';
import '../../features/auth/presentation/bloc/auth_bloc.dart';
import '../platform/screen_service.dart';

/// Service locator (get_it).
final sl = GetIt.instance;

Future<void> initDependencies() async {
  // ─── Auth (Módulo 1) ───
  sl.registerLazySingleton<BiometricDataSource>(
      () => BiometricDataSourceImpl());
  sl.registerLazySingleton(() => AuthenticateUser(sl()));
  sl.registerFactory(() => AuthBloc(sl()));

  // ─── Reto: detector de actividad ───
  sl.registerLazySingleton<MotionSensorDataSource>(
      () => MotionSensorDataSourceImpl());
  // Una sola instancia de TTS para toda la app
  sl.registerLazySingleton<VoiceDataSource>(() => VoiceDataSourceImpl());
  sl.registerLazySingleton(() => ScreenService());
  sl.registerFactory(() => ActivityMonitorCubit(
        sensors: sl(),
        voice: sl(),
        screen: sl(),
      ));
}
