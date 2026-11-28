import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rsu_conductor/models/modelos.dart';

/// Comprueba que la app lee las respuestas REALES del servidor. `verificar.py` las guarda y pasa la carpeta en la
/// variable RSU_CONTRATO; sin ella (ejecución normal) la prueba se omite.
void main() {
  final carpeta = Platform.environment['RSU_CONTRATO'];

  Map<String, dynamic> leer(String nombre) => jsonDecode(File('$carpeta/$nombre.json').readAsStringSync()) as Map<String, dynamic>;
  Map<String, dynamic> mapa(Object? o) => Map<String, dynamic>.from(o as Map);
  List<Map<String, dynamic>> lista(Object? o) => (o as List).map(mapa).toList();

  test('la app del conductor entiende al servidor', () {
    expect(Conductor.desdeJson(mapa(leer('conductor_login')['conductor'])), isNotNull);
    expect(Programacion.desdeJson(mapa(leer('conductor_hoy')['data'])).asistencia, isNotEmpty);
    expect(lista(leer('conductor_programaciones')['data']).map(Programacion.desdeJson).toList(), isNotEmpty);
    expect(Recorrido.desdeJson(mapa(leer('conductor_recorrido')['data'])), isNotNull);
    expect(Recorrido.desdeJson(mapa(leer('conductor_finalizado')['data'])), isNotNull);
    final historial = leer('conductor_historial');
    expect(lista(historial['data']).map(Recorrido.desdeJson).toList(), isNotEmpty);
    expect(historial['ultima_pagina'], isA<int>());
  }, skip: carpeta == null ? 'Se ejecuta desde verificar.py' : false);
}
