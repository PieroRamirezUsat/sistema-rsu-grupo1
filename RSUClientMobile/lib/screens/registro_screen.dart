import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/tema.dart';
import '../models/modelos.dart';
import '../services/api.dart';
import '../widgets/comunes.dart';
import 'inicio_screen.dart';
import 'login_screen.dart';
import 'zona_screen.dart';

/// Registro del ciudadano: DNI, nombres, apellidos, correo, contraseña y zona.
class RegistroScreen extends StatefulWidget {
  const RegistroScreen({super.key});

  @override
  State<RegistroScreen> createState() => _RegistroScreenState();
}

class _RegistroScreenState extends State<RegistroScreen> {
  final _form = GlobalKey<FormState>();
  final _dni = TextEditingController();
  final _nombre = TextEditingController();
  final _apellidos = TextEditingController();
  final _correo = TextEditingController();
  final _clave = TextEditingController();
  final _repetir = TextEditingController();
  bool _verClave = false;
  bool _cargando = false;
  String? _error;
  Zona? _zona;
  bool _zonaFaltante = false;

  static final _soloLetras = RegExp(r"^[\p{L}\s'.\-]+$", unicode: true);

  @override
  void dispose() {
    for (final c in [_dni, _nombre, _apellidos, _correo, _clave, _repetir]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _elegirZona() async {
    final z = await Navigator.of(context).push<Zona>(MaterialPageRoute(builder: (_) => ZonaScreen(zonaActualId: _zona?.id)));
    if (z != null) {
      setState(() {
        _zona = z;
        _zonaFaltante = false;
      });
    }
  }

  Future<void> _registrar() async {
    final valido = _form.currentState!.validate();
    setState(() => _zonaFaltante = _zona == null);
    if (!valido || _zona == null) return;

    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      await Api.instancia.registro(
        dni: _dni.text,
        nombre: _nombre.text,
        apellidos: _apellidos.text,
        correo: _correo.text,
        clave: _clave.text,
        zonaId: _zona!.id,
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const InicioScreen()), (_) => false);
    } on ApiError catch (e) {
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  String? _nombreValido(String? v, String que) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Ingrese $que.';
    if (t.length < 2) return 'Debe tener al menos 2 letras.';
    if (t.length > 100) return 'Máximo 100 caracteres.';
    if (!_soloLetras.hasMatch(t)) return 'Solo letras y espacios.';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Crear cuenta')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              TextFormField(
                controller: _dni,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
                decoration: const InputDecoration(labelText: 'DNI', prefixIcon: Icon(Icons.badge, color: Colores.azulOscuro), counterText: ''),
                validator: (v) {
                  final t = v?.trim() ?? '';
                  if (t.isEmpty) return 'Ingrese su DNI.';
                  if (!RegExp(r'^\d{8}$').hasMatch(t)) return 'El DNI tiene 8 dígitos.';
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nombre,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Nombres', prefixIcon: Icon(Icons.person, color: Colores.azulOscuro), counterText: ''),
                validator: (v) => _nombreValido(v, 'sus nombres'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _apellidos,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Apellidos', prefixIcon: Icon(Icons.person_outline, color: Colores.azulOscuro), counterText: ''),
                validator: (v) => _nombreValido(v, 'sus apellidos'),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _correo,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                maxLength: 150,
                decoration: const InputDecoration(labelText: 'Correo', prefixIcon: Icon(Icons.email, color: Colores.azulOscuro), counterText: ''),
                validator: validarCorreo,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _clave,
                obscureText: !_verClave,
                textInputAction: TextInputAction.next,
                maxLength: 100,
                decoration: InputDecoration(
                  labelText: 'Contraseña',
                  helperText: 'Mínimo 8 caracteres.',
                  counterText: '',
                  prefixIcon: const Icon(Icons.lock, color: Colores.azulOscuro),
                  suffixIcon: IconButton(
                    icon: Icon(_verClave ? Icons.visibility_off : Icons.visibility, color: Colores.azul),
                    onPressed: () => setState(() => _verClave = !_verClave),
                  ),
                ),
                validator: (v) => (v ?? '').length < 8 ? 'La contraseña debe tener al menos 8 caracteres.' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _repetir,
                obscureText: !_verClave,
                textInputAction: TextInputAction.done,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Repetir contraseña', prefixIcon: Icon(Icons.lock_outline, color: Colores.azulOscuro), counterText: ''),
                validator: (v) => v != _clave.text ? 'Las contraseñas no coinciden.' : null,
              ),
              const SizedBox(height: 14),
              Tarjeta(
                onTap: _elegirZona,
                color: _zonaFaltante ? Colores.rojoSuave : null,
                child: Row(
                  children: [
                    const Icon(Icons.location_on, color: Colores.azulOscuro, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Zona', style: TextStyle(color: Colores.textoSuave, fontSize: 13)),
                          Text(_zona?.nombre ?? 'Elegir mi zona', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _zona == null ? Colores.azulBoton : Colores.texto)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: Colores.textoSuave),
                  ],
                ),
              ),
              if (_zonaFaltante)
                const Padding(padding: EdgeInsets.only(top: 6, left: 4), child: Text('Elija su zona.', style: TextStyle(color: Colores.rojo, fontSize: 12))),
              if (_error != null) ...[
                const SizedBox(height: 14),
                CajaError(_error!),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _cargando ? null : _registrar,
                child: _cargando
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : const Text('Crear cuenta'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
