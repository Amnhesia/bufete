import '../core/cej.dart';
import '../core/formato.dart';
import 'modelos.dart';

/// Días desde la última revisión en el CEJ (null si nunca se revisó).
int? diasSinRevisarCej(Expediente e, [DateTime? hoy]) {
  final r = e.cejRevisado;
  if (r == null) return null;
  return soloDia(hoy ?? DateTime.now()).difference(soloDia(r.toLocal())).inDays;
}

/// Cuándo se revisó: «hoy», «ayer», «hace 9 días» o «nunca».
String revisionCej(Expediente e, [DateTime? hoy]) => switch (diasSinRevisarCej(e, hoy)) {
  null => 'nunca',
  0 => 'hoy',
  1 => 'ayer',
  final d => 'hace $d días',
};

/// Expediente judicial en curso que toca revisar en el CEJ.
bool tocaRevisarCej(Expediente e, int cada, [DateTime? hoy]) {
  if (cada <= 0 || !e.activo || NumeroCej.leer(e.autos) == null) return false;
  final dias = diasSinRevisarCej(e, hoy);
  return dias == null || dias >= cada;
}

/// Día en que vuelve a tocar revisarlo (null si nunca se revisó o los avisos
/// están desactivados).
DateTime? proximaRevisionCej(Expediente e, int cada) {
  final r = e.cejRevisado?.toLocal();
  if (r == null || cada <= 0) return null;
  return DateTime(r.year, r.month, r.day + cada);
}

final _organoJudicial = RegExp(r'juzgado|\bsala\b|corte (superior|suprema)', caseSensitive: false);

/// En curso ante un juzgado o una sala, pero sin un número que el CEJ
/// reconozca: falta o está mal escrito.
bool faltaNumeroCej(Expediente e) =>
    e.activo && NumeroCej.leer(e.autos) == null && _organoJudicial.hasMatch(e.organo ?? '');

typedef SeguimientoCej = ({List<Expediente> pendientes, List<Expediente> alDia, List<Expediente> sinNumero});

/// Reparte los expedientes en curso para el seguimiento del CEJ. Con los
/// avisos desactivados (`cada` = 0) todos los que tienen número van a [alDia].
/// Primero lo que lleva más tiempo sin mirarse, y lo nunca revisado antes que
/// nada; a igualdad, por referencia.
SeguimientoCej repartirCej(Iterable<Expediente> expedientes, int cada, [DateTime? hoy]) {
  final pendientes = <Expediente>[];
  final alDia = <Expediente>[];
  final sinNumero = <Expediente>[];
  for (final e in expedientes) {
    if (!e.activo) continue;
    if (NumeroCej.leer(e.autos) == null) {
      if (faltaNumeroCej(e)) sinNumero.add(e);
    } else if (tocaRevisarCej(e, cada, hoy)) {
      pendientes.add(e);
    } else {
      alDia.add(e);
    }
  }
  int antiguedad(Expediente e) => diasSinRevisarCej(e, hoy) ?? 1 << 30;
  int orden(Expediente a, Expediente b) {
    final c = antiguedad(b).compareTo(antiguedad(a));
    return c != 0 ? c : a.referencia.compareTo(b.referencia);
  }

  pendientes.sort(orden);
  alDia.sort(orden);
  sinNumero.sort((a, b) => a.referencia.compareTo(b.referencia));
  return (pendientes: pendientes, alDia: alDia, sinNumero: sinNumero);
}
