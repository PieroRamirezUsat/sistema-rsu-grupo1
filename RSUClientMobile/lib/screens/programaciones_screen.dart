import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/formato.dart';
import '../core/refresco.dart';
import '../core/tema.dart';
import '../models/modelos.dart';
import '../services/api.dart';
import '../services/sesion.dart';
import '../widgets/comunes.dart';
import '../widgets/estado.dart';
import 'detalle_programacion_screen.dart';

/// Mis programaciones: lo programado en la zona del ciudadano, mes a mes.
class ProgramacionesScreen extends StatefulWidget {
  const ProgramacionesScreen({super.key});

  @override
  State<ProgramacionesScreen> createState() => _ProgramacionesScreenState();
}

class _ProgramacionesScreenState extends State<ProgramacionesScreen> with WidgetsBindingObserver {
  static final _formatoMes = DateFormat("MMMM 'de' y", 'es');

  late DateTime _mes;
  late Future<List<Programacion>> _carga;
  RefrescoVisible? _autoRecarga;

  String get _claveMes => '${_mes.year}-${_mes.month.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    final hoy = DateTime.now();
    _mes = DateTime(hoy.year, hoy.month);
    _carga = _pedir();
    WidgetsBinding.instance.addObserver(this);
    // Se actualiza sola cada minuto mientras se está viendo: el administrador puede reprogramar o iniciar un recorrido.
    _autoRecarga = RefrescoVisible(cada: const Duration(seconds: 60), estaVisible: () => mounted && seEstaViendo(context), refrescar: _recargarEnSilencio);
  }

  @override
  void dispose() {
    _autoRecarga?.cerrar();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed && seEstaViendo(context)) _recargarEnSilencio();
  }

  Future<List<Programacion>> _pedir() async => (await Api.instancia.programaciones(mes: _claveMes)).items;

  Future<void> _recargarEnSilencio() async {
    final clave = _claveMes;
    try {
      final lista = await _pedir();
      if (mounted && clave == _claveMes) {
        setState(() {
          _carga = Future.value(lista);
        });
      }
    } on ApiError {
      // Sin conexión: se mantiene lo que ya se ve y se intenta en el siguiente ciclo.
    }
  }

  Future<void> _recargar() async {
    final f = _pedir();
    setState(() {
      _carga = f;
    });
    await f.catchError((_) => <Programacion>[]);
  }

  void _cambiarMes(int delta) {
    setState(() {
      _mes = DateTime(_mes.year, _mes.month + delta);
      _carga = _pedir();
    });
  }

  Future<void> _abrir(Programacion p) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetalleProgramacionScreen(programacionId: p.id)));
    if (mounted) _recargarEnSilencio();
  }

  @override
  Widget build(BuildContext context) {
    final zona = Sesion.instancia.ciudadano?.zona;
    final mes = _formatoMes.format(_mes);

    return Scaffold(
      appBar: AppBar(title: const Text('Mis Programaciones')),
      body: Column(
        children: [
          Container(
            color: Colores.azulOscuro,
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
            child: Column(
              children: [
                if (zona != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Icon(Icons.location_on, color: Colors.white70, size: 16),
                      const SizedBox(width: 4),
                      Text(zona.nombre, style: const TextStyle(color: Colors.white70)),
                    ]),
                  ),
                Row(
                  children: [
                    IconButton(tooltip: 'Mes anterior', onPressed: () => _cambiarMes(-1), icon: const Icon(Icons.chevron_left, color: Colors.white, size: 30)),
                    Expanded(
                      child: Text(
                        mes[0].toUpperCase() + mes.substring(1),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(tooltip: 'Mes siguiente', onPressed: () => _cambiarMes(1), icon: const Icon(Icons.chevron_right, color: Colors.white, size: 30)),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _recargar,
              child: FutureBuilder<List<Programacion>>(
                future: _carga,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) return const Cargando();
                  if (snap.hasError) {
                    return Aviso(icono: Icons.cloud_off, mensaje: '${snap.error}', boton: 'Reintentar', alPresionar: _recargar, color: Colores.rojo);
                  }
                  final lista = snap.data!;
                  if (lista.isEmpty) {
                    return const Aviso(icono: Icons.event_busy, mensaje: 'No hay recolecciones programadas en este mes para su zona.');
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(14),
                    itemCount: lista.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _tarjeta(lista[i]),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tarjeta(Programacion p) {
    return Tarjeta(
      onTap: () => _abrir(p),
      child: Row(
        children: [
          Container(
            width: 56,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: const Color(0xFFE3ECF8), borderRadius: BorderRadius.circular(10)),
            child: Column(children: [
              Text(Formato.dia(p.fecha), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colores.azulOscuro)),
              Text(Formato.mes(p.fecha), style: const TextStyle(fontSize: 12, color: Colores.azulOscuro)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.turno.etiqueta, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 3),
                Text(p.vehiculo.conPlaca, style: const TextStyle(color: Colores.textoSuave, fontSize: 13)),
                const SizedBox(height: 6),
                insigniaEstado(p.estadoServicio),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: Colores.textoSuave),
        ],
      ),
    );
  }
}
