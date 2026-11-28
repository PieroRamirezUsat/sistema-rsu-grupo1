import 'package:flutter/material.dart';

import '../core/formato.dart';
import '../core/tema.dart';
import '../models/modelos.dart';
import '../services/api.dart';
import '../widgets/comunes.dart';
import '../widgets/estado.dart';
import '../widgets/mapa.dart';
import 'calificar_screen.dart';

/// Detalle de un recorrido completado: trayectoria en el mapa, horas, duración y calificación.
class DetalleRecorridoScreen extends StatefulWidget {
  const DetalleRecorridoScreen({super.key, required this.recorridoId});

  final int recorridoId;

  @override
  State<DetalleRecorridoScreen> createState() => _DetalleRecorridoScreenState();
}

class _DetalleRecorridoScreenState extends State<DetalleRecorridoScreen> {
  late Future<Recorrido> _carga;

  @override
  void initState() {
    super.initState();
    _carga = Api.instancia.recorrido(widget.recorridoId);
  }

  void _recargar() => setState(() {
        _carga = Api.instancia.recorrido(widget.recorridoId);
      });

  Future<void> _calificar(Recorrido r) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CalificarScreen(recorridoId: r.id)));
    if (mounted) _recargar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle del recorrido')),
      body: FutureBuilder<Recorrido>(
        future: _carga,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Cargando();
          if (snap.hasError) return Aviso(icono: Icons.cloud_off, mensaje: '${snap.error}', boton: 'Reintentar', alPresionar: _recargar, color: Colores.rojo);
          return _contenido(snap.data!);
        },
      ),
    );
  }

  Widget _contenido(Recorrido r) {
    final d = r.duracion;
    return Column(
      children: [
        Expanded(
          flex: 4,
          child: r.puntos.isEmpty && r.zonaVertices.isEmpty
              ? const Aviso(icono: Icons.map_outlined, mensaje: 'Este recorrido no tiene ubicaciones registradas.')
              : MapaCiudadano(
                  zonas: [ZonaEnMapa(0, r.zonaVertices)],
                  trayectoria: r.trayectoria,
                  marcarInicioYFin: true,
                ),
        ),
        Expanded(
          flex: 5,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            children: [
              Row(children: [
                Expanded(child: Text(Formato.fechaLarga(r.fecha), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colores.azulOscuro))),
                insigniaEstado(EstadoServicio.completado),
              ]),
              FilaInfo(icono: Icons.location_on, etiqueta: 'Zona', valor: r.zonaNombre),
              FilaInfo(icono: Icons.local_shipping, etiqueta: 'Vehículo', valor: r.vehiculo.conPlaca),
              FilaInfo(icono: Icons.schedule, etiqueta: 'Turno', valor: r.turno.etiqueta),
              FilaInfo(
                icono: Icons.timer_outlined,
                etiqueta: 'Recorrido',
                valor: '${Formato.hora(r.inicio)} - ${r.fin == null ? '...' : Formato.hora(r.fin!)}${d == null ? '' : '  (${Formato.duracion(d)})'}',
              ),
              if (r.promedio != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Estrellas(r.promedio!),
                    const SizedBox(width: 8),
                    Text('${r.promedio!.toStringAsFixed(1)} · ${r.totalCalificaciones} ${r.totalCalificaciones == 1 ? 'calificación' : 'calificaciones'}', style: const TextStyle(color: Colores.textoSuave)),
                  ]),
                ),
              const SizedBox(height: 8),
              if (r.calificacion == null)
                FilledButton.icon(onPressed: () => _calificar(r), icon: const Icon(Icons.star), label: const Text('Calificar servicio'))
              else
                Tarjeta(
                  color: Colores.verdeSuave,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Text('Su calificación', style: TextStyle(fontWeight: FontWeight.w700)),
                      const Spacer(),
                      Estrellas(r.calificacion!.estrellas.toDouble()),
                    ]),
                    if (r.calificacion!.comentario != null) ...[
                      const SizedBox(height: 6),
                      Text(r.calificacion!.comentario!),
                    ],
                  ]),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
