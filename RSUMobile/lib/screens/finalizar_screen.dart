import 'package:flutter/material.dart';

import '../core/formato.dart';
import '../core/tema.dart';
import '../models/modelos.dart';
import '../services/api.dart';
import '../services/rastreo.dart';
import '../widgets/comunes.dart';
import 'recorrido_screen.dart' show rastreoActivo;

/// 6 y 7. Finalizar recorrido: observación obligatoria y confirmación.
class FinalizarScreen extends StatefulWidget {
  const FinalizarScreen({super.key, required this.recorrido, required this.rastreo});

  final Recorrido recorrido;
  final Rastreo rastreo;

  @override
  State<FinalizarScreen> createState() => _FinalizarScreenState();
}

class _FinalizarScreenState extends State<FinalizarScreen> {
  static const _maximo = 500;
  final _form = GlobalKey<FormState>();
  final _observacion = TextEditingController();
  bool _enviando = false;

  @override
  void initState() {
    super.initState();
    _observacion.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _observacion.dispose();
    super.dispose();
  }

  Future<void> _finalizar() async {
    if (!_form.currentState!.validate()) return;

    final ok = await dialogoConfirmacion(
      context,
      titulo: '¿Finalizar recorrido?',
      mensaje: 'Una vez confirmado, se registrará la hora de finalización y se detendrá el registro de coordenadas.',
      cancelar: 'Cancelar',
    );
    if (!ok || !mounted) return;

    setState(() => _enviando = true);
    try {
      await widget.rastreo.vaciar();   // envía las ubicaciones que quedaron pendientes
      final r = await Api.instancia.finalizarRecorrido(widget.recorrido.id, _observacion.text.trim());
      await widget.rastreo.detener();
      rastreoActivo = null;
      if (!mounted) return;

      await dialogoConfirmacion(context, titulo: 'Recorrido finalizado', mensaje: 'El recorrido se cerró correctamente a las ${Formato.hora(r.fin ?? DateTime.now())}.');
      if (!mounted) return;
      Navigator.of(context).pop(r.id);   // la pantalla del recorrido abre el detalle en su lugar
    } on ApiError catch (e) {
      if (mounted) mostrarMensaje(context, e.mensaje, error: true);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.recorrido;

    return Scaffold(
      appBar: AppBar(title: const Text('Finalizar recorrido')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Tarjeta(
              child: Column(children: [
                FilaInfo(icono: Icons.location_on, etiqueta: 'Zona', valor: r.zona),
                FilaInfo(icono: Icons.local_shipping, etiqueta: 'Vehículo', valor: r.vehiculo.conPlaca, negrita: false),
                FilaInfo(icono: Icons.groups, etiqueta: 'Ayudantes', valor: r.ayudantes.isEmpty ? 'Sin ayudantes' : r.ayudantes.join('\n'), negrita: false),
                FilaInfo(icono: Icons.schedule, etiqueta: 'Turno', valor: r.turno.etiqueta, negrita: false),
                FilaInfo(icono: Icons.calendar_month, etiqueta: 'Fecha y hora de inicio', valor: Formato.fechaHora(r.inicio), negrita: false),
              ]),
            ),
            const SizedBox(height: 18),
            const Text.rich(TextSpan(
              text: 'Observación del recorrido ',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              children: [TextSpan(text: '*', style: TextStyle(color: Colores.rojo))],
            )),
            const SizedBox(height: 8),
            TextFormField(
              controller: _observacion,
              maxLines: 4,
              maxLength: _maximo,
              buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
              decoration: const InputDecoration(hintText: 'Ingrese una observación...'),
              validator: (v) {
                final t = v?.trim() ?? '';
                if (t.isEmpty) return 'La observación es obligatoria.';
                if (t.length < 3) return 'Escriba al menos 3 caracteres.';
                return null;
              },
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('${_observacion.text.length}/$_maximo', style: const TextStyle(color: Colores.textoSuave)),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _enviando ? null : _finalizar,
              child: _enviando
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : const Text('FINALIZAR RECORRIDO'),
            ),
          ],
        ),
      ),
    );
  }
}
