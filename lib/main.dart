import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/supabase_config.dart';
import 'core/di/injection_container.dart';
import 'core/theme/clay_theme.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/history/presentation/cubit/history_cubit.dart';
import 'features/home/presentation/pages/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // BaaS del historial. No hace peticiones de red aquí: la sesión anónima se
  // crea la primera vez que se usa el historial.
  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.publishableKey,
  );

  await initDependencies();
  runApp(const FitnessApp());
}

class FitnessApp extends StatelessWidget {
  const FitnessApp({super.key});

  @override
  Widget build(BuildContext context) {
    // HistoryCubit va por encima de MaterialApp para que todas las rutas
    // (pasos, GPS, detector, formulario) compartan el mismo historial.
    return BlocProvider<HistoryCubit>.value(
      value: sl<HistoryCubit>(),
      child: MaterialApp(
        title: 'Fitness Tracker',
        debugShowCheckedModeBanner: false,
        theme: ClayTheme.light(),
        home: BlocProvider(
          create: (_) => sl<AuthBloc>(),
          child: const AuthWrapper(),
        ),
      ),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _isAuthenticated = false;

  @override
  Widget build(BuildContext context) {
    if (_isAuthenticated) return const HomePage();
    return LoginPage(
      onAuthSuccess: () => setState(() => _isAuthenticated = true),
    );
  }
}
