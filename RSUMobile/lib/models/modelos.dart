import 'package:latlong2/latlong.dart';

import '../core/formato.dart';

DateTime? _momento(dynamic v) => v == null ? null : DateTime.parse(v as String).toLocal();

class Conductor {
  final int id;
  final String nombreCompleto;
  final String? dni;
  final String? correo;
  final String? licencia;
  final String? telefono;

  Conductor({required this.id, required this.nombreCompleto, this.dni, this.correo, this.licencia, this.telefono});

  factory Conductor.desdeJson(Map<String, dynamic> j) => Conductor(
        id: j['id'] as int,
        nombreCompleto: (j['nombre_completo'] ?? '') as String,
        dni: j['dni'] as String?,
        correo: j['correo'] as String?,
        licencia: j['licencia'] as String?,
        telefono: j['telefono'] as String?,
      );

  Map<String, dynamic> aJson() => {
        'id': id,
        'nombre_completo': nombreCompleto,
        'dni': dni,
        'correo': correo,
        'licencia': licencia,
        'telefono': telefono,
      };
}

class Turno {
  final String nombre;
  final String horaInicio;
  final String horaFin;

  Turno(this.nombre, this.horaInicio, this.horaFin);

  factory Turno.desdeJson(Map<String, dynamic> j) =>
      Turno((j['nombre'] ?? '') as String, (j['hora_inicio'] ?? '') as String, (j['hora_fin'] ?? '') as String);

  String get etiqueta => '$nombre ($horaInicio - $horaFin)';
}

class Vehiculo {
  final String nombre;
  final String? placa;

  Vehiculo(this.nombre, this.placa);

  factory Vehiculo.desdeJson(Map<String, dynamic> j) => Vehiculo((j['nombre'] ?? '') as String, j['placa'] as String?);

  String get conPlaca => placa == null || placa!.isEmpty ? nombre : '$nombre ($placa)';
}

class Integrante {
  final int id;
  final String nombre;
  final String rol;
  final bool presente;

  Integrante(this.id, this.nombre, this.rol, this.presente);

  factory Integrante.desdeJson(Map<String, dynamic> j) =>
      Integrante(j['id'] as int, j['nombre'] as String, j['rol'] as String, j['presente'] as bool);
}

/// Datos breves de un recorrido asociados a una programación.
class RecorridoBreve {
  final int id;
  final String estado;
  final String estadoTexto;
  final DateTime inicio;
  final DateTime? fin;

  RecorridoBreve({required this.id, required this.estado, required this.estadoTexto, required this.inicio, this.fin});

  bool get enCurso => estado == 'en_curso';

  factory RecorridoBreve.desdeJson(Map<String, dynamic> j) => RecorridoBreve(
        id: j['id'] as int,
        estado: j['estado'] as String,
        estadoTexto: (j['estado_texto'] ?? j['estado']) as String,
        inicio: _momento(j['inicio'])!,
        fin: _momento(j['fin']),
      );
}

class Programacion {
  final int id;
  final DateTime fecha;
  final String estado;
  final String zona;
  final Vehiculo vehiculo;
  final Turno turno;
  final List<String> dias;
  final RecorridoBreve? recorrido;
  // Solo en el detalle ("Programación de hoy"):
  final List<String> ayudantes;
  final List<Integrante> asistencia;
  final bool todosPresentes;
  final bool puedeIniciar;
  final String? motivo;

  Programacion({
    required this.id,
    required this.fecha,
    required this.estado,
    required this.zona,
    required this.vehiculo,
    required this.turno,
    required this.dias,
    this.recorrido,
    this.ayudantes = const [],
    this.asistencia = const [],
    this.todosPresentes = false,
    this.puedeIniciar = false,
    this.motivo,
  });

  factory Programacion.desdeJson(Map<String, dynamic> j) => Programacion(
        id: j['id'] as int,
        fecha: Formato.soloFecha(j['fecha'] as String),
        estado: j['estado'] as String,
        zona: ((j['zona'] as Map?)?['nombre'] ?? '—') as String,
        vehiculo: Vehiculo.desdeJson(Map<String, dynamic>.from(j['vehiculo'] as Map)),
        turno: Turno.desdeJson(Map<String, dynamic>.from(j['turno'] as Map)),
        dias: List<String>.from((j['dias'] ?? const []) as List),
        recorrido: j['recorrido'] == null ? null : RecorridoBreve.desdeJson(Map<String, dynamic>.from(j['recorrido'] as Map)),
        ayudantes: ((j['ayudantes'] ?? const []) as List).map((a) => (a as Map)['nombre'] as String).toList(),
        asistencia: ((j['asistencia'] ?? const []) as List).map((a) => Integrante.desdeJson(Map<String, dynamic>.from(a as Map))).toList(),
        todosPresentes: (j['todos_presentes'] ?? false) as bool,
        puedeIniciar: (j['puede_iniciar'] ?? false) as bool,
        motivo: j['motivo'] as String?,
      );
}

class PuntoGps {
  final LatLng posicion;
  final DateTime momento;

  PuntoGps(this.posicion, this.momento);
}

class Recorrido {
  final int id;
  final int programacionId;
  final String estado;
  final String estadoTexto;
  final DateTime fecha;
  final DateTime inicio;
  final DateTime? fin;
  final String zona;
  final Vehiculo vehiculo;
  final Turno turno;
  final List<String> ayudantes;
  final String? observacion;
  final List<LatLng> zonaVertices;
  final List<PuntoGps> puntos;

  Recorrido({
    required this.id,
    required this.programacionId,
    required this.estado,
    required this.estadoTexto,
    required this.fecha,
    required this.inicio,
    this.fin,
    required this.zona,
    required this.vehiculo,
    required this.turno,
    this.ayudantes = const [],
    this.observacion,
    this.zonaVertices = const [],
    this.puntos = const [],
  });

  bool get enCurso => estado == 'en_curso';

  factory Recorrido.desdeJson(Map<String, dynamic> j) => Recorrido(
        id: j['id'] as int,
        programacionId: j['programacion_id'] as int,
        estado: j['estado'] as String,
        estadoTexto: (j['estado_texto'] ?? j['estado']) as String,
        fecha: Formato.soloFecha(j['fecha'] as String),
        inicio: _momento(j['inicio'])!,
        fin: _momento(j['fin']),
        zona: ((j['zona'] as Map?)?['nombre'] ?? '—') as String,
        vehiculo: Vehiculo.desdeJson(Map<String, dynamic>.from(j['vehiculo'] as Map)),
        turno: Turno.desdeJson(Map<String, dynamic>.from(j['turno'] as Map)),
        ayudantes: ((j['ayudantes'] ?? const []) as List).map((a) => (a as Map)['nombre'] as String).toList(),
        observacion: j['observacion'] as String?,
        zonaVertices: ((j['zona_vertices'] ?? const []) as List)
            .map((v) => LatLng(((v as List)[0] as num).toDouble(), (v[1] as num).toDouble()))
            .toList(),
        puntos: ((j['puntos'] ?? const []) as List)
            .map((p) => PuntoGps(
                  LatLng(((p as Map)['lat'] as num).toDouble(), (p['lng'] as num).toDouble()),
                  _momento(p['momento'])!,
                ))
            .toList(),
      );
}
