import 'dart:async';

import 'package:flutter/material.dart';

import '../core/formato.dart';
import '../core/tema.dart';
import '../models/modelos.dart';
import '../services/api.dart';
import '../services/rastreo.dart';
import '../widgets/comunes.dart';
import 'recorrido_screen.dart';

/// 3 y 4. Programación de hoy: datos del turno, asistencia del personal y botón para iniciar el recorrido.
/// Con [programacionId] muestra esa programación (desde "Mis programaciones").
class HoyScreen extends StatefulWidget {
  const HoyScreen({super.key, this.programacionId});

  final int? programacionId;

  @override
  State<HoyScreen> createState() => _HoyScreenState();
}

class _HoyScreenState extends State<HoyScreen> with WidgetsBindingObserver {
  late Future<Programacion?> _carga;
  bool _iniciando = false;
  Timer? _autoRecarga;

  @override
  void initState() {
    super.initState();
    _carga = _pedir();
    WidgetsBinding.instance.addObserver(this);
    // Se actualiza sola cada 15 s: así el botón se activa en cuanto se marca la asistencia en el sistema web.
    _autoRecarga = Timer.periodic(const Duration(seconds: 15), (_) => _recargarEnSilencio());
  }

  @override
  void dispose() {
    _autoRecarga?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState estado) {
    if (estado == AppLifecycleState.resumed) _recargarEnSilencio();
  }

  /// Recarga sin mostrar el indicador de carga (y sin interrumpir mientras se inicia el recorrido).
  Future<void> _recargarEnSilencio() async {
    if (_iniciando) return;
    try {
      final p = await _pedir();
      if (mounted && !_iniciando) {
        setState(() {
          _carga = Future.value(p);
        });
      }
    } catch (_) {
      // Sin conexión: se mantiene lo que ya se ve y se intenta en el siguiente ciclo.
    }
  }

  Future<Programacion?> _pedir() =>
      widget.programacionId == null ? Api.instancia.programacionDeHoy() : Api.instancia.programacion(widget.programacionId!);

  Future<void> _recargar() async {
    final f = _pedir();
    setState(() {
      _carga = f;
    });
    await f.catchError((_) => null);
  }

