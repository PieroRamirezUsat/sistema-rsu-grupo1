import 'package:latlong2/latlong.dart';

import '../core/formato.dart';

DateTime? _momento(dynamic v) => v == null ? null : DateTime.parse(v as String).toLocal();

/// [[lat, lng], ...] → lista de puntos del mapa.
List<LatLng> _puntos(dynamic v) =>
    ((v as List?) ?? const []).map((p) => LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble())).toList();

class Zona {
  final int id;
  final String nombre;
  final String? departamento;
  final String? provincia;
  final String? distrito;
  final String? descripcion;
  final String? foto;
  final List<String> sectores;
  final List<LatLng> vertices;

  Zona({
    required this.id,
    required this.nombre,
    this.departamento,
    this.provincia,
    this.distrito,
    this.descripcion,
    this.foto,
    this.sectores = const [],
    this.vertices = const [],
  });

  factory Zona.desdeJson(Map<String, dynamic> j) => Zona(
        id: j['id'] as int,
        nombre: (j['nombre'] ?? '') as String,
        departamento: j['departamento'] as String?,
        provincia: j['provincia'] as String?,
        distrito: j['distrito'] as String?,
        descripcion: j['descripcion'] as String?,
        foto: j['foto'] as String?,
        sectores: ((j['sectores'] as List?) ?? const []).map((s) => '$s').toList(),
        vertices: _puntos(j['vertices']),
      );

  Map<String, dynamic> aJson() => {
        'id': id,
        'nombre': nombre,
        'departamento': departamento,
        'provincia': provincia,
        'distrito': distrito,
        'descripcion': descripcion,
        'foto': foto,
        'sectores': sectores,
        'vertices': vertices.map((p) => [p.latitude, p.longitude]).toList(),
      };

  /// "José Leonardo Ortiz, Chiclayo" (lo que haya cargado el administrador).
  String get ubicacion => [distrito, provincia].where((t) => t != null && t.isNotEmpty).join(', ');
}

class Ciudadano {
  final int id;
  final String nombreCompleto;
  final String nombre;
  final String apellidos;
  final String dni;
  final String correo;
  final Zona? zona;

  Ciudadano({required this.id, required this.nombreCompleto, required this.nombre, required this.apellidos, required this.dni, required this.correo, this.zona});

  factory Ciudadano.desdeJson(Map<String, dynamic> j) => Ciudadano(
        id: j['id'] as int,
        nombreCompleto: (j['nombre_completo'] ?? '') as String,
        nombre: (j['nombre'] ?? '') as String,
        apellidos: (j['apellidos'] ?? '') as String,
        dni: (j['dni'] ?? '') as String,
        correo: (j['correo'] ?? '') as String,
        zona: j['zona'] == null ? null : Zona.desdeJson(Map<String, dynamic>.from(j['zona'] as Map)),
      );

