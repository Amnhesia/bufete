import '../data/modelos.dart';

String _escapar(String s) => s
    .replaceAll(r'\', r'\\')
    .replaceAll(';', r'\;')
    .replaceAll(',', r'\,')
    .replaceAll('\n', r'\n');

String _dia(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

String _instante(DateTime d) {
  final u = d.toUtc();
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${_dia(u)}T${dos(u.hour)}${dos(u.minute)}${dos(u.second)}Z';
}

/// Calendario iCalendar (RFC 5545) para importar en Outlook, Google o Apple.
String exportarIcs(Iterable<Plazo> plazos, {Map<String, Expediente> expedientes = const {}}) {
  final b = StringBuffer()
    ..writeln('BEGIN:VCALENDAR')
    ..writeln('VERSION:2.0')
    ..writeln('PRODID:-//Bufete//Agenda//ES')
    ..writeln('CALSCALE:GREGORIAN');
  final ahora = _instante(DateTime.now());
  for (final p in plazos) {
    final exp = expedientes[p.expedienteId];
    final titulo = exp == null ? p.titulo : '${p.titulo} (${exp.referencia})';
    b
      ..writeln('BEGIN:VEVENT')
      ..writeln('UID:${p.id}@bufete')
      ..writeln('DTSTAMP:$ahora');
    if (p.todoElDia) {
      final fin = DateTime(p.fecha.year, p.fecha.month, p.fecha.day + 1);
      b
        ..writeln('DTSTART;VALUE=DATE:${_dia(p.fecha)}')
        ..writeln('DTEND;VALUE=DATE:${_dia(fin)}');
    } else {
      b
        ..writeln('DTSTART:${_instante(p.fecha)}')
        ..writeln('DTEND:${_instante(p.fecha.add(const Duration(hours: 1)))}');
    }
    b.writeln('SUMMARY:${_escapar(titulo)}');
    if (p.lugar != null) b.writeln('LOCATION:${_escapar(p.lugar!)}');
    if (p.descripcion != null) b.writeln('DESCRIPTION:${_escapar(p.descripcion!)}');
    if (p.avisoDias > 0) {
      b
        ..writeln('BEGIN:VALARM')
        ..writeln('ACTION:DISPLAY')
        ..writeln('DESCRIPTION:${_escapar(titulo)}')
        ..writeln('TRIGGER:-P${p.avisoDias}D')
        ..writeln('END:VALARM');
    }
    b.writeln('END:VEVENT');
  }
  b.writeln('END:VCALENDAR');
  return b.toString().replaceAll('\n', '\r\n');
}
