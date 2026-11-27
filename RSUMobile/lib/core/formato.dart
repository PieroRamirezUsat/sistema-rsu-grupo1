import 'package:intl/intl.dart';

/// Formatos de fecha y hora en español (Perú).
class Formato {
  static final _fechaLarga = DateFormat("EEEE, d 'de' MMMM 'de' y", 'es');
  static final _fechaCorta = DateFormat('dd/MM/yyyy', 'es');
  static final _hora = DateFormat('HH:mm', 'es');
  static final _mes = DateFormat('MMM', 'es');

  static String fechaLarga(DateTime f) {
    final t = _fechaLarga.format(f);
    return t[0].toUpperCase() + t.substring(1);
  }

  static String fechaCorta(DateTime f) => _fechaCorta.format(f);
  static String hora(DateTime f) => _hora.format(f);
  static String fechaHora(DateTime f) => '${fechaCorta(f)} - ${hora(f)}';
  static String dia(DateTime f) => f.day.toString().padLeft(2, '0');
  static String mes(DateTime f) => _mes.format(f).replaceAll('.', '').toUpperCase();

  static String duracion(Duration d) {
    String dos(int n) => n.toString().padLeft(2, '0');
    return '${dos(d.inHours)}:${dos(d.inMinutes % 60)}:${dos(d.inSeconds % 60)}';
  }

  /// "2026-11-10" → fecha local sin hora.
  static DateTime soloFecha(String texto) {
    final p = texto.split('-').map(int.parse).toList();
    return DateTime(p[0], p[1], p[2]);
  }

  /// Abreviatura de los días de la semana: "Lunes" → "Lun".
  static String diasCortos(List<String> dias) => dias.map((d) => d.length > 3 ? d.substring(0, 3) : d).join(', ');
}
