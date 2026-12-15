import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/clay_theme.dart';
import '../../../../core/widgets/clay.dart';
import '../bloc/auth_bloc.dart';

/// Pantalla de login con huella (claymorfismo).
class LoginPage extends StatelessWidget {
  final VoidCallback onAuthSuccess;

  const LoginPage({super.key, required this.onAuthSuccess});

  @override
  Widget build(BuildContext context) {
    return ClayScaffold(
      title: '',
      showBack: false,
      body: BlocConsumer<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is AuthSuccess) {
            onAuthSuccess();
          } else if (state is AuthFailure) {
            showClaySnack(context, state.message, error: true);
          }
        },
        builder: (context, state) {
          final loading = state is AuthLoading;
          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const ClayIconBadge(
                    icon: Icons.directions_run_rounded,
                    color: ClayColors.peach,
                    iconColor: ClayColors.orange,
                    size: 120,
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'Fitness Tracker',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tu entrenamiento, tus pasos y tus rutas',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 36),
                  ClayContainer(
                    color: ClayColors.lilac,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const ClayIconBadge(
                          icon: Icons.fingerprint_rounded,
                          color: ClayColors.surface,
                          iconColor: ClayColors.primary,
                          size: 84,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Ingresa con tu huella',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: ClayColors.ink,
                          ),
                        ),
                        const SizedBox(height: 20),
                        ClayButton(
                          label: 'Autenticar con Huella',
                          icon: Icons.fingerprint_rounded,
                          loading: loading,
                          onPressed: () => context.read<AuthBloc>().add(
                            AuthenticateRequested(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
