import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/tema.dart';
import 'screens/login_screen.dart';
import 'screens/programaciones_screen.dart';
import 'services/api.dart';
import 'services/sesion.dart';

final navegador = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  await Sesion.instancia.cargar();

  // Si el servidor rechaza el token (sesión vencida o cuenta dada de baja), se vuelve al login.
  Api.instancia.alExpirarSesion = () async {
    await Sesion.instancia.cerrar();
    navegador.currentState?.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginScreen()), (_) => false);
  };

  runApp(const AppConductor());
}

class AppConductor extends StatelessWidget {
  const AppConductor({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RSU Conductor',
      navigatorKey: navegador,
      debugShowCheckedModeBanner: false,
      theme: temaApp(),
      locale: const Locale('es', 'PE'),
      supportedLocales: const [Locale('es', 'PE'), Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Sesion.instancia.activa ? const ProgramacionesScreen() : const LoginScreen(),
    );
  }
}
