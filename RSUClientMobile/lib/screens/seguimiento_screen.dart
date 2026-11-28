import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../core/formato.dart';
import '../core/tema.dart';
import '../models/modelos.dart';
import '../services/api.dart';
import '../services/sesion.dart';
import '../services/ubicacion.dart';
import '../widgets/comunes.dart';
import '../widgets/mapa.dart';
import 'calificar_screen.dart';

/// Seguimiento en vivo: la posición del camión se consulta cada pocos segundos (los mismos que registra el conductor).
/// En ruta se usa la «foto en vivo», muy liviana; la consulta con sesión solo al abrir, al terminar o si faltan puntos.
class SeguimientoScreen extends StatefulWidget {
  const SeguimientoScreen({super.key, required this.programacionId});

  final int programacionId;

  @override
  State<SeguimientoScreen> createState() => _SeguimientoScreenState();
}

class _SeguimientoScreenState extends State<SeguimientoScreen> with WidgetsBindingObserver {
  final List<Punto> _puntos = [];
  Seguimiento? _ultimo;
  String? _error;          // error en la primera carga (no hay nada que mostrar)
  bool _sinRed = false;    // falló una consulta posterior: se sigue mostrando lo último
  bool _rechazada = false;  // hubo conexión, pero el servidor no atendió la consulta
  bool _consultando = false;
  bool _terminado = false;
  bool _avisoFinMostrado = false;
  LatLng? _miUbicacion;
  int? _cadaFoto; // ritmo que pide el servidor
  final _azar = Random();

  Timer? _sondeo;
  Timer? _reloj;
  Duration _desfase = Duration.zero;   // reloj del servidor − reloj del teléfono
  DateTime _ahora = DateTime.now();

  int get _segundos => (_ultimo?.segundosEntrePuntos ?? Sesion.instancia.segundosEntrePuntos).clamp(3, 30).toInt();

  /// Cuánto esperar: bastante más si el camión aún no sale, y siempre con un margen al azar para que
  /// miles de teléfonos no pregunten en el mismo instante.
  Duration get _espera {
    final base = _ultimo?.estado == 'sin_iniciar' ? 20 : (_cadaFoto ?? _segundos).clamp(3, 60).toInt();
    return Duration(milliseconds: base * 1000 + _azar.nextInt(1000));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _consultar();
    _reloj = Timer.periodic(const Duration(seconds: 1), (_) => setState(() => _ahora = DateTime.now()));
    _miPosicion();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sondeo?.cancel();
    _reloj?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    // En segundo plano no se consulta (ahorra batería y datos); al volver se retoma de inmediato.
    if (estado == AppLifecycleState.paused) {
      _sondeo?.cancel();
    } else if (estado == AppLifecycleState.resumed && !_terminado) {
      _consultar();
    }
  }

  /// Ubicación del ciudadano para verla junto al camión. Si no da permiso, simplemente no se muestra.
  Future<void> _miPosicion() async {
    final r = await Ubicacion.actual();
    if (mounted && r.posicion != null) setState(() => _miUbicacion = r.posicion);
  }

