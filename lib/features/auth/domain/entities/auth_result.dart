import 'package:equatable/equatable.dart';

/// Disponibilidad del lector biométrico (independiente de Pigeon).
enum BiometricSupport { available, noHardware, notEnrolled, unavailable }

/// Resultado de la autenticación biométrica
class AuthResult extends Equatable {
  final bool success;
  final String? message;

  const AuthResult({required this.success, this.message});

  @override
  List<Object?> get props => [success, message];
}
