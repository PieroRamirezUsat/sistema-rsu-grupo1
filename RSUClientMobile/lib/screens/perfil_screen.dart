import 'package:flutter/material.dart';

import '../core/tema.dart';
import '../models/modelos.dart';
import '../services/api.dart';
import '../services/sesion.dart';
import '../widgets/comunes.dart';
import 'login_screen.dart';
import 'zona_screen.dart';

/// Perfil: datos del ciudadano, su zona (con opción de cambiarla) y cerrar sesión.
class PerfilScreen extends StatefulWidget {
  const PerfilScreen({super.key, this.alCambiarZona});

  /// Para que las demás pestañas se vuelvan a cargar con la zona nueva.
  final VoidCallback? alCambiarZona;

  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  Ciudadano? _c = Sesion.instancia.ciudadano;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _actualizar();
  }

  /// Trae los datos al día (por ejemplo, si el administrador cargó sectores o foto a la zona).
  Future<void> _actualizar() async {
    try {
      final c = await Api.instancia.perfil();
      if (mounted) setState(() => _c = c);
    } on ApiError {
      // Sin conexión: se muestran los datos guardados en el teléfono.
    }
  }

  Future<void> _cambiarZona() async {
    final actual = _c?.zona;
    final nueva = await Navigator.of(context).push<Zona>(
      MaterialPageRoute(builder: (_) => ZonaScreen(zonaActualId: actual?.id, titulo: 'Cambiar de zona')),
    );
    if (nueva == null || nueva.id == actual?.id || !mounted) return;

    final confirmar = await dialogoConfirmacion(
      context,
      titulo: '¿Cambiar de zona?',
      mensaje: 'Pasará a ver las programaciones y el historial de ${nueva.nombre}.',
      aceptar: 'Cambiar',
      cancelar: 'Cancelar',
      icono: Icons.swap_horiz,
      color: Colores.azul,
    );
    if (!confirmar || !mounted) return;

    setState(() => _guardando = true);
    try {
      final c = await Api.instancia.cambiarZona(nueva.id);
      if (!mounted) return;
      setState(() => _c = c);
      widget.alCambiarZona?.call();
      mostrarMensaje(context, 'Ahora su zona es ${nueva.nombre}.');
    } on ApiError catch (e) {
      if (mounted) mostrarMensaje(context, e.mensaje, error: true);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Future<void> _cerrarSesion() async {
    final salir = await dialogoConfirmacion(
      context,
      titulo: '¿Cerrar sesión?',
      mensaje: 'Tendrá que ingresar de nuevo con su correo y contraseña.',
      aceptar: 'Cerrar sesión',
      cancelar: 'Cancelar',
      icono: Icons.logout,
      color: Colores.rojo,
    );
    if (!salir || !mounted) return;
    final navegador = Navigator.of(context);
    await Api.instancia.logout();
    navegador.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final z = c?.zona;

    return Scaffold(
      appBar: AppBar(title: const Text('Mi perfil')),
      body: c == null
          ? const Cargando()
          : RefreshIndicator(
              onRefresh: _actualizar,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const SizedBox(height: 6),
                  const Center(child: CircleAvatar(radius: 40, backgroundColor: Color(0xFFE3ECF8), child: Icon(Icons.person, size: 48, color: Colores.azulOscuro))),
                  const SizedBox(height: 10),
                  Center(child: Text(c.nombreCompleto, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                  const SizedBox(height: 14),
                  Tarjeta(
                    child: Column(children: [
                      FilaInfo(icono: Icons.badge, etiqueta: 'DNI', valor: c.dni),
                      FilaInfo(icono: Icons.email, etiqueta: 'Correo', valor: c.correo),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  Tarjeta(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FilaInfo(icono: Icons.location_on, etiqueta: 'Mi zona', valor: z?.nombre ?? 'Sin zona'),
                        if (z != null && z.sectores.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(left: 46, bottom: 6),
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [for (final s in z.sectores) Chip(label: Text(s), visualDensity: VisualDensity.compact, backgroundColor: const Color(0xFFE3ECF8), side: BorderSide.none)],
                            ),
                          ),
                        const SizedBox(height: 6),
                        OutlinedButton.icon(
                          onPressed: _guardando ? null : _cambiarZona,
                          icon: _guardando ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5)) : const Icon(Icons.swap_horiz),
                          label: const Text('Cambiar de zona'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: _cerrarSesion,
                    style: OutlinedButton.styleFrom(foregroundColor: Colores.rojo, side: const BorderSide(color: Colores.rojo)),
                    icon: const Icon(Icons.logout),
                    label: const Text('Cerrar sesión'),
                  ),
                ],
              ),
            ),
    );
  }
}
