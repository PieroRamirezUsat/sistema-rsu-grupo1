import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/modelos.dart';
import 'sesion.dart';

/// Error con un mensaje listo para mostrar al ciudadano.
class ApiError implements Exception {
  final String mensaje;
  final int? codigo;

  ApiError(this.mensaje, [this.codigo]);

  bool get sesionVencida => codigo == 401;

  @override
  String toString() => mensaje;
}

/// Cliente de la API del ciudadano (/api/ciudadano/...).
class Api {
  Api._();
  static final Api instancia = Api._();

  /// Se llama cuando el servidor rechaza el token (sesión vencida o cuenta deshabilitada).
  void Function()? alExpirarSesion;

  final _cliente = http.Client();
  final _sesion = Sesion.instancia;

  /// Rutas que se usan sin sesión: un 401 ahí no significa «sesión vencida».
  static const _publicas = {'login', 'registro', 'zonas', 'zonas/ubicacion'};

  Uri _url(String ruta, [Map<String, String>? query]) =>
      Uri.parse('${_sesion.servidor}/api/ciudadano/$ruta').replace(queryParameters: query);

  Map<String, String> get _cabeceras => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        if (_sesion.token != null) 'Authorization': 'Bearer ${_sesion.token}',
      };

  Future<Map<String, dynamic>> _enviar(String metodo, String ruta, {Object? cuerpo, Map<String, String>? query}) async {
    final http.Response r;
    try {
      final url = _url(ruta, query);
      final peticion = switch (metodo) {
        'GET' => _cliente.get(url, headers: _cabeceras),
        'PUT' => _cliente.put(url, headers: _cabeceras, body: jsonEncode(cuerpo ?? {})),
        _ => _cliente.post(url, headers: _cabeceras, body: jsonEncode(cuerpo ?? {})),
      };
      r = await peticion.timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw ApiError('El servidor no respondió a tiempo. Revise su conexión.');
    } on SocketException {
      throw ApiError('No se pudo conectar con el servidor (${_sesion.servidor}). Revise su conexión.');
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

    if (r.statusCode == 401 && !_publicas.contains(ruta)) {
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

  Future<void> _guardarSesion(Map<String, dynamic> j) async {
    final segundos = ((j['config'] as Map?)?['segundos_entre_puntos'] ?? 5) as int;
    await _sesion.iniciar(j['token'] as String, Ciudadano.desdeJson(Map<String, dynamic>.from(j['ciudadano'] as Map)), segundos);
  }

  Future<void> login(String correo, String clave) async {
    final j = await _enviar('POST', 'login', cuerpo: {'email': correo.trim(), 'password': clave, 'dispositivo': 'app-ciudadano-${Platform.operatingSystem}'});
    await _guardarSesion(j);
  }

  Future<void> registro({
    required String dni,
    required String nombre,
    required String apellidos,
    required String correo,
    required String clave,
    required int zonaId,
  }) async {
    final j = await _enviar('POST', 'registro', cuerpo: {
      'dni': dni.trim(),
      'nombre': nombre.trim(),
      'apellidos': apellidos.trim(),
      'email': correo.trim(),
      'password': clave,
      'zone_id': zonaId,
      'dispositivo': 'app-ciudadano-${Platform.operatingSystem}',
    });
    await _guardarSesion(j);
  }

  Future<void> logout() async {
    try {
      await _enviar('POST', 'logout');
    } catch (_) {/* si no hay red, igual se cierra en el teléfono */}
    await _sesion.cerrar();
  }

  Future<Ciudadano> perfil() async {
    final j = await _enviar('GET', 'perfil');
    final c = Ciudadano.desdeJson(Map<String, dynamic>.from(j['ciudadano'] as Map));
    await _sesion.actualizarCiudadano(c);
    return c;
  }

  Future<Ciudadano> cambiarZona(int zonaId) async {
    final j = await _enviar('PUT', 'perfil/zona', cuerpo: {'zone_id': zonaId});
    final c = Ciudadano.desdeJson(Map<String, dynamic>.from(j['ciudadano'] as Map));
    await _sesion.actualizarCiudadano(c);
    return c;
  }

  /* ------------------------------ zonas (públicas) ------------------------------ */

  Future<List<Zona>> zonas() async {
    final j = await _enviar('GET', 'zonas');
    return (j['data'] as List).map((z) => Zona.desdeJson(Map<String, dynamic>.from(z as Map))).toList();
  }

  /// Zonas que contienen la ubicación (puede haber varias, o ninguna con un mensaje).
  Future<({List<Zona> zonas, String? mensaje})> zonasEn(double lat, double lng) async {
    final j = await _enviar('GET', 'zonas/ubicacion', query: {'lat': '$lat', 'lng': '$lng'});
    return (
      zonas: (j['data'] as List).map((z) => Zona.desdeJson(Map<String, dynamic>.from(z as Map))).toList(),
      mensaje: j['mensaje'] as String?,
    );
  }

  /* ------------------------------ programaciones ------------------------------ */

  /// [mes] con formato AAAA-MM; sin él, el mes actual.
  Future<({String mes, List<Programacion> items})> programaciones({String? mes}) async {
    final j = await _enviar('GET', 'programaciones', query: {'mes': ?mes});
    return (
      mes: j['mes'] as String,
      items: (j['data'] as List).map((p) => Programacion.desdeJson(Map<String, dynamic>.from(p as Map))).toList(),
    );
  }

  Future<Programacion> programacion(int id) async {
    final j = await _enviar('GET', 'programaciones/$id');
    return Programacion.desdeJson(Map<String, dynamic>.from(j['data'] as Map));
  }

  /// Seguimiento en vivo: [desdeId] es el último punto que la app ya tiene.
  Future<Seguimiento> seguimiento(int programacionId, {int desdeId = 0}) async {
    final j = await _enviar('GET', 'programaciones/$programacionId/seguimiento', query: {'desde_id': '$desdeId'});
    return Seguimiento.desdeJson(j);
  }

  /// Foto en vivo del camión. Se pide sin sesión para que el servidor reparta la misma respuesta entre todos.
  Future<FotoEnVivo> fotoEnVivo(String ruta) async {
    final http.Response r;
    try {
      r = await _cliente.get(Uri.parse('${_sesion.servidor}$ruta'), headers: const {'Accept': 'application/json'}).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw ApiError('El servidor no respondió a tiempo. Revise su conexión.');
    } on SocketException {
      throw ApiError('No se pudo conectar con el servidor (${_sesion.servidor}). Revise su conexión.');
    } on http.ClientException {
      throw ApiError('No se pudo conectar con el servidor (${_sesion.servidor}).');
    }
    if (r.statusCode != 200) throw ApiError('Error del servidor (${r.statusCode}).', r.statusCode);
    try {
      return FotoEnVivo.desdeJson(Map<String, dynamic>.from(jsonDecode(r.body) as Map));
    } catch (_) {
      throw ApiError('El servidor envió una respuesta que no se pudo leer.');
    }
  }

  /* ------------------------------ recorridos ------------------------------ */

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

  Future<Recorrido> calificar(int recorridoId, int estrellas, String comentario) async {
    final j = await _enviar('POST', 'recorridos/$recorridoId/calificacion', cuerpo: {
      'estrellas': estrellas,
      if (comentario.trim().isNotEmpty) 'comentario': comentario.trim(),
    });
    return Recorrido.desdeJson(Map<String, dynamic>.from(j['data'] as Map));
  }
}
