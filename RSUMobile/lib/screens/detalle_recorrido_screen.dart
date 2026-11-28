import 'package:flutter/material.dart';

import '../core/formato.dart';
import '../core/tema.dart';
import '../models/modelos.dart';
import '../services/api.dart';
import '../widgets/comunes.dart';
import '../widgets/mapa.dart';

/// 9. Detalle del recorrido: trayectoria real en el mapa, información del servicio y observación.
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle del recorrido')),
      body: FutureBuilder<Recorrido>(
        future: _carga,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) return const Cargando();
          if (s.hasError) return Aviso(icono: Icons.cloud_off, mensaje: '${s.error}', boton: 'Reintentar', alPresionar: _recargar, color: Colores.rojo);
          return _contenido(s.data!);
        },
      ),
    );
  }

  Widget _contenido(Recorrido r) {
    final trayectoria = r.puntos.map((p) => p.posicion).toList();
    final horario = '${Formato.hora(r.inicio)} - ${r.fin == null ? '...' : Formato.hora(r.fin!)}';

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Tarjeta(
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _linea(Icons.calendar_month, Text.rich(TextSpan(children: [
                  TextSpan(text: Formato.fechaCorta(r.fecha), style: const TextStyle(fontWeight: FontWeight.w800)),
                  TextSpan(text: '    $horario'),
                ]))),
                _linea(Icons.location_on, Text('${r.zona}   |   ${r.vehiculo.nombre}', style: const TextStyle(fontWeight: FontWeight.w600))),
                _linea(Icons.person, Text(r.ayudantes.isEmpty ? 'Sin ayudantes' : r.ayudantes.join(', '))),
              ]),
            ),
            r.enCurso ? const Insignia(texto: 'En ruta', color: Colores.azulBoton, fondo: Color(0xFFE5EEFC)) : Insignia(texto: r.estadoTexto),
          ]),
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 300,
            child: trayectoria.isEmpty && r.zonaVertices.isEmpty
                ? Container(color: Colores.fondo, alignment: Alignment.center, child: const Text('Este recorrido no tiene ubicaciones registradas.'))
                : MapaRecorrido(trayectoria: trayectoria, zona: r.zonaVertices, marcarInicioYFin: true),
          ),
        ),
        const SizedBox(height: 12),
        Tarjeta(
          child: Row(children: [
            Expanded(child: _extremo(Icons.circle, Colores.verde, 'Inicio', Formato.hora(r.inicio))),
            _extremo(Icons.location_on, Colores.rojo, 'Fin', r.fin == null ? '—' : Formato.hora(r.fin!), alFinal: true),
          ]),
        ),
        const SizedBox(height: 10),
        Tarjeta(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Observación', style: TextStyle(fontWeight: FontWeight.w700, color: Colores.azulOscuro)),
            const SizedBox(height: 4),
            Text(r.observacion?.isNotEmpty == true ? r.observacion! : 'Sin observación.', style: const TextStyle(color: Colores.textoSuave)),
          ]),
        ),
        const SizedBox(height: 10),
        Text('${r.puntos.length} ubicaciones registradas', textAlign: TextAlign.center, style: const TextStyle(color: Colores.textoSuave, fontSize: 12)),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: trayectoria.isEmpty
              ? null
              : () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(title: Text('Recorrido ${Formato.fechaCorta(r.fecha)}')),
                      body: MapaRecorrido(trayectoria: trayectoria, zona: r.zonaVertices, marcarInicioYFin: true),
                    ),
                  )),
          child: const Text('Ver recorrido en mapa'),
        ),
      ],
    );
  }

  Widget _linea(IconData icono, Widget texto) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [Icon(icono, size: 18, color: Colores.azulOscuro), const SizedBox(width: 8), Flexible(child: texto)]),
      );

  Widget _extremo(IconData icono, Color color, String etiqueta, String hora, {bool alFinal = false}) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, color: color, size: alFinal ? 26 : 20),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(etiqueta, style: const TextStyle(color: Colores.textoSuave, fontSize: 13)),
            Text(hora, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ]),
        ],
      );
}
