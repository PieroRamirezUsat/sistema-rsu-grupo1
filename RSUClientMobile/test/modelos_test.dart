import 'package:flutter_test/flutter_test.dart';
import 'package:rsu_ciudadano/models/modelos.dart';

/// Los mapas JSON de estas pruebas tienen la misma forma que devuelve /api/ciudadano/... (ver ServicioCiudadano.php).
void main() {
  final zonaJson = {
    'id': 1,
    'nombre': 'Zona Norte',
    'departamento': 'Lambayeque',
    'provincia': 'Chiclayo',
    'distrito': 'José Leonardo Ortiz',
    'descripcion': 'Sector norte',
    'foto': null,
    'sectores': ['Urb. Las Flores', 'AA.HH. Santa Rosa'],
    'vertices': [
      [-6.748, -79.845],
      [-6.748, -79.83],
      [-6.76, -79.83],
      [-6.76, -79.845],
    ],
  };

  final programacionJson = {
    'id': 7,
    'fecha': '2026-11-10',
    'estado': 'programado',
    'zona': {'id': 1, 'nombre': 'Zona Norte'},
    'vehiculo': {'id': 2, 'nombre': 'Camión 01', 'placa': 'ABC-123', 'codigo': 'V01'},
    'turno': {'id': 1, 'nombre': 'Mañana', 'hora_inicio': '06:00', 'hora_fin': '14:00'},
    'inicio': '2026-11-10T06:00:00-05:00',
    'fin': '2026-11-10T14:00:00-05:00',
    'dias': ['Lunes', 'Martes'],
    'recorrido': null,
  };

  test('lee la zona con sectores y vértices', () {
    final z = Zona.desdeJson(zonaJson);
    expect(z.sectores, ['Urb. Las Flores', 'AA.HH. Santa Rosa']);
    expect(z.vertices.length, 4);
    expect(z.vertices.first.latitude, -6.748);
    expect(z.ubicacion, 'José Leonardo Ortiz, Chiclayo');
    expect(z.foto, isNull);
  });

  test('el ciudadano se guarda y se vuelve a leer igual (sesión en el teléfono)', () {
    final c = Ciudadano.desdeJson({
      'id': 3,
      'dni': '12345678',
      'nombre': 'María',
      'apellidos': 'Pérez',
      'nombre_completo': 'María Pérez',
      'correo': 'maria@prueba.test',
      'zona': zonaJson,
    });
    final otra = Ciudadano.desdeJson(c.aJson());
    expect(otra.nombreCompleto, 'María Pérez');
    expect(otra.zona!.nombre, 'Zona Norte');
    expect(otra.zona!.vertices.length, 4);
  });

  test('lee una programación sin recorrido como «programado»', () {
    final p = Programacion.desdeJson(programacionJson);
    expect(p.vehiculo.conPlaca, 'Camión 01 (ABC-123)');
    expect(p.turno.etiqueta, 'Mañana (06:00 - 14:00)');
    expect(p.fecha, DateTime(2026, 11, 10));
    expect(p.recorrido, isNull);
    expect(p.puedeSeguir, isFalse);
    expect(p.calificacion, isNull);
    // El turno ya pasó (2026-11-10): sin recorrido registrado.
    expect(p.estadoServicio, EstadoServicio.sinRegistro);
  });

  test('una programación con recorrido en curso permite el seguimiento', () {
    final p = Programacion.desdeJson({
      ...programacionJson,
      'recorrido': {'id': 5, 'estado': 'en_curso', 'estado_texto': 'En ruta', 'inicio': '2026-11-10T06:05:00-05:00', 'fin': null},
      'puede_seguir': true,
      'zona_detalle': zonaJson,
      'calificacion': null,
    });
    expect(p.recorridoEnCurso, isTrue);
    expect(p.puedeSeguir, isTrue);
    expect(p.estadoServicio, EstadoServicio.enRuta);
    expect(p.zonaDetalle!.sectores.length, 2);
  });

  test('lee el recorrido completado con su calificación y el promedio', () {
    final r = Recorrido.desdeJson({
      'id': 5,
      'estado': 'completado',
      'estado_texto': 'Completado',
      'inicio': '2026-11-10T06:05:00-05:00',
      'fin': '2026-11-10T08:05:00-05:00',
      'programacion_id': 7,
      'fecha': '2026-11-10',
      'zona': {'id': 1, 'nombre': 'Zona Norte'},
      'vehiculo': {'id': 2, 'nombre': 'Camión 01', 'placa': 'ABC-123', 'codigo': 'V01'},
      'turno': {'nombre': 'Mañana', 'hora_inicio': '06:00', 'hora_fin': '14:00'},
      'calificacion': {'estrellas': 5, 'comentario': 'Excelente', 'fecha': '2026-11-10T09:00:00-05:00'},
      'total_calificaciones': 2,
      'promedio': 4.0,
      'zona_vertices': zonaJson['vertices'],
      'puntos': [
        {'id': 1, 'lat': -6.75, 'lng': -79.84, 'momento': '2026-11-10T06:06:00-05:00'},
        {'id': 2, 'lat': -6.752, 'lng': -79.839, 'momento': '2026-11-10T06:06:05-05:00'},
      ],
      'segundos_entre_puntos': 5,
    });
    expect(r.duracion, const Duration(hours: 2));
    expect(r.calificacion!.estrellas, 5);
    expect(r.promedio, 4.0);
    expect(r.trayectoria.length, 2);
    expect(r.zonaVertices.length, 4);
  });

  test('lee la respuesta del seguimiento en vivo', () {
    final s = Seguimiento.desdeJson({
      'ahora': '2026-11-10T07:00:00-05:00',
      'estado': 'en_curso',
      'programacion': programacionJson,
      'recorrido': {'id': 5, 'estado': 'en_curso', 'estado_texto': 'En ruta', 'inicio': '2026-11-10T06:05:00-05:00', 'fin': null},
      'zona_vertices': zonaJson['vertices'],
      'puntos': [
        {'id': 9, 'lat': -6.75, 'lng': -79.84, 'momento': '2026-11-10T06:59:55-05:00'},
      ],
      'segundos_entre_puntos': 5,
    });
    expect(s.estado, 'en_curso');
    expect(s.puntos.single.id, 9);
    expect(s.recorrido!.enCurso, isTrue);
    expect(s.programacion.zonaNombre, 'Zona Norte');
  });

  group('foto en vivo', () {
    Map<String, dynamic> punto(int id) => {'id': id, 'lat': -6.76, 'lng': -79.84, 'momento': '2026-11-10T07:00:00-05:00'};

    FotoEnVivo foto({String estado = 'en_curso', int anterior = 0, List<int> ids = const [11, 12, 13]}) =>
        FotoEnVivo.desdeJson({'estado': estado, 'anterior_id': anterior, 'cada': 5, 'puntos': ids.map(punto).toList()});

    test('entrega solo las ubicaciones que faltan', () {
      expect(foto().nuevosDesde(11)!.map((p) => p.id), [12, 13]);
      expect(foto().nuevosDesde(0)!.length, 3);
      expect(foto().nuevosDesde(13), isEmpty);
    });

    test('pide la consulta completa si se perdieron ubicaciones', () {
      expect(foto(anterior: 9).nuevosDesde(5), isNull);
      expect(foto(anterior: 9).nuevosDesde(9)!.length, 3);
      expect(foto(anterior: 9).nuevosDesde(0), isNull);
    });

    test('pide la consulta completa cuando el recorrido termina', () {
      expect(foto(estado: 'completado', ids: []).nuevosDesde(13), isNull);
    });

    test('el seguimiento indica la dirección ligera solo si viene', () {
      final base = {'ahora': '2026-11-10T07:00:00-05:00', 'estado': 'en_curso', 'programacion': programacionJson, 'recorrido': null, 'zona_vertices': [], 'puntos': [], 'segundos_entre_puntos': 5};
      expect(Seguimiento.desdeJson(base).enVivo, isNull);
      expect(Seguimiento.desdeJson({...base, 'en_vivo': {'ruta': '/api/vivo/abc', 'cada': 5}}).enVivo!.ruta, '/api/vivo/abc');
    });
  });
}
