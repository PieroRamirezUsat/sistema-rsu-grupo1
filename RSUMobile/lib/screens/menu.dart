import 'package:flutter/material.dart';

import '../core/tema.dart';
import '../services/api.dart';
import '../services/sesion.dart';
import 'historial_screen.dart';
import 'hoy_screen.dart';
import 'login_screen.dart';

/// Menú lateral: Mis programaciones, Programación de hoy, Historial y cerrar sesión.
class MenuLateral extends StatelessWidget {
  const MenuLateral({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Sesion.instancia.conductor;

    void ir(Widget pantalla) {
      Navigator.pop(context);
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => pantalla));
    }

    return Drawer(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colores.azulOscuro,
            padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 20, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(radius: 30, backgroundColor: Colors.white, child: Icon(Icons.person, size: 38, color: Colores.azulOscuro)),
                const SizedBox(height: 12),
                Text(c?.nombreCompleto ?? '', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700)),
                Text('DNI: ${c?.dni ?? '—'}', style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
          ListTile(leading: const Icon(Icons.event_note), title: const Text('Mis programaciones'), onTap: () => Navigator.pop(context)),
          ListTile(leading: const Icon(Icons.today), title: const Text('Programación de hoy'), onTap: () => ir(const HoyScreen())),
          ListTile(leading: const Icon(Icons.history), title: const Text('Historial de recorridos'), onTap: () => ir(const HistorialScreen())),
          const Spacer(),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.logout, color: Colores.rojo),
            title: const Text('Cerrar sesión', style: TextStyle(color: Colores.rojo)),
            onTap: () => cerrarSesion(context),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

Future<void> cerrarSesion(BuildContext context) async {
  final navegador = Navigator.of(context);
  await Api.instancia.logout();
  navegador.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
}

void mostrarPerfil(BuildContext context) {
  final c = Sesion.instancia.conductor;
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircleAvatar(radius: 36, backgroundColor: Color(0xFFE3ECF8), child: Icon(Icons.person, size: 44, color: Colores.azulOscuro)),
            const SizedBox(height: 10),
            Text(c?.nombreCompleto ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 14),
            _dato('DNI', c?.dni),
            _dato('Licencia', c?.licencia),
            _dato('Correo', c?.correo),
            _dato('Teléfono', c?.telefono),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                cerrarSesion(context);
              },
              icon: const Icon(Icons.logout),
              label: const Text('Cerrar sesión'),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _dato(String etiqueta, String? valor) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        SizedBox(width: 90, child: Text(etiqueta, style: const TextStyle(color: Colores.textoSuave))),
        Expanded(child: Text(valor ?? '—', style: const TextStyle(fontWeight: FontWeight.w600))),
      ]),
    );
