import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

/// Repite una actualización cada cierto tiempo, solo mientras la pantalla se está viendo. Con miles de teléfonos,
/// las pantallas tapadas o la app en segundo plano no consultan al servidor, y el margen al azar evita que
/// todos pregunten en el mismo instante.
class RefrescoVisible {
  RefrescoVisible({required this.cada, required this.estaVisible, required this.refrescar}) {
    _programar();
  }

  final Duration cada;
  final bool Function() estaVisible;
  final Future<void> Function() refrescar;

  static const margen = Duration(seconds: 5);

  final _azar = Random();
  Timer? _temporizador;
  bool _cerrado = false;

  void _programar() {
    _temporizador = Timer(cada + Duration(milliseconds: _azar.nextInt(margen.inMilliseconds)), () async {
      try {
        if (estaVisible()) await refrescar();
      } finally {
        if (!_cerrado) _programar();
      }
    });
  }

  void cerrar() {
    _cerrado = true;
    _temporizador?.cancel();
  }
}

/// ¿El ciudadano está viendo esta pantalla ahora? (app abierta, sin otra pantalla encima y en la pestaña elegida)
bool seEstaViendo(BuildContext context) {
  final estado = WidgetsBinding.instance.lifecycleState;
  return (estado == null || estado == AppLifecycleState.resumed) && (ModalRoute.of(context)?.isCurrent ?? true) && Visibility.of(context);
}
