import 'package:intl/intl.dart';

final _fecha = DateFormat('d MMM y', 'es');
final _fechaLarga = DateFormat("EEEE, d 'de' MMMM 'de' y", 'es');
final _fechaCorta = DateFormat('dd/MM/yyyy', 'es');
final _hora = DateFormat('HH:mm', 'es');
final _miles = NumberFormat('#,##0.00', 'en_US');

String fecha(DateTime d) => _fecha.format(d);
String fechaCorta(DateTime d) => _fechaCorta.format(d);
String fechaLarga(DateTime d) => _fechaLarga.format(d);
String hora(DateTime d) => _hora.format(d);
/// Soles con el formato habitual en Perú: S/ 1,250.00
String moneda(num v) => 'S/ ${_miles.format(v)}';

String duracion(int minutos) {
  final h = minutos ~/ 60;
  final m = minutos % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h $m min';
}

DateTime soloDia(DateTime d) => DateTime(d.year, d.month, d.day);

bool mismoDia(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// "hoy", "mañana", "en 5 días", "hace 2 días".
String relativo(DateTime d, {DateTime? ahora}) {
  final dias = soloDia(d).difference(soloDia(ahora ?? DateTime.now())).inDays;
  return switch (dias) {
    0 => 'hoy',
    1 => 'mañana',
    -1 => 'ayer',
    > 1 => 'en $dias días',
    _ => 'hace ${-dias} días',
  };
}

String iniciales(String nombre) {
  final partes = nombre.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  return partes.take(2).map((p) => p[0].toUpperCase()).join();
}

final _mes = DateFormat('MMM', 'es');

/// "dic", sin el punto que añade la abreviatura española.
String mesCorto(DateTime d) => _mes.format(d).replaceAll('.', '');