  Map<String, dynamic> aJson() => {
        'id': id,
        'nombre_completo': nombreCompleto,
        'nombre': nombre,
        'apellidos': apellidos,
        'dni': dni,
        'correo': correo,
        'zona': zona?.aJson(),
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

class Calificacion {
  final int estrellas;
  final String? comentario;

  Calificacion(this.estrellas, this.comentario);

  factory Calificacion.desdeJson(Map<String, dynamic> j) => Calificacion(j['estrellas'] as int, j['comentario'] as String?);
}

/// Datos mínimos de un recorrido (estado y horas).
class RecorridoBreve {
  final int id;
  final String estado;
  final String estadoTexto;
  final DateTime inicio;
  final DateTime? fin;

  RecorridoBreve({required this.id, required this.estado, required this.estadoTexto, required this.inicio, this.fin});

  factory RecorridoBreve.desdeJson(Map<String, dynamic> j) => RecorridoBreve(
        id: j['id'] as int,
        estado: (j['estado'] ?? '') as String,
        estadoTexto: (j['estado_texto'] ?? '') as String,
        inicio: _momento(j['inicio'])!,
        fin: _momento(j['fin']),
      );

  bool get enCurso => estado == 'en_curso';
  bool get completado => estado == 'completado';
}

class Programacion {
  final int id;
  final DateTime fecha;
  final String estado;
  final int zonaId;
  final String zonaNombre;
  final Vehiculo vehiculo;
  final Turno turno;
  final DateTime inicio;
  final DateTime fin;
  final List<String> dias;
  final RecorridoBreve? recorrido;

  // Solo en el detalle:
  final Zona? zonaDetalle;
  final bool puedeSeguir;
  final Calificacion? calificacion;

  Programacion({
    required this.id,
    required this.fecha,
    required this.estado,
    required this.zonaId,
    required this.zonaNombre,
    required this.vehiculo,
    required this.turno,
    required this.inicio,
    required this.fin,
    required this.dias,
    this.recorrido,
    this.zonaDetalle,
    this.puedeSeguir = false,
    this.calificacion,
  });

  factory Programacion.desdeJson(Map<String, dynamic> j) => Programacion(
        id: j['id'] as int,
        fecha: Formato.soloFecha(j['fecha'] as String),
        estado: (j['estado'] ?? '') as String,
        zonaId: (j['zona'] as Map)['id'] as int,
        zonaNombre: ((j['zona'] as Map)['nombre'] ?? '') as String,
        vehiculo: Vehiculo.desdeJson(Map<String, dynamic>.from(j['vehiculo'] as Map)),
        turno: Turno.desdeJson(Map<String, dynamic>.from(j['turno'] as Map)),
        inicio: _momento(j['inicio'])!,
        fin: _momento(j['fin'])!,
        dias: ((j['dias'] as List?) ?? const []).map((d) => '$d').toList(),
        recorrido: j['recorrido'] == null ? null : RecorridoBreve.desdeJson(Map<String, dynamic>.from(j['recorrido'] as Map)),
        zonaDetalle: j['zona_detalle'] == null ? null : Zona.desdeJson(Map<String, dynamic>.from(j['zona_detalle'] as Map)),
        puedeSeguir: (j['puede_seguir'] ?? false) as bool,
        calificacion: j['calificacion'] == null ? null : Calificacion.desdeJson(Map<String, dynamic>.from(j['calificacion'] as Map)),
      );

  bool get recorridoEnCurso => recorrido?.enCurso ?? false;
  bool get recorridoCompletado => recorrido?.completado ?? false;

  /// Texto y tipo de estado para la insignia de la lista.
  EstadoServicio get estadoServicio {
    if (recorridoEnCurso) return EstadoServicio.enRuta;
    if (recorridoCompletado) return EstadoServicio.completado;
    if (estado == 'finalizado') return EstadoServicio.finalizado;
    if (DateTime.now().isAfter(fin)) return EstadoServicio.sinRegistro;
    return estado == 'reprogramado' ? EstadoServicio.reprogramado : EstadoServicio.programado;
  }
}

enum EstadoServicio {
  programado('Programado'),
  reprogramado('Reprogramado'),
  enRuta('En ruta'),
  completado('Completado'),
  finalizado('Finalizado'),
  sinRegistro('Sin recorrido registrado');

  const EstadoServicio(this.texto);
  final String texto;
}

class Punto {
  final int id;
  final LatLng posicion;
  final DateTime momento;

  Punto(this.id, this.posicion, this.momento);

  factory Punto.desdeJson(Map<String, dynamic> j) =>
      Punto(j['id'] as int, LatLng((j['lat'] as num).toDouble(), (j['lng'] as num).toDouble()), _momento(j['momento'])!);
}

/// Fila del historial (y base del detalle del recorrido).
class Recorrido {
  final int id;
  final String estado;
  final DateTime inicio;
  final DateTime? fin;
  final int programacionId;
  final DateTime fecha;
  final String zonaNombre;
  final Vehiculo vehiculo;
  final Turno turno;
  final Calificacion? calificacion;
  final int totalCalificaciones;
  final double? promedio;

  // Solo en el detalle:
  final List<LatLng> zonaVertices;
  final List<Punto> puntos;

  Recorrido({
    required this.id,
    required this.estado,
    required this.inicio,
    this.fin,
    required this.programacionId,
    required this.fecha,
    required this.zonaNombre,
    required this.vehiculo,
    required this.turno,
    this.calificacion,
    this.totalCalificaciones = 0,
    this.promedio,
    this.zonaVertices = const [],
    this.puntos = const [],
  });

  factory Recorrido.desdeJson(Map<String, dynamic> j) => Recorrido(
        id: j['id'] as int,
        estado: (j['estado'] ?? '') as String,
        inicio: _momento(j['inicio'])!,
        fin: _momento(j['fin']),
        programacionId: j['programacion_id'] as int,
        fecha: Formato.soloFecha(j['fecha'] as String),
        zonaNombre: ((j['zona'] as Map)['nombre'] ?? '') as String,
        vehiculo: Vehiculo.desdeJson(Map<String, dynamic>.from(j['vehiculo'] as Map)),
        turno: Turno.desdeJson(Map<String, dynamic>.from(j['turno'] as Map)),
        calificacion: j['calificacion'] == null ? null : Calificacion.desdeJson(Map<String, dynamic>.from(j['calificacion'] as Map)),
        totalCalificaciones: (j['total_calificaciones'] ?? 0) as int,
        promedio: (j['promedio'] as num?)?.toDouble(),
        zonaVertices: _puntos(j['zona_vertices']),
        puntos: ((j['puntos'] as List?) ?? const []).map((p) => Punto.desdeJson(Map<String, dynamic>.from(p as Map))).toList(),
      );

  Duration? get duracion => fin?.difference(inicio);
  List<LatLng> get trayectoria => puntos.map((p) => p.posicion).toList();
}

/// Dirección ligera que entrega el seguimiento mientras el camión está en ruta.
class AccesoEnVivo {
  final String ruta; // /api/vivo/{clave}
  final int cada;    // segundos entre consultas

  AccesoEnVivo(this.ruta, this.cada);

  factory AccesoEnVivo.desdeJson(Map<String, dynamic> j) => AccesoEnVivo(j['ruta'] as String, (j['cada'] ?? 5) as int);
}

/// «Foto en vivo»: las últimas ubicaciones del camión, iguales para todos los que lo siguen.
class FotoEnVivo {
  final String estado;
  final int anteriorId; // ubicación justo anterior a las que vienen (0 = vienen todas)
  final int cada;
  final List<Punto> puntos;

  FotoEnVivo({required this.estado, required this.anteriorId, required this.cada, required this.puntos});

  factory FotoEnVivo.desdeJson(Map<String, dynamic> j) => FotoEnVivo(
        estado: (j['estado'] ?? '') as String,
        anteriorId: (j['anterior_id'] ?? 0) as int,
        cada: (j['cada'] ?? 5) as int,
        puntos: ((j['puntos'] as List?) ?? const []).map((p) => Punto.desdeJson(Map<String, dynamic>.from(p as Map))).toList(),
      );

  /// Ubicaciones posteriores a [ultimoId]. Devuelve null si hay que pedir el seguimiento completo:
  /// el recorrido terminó, o se perdieron ubicaciones que ya no entran en la foto.
  List<Punto>? nuevosDesde(int ultimoId) {
    if (estado != 'en_curso' || anteriorId > ultimoId) return null;
    return puntos.where((p) => p.id > ultimoId).toList();
  }
}

/// Respuesta del seguimiento en vivo (cada consulta trae solo los puntos nuevos).
class Seguimiento {
  final DateTime ahora;
  final String estado; // sin_iniciar | en_curso | completado | finalizado
  final Programacion programacion;
  final RecorridoBreve? recorrido;
  final List<LatLng> zonaVertices;
  final List<Punto> puntos;
  final int segundosEntrePuntos;
  final AccesoEnVivo? enVivo; // solo mientras está en ruta

  Seguimiento({required this.ahora, required this.estado, required this.programacion, this.recorrido, required this.zonaVertices, required this.puntos, required this.segundosEntrePuntos, this.enVivo});

  factory Seguimiento.desdeJson(Map<String, dynamic> j) => Seguimiento(
        ahora: _momento(j['ahora'])!,
        estado: (j['estado'] ?? '') as String,
        programacion: Programacion.desdeJson(Map<String, dynamic>.from(j['programacion'] as Map)),
        recorrido: j['recorrido'] == null ? null : RecorridoBreve.desdeJson(Map<String, dynamic>.from(j['recorrido'] as Map)),
        zonaVertices: _puntos(j['zona_vertices']),
        puntos: ((j['puntos'] as List?) ?? const []).map((p) => Punto.desdeJson(Map<String, dynamic>.from(p as Map))).toList(),
        segundosEntrePuntos: (j['segundos_entre_puntos'] ?? 5) as int,
        enVivo: j['en_vivo'] == null ? null : AccesoEnVivo.desdeJson(Map<String, dynamic>.from(j['en_vivo'] as Map)),
      );
}
