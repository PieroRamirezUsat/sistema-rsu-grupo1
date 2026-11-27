import 'package:flutter/material.dart';

import '../core/tema.dart';
import 'historial_screen.dart';
import 'perfil_screen.dart';
import 'programaciones_screen.dart';

/// Pantalla principal con la barra inferior: Inicio (programaciones), Historial y Perfil.
class InicioScreen extends StatefulWidget {
  const InicioScreen({super.key});

  @override
  State<InicioScreen> createState() => _InicioScreenState();
}

class _InicioScreenState extends State<InicioScreen> {
  int _pestana = 0;

  // Cada pestaña se crea la primera vez que se abre y conserva su estado.
  final _creadas = <int>{0};

  @override
  Widget build(BuildContext context) {
    final pantallas = <Widget>[
      const ProgramacionesScreen(),
      const HistorialScreen(),
      PerfilScreen(alCambiarZona: () => setState(() => _creadas.removeWhere((i) => i != 2))),
    ];

    return Scaffold(
      body: IndexedStack(
        index: _pestana,
        children: [for (var i = 0; i < pantallas.length; i++) _creadas.contains(i) ? pantallas[i] : const SizedBox.shrink()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _pestana,
        indicatorColor: const Color(0xFFD6E4F8),
        onDestinationSelected: (i) => setState(() {
          _pestana = i;
          _creadas.add(i);
        }),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home, color: Colores.azulOscuro), label: 'Inicio'),
          NavigationDestination(icon: Icon(Icons.history), selectedIcon: Icon(Icons.history, color: Colores.azulOscuro), label: 'Historial'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person, color: Colores.azulOscuro), label: 'Perfil'),
        ],
      ),
    );
  }
}