  Future<void> _consultar() async {
    if (_consultando || _terminado) return;
    _consultando = true;
    _sondeo?.cancel();
    try {
      if (!await _consultarFoto()) await _consultarCompleto();
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() {
        if (_ultimo == null) {
          _error = e.mensaje;
        } else {
          _sinRed = true;
          _rechazada = e.codigo != null;
        }
      });
    } finally {
      _consultando = false;
      if (mounted && !_terminado && _error == null) {
        _sondeo = Timer(_espera, _consultar);
      }
    }
  }

  int get _ultimoId => _puntos.isEmpty ? 0 : _puntos.last.id;

  /// Camino ligero. Devuelve false cuando hace falta la consulta completa.
  Future<bool> _consultarFoto() async {
    final acceso = _ultimo?.enVivo;
    if (acceso == null) return false;

    final FotoEnVivo foto;
    try {
      foto = await Api.instancia.fotoEnVivo(acceso.ruta);
    } on ApiError catch (e) {
      if (e.codigo == 404) return false;
      rethrow;
    }

    final nuevos = foto.nuevosDesde(_ultimoId);
    if (nuevos == null) return false;
    if (mounted) {
      setState(() {
        _puntos.addAll(nuevos);
        _cadaFoto = foto.cada;
        _sinRed = false;
      });
    }
    return true;
  }

  Future<void> _consultarCompleto() async {
    final s = await Api.instancia.seguimiento(widget.programacionId, desdeId: _ultimoId);
    if (!mounted) return;
    setState(() {
      _ultimo = s;
      _puntos.addAll(s.puntos);
      _desfase = s.ahora.difference(DateTime.now());
      _error = null;
      _sinRed = false;
      _terminado = s.estado != 'en_curso' && s.estado != 'sin_iniciar';
    });
    if (_terminado) _avisarFin();
  }

  Future<void> _avisarFin() async {
    if (_avisoFinMostrado) return;
    _avisoFinMostrado = true;
    final recorrido = _ultimo?.recorrido;
    final puedeCalificar = recorrido != null && recorrido.completado && _ultimo!.programacion.recorrido != null;
    final calificar = await dialogoConfirmacion(
      context,
      titulo: 'Recolección finalizada',
      mensaje: puedeCalificar ? 'El camión terminó el recorrido en su zona. ¿Desea calificar el servicio?' : 'Este servicio ya no está en ruta.',
      aceptar: puedeCalificar ? 'Calificar servicio' : 'Aceptar',
      cancelar: puedeCalificar ? 'Ahora no' : null,
    );
    if (!mounted) return;
    if (calificar && puedeCalificar) {
      await Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => CalificarScreen(recorridoId: recorrido.id)));
    }
  }

  DateTime get _ahoraServidor => _ahora.add(_desfase);

  Duration? get _transcurrido {
    final r = _ultimo?.recorrido;
    if (r == null) return null;
    final fin = r.fin ?? _ahoraServidor;
    final d = fin.difference(r.inicio);
    return d.isNegative ? Duration.zero : d;
  }

  /// Segundos desde la última posición recibida del camión (null si todavía no hay ninguna).
  int? get _segundosSinSenal {
    if (_puntos.isEmpty) return null;
    final d = _ahoraServidor.difference(_puntos.last.momento).inSeconds;
    return d < 0 ? 0 : d;
  }

  bool get _senalPerdida => (_segundosSinSenal ?? 0) > (_segundos * 6).clamp(30, 300).toInt();

  String _haceCuanto(int segundos) => segundos < 90 ? 'hace $segundos s' : 'hace ${(segundos / 60).round()} min';

  @override
  Widget build(BuildContext context) {
    final s = _ultimo;
    return Scaffold(
      appBar: AppBar(title: const Text('Seguimiento en vivo')),
      body: _error != null
          ? Aviso(icono: Icons.cloud_off, mensaje: _error!, boton: 'Reintentar', alPresionar: () {
              setState(() => _error = null);
              _consultar();
            }, color: Colores.rojo)
          : s == null
              ? const Cargando()
              : Column(
                  children: [
                    Expanded(
                      child: Stack(
                        children: [
                          MapaCiudadano(
                            zonas: [ZonaEnMapa(s.programacion.zonaId, s.zonaVertices, resaltada: true)],
                            trayectoria: _puntos.map((p) => p.posicion).toList(),
                            camion: _puntos.isEmpty ? null : _puntos.last.posicion,
                            ubicacion: _miUbicacion,
                          ),
                          if (_sinRed)
                            _banner(_rechazada ? 'El servidor no pudo responder. Reintentando…' : 'Sin conexión. Reintentando…',
                                Colores.rojo, Colores.rojoSuave, _rechazada ? Icons.cloud_off : Icons.wifi_off),
                          if (!_sinRed && s.estado == 'en_curso' && _senalPerdida)
                            _banner('Sin señal del camión ${_haceCuanto(_segundosSinSenal!)}. Se muestra su última posición.', Colores.ambar, Colores.ambarSuave, Icons.signal_cellular_connected_no_internet_0_bar),
                        ],
                      ),
                    ),
                    _panel(s),
                  ],
                ),
    );
  }

  Widget _banner(String texto, Color color, Color fondo, IconData icono) {
    return Positioned(
      left: 12,
      right: 12,
      top: 12,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(10), border: Border.all(color: color.withValues(alpha: 0.4))),
        child: Row(children: [
          Icon(icono, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(texto, style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w600))),
        ]),
      ),
    );
  }

  Widget _panel(Seguimiento s) {
    final enCurso = s.estado == 'en_curso';
    final sinIniciar = s.estado == 'sin_iniciar';
    final t = _transcurrido;

    final (texto, color, fondo, icono) = switch (s.estado) {
      'en_curso' => ('En ruta', Colores.verde, Colores.verdeSuave, Icons.local_shipping),
      'sin_iniciar' => ('Aún no inicia', Colores.azul, const Color(0xFFE3ECF8), Icons.schedule),
      'completado' => ('Recorrido completado', Colores.verde, Colores.verdeSuave, Icons.check_circle),
      _ => ('Finalizado', Colores.textoSuave, const Color(0xFFEDF0F5), Icons.flag),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8)]),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Insignia(texto: texto, color: color, fondo: fondo, icono: icono),
              const Spacer(),
              if (t != null) ...[
                const Icon(Icons.timer_outlined, size: 18, color: Colores.textoSuave),
                const SizedBox(width: 4),
                Text(Formato.duracion(t), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, fontFeatures: [FontFeature.tabularFigures()])),
              ],
            ]),
            const SizedBox(height: 10),
            Text('${s.programacion.zonaNombre} · ${s.programacion.turno.etiqueta}', style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(s.programacion.vehiculo.conPlaca, style: const TextStyle(color: Colores.textoSuave, fontSize: 13)),
            const SizedBox(height: 8),
            if (sinIniciar)
              const Text('El camión todavía no salió. Esta pantalla se actualizará sola cuando inicie el recorrido.', style: TextStyle(color: Colores.textoSuave, fontSize: 13))
            else if (enCurso && _puntos.isEmpty)
              const Text('Esperando la primera ubicación del camión…', style: TextStyle(color: Colores.textoSuave, fontSize: 13))
            else if (enCurso && _segundosSinSenal != null)
              Text('Última ubicación ${_haceCuanto(_segundosSinSenal!)}.', style: const TextStyle(color: Colores.textoSuave, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}
