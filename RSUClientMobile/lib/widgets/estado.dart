import 'package:flutter/material.dart';

import '../core/tema.dart';
import '../models/modelos.dart';
import 'comunes.dart';

/// Insignia de color según el estado del servicio de recolección.
Widget insigniaEstado(EstadoServicio e) {
  return switch (e) {
    EstadoServicio.programado => Insignia(texto: e.texto, color: Colores.azul, fondo: const Color(0xFFE3ECF8), icono: Icons.schedule),
    EstadoServicio.reprogramado => Insignia(texto: e.texto, color: Colores.ambar, fondo: Colores.ambarSuave, icono: Icons.update),
    EstadoServicio.enRuta => Insignia(texto: e.texto, color: Colores.verde, fondo: Colores.verdeSuave, icono: Icons.local_shipping),
    EstadoServicio.completado => Insignia(texto: e.texto, color: Colores.verde, fondo: Colores.verdeSuave, icono: Icons.check_circle),
    EstadoServicio.finalizado => Insignia(texto: e.texto, color: Colores.textoSuave, fondo: const Color(0xFFEDF0F5), icono: Icons.flag),
    EstadoServicio.sinRegistro => Insignia(texto: e.texto, color: Colores.ambar, fondo: Colores.ambarSuave, icono: Icons.info_outline),
  };
}

/// Estrellas de solo lectura (valor de 0 a 5; admite medias estrellas para promedios).
class Estrellas extends StatelessWidget {
  const Estrellas(this.valor, {super.key, this.tamano = 18});

  final double valor;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            valor >= i - 0.25 ? Icons.star : (valor >= i - 0.75 ? Icons.star_half : Icons.star_border),
            size: tamano,
            color: const Color(0xFFF2B01E),
          ),
      ],
    );
  }
}
