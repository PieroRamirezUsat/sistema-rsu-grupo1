import 'package:flutter/material.dart';

/// Colores de la app (azul municipal como en los mockups del Avance 6).
class Colores {
  static const azulOscuro = Color(0xFF0B3D91);
  static const azul = Color(0xFF1565C0);
  static const azulBoton = Color(0xFF1E6FE8);
  static const fondo = Color(0xFFF4F7FB);
  static const borde = Color(0xFFE1E7F0);
  static const verde = Color(0xFF2E9D4F);
  static const verdeSuave = Color(0xFFE6F6EA);
  static const rojo = Color(0xFFD93A3A);
  static const rojoSuave = Color(0xFFFDECEC);
  static const ambar = Color(0xFFB7791F);
  static const ambarSuave = Color(0xFFFFF5E0);
  static const texto = Color(0xFF1B2533);
  static const textoSuave = Color(0xFF6B7788);
}

ThemeData temaApp() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: Colores.azul, primary: Colores.azul),
    scaffoldBackgroundColor: Colors.white,
  );

  return base.copyWith(
    appBarTheme: const AppBarTheme(
      backgroundColor: Colores.azulOscuro,
      foregroundColor: Colors.white,
      centerTitle: true,
      elevation: 0,
      titleTextStyle: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Colores.azulBoton,
        disabledBackgroundColor: const Color(0xFFB7C6DD),
        disabledForegroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: 0.4),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colores.azulBoton,
        minimumSize: const Size.fromHeight(50),
        side: const BorderSide(color: Colores.azulBoton),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colores.borde)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colores.borde)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: Colores.azul, width: 1.6)),
      hintStyle: const TextStyle(color: Color(0xFFA0AAB8)),
    ),
  );
}
