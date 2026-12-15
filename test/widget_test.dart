import 'package:fitness_tracker/core/theme/clay_theme.dart';
import 'package:fitness_tracker/features/auth/data/datasources/biometric_datasource.dart';
import 'package:fitness_tracker/features/auth/domain/entities/auth_result.dart';
import 'package:fitness_tracker/features/auth/domain/usecases/authenticate_user.dart';
import 'package:fitness_tracker/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:fitness_tracker/features/auth/presentation/pages/login_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeBiometric implements BiometricDataSource {
  final BiometricSupport support;
  _FakeBiometric(this.support);

  @override
  Future<BiometricSupport> checkSupport() async => support;

  @override
  Future<AuthResult> authenticate() async =>
      const AuthResult(success: true, message: 'ok');
}

Widget _app(BiometricSupport support, VoidCallback onSuccess) => MaterialApp(
  theme: ClayTheme.light(),
  home: BlocProvider(
    create: (_) => AuthBloc(AuthenticateUser(_FakeBiometric(support))),
    child: LoginPage(onAuthSuccess: onSuccess),
  ),
);

void main() {
  testWidgets('Login con huella: entra cuando la biometría responde', (
    tester,
  ) async {
    var authenticated = false;
    await tester.pumpWidget(
      _app(BiometricSupport.available, () => authenticated = true),
    );

    expect(find.text('Fitness Tracker'), findsOneWidget);
    expect(find.text('Autenticar con Huella'), findsOneWidget);

    await tester.tap(find.text('Autenticar con Huella'));
    await tester.pumpAndSettle();
    expect(authenticated, isTrue);
  });

  testWidgets('Sin huellas registradas muestra el motivo', (tester) async {
    var authenticated = false;
    await tester.pumpWidget(
      _app(BiometricSupport.notEnrolled, () => authenticated = true),
    );

    await tester.tap(find.text('Autenticar con Huella'));
    await tester.pumpAndSettle();
    expect(authenticated, isFalse);
    expect(find.textContaining('No hay huellas registradas'), findsOneWidget);
  });
}
