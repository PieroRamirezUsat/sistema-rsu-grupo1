import 'package:flutter/material.dart';

import '../core/tema.dart';
import '../services/api.dart';
import '../widgets/comunes.dart';

/// Calificar servicio: de 1 a 5 estrellas y un comentario opcional. Solo se puede una vez por recorrido.
class CalificarScreen extends StatefulWidget {
  const CalificarScreen({super.key, required this.recorridoId});

  final int recorridoId;

  @override
  State<CalificarScreen> createState() => _CalificarScreenState();
}

class _CalificarScreenState extends State<CalificarScreen> {
  static const _maximo = 500;
  static const _etiquetas = ['Muy malo', 'Malo', 'Regular', 'Bueno', 'Excelente'];

  final _comentario = TextEditingController();
  int _estrellas = 0;
  bool _enviando = false;
  String? _error;

  @override
  void dispose() {
    _comentario.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_estrellas == 0) {
      setState(() => _error = 'Elija de 1 a 5 estrellas.');
      return;
    }
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      await Api.instancia.calificar(widget.recorridoId, _estrellas, _comentario.text);
      if (!mounted) return;
      await dialogoConfirmacion(context, titulo: '¡Gracias!', mensaje: 'Su calificación fue enviada.');
      if (mounted) Navigator.of(context).pop(true);
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _error = e.mensaje);
      // Ya había calificado (por ejemplo desde otro teléfono): no tiene sentido seguir en esta pantalla.
      if (e.codigo == 422 && e.mensaje.startsWith('Ya calificó')) {
        await dialogoConfirmacion(context, titulo: 'Ya calificó', mensaje: e.mensaje, icono: Icons.info, color: Colores.azul);
        if (mounted) Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Calificar servicio')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('¿Cómo fue el servicio de recolección?', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colores.azulOscuro)),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 1; i <= 5; i++)
                  IconButton(
                    tooltip: '$i ${i == 1 ? 'estrella' : 'estrellas'}',
                    iconSize: 46,
                    onPressed: _enviando ? null : () => setState(() {
                      _estrellas = i;
                      _error = null;
                    }),
                    icon: Icon(i <= _estrellas ? Icons.star : Icons.star_border, color: const Color(0xFFF2B01E)),
                  ),
              ],
            ),
            SizedBox(height: 22, child: Center(child: Text(_estrellas == 0 ? '' : _etiquetas[_estrellas - 1], style: const TextStyle(fontWeight: FontWeight.w700, color: Colores.textoSuave)))),
            const SizedBox(height: 16),
            TextField(
              controller: _comentario,
              maxLines: 4,
              maxLength: _maximo,
              enabled: !_enviando,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Comentario (opcional)', alignLabelWithHint: true, hintText: 'Cuéntenos su experiencia'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              CajaError(_error!),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _enviando ? null : _enviar,
              child: _enviando
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : const Text('Enviar calificación'),
            ),
            const SizedBox(height: 8),
            const Text('Solo puede calificar una vez cada recorrido.', textAlign: TextAlign.center, style: TextStyle(color: Colores.textoSuave, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
