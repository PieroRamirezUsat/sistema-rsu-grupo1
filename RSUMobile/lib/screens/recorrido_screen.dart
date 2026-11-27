import 'dart:async';

import 'package:flutter/material.dart';

import '../core/formato.dart';
import '../core/tema.dart';
import '../models/modelos.dart';
import '../services/rastreo.dart';
import '../services/sesion.dart';
import '../widgets/comunes.dart';
import '../widgets/mapa.dart';
import 'detalle_recorrido_screen.dart';
import 'finalizar_screen.dart';

/// Rastreo del recorrido en curso: sigue vivo aunque el conductor salga de esta pantalla.
Rastreo? rastreoActivo;

/// 5. Recorrido en curso: registra la ubicación cada 5 segundos y la muestra en el mapa.
class RecorridoScreen extends StatefulWidget {
  const RecorridoScreen({super.key, required this.recorrido});

  final Recorrido recorrido;

  @override
  State<RecorridoScreen> createState() => _RecorridoScreenState();
}

class _RecorridoScreenState extends State<RecorridoScreen> {
  late final Rastreo _rastreo;
  Timer? _reloj;
  Duration _transcurrido = Duration.zero;

  @override
  void initState() {
    super.initState();
    final r = widget.recorrido;
    if (rastreoActivo?.recorridoId != r.id) {
      rastreoActivo?.detener();
      rastreoActivo = Rastreo(
        recorridoId: r.id,
        segundos: Sesion.instancia.segundosEntrePuntos,
        puntosPrevios: r.puntos.map((p) => p.posicion).toList(),
      );
    }
    _rastreo = rastreoActivo!;
    _rastreo.addListener(_actualizar);
    _arrancar();

    _transcurrido = DateTime.now().difference(r.inicio);
    _reloj = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _transcurrido = DateTime.now().difference(r.inicio));
    });
  }

  Future<void> _arrancar() async {
    final problema = await Rastreo.verificarPermisos();
    if (problema != null) {
      if (mounted) mostrarMensaje(context, problema, error: true);
      return;
    }
    await _rastreo.iniciar();
  }

  void _actualizar() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _rastreo.removeListener(_actualizar);
    super.dispose();
  }

  Future<void> _finalizar() async {
    final idCerrado = await Navigator.of(context).push<int>(
      MaterialPageRoute(builder: (_) => FinalizarScreen(recorrido: widget.recorrido, rastreo: _rastreo)),
    );
    if (idCerrado != null && mounted) {
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => DetalleRecorridoScreen(recorridoId: idCerrado)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.recorrido;
    final actual = _rastreo.actual;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recorrido en curso'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              tooltip: 'Finalizar recorrido',
              style: IconButton.styleFrom(backgroundColor: Colores.rojo, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
              onPressed: _finalizar,
              icon: const Icon(Icons.stop, color: Colors.white),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: Column(children: [
              Row(children: [
                Expanded(child: FilaInfo(icono: Icons.location_on, etiqueta: 'Zona', valor: r.zona)),
                Expanded(child: FilaInfo(icono: Icons.local_shipping, etiqueta: 'Vehículo', valor: r.vehiculo.nombre)),
              ]),
              Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Expanded(
                  child: FilaInfo(
                    icono: Icons.groups,
                    etiqueta: 'Ayudantes',
                    valor: r.ayudantes.isEmpty ? 'Sin ayudantes' : r.ayudantes.join('\n'),
                    negrita: false,
                  ),
                ),
                const Insignia(texto: 'En ruta'),
              ]),
            ]),
          ),
          Expanded(
            child: MapaRecorrido(
              trayectoria: _rastreo.trayectoria,
              zona: r.zonaVertices,
              actual: actual,
              seguirPosicion: true,
            ),
          ),
          Container(
            width: double.infinity,
            color: _rastreo.error == null ? Colores.verdeSuave : Colores.ambarSuave,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              Icon(Icons.circle, size: 12, color: _rastreo.error == null ? Colores.verde : Colores.ambar),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _rastreo.error ??
                      (actual == null ? 'Buscando señal GPS...' : 'Registrando ubicación cada ${_rastreo.segundos} segundos...'),
                  style: TextStyle(color: _rastreo.error == null ? const Color(0xFF1E7A3C) : Colores.ambar, fontWeight: FontWeight.w500),
                ),
              ),
            ]),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Row(children: [
                Expanded(
                  child: _dato(
                    Icons.location_on,
                    actual == null ? '—' : '${actual.latitude.toStringAsFixed(4)}, ${actual.longitude.toStringAsFixed(4)}',
                    'Coordenadas actuales',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: _dato(Icons.schedule, Formato.duracion(_transcurrido), 'Tiempo transcurrido')),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dato(IconData icono, String valor, String etiqueta) => Tarjeta(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        color: const Color(0xFFF7F9FC),
        child: Row(children: [
          Icon(icono, color: Colores.azulOscuro),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(valor, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              Text(etiqueta, style: const TextStyle(color: Colores.textoSuave, fontSize: 12)),
            ]),
          ),
        ]),
      );
}
