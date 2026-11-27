import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/modelos.dart';

/// Guarda en el teléfono el token, el ciudadano y la dirección del servidor.
class Sesion {
  Sesion._();
  static final Sesion instancia = Sesion._();

  /// Se puede fijar al compilar con `--dart-define=API_URL=<origen HTTPS>`.
  /// (10.0.2.2 es la PC vista desde el emulador de Android).
  static const servidorPorDefecto = String.fromEnvironment('API_URL', defaultValue: 'https://glowing-spoon-qw4j6rv75vx24jq9-8080.app.github.dev');

  late SharedPreferences _prefs;
  String? token;
  Ciudadano? ciudadano;
  String servidor = servidorPorDefecto;
  int segundosEntrePuntos = 5;

  Future<void> cargar() async {
    _prefs = await SharedPreferences.getInstance();
    token = _prefs.getString('token');
    servidor = _prefs.getString('servidor') ?? servidorPorDefecto;
    segundosEntrePuntos = _prefs.getInt('segundos_entre_puntos') ?? 5;
    final texto = _prefs.getString('ciudadano');
    try {
      ciudadano = texto == null ? null : Ciudadano.desdeJson(jsonDecode(texto) as Map<String, dynamic>);
    } catch (_) {
      ciudadano = null;   // datos guardados con otro formato: se pide ingresar de nuevo
      token = null;
    }
  }

  bool get activa => token != null && ciudadano != null;

  Future<void> iniciar(String nuevoToken, Ciudadano c, int segundos) async {
    token = nuevoToken;
    ciudadano = c;
    segundosEntrePuntos = segundos;
    await _prefs.setString('token', nuevoToken);
    await _prefs.setString('ciudadano', jsonEncode(c.aJson()));
    await _prefs.setInt('segundos_entre_puntos', segundos);
  }

  Future<void> actualizarCiudadano(Ciudadano c) async {
    ciudadano = c;
    await _prefs.setString('ciudadano', jsonEncode(c.aJson()));
  }

  Future<void> cambiarServidor(String url) async {
    servidor = url.trim().replaceAll(RegExp(r'/+$'), '');
    await _prefs.setString('servidor', servidor);
  }

  Future<void> cerrar() async {
    token = null;
    ciudadano = null;
    await _prefs.remove('token');
    await _prefs.remove('ciudadano');
  }
}
