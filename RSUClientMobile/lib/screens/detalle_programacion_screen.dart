import 'package:flutter/material.dart';

import '../core/formato.dart';
import '../core/refresco.dart';
import '../core/tema.dart';
import '../models/modelos.dart';
import '../services/api.dart';
import '../widgets/comunes.dart';
import '../widgets/estado.dart';
import '../widgets/mapa.dart';
import 'calificar_screen.dart';
import 'detalle_recorrido_screen.dart';
import 'seguimiento_screen.dart';

/// Detalle de una programación: zona en el mapa, turno, vehículo y acceso al seguimiento en vivo.
class DetalleProgramacionScreen extends StatefulWidget {
  const DetalleProgramacionScreen({super.key, required this.programacionId});

  final int programacionId;

  @override
  State<DetalleProgramacionScreen> createState() => _DetalleProgramacionScreenState();
}

class _DetalleProgramacionScreenState extends State<DetalleProgramacionScreen> {
  Programacion? _p;
  String? _error;
  RefrescoVisible? _auto;

  @override
  void initState() {
    super.initState();
    _cargar();
    // Si el conductor inicia (o termina) el recorrido mientras se mira esta pantalla, los botones se actualizan solos.
    _auto = RefrescoVisible(cada: const Duration(seconds: 30), estaVisible: () => mounted && seEstaViendo(context), refrescar: () => _cargar(silencioso: true));
  }

  @override
  void dispose() {
    _auto?.cerrar();
    super.dispose();
  }

  Future<void> _cargar({bool silencioso = false}) async {
    try {
      final p = await Api.instancia.programacion(widget.programacionId);
      if (mounted) {
        setState(() {
          _p = p;
          _error = null;
        });
      }
    } on ApiError catch (e) {
      if (mounted && !silencioso) setState(() => _error = e.mensaje);
    }
  }

  Future<void> _ir(Widget pantalla) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => pantalla));
    if (mounted) _cargar(silencioso: true);
  }

  @override
  Widget build(BuildContext context) {
    final p = _p;
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de programación')),
      body: _error != null && p == null
          ? Aviso(icono: Icons.cloud_off, mensaje: _error!, boton: 'Reintentar', alPresionar: _cargar, color: Colores.rojo)
          : p == null
              ? const Cargando()
              : RefreshIndicator(onRefresh: _cargar, child: _contenido(p)),
    );
  }

  Widget _contenido(Programacion p) {
    final zona = p.zonaDetalle;

    return ListView(
      children: [
        if (zona != null && zona.vertices.length >= 3)
          SizedBox(
            height: 210,
            child: IgnorePointer(
              // Vista previa: el mapa interactivo está en «Ver recorrido en mapa».
              child: MapaCiudadano(zonas: [ZonaEnMapa(zona.id, zona.vertices, resaltada: true)]),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(child: Text(Formato.fechaLarga(p.fecha), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Colores.azulOscuro))),
                insigniaEstado(p.estadoServicio),
              ]),
              const SizedBox(height: 6),
              FilaInfo(icono: Icons.location_on, etiqueta: 'Zona', valor: p.zonaNombre),
              FilaInfo(icono: Icons.schedule, etiqueta: 'Turno', valor: p.turno.etiqueta),
              FilaInfo(icono: Icons.local_shipping, etiqueta: 'Vehículo', valor: p.vehiculo.conPlaca),
              if (p.dias.isNotEmpty) FilaInfo(icono: Icons.calendar_month, etiqueta: 'Días de recolección', valor: Formato.diasCortos(p.dias)),
              if (zona != null) ...[
                FilaInfo(
                  icono: Icons.holiday_village,
                  etiqueta: 'Sectores',
                  valor: zona.sectores.isEmpty ? 'Sin sectores registrados' : zona.sectores.join(', '),
                  negrita: zona.sectores.isNotEmpty,
                ),
              ],
              const SizedBox(height: 14),
              ..._acciones(p),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _acciones(Programacion p) {
    final r = p.recorrido;

    if (p.puedeSeguir) {
      return [
        FilledButton.icon(
          onPressed: () => _ir(SeguimientoScreen(programacionId: p.id)),
          icon: const Icon(Icons.map),
          label: const Text('Ver recorrido en mapa'),
        ),
        const SizedBox(height: 8),
        const Text('El camión está en ruta. Verá su posición en tiempo real.', textAlign: TextAlign.center, style: TextStyle(color: Colores.textoSuave, fontSize: 13)),
      ];
    }

    if (r != null && r.completado) {
      return [
        OutlinedButton.icon(
          onPressed: () => _ir(DetalleRecorridoScreen(recorridoId: r.id)),
          icon: const Icon(Icons.route),
          label: const Text('Ver recorrido realizado'),
        ),
        const SizedBox(height: 10),
        if (p.calificacion == null)
          FilledButton.icon(
            onPressed: () => _ir(CalificarScreen(recorridoId: r.id)),
            icon: const Icon(Icons.star),
            label: const Text('Calificar servicio'),
          )
        else
          Tarjeta(
            color: Colores.verdeSuave,
            child: Row(children: [
              const Icon(Icons.check_circle, color: Colores.verde),
              const SizedBox(width: 10),
              const Expanded(child: Text('Ya calificó este servicio. ¡Gracias!', style: TextStyle(fontWeight: FontWeight.w600))),
              Estrellas(p.calificacion!.estrellas.toDouble()),
            ]),
          ),
      ];
    }

    final mensaje = switch (p.estadoServicio) {
      EstadoServicio.finalizado => 'Esta programación fue finalizada y no tiene un recorrido registrado.',
      EstadoServicio.sinRegistro => 'El turno ya terminó y no se registró un recorrido.',
      _ => 'El recorrido aún no ha iniciado. Cuando el camión salga podrá verlo en el mapa.',
    };

    return [
      FilledButton.icon(onPressed: null, icon: const Icon(Icons.map), label: const Text('Ver recorrido en mapa')),
      const SizedBox(height: 8),
      Text(mensaje, textAlign: TextAlign.center, style: const TextStyle(color: Colores.textoSuave, fontSize: 13)),
    ];
  }
}
