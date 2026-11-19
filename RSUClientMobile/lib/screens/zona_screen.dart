import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../core/tema.dart';
import '../models/modelos.dart';
import '../services/api.dart';
import '../services/ubicacion.dart';
import '../widgets/comunes.dart';
import '../widgets/mapa.dart';

/// Seleccionar zona: mapa con las zonas, «Encontrar mi ubicación», y la ficha de la zona elegida
/// (foto, descripción y sectores cargados por el administrador). Devuelve la [Zona] elegida.
class ZonaScreen extends StatefulWidget {
  const ZonaScreen({super.key, this.zonaActualId, this.titulo = 'Seleccionar zona'});

  /// Zona que ya tiene el ciudadano (queda preseleccionada).
  final int? zonaActualId;
  final String titulo;

  @override
  State<ZonaScreen> createState() => _ZonaScreenState();
}

class _ZonaScreenState extends State<ZonaScreen> {
  List<Zona>? _zonas;
  String? _error;
  int? _elegidaId;
  LatLng? _ubicacion;
  LatLng? _enfocar;
  bool _buscando = false;

  @override
  void initState() {
    super.initState();
    _elegidaId = widget.zonaActualId;
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _error = null);
    try {
      final zonas = await Api.instancia.zonas();
      if (!mounted) return;
      setState(() {
        _zonas = zonas;
        if (_elegidaId != null && !zonas.any((z) => z.id == _elegidaId)) _elegidaId = null;   // la zona ya no está activa
      });
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    }
  }

  Zona? get _elegida => _zonas?.where((z) => z.id == _elegidaId).firstOrNull;

  Future<void> _encontrarUbicacion() async {
    setState(() => _buscando = true);
    try {
      final r = await Ubicacion.actual();
      if (!mounted) return;
      if (r.posicion == null) {
        mostrarMensaje(context, r.mensaje!, error: true);
        return;
      }
      setState(() {
        _ubicacion = r.posicion;
        _enfocar = r.posicion;
      });

      final res = await Api.instancia.zonasEn(r.posicion!.latitude, r.posicion!.longitude);
      if (!mounted) return;
      if (res.zonas.isEmpty) {
        mostrarMensaje(context, res.mensaje ?? 'Su ubicación no está dentro de ninguna zona. Elija su zona en el mapa.', error: true);
      } else if (res.zonas.length == 1) {
        setState(() => _elegidaId = res.zonas.first.id);
        mostrarMensaje(context, 'Su ubicación está en ${res.zonas.first.nombre}.');
      } else {
        await _elegirEntreVarias(res.zonas);
      }
    } on ApiError catch (e) {
      if (mounted) mostrarMensaje(context, e.mensaje, error: true);
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  /// Las zonas pueden compartir borde: si la ubicación cae en varias, la persona decide.
  Future<void> _elegirEntreVarias(List<Zona> zonas) async {
    final id = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Su ubicación está en el límite de varias zonas', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const Text('Elija la que le corresponde:', style: TextStyle(color: Colores.textoSuave)),
              const SizedBox(height: 8),
              for (final z in zonas)
                ListTile(
                  leading: const Icon(Icons.location_on, color: Colores.azulOscuro),
                  title: Text(z.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: z.ubicacion.isEmpty ? null : Text(z.ubicacion),
                  onTap: () => Navigator.pop(ctx, z.id),
                ),
            ],
          ),
        ),
      ),
    );
    if (id != null && mounted) setState(() => _elegidaId = id);
  }

  @override
  Widget build(BuildContext context) {
    final zonas = _zonas;
    return Scaffold(
      appBar: AppBar(title: Text(widget.titulo)),
      body: _error != null
          ? Aviso(icono: Icons.cloud_off, mensaje: _error!, boton: 'Reintentar', alPresionar: _cargar)
          : zonas == null
              ? const Cargando()
              : zonas.isEmpty
                  ? const Aviso(icono: Icons.location_off, mensaje: 'Todavía no hay zonas de recolección disponibles. Inténtelo más tarde.')
                  : Column(
                      children: [
                        Expanded(
                          flex: 5,
                          child: Stack(
                            children: [
                              MapaCiudadano(
                                zonas: [for (final z in zonas) ZonaEnMapa(z.id, z.vertices, resaltada: z.id == _elegidaId)],
                                ubicacion: _ubicacion,
                                enfocar: _enfocar,
                                alTocarZona: (id) => setState(() => _elegidaId = id),
                              ),
                              Positioned(
                                left: 12,
                                right: 12,
                                top: 12,
                                child: FilledButton.icon(
                                  onPressed: _buscando ? null : _encontrarUbicacion,
                                  icon: _buscando
                                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                                      : const Icon(Icons.my_location),
                                  label: const Text('Encontrar mi ubicación'),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(flex: 5, child: _ficha(zonas)),
                      ],
                    ),
    );
  }

  Widget _ficha(List<Zona> zonas) {
    final z = _elegida;
    if (z == null) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('Toque su zona en el mapa o use «Encontrar mi ubicación».', style: TextStyle(color: Colores.textoSuave, fontSize: 15)),
          const SizedBox(height: 14),
          for (final o in zonas)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.location_on_outlined, color: Colores.azulOscuro),
              title: Text(o.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: o.ubicacion.isEmpty ? null : Text(o.ubicacion),
              onTap: () => setState(() => _elegidaId = o.id),
            ),
        ],
      );
    }

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            children: [
              Text(z.nombre, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Colores.azulOscuro)),
              if (z.ubicacion.isNotEmpty) Text(z.ubicacion, style: const TextStyle(color: Colores.textoSuave)),
              if (z.foto != null) ...[
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.network(
                    z.foto!,
                    height: 150,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),   // si la foto no carga, no se muestra nada
                  ),
                ),
              ],
              if (z.descripcion != null && z.descripcion!.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(z.descripcion!, style: const TextStyle(fontSize: 15, height: 1.35)),
              ],
              const SizedBox(height: 12),
              const Text('Sectores', style: TextStyle(fontWeight: FontWeight.w700, color: Colores.azulOscuro)),
              const SizedBox(height: 6),
              if (z.sectores.isEmpty)
                const Text('Esta zona aún no tiene sectores registrados.', style: TextStyle(color: Colores.textoSuave))
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [for (final s in z.sectores) Chip(label: Text(s), visualDensity: VisualDensity.compact, backgroundColor: const Color(0xFFE3ECF8), side: BorderSide.none)],
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: FilledButton(onPressed: () => Navigator.pop(context, z), child: const Text('Seleccionar esta zona')),
          ),
        ),
      ],
    );
  }
}
