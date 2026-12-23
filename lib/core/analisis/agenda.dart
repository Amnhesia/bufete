import '../../data/modelos.dart';
import '../dias_habiles.dart';
import '../formato.dart' as fmt;
import 'analisis.dart';
import 'lenguaje.dart';

/// Antigüedad a partir de la cual ya no se insiste en confirmar una
/// notificación: o se atendió, o el proceso siguió.
const _diasRecientes = 30;

const _confirmar = 'Confirma cuándo se notificó: ';

/// Lo que hay en la agenda para un deber.
class EnAgenda {
  const EnAgenda(this.plazo, {required this.propio});

  final Plazo plazo;

  /// Salió de este mismo deber. Si no, es algo que alguien anotó a mano y
  /// que parece lo mismo.
  final bool propio;

  /// Días que la agenda va por detrás de lo que da la lectura; negativo, si
  /// se adelanta.
  int desfase(Deber d) => d.vence == null ? 0 : _dias(d.vence!, plazo.fecha);
}

/// Lo que hay que escribir en la agenda.
class PlanAgenda {
  const PlanAgenda({this.marcar = const [], this.mover = const [], this.sinParte = 0});

  final List<Plazo> marcar;

  /// Ya estaban, con otra fecha.
  final List<Plazo> mover;

  /// Plazos que no se marcan porque no se sabe de qué lado está el cliente.
  final int sinParte;

  bool get vacio => marcar.isEmpty && mover.isEmpty;
}

int _dias(DateTime desde, DateTime hasta) => DateTime.utc(
  hasta.year,
  hasta.month,
  hasta.day,
).difference(DateTime.utc(desde.year, desde.month, desde.day)).inDays;

/// Texto del recordatorio: por qué toca, qué plazo es y qué hay que mirar.
String descripcionDe(Deber d) => [
  d.motivo,
  if (d.plazo != null || d.base != null)
    [
      if (d.plazo != null) 'Plazo: ${d.plazo}',
      if (d.base != null) d.plazo == null ? 'Base: ${d.base}' : '(${d.base})',
    ].join(' '),
  if (d.porConfirmar) 'Contado desde la fecha de la resolución: confirma cuándo se notificó.',
  ...d.notas,
].join('\n');

/// El recordatorio de [d]. Sin fecha propia, se pone para el siguiente día
/// hábil.
Plazo plazoDe(
  Deber d, {
  required String id,
  required String expedienteId,
  required CalendarioProcesal calendario,
  required DateTime hoy,
  String? responsableId,
  int avisoDias = 3,
}) {
  final verificar = d.estado == EstadoDeber.porVerificar;
  final sinFecha = d.vence == null || verificar;
  final dia = verificar ? hoy : d.vence ?? calendario.siguienteHabil(DateTime(hoy.year, hoy.month, hoy.day + 1));
  return Plazo(
    id: id,
    titulo: verificar ? '$_confirmar${_enMinuscula(d.titulo)}' : d.titulo,
    fecha: d.conHora && !sinFecha ? dia : fmt.soloDia(dia),
    tipo: sinFecha && !d.audiencia ? TipoPlazo.tarea : d.tipo,
    expedienteId: expedienteId,
    responsableId: responsableId,
    todoElDia: !d.conHora || sinFecha,
    lugar: d.lugar,
    descripcion: descripcionDe(d),
    avisoDias: avisoDias,
    clave: d.clave,
  );
}

