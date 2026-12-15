import 'dart:math' as math;

import 'package:equatable/equatable.dart';

/// Un punto de la ruta GPS.
class LocationPoint extends Equatable {
  final double latitude;
  final double longitude;
  final double altitude;

  /// Velocidad instantánea (m/s).
  final double speed;

  /// Precisión horizontal estimada (m).
  final double accuracy;
  final DateTime timestamp;

  const LocationPoint({
    required this.latitude,
    required this.longitude,
    this.altitude = 0,
    this.speed = 0,
    this.accuracy = 0,
    required this.timestamp,
  });

  /// Distancia en metros (fórmula de Haversine).
  double distanceTo(LocationPoint other) {
    const earthRadius = 6371000.0;
    final lat1 = latitude * math.pi / 180;
    final lat2 = other.latitude * math.pi / 180;
    final dLat = (other.latitude - latitude) * math.pi / 180;
    final dLon = (other.longitude - longitude) * math.pi / 180;
    final a =
        math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1) *
            math.cos(lat2) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    return earthRadius * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  @override
  List<Object?> get props => [latitude, longitude, timestamp];
}
