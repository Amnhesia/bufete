import '../core/analisis/agenda.dart';
import '../core/analisis/analisis.dart';
import '../core/dias_habiles.dart';
import 'modelos.dart';
import 'repositorio.dart';

/// Lo que resulta de un cambio en el expediente: su lectura al día y lo que se
/// escribió en la agenda.
class Novedades {
  const Novedades({this.analisis, this.nuevos = const {}, this.agenda = const PlanAgenda(), this.error});

  final Analisis? analisis;

  /// Actuados que no estaban antes.
  final Set<String> nuevos;
  final PlanAgenda agenda;

  /// El cambio se guardó, pero la agenda no se pudo tocar.
  final String? error;

  /// Con lo que trajo otro cambio posterior en el mismo expediente.
  Novedades mas(Novedades n) => Novedades(
    analisis: n.analisis ?? analisis,
    nuevos: {...nuevos, ...n.nuevos},
    agenda: PlanAgenda(
      marcar: [...agenda.marcar, ...n.agenda.marcar],
      mover: [...agenda.mover, ...n.agenda.mover],
      sinParte: n.agenda.sinParte,
    ),
    error: n.error ?? error,
  );
}

CalendarioProcesal calendarioDe(Ajustes a) =>
    CalendarioProcesal(diaDelJuez: a.diaDelJuez, festivos: a.festivos.toSet());

/// Hace [cambio] en el expediente [id] y pone la agenda al día con lo que
/// traiga: los plazos y audiencias de los actuados nuevos, y las fechas que se
/// aclaran. Los [releidos] ya estaban, pero ahora se sabe qué dicen: cuentan
/// como nuevos para la agenda.
///
/// Los errores de [cambio] se propagan. Uno al leer o escribir la agenda no
/// deshace lo guardado: queda en [Novedades.error].
Future<Novedades> conAgenda(
  Repositorio repo,
  String id,
  Future<void> Function() cambio, {
  String? autorId,
  DateTime? ahora,
  Set<String> releidos = const {},
}) async {
  final hoy = ahora ?? DateTime.now();
  Future<(Expediente?, List<Actuacion>)> leer() async {
    // Future.wait y no `.wait`: este último envuelve el error y se perdería
    // el mensaje.
    final r = await Future.wait([repo.expedientes(), repo.actuaciones(id)]);
    return ((r[0] as List<Expediente>).where((e) => e.id == id).firstOrNull, r[1] as List<Actuacion>);
  }

  final (previo, actosPrevios) = await leer();
  await cambio();
  try {
    final r = await Future.wait<Object>([leer(), repo.ajustes(), repo.plazos()]);
    final (e, actos) = r[0] as (Expediente?, List<Actuacion>);
    final ajustes = r[1] as Ajustes;
    final plazos = r[2] as List<Plazo>;
    if (e == null || previo == null) return const Novedades();
    final calendario = calendarioDe(ajustes);
    final nuevos = {for (final a in actos) a.id}.difference({for (final a in actosPrevios) a.id});
    final lectura = analizar(e, actos, calendario: calendario, hoy: hoy);
    final plan = planear(
      antes: analizar(previo, actosPrevios, calendario: calendario, hoy: hoy),
      ahora: lectura,
      nuevos: {...nuevos, ...releidos},
      expedienteId: id,
      plazos: [
        for (final p in plazos)
          if (p.expedienteId == id) p,
      ],
      calendario: calendario,
      hoy: hoy,
      nuevoId: repo.nuevoId,
      responsableId: e.responsableId ?? autorId,
      avisoDias: ajustes.avisoDias,
      marcar: ajustes.agendaAuto && e.activo,
    );
    // Si una fecha no se puede guardar, las demás se marcan igual.
    final fallidos = <Plazo>{};
    String? error;
    for (final p in [...plan.mover, ...plan.marcar]) {
      try {
        await repo.guardarPlazo(p);
      } on ErrorDatos catch (e) {
        fallidos.add(p);
        error ??= e.mensaje;
      }
    }
    if (fallidos.isNotEmpty) {
      // Otra persona del estudio la marcó en el mismo momento: ya está.
      final puestas = {
        for (final p in await repo.plazos())
          if (p.expedienteId == id) ?p.clave,
      };
      if (fallidos.every((p) => puestas.contains(p.clave) && plan.marcar.contains(p))) error = null;
    }
    return Novedades(
      analisis: lectura,
      nuevos: nuevos,
      agenda: PlanAgenda(
        marcar: [...plan.marcar.where((p) => !fallidos.contains(p))],
        mover: [...plan.mover.where((p) => !fallidos.contains(p))],
        sinParte: plan.sinParte,
      ),
      error: error,
    );
  } on ErrorDatos catch (error) {
    return Novedades(error: error.mensaje);
  } catch (_) {
    return const Novedades(error: 'No se pudo poner la agenda al día.');
  }
}

/// «2 fechas marcadas en la agenda y 1 cambiada»; nulo si no cambió nada.
String? resumenAgenda(PlanAgenda p) {
  final n = p.marcar.length, m = p.mover.length;
  final marcadas = switch (n) {
    0 => null,
    1 => '1 fecha marcada en la agenda',
    _ => '$n fechas marcadas en la agenda',
  };
  final movidas = m == 0
      ? null
      : marcadas == null
      ? '$m ${m == 1 ? 'fecha cambiada' : 'fechas cambiadas'} en la agenda'
      : '$m ${m == 1 ? 'cambiada' : 'cambiadas'}';
  final partes = [?marcadas, ?movidas];
  return partes.isEmpty ? null : partes.join(' y ');
}