String _enMinuscula(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

// Palabras que dicen de qué trata un plazo, escritas de cualquier manera.
final _temas = [
  for (final p in const [
    'CONTEST',
    'APEL',
    'SUBSAN',
    r'ABSOLV|ABSUEL',
    'EXCEPC',
    'CASACI',
    'QUEJA',
    'RECONSIDER',
    'REPOSICI',
    'CONTRADIC',
    'ALEGATO',
    'TACHA',
    'LIQUIDACI',
    'NULIDAD',
    'PERIC',
    'OPOSICI|OPONER',
    'ACUSACI',
    r'\bPAG(O|AR)\b',
    'RECONVEN',
    'IMPULS',
  ])
    RegExp(p),
];

Set<int> _temasDe(String titulo) {
  final n = normalizar(titulo);
  return {
    for (final (i, t) in _temas.indexed)
      if (t.hasMatch(n)) i,
  };
}

/// Lo que la agenda tiene ya para [d], o nulo.
///
/// Sin la clave del deber solo se da por bueno lo que es claramente lo mismo:
/// una audiencia el mismo día, o un plazo sobre el mismo asunto y en fecha
/// cercana que anotó alguien a mano.
EnAgenda? enAgenda(Deber d, Iterable<Plazo> plazos) {
  for (final p in plazos) {
    if (p.clave == d.clave) return EnAgenda(p, propio: true);
  }
  final v = d.vence;
  if (v == null) return null;
  Plazo? mejor;
  for (final p in plazos) {
    final lejos = _dias(v, p.fecha).abs();
    final bool igual;
    if (d.audiencia) {
      igual = p.tipo == TipoPlazo.audiencia && lejos == 0;
    } else if (p.clave != null) {
      // El mismo deber leído en dos actuados (la cédula y su nota).
      igual = lejos == 0 && p.titulo == d.titulo;
    } else {
      igual =
          p.tipo != TipoPlazo.audiencia &&
          lejos <= 12 &&
          _temasDe(p.titulo).intersection(_temasDe(d.titulo)).isNotEmpty;
    }
    if (igual && (mejor == null || lejos < _dias(v, mejor.fecha).abs())) mejor = p;
  }
  return mejor == null ? null : EnAgenda(mejor, propio: false);
}

/// Se marca sin preguntar lo que obliga o hace perder un derecho. Lo
/// facultativo se propone en el expediente, con un botón.
bool _seMarca(Deber d, DateTime hoy) => switch (d.estado) {
  EstadoDeber.pendiente => !d.opcional,
  EstadoDeber.porVerificar => !d.opcional && _dias(d.acto.fecha, hoy) <= _diasRecientes,
  _ => false,
};

/// Qué escribir en la agenda después de un cambio en el expediente.
///
/// - Se marcan los deberes que trae el cambio: los de los actuados [nuevos] y
///   los que [antes] no se sabía si eran del cliente.
/// - Se mueven los que ya estaban y han cambiado de fecha: una audiencia
///   reprogramada, o un plazo cuya notificación se confirmó. Si alguien puso
///   otra fecha a mano, se respeta.
/// - No se vuelve a marcar lo que se borró de la agenda, porque sus actuados
///   ya no son nuevos.
PlanAgenda planear({
  required Analisis antes,
  required Analisis ahora,
  required Set<String> nuevos,
  required String expedienteId,
  required List<Plazo> plazos,
  required CalendarioProcesal calendario,
  required DateTime hoy,
  required String Function() nuevoId,
  String? responsableId,
  int avisoDias = 3,
  bool marcar = true,
}) {
  final nuevosPlazos = <Plazo>[], movidos = <Plazo>[];
  var sinParte = 0;
  Plazo hacer(Deber d, {Plazo? sobre}) => plazoDe(
    d,
    id: sobre?.id ?? nuevoId(),
    expedienteId: expedienteId,
    calendario: calendario,
    hoy: hoy,
    responsableId: sobre?.responsableId ?? responsableId,
    avisoDias: sobre?.avisoDias ?? avisoDias,
  );

  for (final d in ahora.pendientes) {
    final previo = antes.deber(d.clave);
    // La que se reprograma ocupa el sitio de la anterior.
    final anterior = d.reemplaza == null
        ? null
        : plazos.where((p) => p.clave == d.reemplaza && !p.completado).firstOrNull;
    if (anterior != null && !plazos.any((p) => p.clave == d.clave)) {
      final nota =
          'Antes: ${anterior.todoElDia ? fmt.fecha(anterior.fecha) : '${fmt.fecha(anterior.fecha)}, ${fmt.hora(anterior.fecha)}'}.';
      final nuevo = hacer(d, sobre: anterior);
      movidos.add(nuevo.copyWith(descripcion: '$nota\n${nuevo.descripcion}', avisarCliente: anterior.avisarCliente));
      continue;
    }

    final ya = enAgenda(d, [...plazos, ...nuevosPlazos]);
    if (ya != null) {
      final p = ya.plazo;
      if (!ya.propio || p.completado || d.vence == null || d.estado != EstadoDeber.pendiente) continue;
      final deAntes = previo?.vence;
      final sinTocar = p.titulo.startsWith(_confirmar) || deAntes != null && fmt.mismoDia(p.fecha, deAntes);
      final otra = !fmt.mismoDia(p.fecha, d.vence!) || d.conHora && p.fecha != d.vence;
      if (sinTocar && otra) movidos.add(hacer(d, sobre: p).copyWith(avisarCliente: p.avisarCliente));
      continue;
    }

    final aclarado = previo != null && previo.propio == null && d.propio == true;
    if (!nuevos.contains(d.acto.id) && !aclarado) continue;
    if (!_seMarca(d, hoy)) continue;
    if (d.propio == null && d.para != null && d.para != Destino.ambas) {
      sinParte++;
      continue;
    }
    if (marcar) nuevosPlazos.add(hacer(d));
  }
  return PlanAgenda(marcar: nuevosPlazos, mover: movidos, sinParte: sinParte);
}

/// Un recordatorio que salió de la lectura y ya no hace falta.
class Sobrante {
  const Sobrante(this.plazo, this.motivo);

  final Plazo plazo;
  final String motivo;
}

/// Recordatorios abiertos que el proceso dejó atrás. Se proponen, no se
/// quitan solos: quien lleva el caso puede saber algo que la sumilla no dice.
List<Sobrante> sobrantes(Analisis a, Iterable<Plazo> plazos) => [
  for (final p in plazos)
    if (!p.completado && (p.clave?.startsWith('an:') ?? false))
      if (_sobra(a, a.deber(p.clave!)) case final motivo?) Sobrante(p, motivo),
];

String? _sobra(Analisis a, Deber? d) {
  if (d == null) return 'Ya no sale de los actuados.';
  if (d.propio == false) return 'Le corresponde a la otra parte.';
  // Cambió de fecha y ya hay otra que ocupa su lugar.
  if (d.estado == EstadoDeber.cumplido || d.estado == EstadoDeber.superado) return d.cierre ?? 'El proceso siguió.';
  return null;
}
