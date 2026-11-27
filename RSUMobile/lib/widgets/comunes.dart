import 'package:flutter/material.dart';

import '../core/tema.dart';

/// Recuadro blanco con borde suave (base de todas las tarjetas).
class Tarjeta extends StatelessWidget {
  const Tarjeta({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.color, this.onTap});

  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color ?? Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Colores.borde)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

/// Ícono azul + etiqueta gris + valor en negrita (como en "Zona / Zona Norte").
class FilaInfo extends StatelessWidget {
  const FilaInfo({super.key, required this.icono, required this.etiqueta, required this.valor, this.negrita = true});

  final IconData icono;
  final String etiqueta;
  final String valor;
  final bool negrita;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 36, child: Icon(icono, color: Colores.azulOscuro, size: 26)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(etiqueta, style: const TextStyle(color: Colores.textoSuave, fontSize: 13)),
                const SizedBox(height: 2),
                Text(valor, style: TextStyle(fontSize: 15, color: Colores.texto, fontWeight: negrita ? FontWeight.w700 : FontWeight.w400)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Píldora de estado ("Completado", "En ruta"...).
class Insignia extends StatelessWidget {
  const Insignia({super.key, required this.texto, this.color = Colores.verde, this.fondo = Colores.verdeSuave, this.icono});

  final String texto;
  final Color color;
  final Color fondo;
  final IconData? icono;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: fondo, borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icono != null) ...[Icon(icono, size: 15, color: color), const SizedBox(width: 5)] else ...[
            Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 6),
          ],
          Text(texto, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13)),
        ],
      ),
    );
  }
}

class Cargando extends StatelessWidget {
  const Cargando({super.key});

  @override
  Widget build(BuildContext context) => const Center(child: CircularProgressIndicator());
}

/// Mensaje centrado con ícono y botón opcional (errores y listas vacías).
class Aviso extends StatelessWidget {
  const Aviso({super.key, required this.icono, required this.mensaje, this.boton, this.alPresionar, this.color = Colores.textoSuave});

  final IconData icono;
  final String mensaje;
  final String? boton;
  final VoidCallback? alPresionar;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ListView(
      // ListView para que funcione el "deslizar para actualizar".
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 60),
        Icon(icono, size: 64, color: color.withValues(alpha: 0.7)),
        const SizedBox(height: 16),
        Text(mensaje, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: Colores.textoSuave)),
        if (boton != null) ...[
          const SizedBox(height: 20),
          Center(child: OutlinedButton(onPressed: alPresionar, child: Text(boton!))),
        ],
      ],
    );
  }
}

void mostrarMensaje(BuildContext context, String texto, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(texto),
      backgroundColor: error ? Colores.rojo : Colores.texto,
      behavior: SnackBarBehavior.floating,
    ));
}

/// Diálogo con check verde, título, mensaje y uno o dos botones (mockups 4 y 7).
Future<bool> dialogoConfirmacion(
  BuildContext context, {
  required String titulo,
  required String mensaje,
  String aceptar = 'Aceptar',
  String? cancelar,
  IconData icono = Icons.check_circle,
  Color color = Colores.verde,
}) async {
  final r = await showDialog<bool>(
    context: context,
    barrierDismissible: cancelar != null,
    builder: (ctx) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 28),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, color: color, size: 64),
            const SizedBox(height: 14),
            Text(titulo, textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: color == Colores.verde ? const Color(0xFF1E7A3C) : Colores.texto)),
            const SizedBox(height: 8),
            Text(mensaje, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: Colores.textoSuave, height: 1.35)),
            const SizedBox(height: 22),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(aceptar)),
            if (cancelar != null) ...[
              const SizedBox(height: 10),
              OutlinedButton(onPressed: () => Navigator.pop(ctx, false), child: Text(cancelar)),
            ],
          ],
        ),
      ),
    ),
  );
  return r ?? false;
}
