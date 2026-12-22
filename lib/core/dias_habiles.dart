import 'formato.dart';

/// Cómputo de plazos procesales en días hábiles.
///
/// Por defecto aplica el calendario peruano: sábados, domingos y feriados
/// nacionales son inhábiles y el plazo corre desde el día siguiente a la
/// notificación. Los días no laborables que decrete el Gobierno o la Corte
/// Superior se añaden desde Ajustes.
class CalendarioProcesal {
  const CalendarioProcesal({this.diaDelJuez = true, this.festivos = const {}});

  /// 4 de agosto, no laborable en el Poder Judicial.
  final bool diaDelJuez;

  /// Feriados regionales y días no laborables adicionales.
  final Set<DateTime> festivos;

  bool esHabil(DateTime dia) {
    final d = soloDia(dia);
    if (d.weekday == DateTime.saturday || d.weekday == DateTime.sunday) return false;
    if (diaDelJuez && d.month == DateTime.august && d.day == 4) return false;
    if (feriadosNacionales(d.year).contains(d)) return false;
    return !festivos.contains(d);
  }

  DateTime siguienteHabil(DateTime dia) {
    var d = soloDia(dia);
    while (!esHabil(d)) {
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return d;
  }

  /// Último día del plazo.
  ///
  /// Con [habiles] se cuentan solo días hábiles. Si no, se cuentan días
  /// calendario y, si el último cae en inhábil, se traslada al siguiente hábil.
  DateTime vencimiento(DateTime notificacion, int dias, {bool habiles = true}) {
    assert(dias > 0);
    var d = soloDia(notificacion);
    if (!habiles) return siguienteHabil(DateTime(d.year, d.month, d.day + dias));
    var restantes = dias;
    while (restantes > 0) {
      d = DateTime(d.year, d.month, d.day + 1);
      if (esHabil(d)) restantes--;
    }
    return d;
  }

  /// Plazo por meses (art. 183 del Código Civil): vence el día del mes final
  /// que corresponde al inicial, o el último del mes si ese no existe. Si cae
  /// en inhábil, pasa al siguiente hábil.
  DateTime vencimientoMeses(DateTime desde, int meses) {
    assert(meses > 0);
    final d = soloDia(desde);
    final ultimo = DateTime(d.year, d.month + meses + 1, 0).day;
    final dia = d.day > ultimo ? ultimo : d.day;
    return siguienteHabil(DateTime(d.year, d.month + meses, dia));
  }

  /// El mismo calendario para la administración pública, donde el Día del
  /// Juez no es inhábil.
  CalendarioProcesal sinDiaDelJuez() =>
      diaDelJuez ? CalendarioProcesal(diaDelJuez: false, festivos: festivos) : this;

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

final _cache = <int, Set<DateTime>>{};

/// Feriados nacionales del Perú, incluidos Jueves y Viernes Santo.
Set<DateTime> feriadosNacionales(int anio) {
  return _cache.putIfAbsent(anio, () {
    final pascua = domingoDePascua(anio);
    return {
      DateTime(anio, 1, 1), // Año Nuevo
      DateTime(pascua.year, pascua.month, pascua.day - 3), // Jueves Santo
      DateTime(pascua.year, pascua.month, pascua.day - 2), // Viernes Santo
      DateTime(anio, 5, 1), // Día del Trabajo
      DateTime(anio, 6, 7), // Batalla de Arica y Día de la Bandera
      DateTime(anio, 6, 29), // San Pedro y San Pablo
      DateTime(anio, 7, 23), // Día de la Fuerza Aérea del Perú
      DateTime(anio, 7, 28), // Fiestas Patrias
      DateTime(anio, 7, 29),
      DateTime(anio, 8, 6), // Batalla de Junín
      DateTime(anio, 8, 30), // Santa Rosa de Lima
      DateTime(anio, 10, 8), // Combate de Angamos
      DateTime(anio, 11, 1), // Todos los Santos
      DateTime(anio, 12, 8), // Inmaculada Concepción
      DateTime(anio, 12, 9), // Batalla de Ayacucho
      DateTime(anio, 12, 25), // Navidad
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
