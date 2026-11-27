import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/modelos.dart';

/// Guarda en el teléfono el token, el conductor y la dirección del servidor.
class Sesion {
  Sesion._();
  static final Sesion instancia = Sesion._();

  /// Se puede fijar al compilar con `--dart-define=API_URL=<origen HTTPS>`.
  static const servidorPorDefecto = String.fromEnvironment('API_URL', defaultValue: 'https://glowing-spoon-qw4j6rv75vx24jq9-8080.app.github.dev');

  late SharedPreferences _prefs;
  String? token;
  Conductor? conductor;
  String servidor = servidorPorDefecto;
  int segundosEntrePuntos = 5;

  Future<void> cargar() async {
    _prefs = await SharedPreferences.getInstance();
    token = _prefs.getString('token');
    servidor = _prefs.getString('servidor') ?? servidorPorDefecto;
    segundosEntrePuntos = _prefs.getInt('segundos_entre_puntos') ?? 5;
    final texto = _prefs.getString('conductor');
    conductor = texto == null ? null : Conductor.desdeJson(jsonDecode(texto) as Map<String, dynamic>);
  }

  bool get activa => token != null && conductor != null;

  Future<void> iniciar(String nuevoToken, Conductor c, int segundos) async {
    token = nuevoToken;
    conductor = c;
    segundosEntrePuntos = segundos;
    await _prefs.setString('token', nuevoToken);
    await _prefs.setString('conductor', jsonEncode(c.aJson()));
    await _prefs.setInt('segundos_entre_puntos', segundos);
  }

  Future<void> actualizarConductor(Conductor c) async {
    conductor = c;
    await _prefs.setString('conductor', jsonEncode(c.aJson()));
  }

  Future<void> cambiarServidor(String url) async {
    servidor = url.trim().replaceAll(RegExp(r'/+$'), '');
    await _prefs.setString('servidor', servidor);
  }

  Future<void> cerrar() async {
    token = null;
    conductor = null;
    await _prefs.remove('token');
    await _prefs.remove('conductor');
  }
}
