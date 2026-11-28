import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/tema.dart';

/// Centro por defecto: José Leonardo Ortiz, Chiclayo.
const centroPorDefecto = LatLng(-6.7686, -79.8395);

/// Una zona dibujada en el mapa.
class ZonaEnMapa {
  final int id;
  final List<LatLng> vertices;
  final bool resaltada;

  const ZonaEnMapa(this.id, this.vertices, {this.resaltada = false});
}

/// Mapa de OpenStreetMap con zonas, trayectoria, camión y la ubicación del ciudadano.
class MapaCiudadano extends StatefulWidget {
  const MapaCiudadano({
    super.key,
    this.zonas = const [],
    this.trayectoria = const [],
    this.camion,
    this.ubicacion,
    this.marcarInicioYFin = false,
    this.alTocarMapa,
    this.alTocarZona,
    this.enfocar,
    this.seguirCamion = false,
  });

  final List<ZonaEnMapa> zonas;
  final List<LatLng> trayectoria;

  /// Última posición conocida del camión.
  final LatLng? camion;

  /// Ubicación del ciudadano (punto azul).
  final LatLng? ubicacion;
  final bool marcarInicioYFin;
  final void Function(LatLng)? alTocarMapa;
  final void Function(int zonaId)? alTocarZona;

  /// Si cambia, el mapa se encuadra de nuevo (por ejemplo, al llegar la ubicación).
  final LatLng? enfocar;
  final bool seguirCamion;

  @override
  State<MapaCiudadano> createState() => _MapaCiudadanoState();
}

class _MapaCiudadanoState extends State<MapaCiudadano> {
  final _controlador = MapController();
  bool _listo = false;

  @override
  void didUpdateWidget(covariant MapaCiudadano anterior) {
    super.didUpdateWidget(anterior);
    if (!_listo) return;
    if (widget.enfocar != null && widget.enfocar != anterior.enfocar) {
      _controlador.move(widget.enfocar!, 16);
    } else if (widget.seguirCamion && widget.camion != null && widget.camion != anterior.camion) {
      _controlador.move(widget.camion!, _controlador.camera.zoom);
    } else if (widget.zonas.length != anterior.zonas.length && anterior.zonas.isEmpty) {
      _encuadrarAlDibujar();
    }
  }

  /// Mover la cámara mientras el mapa se está armando deja las imágenes sin pedir: se espera al fotograma siguiente.
  void _encuadrarAlDibujar() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _encuadrar();
      });

  List<LatLng> get _todos => [
        ...widget.trayectoria,
        for (final z in widget.zonas) ...z.vertices,
        if (widget.camion != null) widget.camion!,
        if (widget.ubicacion != null) widget.ubicacion!,
      ];

  void _encuadrar() {
    final puntos = _todos;
    if (puntos.isEmpty) return;
    if (puntos.length == 1) {
      _controlador.move(puntos.first, 16);
      return;
    }
    _controlador.fitCamera(CameraFit.coordinates(coordinates: puntos, padding: const EdgeInsets.all(40), maxZoom: 17));
  }

  /// Zona tocada: la más chica que contiene el punto (si se solapan, gana la de menor perímetro).
  int? _zonaEn(LatLng p) {
    int? mejor;
    var menor = double.infinity;
    for (final z in widget.zonas) {
      if (z.vertices.length < 3 || !_contiene(z.vertices, p)) continue;
      final area = _caja(z.vertices);
      if (area < menor) {
        menor = area;
        mejor = z.id;
      }
    }
    return mejor;
  }

  double _caja(List<LatLng> v) {
    final lats = v.map((p) => p.latitude), lngs = v.map((p) => p.longitude);
    return (lats.reduce((a, b) => a > b ? a : b) - lats.reduce((a, b) => a < b ? a : b)) *
        (lngs.reduce((a, b) => a > b ? a : b) - lngs.reduce((a, b) => a < b ? a : b));
  }

  /// Punto dentro de un polígono (trazado de rayos).
  static bool _contiene(List<LatLng> v, LatLng p) {
    var dentro = false;
    for (var i = 0, j = v.length - 1; i < v.length; j = i++) {
      final a = v[i], b = v[j];
      if ((a.longitude > p.longitude) != (b.longitude > p.longitude) &&
          p.latitude < (b.latitude - a.latitude) * (p.longitude - a.longitude) / (b.longitude - a.longitude) + a.latitude) {
        dentro = !dentro;
      }
    }
    return dentro;
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.trayectoria;

    return Stack(
      children: [
        FlutterMap(
          mapController: _controlador,
          options: MapOptions(
            initialCenter: widget.camion ?? widget.ubicacion ?? (t.isNotEmpty ? t.last : (widget.zonas.isNotEmpty && widget.zonas.first.vertices.isNotEmpty ? widget.zonas.first.vertices.first : centroPorDefecto)),
            initialZoom: 15,
            onMapReady: () {
              _listo = true;
              _encuadrarAlDibujar();
            },
            onTap: (_, punto) {
              widget.alTocarMapa?.call(punto);
              final id = widget.alTocarZona == null ? null : _zonaEn(punto);
              if (id != null) widget.alTocarZona!(id);
            },
          ),
          children: [
            TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'pe.rsu.ciudadano'),
            PolygonLayer(polygons: [
              for (final z in widget.zonas)
                if (z.vertices.length >= 3)
                  Polygon(
                    points: z.vertices,
                    color: (z.resaltada ? Colores.verde : Colores.azul).withValues(alpha: z.resaltada ? 0.22 : 0.08),
                    borderColor: (z.resaltada ? Colores.verde : Colores.azul).withValues(alpha: 0.7),
                    borderStrokeWidth: z.resaltada ? 3 : 2,
                  ),
            ]),
            if (t.length >= 2) PolylineLayer(polylines: [Polyline(points: t, color: Colores.azulBoton, strokeWidth: 5)]),
            MarkerLayer(markers: [
              if (widget.marcarInicioYFin && t.isNotEmpty)
                Marker(point: t.first, width: 40, height: 40, alignment: Alignment.topCenter, child: const Icon(Icons.location_on, color: Colores.verde, size: 40)),
              if (widget.marcarInicioYFin && t.length >= 2)
                Marker(point: t.last, width: 40, height: 40, alignment: Alignment.topCenter, child: const Icon(Icons.location_on, color: Colores.rojo, size: 40)),
              if (widget.ubicacion != null)
                Marker(
                  point: widget.ubicacion!,
                  width: 34,
                  height: 34,
                  child: Container(
                    decoration: BoxDecoration(color: Colores.azulBoton.withValues(alpha: 0.25), shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(color: Colores.azulBoton, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
                    ),
                  ),
                ),
              if (widget.camion != null)
                Marker(
                  point: widget.camion!,
                  width: 46,
                  height: 46,
                  child: Container(
                    decoration: BoxDecoration(color: Colores.verde, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3), boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)]),
                    child: const Icon(Icons.local_shipping, color: Colors.white, size: 24),
                  ),
                ),
            ]),
            const SimpleAttributionWidget(source: Text('OpenStreetMap')),
          ],
        ),
        Positioned(
          right: 12,
          bottom: 30,
          child: FloatingActionButton.small(
            heroTag: null,
            backgroundColor: Colors.white,
            foregroundColor: Colores.texto,
            tooltip: 'Centrar',
            onPressed: _encuadrar,
            child: const Icon(Icons.center_focus_strong),
          ),
        ),
      ],
    );
  }
}
