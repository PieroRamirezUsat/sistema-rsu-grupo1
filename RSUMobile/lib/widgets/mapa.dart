import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/tema.dart';

/// Centro por defecto: José Leonardo Ortiz, Chiclayo.
const centroPorDefecto = LatLng(-6.7686, -79.8395);

/// Mapa de OpenStreetMap con la zona, la trayectoria, el inicio/fin y la posición actual.
class MapaRecorrido extends StatefulWidget {
  const MapaRecorrido({
    super.key,
    this.trayectoria = const [],
    this.zona = const [],
    this.actual,
    this.marcarInicioYFin = false,
    this.seguirPosicion = false,
  });

  final List<LatLng> trayectoria;
  final List<LatLng> zona;
  final LatLng? actual;
  final bool marcarInicioYFin;
  final bool seguirPosicion;

  @override
  State<MapaRecorrido> createState() => _MapaRecorridoState();
}

class _MapaRecorridoState extends State<MapaRecorrido> {
  final _controlador = MapController();
  bool _listo = false;

  @override
  void didUpdateWidget(covariant MapaRecorrido anterior) {
    super.didUpdateWidget(anterior);
    if (_listo && widget.seguirPosicion && widget.actual != null && widget.actual != anterior.actual) {
      _controlador.move(widget.actual!, _controlador.camera.zoom);
    }
  }

  List<LatLng> get _todos => [...widget.trayectoria, ...widget.zona, if (widget.actual != null) widget.actual!];

  void _encuadrar() {
    if (widget.seguirPosicion && widget.actual != null) {
      _controlador.move(widget.actual!, 17);
      return;
    }
    final puntos = _todos;
    if (puntos.isEmpty) return;
    if (puntos.length == 1) {
      _controlador.move(puntos.first, 16);
      return;
    }
    _controlador.fitCamera(CameraFit.coordinates(coordinates: puntos, padding: const EdgeInsets.all(40), maxZoom: 17));
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.trayectoria;

    return Stack(
      children: [
        FlutterMap(
          mapController: _controlador,
          options: MapOptions(
            initialCenter: widget.actual ?? (t.isNotEmpty ? t.last : (widget.zona.isNotEmpty ? widget.zona.first : centroPorDefecto)),
            initialZoom: 15,
            onMapReady: () {
              _listo = true;
              _encuadrar();
            },
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'pe.rsu.conductor',
            ),
            if (widget.zona.length >= 3)
              PolygonLayer(polygons: [
                Polygon(
                  points: widget.zona,
                  color: Colores.azul.withValues(alpha: 0.08),
                  borderColor: Colores.azul.withValues(alpha: 0.5),
                  borderStrokeWidth: 2,
                ),
              ]),
            if (t.length >= 2)
              PolylineLayer(polylines: [
                Polyline(points: t, color: Colores.azulBoton, strokeWidth: 5),
              ]),
            MarkerLayer(markers: [
              if (widget.marcarInicioYFin && t.isNotEmpty)
                Marker(point: t.first, width: 40, height: 40, alignment: Alignment.topCenter, child: const Icon(Icons.location_on, color: Colores.verde, size: 40)),
              if (widget.marcarInicioYFin && t.length >= 2)
                Marker(point: t.last, width: 40, height: 40, alignment: Alignment.topCenter, child: const Icon(Icons.location_on, color: Colores.rojo, size: 40)),
              if (widget.actual != null)
                Marker(
                  point: widget.actual!,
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
            onPressed: _encuadrar,
            child: const Icon(Icons.my_location),
          ),
        ),
      ],
    );
  }
}
