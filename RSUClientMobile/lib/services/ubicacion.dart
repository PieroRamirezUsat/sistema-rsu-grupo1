import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Resultado de pedir la ubicación del teléfono: o hay posición o hay un mensaje para mostrar.
class ResultadoUbicacion {
  final LatLng? posicion;
  final String? mensaje;

  const ResultadoUbicacion.ok(LatLng this.posicion) : mensaje = null;
  const ResultadoUbicacion.error(String this.mensaje) : posicion = null;
}

/// Ubicación puntual del ciudadano (no se rastrea en segundo plano).
class Ubicacion {
  static Future<ResultadoUbicacion> actual() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const ResultadoUbicacion.error('Active la ubicación (GPS) del teléfono o elija su zona en el mapa.');
      }
      var permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) permiso = await Geolocator.requestPermission();
      if (permiso == LocationPermission.denied) {
        return const ResultadoUbicacion.error('No permitió el acceso a la ubicación. Puede elegir su zona tocándola en el mapa.');
      }
      if (permiso == LocationPermission.deniedForever) {
        return const ResultadoUbicacion.error('El permiso de ubicación está bloqueado. Actívelo en Ajustes > Aplicaciones > RSU Ciudadano > Permisos, o elija su zona en el mapa.');
      }

      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
      );
      return ResultadoUbicacion.ok(LatLng(p.latitude, p.longitude));
    } catch (_) {
      return const ResultadoUbicacion.error('No se pudo obtener su ubicación. Inténtelo de nuevo o elija su zona en el mapa.');
    }
  }
}
