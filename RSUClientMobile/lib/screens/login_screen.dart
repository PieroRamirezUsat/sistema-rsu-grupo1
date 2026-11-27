import 'package:flutter/material.dart';

import '../core/tema.dart';
import '../services/api.dart';
import '../services/sesion.dart';
import '../widgets/comunes.dart';
import 'inicio_screen.dart';
import 'registro_screen.dart';

/// Login: ingreso con correo y contraseña, y acceso al registro.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _correo = TextEditingController();
  final _clave = TextEditingController();
  bool _verClave = false;
  bool _cargando = false;
  String? _error;

  @override
  void dispose() {
    _correo.dispose();
    _clave.dispose();
    super.dispose();
  }

  Future<void> _ingresar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      await Api.instancia.login(_correo.text, _clave.text);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const InicioScreen()));
    } on ApiError catch (e) {
      setState(() => _error = e.mensaje);
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _configurarServidor() async {
    final ctrl = TextEditingController(text: Sesion.instancia.servidor);
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Servidor'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Dirección del sistema RSU (la PC donde corre Laravel):', style: TextStyle(fontSize: 13)),
            const SizedBox(height: 10),
            TextField(controller: ctrl, keyboardType: TextInputType.url, decoration: const InputDecoration(hintText: 'http://192.168.1.50:8000')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Guardar')),
        ],
      ),
    );
    if (url == null || url.trim().isEmpty) return;
    if (!RegExp(r'^https?://').hasMatch(url.trim())) {
      if (mounted) mostrarMensaje(context, 'La dirección debe empezar con http:// o https://', error: true);
      return;
    }
    await Sesion.instancia.cambiarServidor(url);
    if (mounted) mostrarMensaje(context, 'Servidor: ${Sesion.instancia.servidor}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colores.azulOscuro,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0D47A1), Colores.azulOscuro]),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Positioned(
                right: 4,
                top: 4,
                child: IconButton(tooltip: 'Servidor', onPressed: _configurarServidor, icon: const Icon(Icons.settings, color: Colors.white70)),
              ),
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
                  child: Column(
                    children: [
                      const LogoRsu(subtitulo: 'Aplicación para ciudadanos'),
                      const SizedBox(height: 28),
                      _formulario(),
                      const SizedBox(height: 20),
                      const Text('¿Aún no tiene cuenta?', style: TextStyle(color: Colors.white70)),
                      TextButton(
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegistroScreen())),
                        child: const Text('Registrarse', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700, decoration: TextDecoration.underline, decorationColor: Colors.white)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _formulario() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _correo,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'Correo', prefixIcon: Icon(Icons.person, color: Colores.azulOscuro), hintText: 'Ingrese su correo'),
              validator: validarCorreo,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _clave,
              obscureText: !_verClave,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _ingresar(),
              decoration: InputDecoration(
                labelText: 'Contraseña',
                hintText: 'Ingrese su contraseña',
                prefixIcon: const Icon(Icons.lock, color: Colores.azulOscuro),
                suffixIcon: IconButton(
                  icon: Icon(_verClave ? Icons.visibility_off : Icons.visibility, color: Colores.azul),
                  onPressed: () => setState(() => _verClave = !_verClave),
                ),
              ),
              validator: (v) => (v ?? '').isEmpty ? 'Ingrese su contraseña.' : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              CajaError(_error!),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _cargando ? null : _ingresar,
              child: _cargando
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : const Text('Ingresar'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Validación de correo compartida por login y registro.
String? validarCorreo(String? v) {
  final t = v?.trim() ?? '';
  if (t.isEmpty) return 'Ingrese su correo.';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)) return 'Ingrese un correo válido.';
  return null;
}
