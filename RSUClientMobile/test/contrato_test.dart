import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rsu_ciudadano/models/modelos.dart';

/// Comprueba que la app lee las respuestas REALES del servidor. `verificar.py` las guarda y pasa la carpeta en la
/// variable RSU_CONTRATO; sin ella (ejecución normal) la prueba se omite.
void main() {
  final carpeta = Platform.environment['RSU_CONTRATO'];

  Map<String, dynamic> leer(String nombre) => jsonDecode(File('$carpeta/$nombre.json').readAsStringSync()) as Map<String, dynamic>;
  Map<String, dynamic> mapa(Object? o) => Map<String, dynamic>.from(o as Map);
  List<Map<String, dynamic>> lista(Object? o) => (o as List).map(mapa).toList();

  test('la app del ciudadano entiende al servidor', () {
    expect(lista(leer('ciudadano_zonas')['data']).map(Zona.desdeJson), isNotEmpty);
    expect(Ciudadano.desdeJson(mapa(leer('ciudadano_login')['ciudadano'])).correo, contains('@'));
    expect(lista(leer('ciudadano_programaciones')['data']).map(Programacion.desdeJson).toList(), isNotEmpty);
    expect(Programacion.desdeJson(mapa(leer('ciudadano_programacion')['data'])).zonaNombre, isNotEmpty);

    final s = Seguimiento.desdeJson(leer('ciudadano_seguimiento'));
    expect(s.estado, 'en_curso');
    expect(s.puntos, hasLength(5));
    expect(s.enVivo!.ruta, startsWith('/api/vivo/'));

    final foto = FotoEnVivo.desdeJson(leer('ciudadano_foto'));
    expect(foto.nuevosDesde(0), hasLength(5));
    expect(foto.nuevosDesde(s.puntos.last.id), isEmpty);

    final fin = Seguimiento.desdeJson(leer('ciudadano_seguimiento_final'));
    expect(fin.estado, 'completado');
    expect(fin.enVivo, isNull);

    final r = Recorrido.desdeJson(mapa(leer('ciudadano_recorrido')['data']));
    expect(r.calificacion!.estrellas, 5);
    expect(r.puntos, isNotEmpty);
    expect(lista(leer('ciudadano_historial')['data']).map(Recorrido.desdeJson).toList(), isNotEmpty);
  }, skip: carpeta == null ? 'Se ejecuta desde verificar.py' : false);
}
