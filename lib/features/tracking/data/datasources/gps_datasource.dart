import 'package:geolocator/geolocator.dart';

import '../../domain/entities/location_point.dart';

/// Resultado de preparar el GPS antes de rastrear.
enum GpsReadiness { ready, serviceDisabled, denied, deniedForever }

/// GPS con el plugin **geolocator**.
///
/// v2: reemplaza al MethodChannel/EventChannel 'com.tuinstituto.fitness/gps'
/// y al LocationManager que manejábamos a mano en MainActivity. El plugin ya
/// pide los permisos, comprueba el servicio de ubicación y entrega un Stream.
abstract class GpsDataSource {
  Future<GpsReadiness> prepare();
  Future<LocationPoint?> currentLocation();
  Stream<LocationPoint> track();
  Future<void> openLocationSettings();
  Future<void> openAppSettings();
}

class GpsDataSourceImpl implements GpsDataSource {
  @override
  Future<GpsReadiness> prepare() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return GpsReadiness.serviceDisabled;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      // Android 12+: pide FINE y COARSE en la misma solicitud
      permission = await Geolocator.requestPermission();
    }
    switch (permission) {
      case LocationPermission.always:
      case LocationPermission.whileInUse:
        return GpsReadiness.ready;
      case LocationPermission.deniedForever:
        return GpsReadiness.deniedForever;
      case LocationPermission.denied:
      case LocationPermission.unableToDetermine:
        return GpsReadiness.denied;
    }
  }

  @override
  Future<LocationPoint?> currentLocation() async {
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
      return _toPoint(p);
    } catch (_) {
      final last = await Geolocator.getLastKnownPosition();
      return last == null ? null : _toPoint(last);
    }
  }

  @override
  Stream<LocationPoint> track() {
    return Geolocator.getPositionStream(
      locationSettings: AndroidSettings(
        accuracy: LocationAccuracy.high,
        // Nuevo punto cada 3 m o cada segundo
        distanceFilter: 3,
        intervalDuration: const Duration(seconds: 1),
      ),
    ).map(_toPoint);
  }

  @override
  Future<void> openLocationSettings() => Geolocator.openLocationSettings();

  @override
  Future<void> openAppSettings() => Geolocator.openAppSettings();

  static LocationPoint _toPoint(Position p) => LocationPoint(
    latitude: p.latitude,
    longitude: p.longitude,
    altitude: p.altitude,
    speed: p.speed < 0 ? 0 : p.speed,
    accuracy: p.accuracy,
    timestamp: p.timestamp,
  );
}
