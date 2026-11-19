import 'package:flutter/material.dart';

import '../core/formato.dart';
import '../core/tema.dart';
import '../models/modelos.dart';
import '../services/api.dart';
import '../widgets/comunes.dart';
import '../widgets/estado.dart';
import 'detalle_recorrido_screen.dart';

/// Historial: recorridos completados en la zona del ciudadano, con su calificación y el promedio de todos.
class HistorialScreen extends StatefulWidget {
  const HistorialScreen({super.key});

  @override
  State<HistorialScreen> createState() => _HistorialScreenState();
}

class _HistorialScreenState extends State<HistorialScreen> {
  final _items = <Recorrido>[];
  final _scroll = ScrollController();
  int _pagina = 0;
  int _ultima = 1;
  bool _cargando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 200) _siguiente();
    });
    _siguiente();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _recargar() async {
    setState(() {
      _items.clear();
      _pagina = 0;
      _ultima = 1;
      _error = null;
    });
    await _siguiente();
  }

  Future<void> _siguiente() async {
    if (_cargando || _pagina >= _ultima) return;
    setState(() => _cargando = true);
    try {
      final r = await Api.instancia.historial(pagina: _pagina + 1);
      if (!mounted) return;
      setState(() {
        _items.addAll(r.items);
        _pagina = r.pagina;
        _ultima = r.ultima;
        _error = null;
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _abrir(Recorrido r) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetalleRecorridoScreen(recorridoId: r.id)));
    if (mounted) _recargar();   // por si calificó el servicio
  }

  @override
  Widget build(BuildContext context) {
    Widget cuerpo;
    if (_items.isEmpty && _cargando) {
      cuerpo = const Cargando();
    } else if (_items.isEmpty && _error != null) {
      cuerpo = Aviso(icono: Icons.cloud_off, mensaje: _error!, boton: 'Reintentar', alPresionar: _recargar, color: Colores.rojo);
    } else if (_items.isEmpty) {
      cuerpo = const Aviso(icono: Icons.history, mensaje: 'Todavía no hay recorridos completados en su zona.');
    } else {
      cuerpo = ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _items.length + (_cargando || _error != null ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          if (i < _items.length) return _tarjeta(_items[i]);
          if (_cargando) return const Padding(padding: EdgeInsets.all(12), child: Cargando());
          return TextButton(onPressed: _siguiente, child: Text('$_error  Toque para reintentar.'));
        },
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Historial')),
      body: RefreshIndicator(onRefresh: _recargar, child: cuerpo),
    );
  }

  Widget _tarjeta(Recorrido r) {
    final horario = '${Formato.hora(r.inicio)} - ${r.fin == null ? '...' : Formato.hora(r.fin!)}';
    return Tarjeta(
      onTap: () => _abrir(r),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(Formato.fechaCorta(r.fecha), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colores.azulOscuro)),
              const SizedBox(width: 12),
              Text(horario, style: const TextStyle(color: Colores.azulOscuro)),
            ]),
            const SizedBox(height: 6),
            Row(children: [
              const Icon(Icons.location_on, size: 18, color: Colores.azulOscuro),
              const SizedBox(width: 4),
              Flexible(child: Text('${r.zonaNombre}   |   ${r.vehiculo.nombre}', style: const TextStyle(color: Colores.textoSuave))),
            ]),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                insigniaEstado(EstadoServicio.completado),
                if (r.calificacion != null)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    const Text('Su calificación: ', style: TextStyle(fontSize: 12, color: Colores.textoSuave)),
                    Estrellas(r.calificacion!.estrellas.toDouble(), tamano: 16),
                  ])
                else
                  const Text('Sin calificar', style: TextStyle(fontSize: 12, color: Colores.ambar, fontWeight: FontWeight.w600)),
              ],
            ),
            if (r.promedio != null) ...[
              const SizedBox(height: 6),
              Text('Promedio de la zona: ${r.promedio!.toStringAsFixed(1)} (${r.totalCalificaciones} ${r.totalCalificaciones == 1 ? 'calificación' : 'calificaciones'})',
                  style: const TextStyle(fontSize: 12, color: Colores.textoSuave)),
            ],
          ]),
        ),
        const Icon(Icons.chevron_right, color: Colores.textoSuave),
      ]),
    );
  }
}
