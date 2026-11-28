import 'dart:async';

import 'package:flutter/material.dart';

import '../core/formato.dart';
import '../core/tema.dart';
import '../models/modelos.dart';
import '../services/api.dart';
import '../services/sesion.dart';
import '../widgets/comunes.dart';
import 'hoy_screen.dart';
import 'menu.dart';

/// 2. Mis programaciones: lista de programaciones del conductor, ordenadas por fecha.
class ProgramacionesScreen extends StatefulWidget {
  const ProgramacionesScreen({super.key});

  @override
  State<ProgramacionesScreen> createState() => _ProgramacionesScreenState();
}

class _ProgramacionesScreenState extends State<ProgramacionesScreen> with WidgetsBindingObserver {
  late Future<List<Programacion>> _carga;
  Timer? _autoRecarga;

  @override
  void initState() {
    super.initState();
    _carga = Api.instancia.programaciones();
    WidgetsBinding.instance.addObserver(this);
    // Se actualiza sola cada 30 s, por si el administrador asigna o cambia programaciones.
    _autoRecarga = Timer.periodic(const Duration(seconds: 30), (_) => _recargarEnSilencio());
  }

  @override
  void dispose() {
    _autoRecarga?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Al volver a la app (desde otra app o con la pantalla desbloqueada) se actualiza la lista.
  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed) _recargarEnSilencio();
  }

  /// Recarga sin mostrar el indicador de carga: la lista cambia solo cuando llegan los datos nuevos.
  Future<void> _recargarEnSilencio() async {
    try {
      final lista = await Api.instancia.programaciones();
      if (mounted) {
        setState(() {
          _carga = Future.value(lista);
        });
      }
    } catch (_) {
      // Sin conexión: se mantiene lo que ya se ve y se intenta en el siguiente ciclo.
    }
  }

  Future<void> _recargar() async {
    final f = Api.instancia.programaciones();
    setState(() {
      _carga = f;
    });
    await f.catchError((_) => <Programacion>[]);
  }

  Future<void> _abrir(Programacion p) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => HoyScreen(programacionId: p.id)));
    _recargar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis Programaciones'),
        actions: [IconButton(icon: const Icon(Icons.person, size: 28), tooltip: 'Mi perfil', onPressed: () => mostrarPerfil(context))],
      ),
      drawer: const MenuLateral(),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colores.azulBoton,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.today),
        label: const Text('Programación de hoy'),
        onPressed: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HoyScreen()));
          _recargar();
        },
      ),
      body: RefreshIndicator(
        onRefresh: _recargar,
        child: FutureBuilder<List<Programacion>>(
          future: _carga,
          builder: (context, s) {
            // Mientras recarga se sigue mostrando lo anterior; el indicador solo sale en la primera carga.
            if (s.connectionState != ConnectionState.done && !s.hasData) return const Cargando();
            if (s.hasError) {
              return Aviso(icono: Icons.cloud_off, mensaje: '${s.error}', boton: 'Reintentar', alPresionar: _recargar, color: Colores.rojo);
            }
            final lista = s.data!;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                _cabecera(),
                const SizedBox(height: 18),
                const Text('Programaciones', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Colores.azulOscuro)),
                const SizedBox(height: 10),
                if (lista.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 40),
                    child: Text('No tiene programaciones pendientes.', textAlign: TextAlign.center, style: TextStyle(color: Colores.textoSuave)),
                  ),
                for (final p in lista) ...[_TarjetaProgramacion(p, alTocar: () => _abrir(p)), const SizedBox(height: 12)],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _cabecera() {
    final c = Sesion.instancia.conductor;
    return Tarjeta(
      color: const Color(0xFFF0F4FA),
      child: Row(
        children: [
          const Icon(Icons.account_circle, size: 54, color: Colores.azulOscuro),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Conductor: ${c?.nombreCompleto ?? ''}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Colores.azulOscuro)),
                const SizedBox(height: 2),
                Text('DNI: ${c?.dni ?? '—'}', style: const TextStyle(color: Colores.textoSuave)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaProgramacion extends StatelessWidget {
  const _TarjetaProgramacion(this.p, {required this.alTocar});

  final Programacion p;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final hoy = DateUtils.isSameDay(p.fecha, DateTime.now());

    return Tarjeta(
      padding: const EdgeInsets.all(10),
      onTap: alTocar,
      child: Row(
        children: [
          Container(
            width: 64,
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(color: Colores.azulBoton, borderRadius: BorderRadius.circular(8)),
            child: Column(
              children: [
                Text(Formato.dia(p.fecha), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800, height: 1)),
                const SizedBox(height: 2),
                Text(Formato.mes(p.fecha), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                Text('${p.fecha.year}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Icon(Icons.location_on, size: 18, color: Colores.azulOscuro),
                  const SizedBox(width: 4),
                  Expanded(child: Text(p.zona, style: const TextStyle(fontWeight: FontWeight.w700, color: Colores.azulOscuro, fontSize: 15))),
                  if (p.recorrido?.enCurso == true)
                    const Insignia(texto: 'En ruta')
                  else if (hoy)
                    const Insignia(texto: 'Hoy', color: Colores.azulBoton, fondo: Color(0xFFE5EEFC)),
                ]),
                const SizedBox(height: 4),
                _linea(Icons.local_shipping_outlined, 'Vehículo: ${p.vehiculo.conPlaca}'),
                _linea(Icons.schedule, 'Turno: ${p.turno.etiqueta}'),
                if (p.dias.isNotEmpty) _linea(Icons.event_repeat, Formato.diasCortos(p.dias)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, color: Colores.textoSuave),
        ],
      ),
    );
  }

  Widget _linea(IconData icono, String texto) => Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Row(children: [
          Icon(icono, size: 16, color: Colores.textoSuave),
          const SizedBox(width: 6),
          Expanded(child: Text(texto, style: const TextStyle(color: Colores.textoSuave, fontSize: 13))),
        ]),
      );
}
