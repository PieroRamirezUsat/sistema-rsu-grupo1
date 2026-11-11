import 'package:flutter/material.dart';

import '../core/formato.dart';
import '../core/tema.dart';
import '../models/modelos.dart';
import '../services/api.dart';
import '../widgets/comunes.dart';
import 'detalle_recorrido_screen.dart';

/// 8. Historial de recorridos realizados y su estado.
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
      setState(() {
        _items.addAll(r.items);
        _pagina = r.pagina;
        _ultima = r.ultima;
        _error = null;
      });
    } on ApiError catch (e) {
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget cuerpo;
    if (_items.isEmpty && _cargando) {
      cuerpo = const Cargando();
    } else if (_items.isEmpty && _error != null) {
      cuerpo = Aviso(icono: Icons.cloud_off, mensaje: _error!, boton: 'Reintentar', alPresionar: _recargar, color: Colores.rojo);
    } else if (_items.isEmpty) {
      cuerpo = const Aviso(icono: Icons.route, mensaje: 'Todavía no tiene recorridos registrados.');
    } else {
      cuerpo = ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: _items.length + (_cargando ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, i) => i >= _items.length ? const Padding(padding: EdgeInsets.all(12), child: Cargando()) : _tarjeta(_items[i]),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Historial de recorridos')),
      body: RefreshIndicator(onRefresh: _recargar, child: cuerpo),
    );
  }

  Widget _tarjeta(Recorrido r) {
    final horario = '${Formato.hora(r.inicio)} - ${r.fin == null ? '...' : Formato.hora(r.fin!)}';
    return Tarjeta(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetalleRecorridoScreen(recorridoId: r.id))),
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
              Flexible(child: Text('${r.zona}   |   ${r.vehiculo.nombre}', style: const TextStyle(color: Colores.textoSuave))),
            ]),
            const SizedBox(height: 8),
            r.enCurso
                ? const Insignia(texto: 'En ruta', color: Colores.azulBoton, fondo: Color(0xFFE5EEFC))
                : Insignia(texto: r.estadoTexto, icono: Icons.check_circle),
          ]),
        ),
        const Icon(Icons.chevron_right, color: Colores.textoSuave),
      ]),
    );
  }
}
