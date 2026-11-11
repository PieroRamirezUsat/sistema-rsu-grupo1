import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'api.dart';

/// Registra la ubicación del vehículo cada N segundos mientras el recorrido está en curso.
/// Si no hay señal, guarda los puntos y los envía todos juntos cuando vuelve la conexión.
class Rastreo extends ChangeNotifier {
  Rastreo({required this.recorridoId, required this.segundos, List<LatLng> puntosPrevios = const []}) {
    trayectoria.addAll(puntosPrevios);
  }

  final int recorridoId;
  final int segundos;

  final List<LatLng> trayectoria = [];
  final List<Map<String, dynamic>> _pendientes = [];
  LatLng? actual;
  String? error;
  bool activo = false;
  bool enviando = false;
  DateTime? ultimoEnvio;

  StreamSubscription<Position>? _suscripcion;
  Timer? _temporizador;
  Position? _ultima;

  int get pendientes => _pendientes.length;

  /// Pide permisos y verifica que el GPS esté encendido. Devuelve un mensaje si algo falta.
  static Future<String?> verificarPermisos() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return 'Active la ubicación (GPS) del teléfono para registrar el recorrido.';
    }
    var permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) permiso = await Geolocator.requestPermission();
    if (permiso == LocationPermission.denied) return 'Debe permitir el acceso a la ubicación para registrar el recorrido.';
    if (permiso == LocationPermission.deniedForever) {
      return 'El permiso de ubicación está bloqueado. Actívelo en Ajustes > Aplicaciones > RSU Conductor > Permisos.';
    }
    return null;
  }

  Future<void> iniciar() async {
    if (activo) return;
    activo = true;

    final ajustes = defaultTargetPlatform == TargetPlatform.android
        ? AndroidSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 0,
            intervalDuration: Duration(seconds: segundos),
            // Servicio en primer plano: el registro sigue aunque se bloquee la pantalla.
            foregroundNotificationConfig: const ForegroundNotificationConfig(
              notificationTitle: 'Recorrido en curso',
              notificationText: 'RSU está registrando la ubicación del vehículo.',
              enableWakeLock: true,
            ),
          )
        : const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 0);

    _suscripcion = Geolocator.getPositionStream(locationSettings: ajustes).listen(
      (p) {
        _ultima = p;
        actual = LatLng(p.latitude, p.longitude);
        error = null;
        notifyListeners();
      },
      onError: (e) {
        error = 'No se pudo leer el GPS: $e';
        notifyListeners();
      },
    );

    // Primer punto de inmediato y luego uno cada N segundos.
    try {
      _ultima = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high))
          .timeout(const Duration(seconds: 15));
      actual = LatLng(_ultima!.latitude, _ultima!.longitude);
    } catch (_) {/* el stream lo traerá */}
    _registrar();
    _temporizador = Timer.periodic(Duration(seconds: segundos), (_) => _registrar());
  }

  void _registrar() {
    final p = _ultima;
    if (p == null) return;
    final punto = LatLng(p.latitude, p.longitude);
    trayectoria.add(punto);
    _pendientes.add({
      'lat': p.latitude,
      'lng': p.longitude,
      'precision': p.accuracy,
      'momento': DateTime.now().toUtc().toIso8601String(),
    });
    notifyListeners();
    _enviar();
  }

  Future<void> _enviar() async {
    if (enviando || _pendientes.isEmpty) return;
    enviando = true;
    final lote = List<Map<String, dynamic>>.from(_pendientes.take(500));
    try {
      await Api.instancia.enviarPuntos(recorridoId, lote);
      _pendientes.removeRange(0, lote.length);
      ultimoEnvio = DateTime.now();
      error = null;
    } on ApiError catch (e) {
      // 422: el recorrido ya se cerró → se descartan; otros errores se reintentan en el siguiente ciclo.
      if (e.codigo == 422) _pendientes.removeRange(0, lote.length);
      error = e.codigo == null ? 'Sin conexión: ${_pendientes.length} ubicaciones por enviar.' : e.mensaje;
    } finally {
      enviando = false;
      notifyListeners();
    }
  }

  /// Envía lo que quede pendiente antes de finalizar (lo intenta unas veces).
  Future<void> vaciar() async {
    for (var i = 0; i < 3 && _pendientes.isNotEmpty; i++) {
      await _enviar();
      if (_pendientes.isNotEmpty) await Future.delayed(const Duration(seconds: 1));
    }
  }

  Future<void> detener() async {
    activo = false;
    _temporizador?.cancel();
    _temporizador = null;
    await _suscripcion?.cancel();
    _suscripcion = null;
  }

  @override
  void dispose() {
    _temporizador?.cancel();
    _suscripcion?.cancel();
    super.dispose();
  }
}
