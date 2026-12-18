import 'formato.dart';

/// Cómputo de plazos procesales.
///
/// Por defecto sigue el criterio español (arts. 130 y 133 LEC):
/// sábados, domingos, festivos y agosto son inhábiles, y el cómputo empieza
/// el día siguiente a la notificación. Todo es configurable desde Ajustes
/// porque los festivos autonómicos y locales cambian según el partido judicial.
class CalendarioProcesal {
  const CalendarioProcesal({
    this.agostoInhabil = true,
    this.navidadInhabil = true,
    this.festivos = const {},
  });

  final bool agostoInhabil;

  /// Del 24 de diciembre al 6 de enero.
  final bool navidadInhabil;

  /// Festivos adicionales (autonómicos, locales). Se comparan por día.
  final Set<DateTime> festivos;

  bool esHabil(DateTime dia) {
    final d = soloDia(dia);
    if (d.weekday == DateTime.saturday || d.weekday == DateTime.sunday) {
      return false;
    }
    if (agostoInhabil && d.month == DateTime.august) return false;
    if (navidadInhabil &&
        ((d.month == DateTime.december && d.day >= 24) ||
            (d.month == DateTime.january && d.day <= 6))) {
      return false;
    }
    if (festivosNacionales(d.year).contains(d)) return false;
    return !festivos.contains(d);
  }

  DateTime siguienteHabil(DateTime dia) {
    var d = soloDia(dia);
    while (!esHabil(d)) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  /// Último día del plazo.
  ///
  /// Con [habiles] se cuentan solo días hábiles. Si no, se cuentan días
  /// naturales y, si el último cae en inhábil, se traslada al siguiente hábil.
  DateTime vencimiento(DateTime notificacion, int dias, {bool habiles = true}) {
    assert(dias > 0);
    var d = soloDia(notificacion);
    if (!habiles) {
      return siguienteHabil(DateTime(d.year, d.month, d.day + dias));
    }
    var restantes = dias;
    while (restantes > 0) {
      d = DateTime(d.year, d.month, d.day + 1);
      if (esHabil(d)) restantes--;
    }
    return d;
  }

  /// Días hábiles desde [desde] (excluido) hasta [hasta] (incluido).
  int habilesEntre(DateTime desde, DateTime hasta) {
    var d = soloDia(desde);
    final fin = soloDia(hasta);
    var n = 0;
    while (d.isBefore(fin)) {
      d = DateTime(d.year, d.month, d.day + 1);
      if (esHabil(d)) n++;
    }
    return n;
  }
}

final _cacheFestivos = <int, Set<DateTime>>{};

/// Fiestas nacionales comunes a todo el territorio, incluido Viernes Santo.
Set<DateTime> festivosNacionales(int anio) {
  return _cacheFestivos.putIfAbsent(anio, () {
    final pascua = domingoDePascua(anio);
    return {
      DateTime(anio, 1, 1),
      DateTime(anio, 1, 6),
      DateTime(pascua.year, pascua.month, pascua.day - 2),
      DateTime(anio, 5, 1),
      DateTime(anio, 8, 15),
      DateTime(anio, 10, 12),
      DateTime(anio, 11, 1),
      DateTime(anio, 12, 6),
      DateTime(anio, 12, 8),
      DateTime(anio, 12, 25),
    };
  });
}

/// Algoritmo de Meeus/Jones/Butcher para el calendario gregoriano.
DateTime domingoDePascua(int anio) {
  final a = anio % 19;
  final b = anio ~/ 100;
  final c = anio % 100;
  final d = b ~/ 4;
  final e = b % 4;
  final f = (b + 8) ~/ 25;
  final g = (b - f + 1) ~/ 3;
  final h = (19 * a + b - d - g + 15) % 30;
  final i = c ~/ 4;
  final k = c % 4;
  final l = (32 + 2 * e + 2 * i - h - k) % 7;
  final m = (a + 11 * h + 22 * l) ~/ 451;
  final mes = (h + l - 7 * m + 114) ~/ 31;
  final dia = ((h + l - 7 * m + 114) % 31) + 1;
  return DateTime(anio, mes, dia);
}