  Future<void> _iniciar(Programacion p) async {
    // 4. Validación de asistencia: confirmación antes de iniciar.
    final ok = await dialogoConfirmacion(
      context,
      titulo: '¡Todo el personal ha asistido!',
      mensaje: 'Puede iniciar el recorrido.',
      cancelar: 'Cancelar',
    );
    if (!ok || !mounted) return;

    final problema = await Rastreo.verificarPermisos();
    if (problema != null) {
      if (mounted) mostrarMensaje(context, problema, error: true);
      return;
    }

    setState(() => _iniciando = true);
    try {
      final recorrido = await Api.instancia.iniciarRecorrido(p.id);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecorridoScreen(recorrido: recorrido)));
      _recargar();
    } on ApiError catch (e) {
      if (mounted) mostrarMensaje(context, e.mensaje, error: true);
      _recargar();
    } finally {
      if (mounted) setState(() => _iniciando = false);
    }
  }

  Future<void> _verEnCurso(int recorridoId) async {
    try {
      final r = await Api.instancia.recorrido(recorridoId);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecorridoScreen(recorrido: r)));
      _recargar();
    } on ApiError catch (e) {
      if (mounted) mostrarMensaje(context, e.mensaje, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.programacionId == null ? 'Programación de Hoy' : 'Detalle de Programación')),
      body: RefreshIndicator(
        onRefresh: _recargar,
        child: FutureBuilder<Programacion?>(
          future: _carga,
          builder: (context, s) {
            // Mientras recarga se sigue mostrando lo anterior; el indicador solo sale en la primera carga.
            if (s.connectionState != ConnectionState.done && !s.hasData) return const Cargando();
            if (s.hasError) {
              return Aviso(icono: Icons.cloud_off, mensaje: '${s.error}', boton: 'Reintentar', alPresionar: _recargar, color: Colores.rojo);
            }
            return _contenido(s.data);
          },
        ),
      ),
    );
  }

  Widget _contenido(Programacion? p) {
    final hoy = DateTime.now();
    final esHoy = p != null && (DateUtils.isSameDay(p.fecha, hoy) || p.recorrido?.enCurso == true || widget.programacionId == null);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Tarjeta(
          color: const Color(0xFFF0F4FA),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            const Icon(Icons.calendar_month, color: Colores.azulOscuro),
            const SizedBox(width: 12),
            Text(Formato.fechaLarga(p?.fecha ?? hoy), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
          ]),
        ),
        const SizedBox(height: 10),
        _banner(p, esHoy),
        if (p != null) ...[
          const SizedBox(height: 12),
          Tarjeta(
            child: Column(children: [
              FilaInfo(icono: Icons.location_on, etiqueta: 'Zona', valor: p.zona),
              FilaInfo(icono: Icons.local_shipping, etiqueta: 'Vehículo', valor: p.vehiculo.conPlaca),
              FilaInfo(icono: Icons.groups, etiqueta: 'Ayudantes', valor: p.ayudantes.isEmpty ? 'Sin ayudantes' : p.ayudantes.join('\n'), negrita: false),
              FilaInfo(icono: Icons.schedule, etiqueta: 'Turno', valor: p.turno.etiqueta, negrita: false),
            ]),
          ),
          const SizedBox(height: 16),
          const Text('Estado de asistencia del personal', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Tarjeta(
            color: const Color(0xFFF7F9FC),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(children: [for (final i in p.asistencia) _filaAsistencia(i)]),
          ),
          const SizedBox(height: 18),
          if (p.motivo != null && p.recorrido == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                const Icon(Icons.info_outline, size: 18, color: Colores.ambar),
                const SizedBox(width: 8),
                Expanded(child: Text(p.motivo!, style: const TextStyle(color: Colores.ambar, fontSize: 13))),
              ]),
            ),
          _boton(p),
        ],
      ],
    );
  }

  Widget _banner(Programacion? p, bool esHoy) {
    if (p == null) {
      return const Tarjeta(
        color: Colores.ambarSuave,
        child: Row(children: [
          Icon(Icons.event_busy, color: Colores.ambar, size: 28),
          SizedBox(width: 12),
          Expanded(child: Text('No hay programación para hoy', style: TextStyle(fontWeight: FontWeight.w700, color: Colores.ambar))),
        ]),
      );
    }
    final texto = p.recorrido?.enCurso == true
        ? 'Recorrido en curso'
        : p.recorrido != null
            ? 'Recorrido completado'
            : esHoy
                ? 'Hay programación para hoy'
                : 'Programación pendiente';
    return Tarjeta(
      color: Colores.verdeSuave,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(children: [
        const Icon(Icons.check_circle, color: Colores.verde, size: 28),
        const SizedBox(width: 12),
        Text(texto, style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF1E7A3C))),
      ]),
    );
  }

  Widget _filaAsistencia(Integrante i) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Icon(i.rol == 'conductor' ? Icons.badge : Icons.person, color: Colores.azulOscuro, size: 22),
        const SizedBox(width: 10),
        Expanded(child: Text(i.rol == 'conductor' ? 'Conductor (Tú)' : i.nombre, style: const TextStyle(fontSize: 14))),
        Icon(i.presente ? Icons.check_circle : Icons.cancel, color: i.presente ? Colores.verde : Colores.rojo, size: 20),
        const SizedBox(width: 6),
        Text(i.presente ? 'Presente' : 'Ausente', style: TextStyle(color: i.presente ? Colores.verde : Colores.rojo, fontWeight: FontWeight.w600)),
      ]),
    );
  }

  Widget _boton(Programacion p) {
    if (p.recorrido?.enCurso == true) {
      return FilledButton.icon(
        onPressed: () => _verEnCurso(p.recorrido!.id),
        icon: const Icon(Icons.map),
        label: const Text('VER RECORRIDO EN CURSO'),
      );
    }
    if (p.recorrido != null) {
      return OutlinedButton(onPressed: null, child: Text('Recorrido completado a las ${Formato.hora(p.recorrido!.fin ?? p.recorrido!.inicio)}'));
    }
    // El botón se habilita solo si todos han asistido (y el turno está vigente).
    return FilledButton(
      onPressed: p.puedeIniciar && !_iniciando ? () => _iniciar(p) : null,
      child: _iniciando
          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
          : const Text('INICIAR RECORRIDO'),
    );
  }
}
