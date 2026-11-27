import 'package:flutter_test/flutter_test.dart';
import 'package:rsu_conductor/models/modelos.dart';

void main() {
  test('lee una programación como la devuelve /api/conductor/programaciones/hoy', () {
    final p = Programacion.desdeJson({
      'id': 7,
      'fecha': '2026-11-10',
      'estado': 'programado',
      'zona': {'id': 1, 'nombre': 'Zona Norte'},
      'vehiculo': {'id': 2, 'nombre': 'Camión 01', 'placa': 'ABC-123', 'codigo': 'V01'},
      'turno': {'id': 1, 'nombre': 'Mañana', 'hora_inicio': '06:00', 'hora_fin': '14:00'},
      'dias': ['Lunes', 'Martes'],
      'recorrido': null,
      'ayudantes': [
        {'id': 3, 'nombre': 'Carlos López'},
      ],
      'asistencia': [
        {'id': 9, 'nombre': 'Juan Pérez', 'rol': 'conductor', 'presente': true},
        {'id': 3, 'nombre': 'Carlos López', 'rol': 'ayudante', 'presente': false},
      ],
      'todos_presentes': false,
      'puede_iniciar': false,
      'motivo': 'Todo el personal debe registrar su asistencia antes de iniciar el recorrido.',
    });

    expect(p.vehiculo.conPlaca, 'Camión 01 (ABC-123)');
    expect(p.turno.etiqueta, 'Mañana (06:00 - 14:00)');
    expect(p.fecha, DateTime(2026, 11, 10));
    expect(p.asistencia.last.presente, isFalse);
    expect(p.puedeIniciar, isFalse);
  });

  test('lee un recorrido con su trayectoria', () {
    final r = Recorrido.desdeJson({
      'id': 4,
      'programacion_id': 7,
      'estado': 'completado',
      'estado_texto': 'Completado',
      'fecha': '2026-11-10',
      'inicio': '2026-11-10T06:05:00-05:00',
      'fin': '2026-11-10T13:58:00-05:00',
      'zona': {'id': 1, 'nombre': 'Zona Norte'},
      'vehiculo': {'id': 2, 'nombre': 'Camión 01', 'placa': 'ABC-123'},
      'turno': {'nombre': 'Mañana', 'hora_inicio': '06:00', 'hora_fin': '14:00'},
      'observacion': 'Sin incidencias.',
      'zona_vertices': [
        [-6.77, -79.84],
        [-6.78, -79.84],
        [-6.78, -79.83],
      ],
      'puntos': [
        {'lat': -6.7775, 'lng': -79.8401, 'momento': '2026-11-10T06:05:05-05:00'},
        {'lat': -6.7779, 'lng': -79.8405, 'momento': '2026-11-10T06:05:10-05:00'},
      ],
    });

    expect(r.enCurso, isFalse);
    expect(r.puntos, hasLength(2));
    expect(r.zonaVertices, hasLength(3));
    expect(r.fin!.difference(r.inicio).inMinutes, 473);
  });
}
