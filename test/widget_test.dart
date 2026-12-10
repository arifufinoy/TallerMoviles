import 'package:fitness_tracker/features/auth/data/datasources/biometric_datasource.dart';
import 'package:fitness_tracker/features/auth/domain/entities/auth_result.dart';
import 'package:fitness_tracker/features/auth/domain/usecases/authenticate_user.dart';
import 'package:fitness_tracker/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:fitness_tracker/features/auth/presentation/pages/login_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeBiometric implements BiometricDataSource {
  @override
  Future<bool> canAuthenticate() async => true;

  @override
  Future<AuthResult> authenticate() async =>
      const AuthResult(success: true, message: 'ok');
}

void main() {
  testWidgets('La pantalla de login muestra el botón de huella',
      (tester) async {
    var authenticated = false;
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider(
          create: (_) => AuthBloc(AuthenticateUser(_FakeBiometric())),
          child: LoginPage(onAuthSuccess: () => authenticated = true),
        ),
      ),
    );

    expect(find.text('Fitness Tracker'), findsOneWidget);
    expect(find.text('Autenticar con Huella'), findsOneWidget);

    await tester.tap(find.text('Autenticar con Huella'));
    await tester.pumpAndSettle();
    expect(authenticated, isTrue);
  });
}
