import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/modelos.dart';
import 'sesion.dart';

/// Error con un mensaje listo para mostrar al conductor.
class ApiError implements Exception {
  final String mensaje;
  final int? codigo;

  ApiError(this.mensaje, [this.codigo]);

  bool get sesionVencida => codigo == 401;

  @override
  String toString() => mensaje;
}

/// Cliente de la API del conductor (/api/conductor/...).
class Api {
  Api._();
  static final Api instancia = Api._();

  /// Se llama cuando el servidor rechaza el token (sesión vencida o cuenta dada de baja).
  void Function()? alExpirarSesion;

  final _cliente = http.Client();
  final _sesion = Sesion.instancia;

  Uri _url(String ruta, [Map<String, String>? query]) =>
      Uri.parse('${_sesion.servidor}/api/conductor/$ruta').replace(queryParameters: query);

  Map<String, String> get _cabeceras => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        if (_sesion.token != null) 'Authorization': 'Bearer ${_sesion.token}',
      };

  Future<Map<String, dynamic>> _enviar(String metodo, String ruta, {Object? cuerpo, Map<String, String>? query}) async {
    final http.Response r;
    try {
      final peticion = switch (metodo) {
        'GET' => _cliente.get(_url(ruta, query), headers: _cabeceras),
        _ => _cliente.post(_url(ruta, query), headers: _cabeceras, body: jsonEncode(cuerpo ?? {})),
      };
      r = await peticion.timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw ApiError('El servidor no respondió a tiempo. Revise su conexión.');
    } on SocketException {
      throw ApiError('No se pudo conectar con el servidor (${_sesion.servidor}). Revise la conexión y la dirección del servidor.');
    } on http.ClientException {
      throw ApiError('No se pudo conectar con el servidor (${_sesion.servidor}).');
    }

    Map<String, dynamic> json = {};
    if (r.body.isNotEmpty) {
      try {
        final d = jsonDecode(r.body);
        if (d is Map<String, dynamic>) json = d;
      } catch (_) {/* respuesta no JSON */}
    }

    if (r.statusCode >= 200 && r.statusCode < 300) return json;

    if (r.statusCode == 401 && ruta != 'login') {
      alExpirarSesion?.call();
      throw ApiError('Su sesión expiró. Ingrese nuevamente.', 401);
    }

    // Errores de validación de Laravel: { message, errors: { campo: [mensaje] } }
    final errores = json['errors'];
    if (errores is Map && errores.isNotEmpty) {
      final primero = errores.values.first;
      throw ApiError(primero is List && primero.isNotEmpty ? '${primero.first}' : '${json['message']}', r.statusCode);
    }
    if (r.statusCode == 429) throw ApiError('Demasiados intentos. Espere un minuto e inténtelo de nuevo.', 429);
    throw ApiError((json['message'] as String?)?.isNotEmpty == true ? json['message'] as String : 'Error del servidor (${r.statusCode}).', r.statusCode);
  }

  /* ------------------------------ acceso ------------------------------ */

  Future<void> login(String correo, String clave) async {
    final j = await _enviar('POST', 'login', cuerpo: {'email': correo.trim(), 'password': clave, 'dispositivo': 'app-conductor-${Platform.operatingSystem}'});
    final segundos = ((j['config'] as Map?)?['segundos_entre_puntos'] ?? 5) as int;
    await _sesion.iniciar(j['token'] as String, Conductor.desdeJson(Map<String, dynamic>.from(j['conductor'] as Map)), segundos);
  }

  Future<void> logout() async {
    try {
      await _enviar('POST', 'logout');
    } catch (_) {/* si no hay red, igual se cierra en el teléfono */}
    await _sesion.cerrar();
  }

  /* ------------------------------ programaciones ------------------------------ */

  Future<List<Programacion>> programaciones() async {
    final j = await _enviar('GET', 'programaciones');
    if (j['conductor'] != null) {
      await _sesion.actualizarConductor(Conductor.desdeJson(Map<String, dynamic>.from(j['conductor'] as Map)));
    }
    return (j['data'] as List).map((p) => Programacion.desdeJson(Map<String, dynamic>.from(p as Map))).toList();
  }

  Future<Programacion?> programacionDeHoy() async {
    final j = await _enviar('GET', 'programaciones/hoy');
    return j['data'] == null ? null : Programacion.desdeJson(Map<String, dynamic>.from(j['data'] as Map));
  }

  Future<Programacion> programacion(int id) async {
    final j = await _enviar('GET', 'programaciones/$id');
    return Programacion.desdeJson(Map<String, dynamic>.from(j['data'] as Map));
  }

  /* ------------------------------ recorridos ------------------------------ */

  Future<Recorrido> iniciarRecorrido(int programacionId) async {
    final j = await _enviar('POST', 'programaciones/$programacionId/recorrido');
    return Recorrido.desdeJson(Map<String, dynamic>.from(j['data'] as Map));
  }

  Future<Recorrido?> recorridoActual() async {
    final j = await _enviar('GET', 'recorridos/actual');
    return j['data'] == null ? null : Recorrido.desdeJson(Map<String, dynamic>.from(j['data'] as Map));
  }

  Future<void> enviarPuntos(int recorridoId, List<Map<String, dynamic>> puntos) =>
      _enviar('POST', 'recorridos/$recorridoId/puntos', cuerpo: {'puntos': puntos});

  Future<Recorrido> finalizarRecorrido(int recorridoId, String observacion) async {
    final j = await _enviar('POST', 'recorridos/$recorridoId/finalizar', cuerpo: {'observacion': observacion});
    return Recorrido.desdeJson(Map<String, dynamic>.from(j['data'] as Map));
  }

  Future<({List<Recorrido> items, int pagina, int ultima})> historial({int pagina = 1}) async {
    final j = await _enviar('GET', 'recorridos', query: {'page': '$pagina'});
    return (
      items: (j['data'] as List).map((r) => Recorrido.desdeJson(Map<String, dynamic>.from(r as Map))).toList(),
      pagina: j['pagina'] as int,
      ultima: j['ultima_pagina'] as int,
    );
  }

  Future<Recorrido> recorrido(int id) async {
    final j = await _enviar('GET', 'recorridos/$id');
    return Recorrido.desdeJson(Map<String, dynamic>.from(j['data'] as Map));
  }
}
