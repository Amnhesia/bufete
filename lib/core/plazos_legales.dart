/// Plazos que fija la ley para los actos más habituales, por vía procesal.
///
/// Sirven para proponer el plazo al registrar una notificación: el abogado lo
/// confirma o lo corrige. Lo que fija el juez en cada resolución (subsanar,
/// absolver un traslado concreto) no está aquí, porque no lo dice la ley.
library;

import '../data/modelos.dart';
import 'dias_habiles.dart';
import 'formato.dart';

enum Computo {
  habiles('Hábiles'),
  naturales('Naturales'),
  meses('Meses');

  const Computo(this.etiqueta);
  final String etiqueta;
}

enum AreaPlazo {
  conocimiento('Civil · proceso de conocimiento'),
  abreviado('Civil · proceso abreviado'),
  sumarisimo('Civil · proceso sumarísimo'),
  ejecucion('Civil · proceso único de ejecución'),
  recursosCiviles('Civil · recursos (cualquier vía)'),
  laboral('Laboral · Ley 29497'),
  familia('Familia · proceso único de niños y adolescentes'),
  penal('Penal · Código Procesal Penal'),
  contencioso('Contencioso administrativo'),
  constitucional('Constitucional'),
  administrativo('Procedimiento administrativo'),
  tributario('Tributario');

  const AreaPlazo(this.etiqueta);
  final String etiqueta;
}

class PlazoLegal {
  const PlazoLegal(
    this.id,
    this.area,
    this.acto,
    this.cantidad,
    this.base, {
    this.computo = Computo.habiles,
    this.judicial = true,
    this.nota,
  });

  final String id;
  final AreaPlazo area;

  /// Lo que hay que hacer, en infinitivo: «Contestar la demanda».
  final String acto;
  final int cantidad;
  final Computo computo;

  /// Norma que lo fija: «art. 478.5 CPC».
  final String base;

  /// En sede judicial el 4 de agosto (Día del Juez) es inhábil; en la
  /// administración pública, no.
  final bool judicial;
  final String? nota;

  String get duracion => switch (computo) {
        Computo.meses => cantidad == 1 ? '1 mes' : '$cantidad meses',
        Computo.naturales => '$cantidad días naturales',
        Computo.habiles => '$cantidad días hábiles',
      };
}

const plazosLegales = <PlazoLegal>[
  // Código Procesal Civil (D. Leg. 768), art. 478.
  PlazoLegal('cpc-con-tachas', AreaPlazo.conocimiento, 'Interponer tachas u oposiciones', 5, 'art. 478.1 CPC'),
  PlazoLegal('cpc-con-absolver-tachas', AreaPlazo.conocimiento, 'Absolver tachas u oposiciones', 5, 'art. 478.2 CPC'),
  PlazoLegal('cpc-con-excepciones', AreaPlazo.conocimiento, 'Interponer excepciones o defensas previas', 10,
      'art. 478.3 CPC', nota: 'Se cuenta desde la notificación de la demanda o de la reconvención.'),
  PlazoLegal('cpc-con-absolver-excepciones', AreaPlazo.conocimiento, 'Absolver excepciones o defensas previas', 10,
      'art. 478.4 CPC'),
  PlazoLegal('cpc-con-contestar', AreaPlazo.conocimiento, 'Contestar la demanda y reconvenir', 30, 'art. 478.5 CPC'),
  PlazoLegal('cpc-con-reconvencion', AreaPlazo.conocimiento, 'Contestar la reconvención', 30, 'art. 478.7 CPC'),
  PlazoLegal('cpc-con-apelar', AreaPlazo.conocimiento, 'Apelar la sentencia', 10, 'arts. 373 y 478.13 CPC'),

  // Art. 491.
  PlazoLegal('cpc-abr-tachas', AreaPlazo.abreviado, 'Interponer tachas u oposiciones', 3, 'art. 491.1 CPC'),
  PlazoLegal('cpc-abr-absolver-tachas', AreaPlazo.abreviado, 'Absolver tachas u oposiciones', 3, 'art. 491.2 CPC'),
  PlazoLegal('cpc-abr-excepciones', AreaPlazo.abreviado, 'Interponer excepciones o defensas previas', 5,
      'art. 491.3 CPC'),
  PlazoLegal('cpc-abr-absolver-excepciones', AreaPlazo.abreviado, 'Absolver excepciones o defensas previas', 5,
      'art. 491.4 CPC'),
  PlazoLegal('cpc-abr-contestar', AreaPlazo.abreviado, 'Contestar la demanda y reconvenir', 10, 'art. 491.5 CPC'),
  PlazoLegal('cpc-abr-reconvencion', AreaPlazo.abreviado, 'Contestar la reconvención', 10, 'art. 491.7 CPC'),
  PlazoLegal('cpc-abr-apelar', AreaPlazo.abreviado, 'Apelar la sentencia', 5, 'arts. 373 y 491.12 CPC'),

  // Proceso sumarísimo.
  PlazoLegal('cpc-sum-contestar', AreaPlazo.sumarisimo, 'Contestar la demanda', 5, 'art. 554 CPC',
      nota: 'Las excepciones y defensas previas se proponen al contestar (art. 552 CPC).'),
  PlazoLegal('cpc-sum-apelar', AreaPlazo.sumarisimo, 'Apelar la sentencia', 3, 'art. 556 CPC'),

  // Proceso único de ejecución.
  PlazoLegal('cpc-eje-contradecir', AreaPlazo.ejecucion, 'Contradecir el mandato ejecutivo', 5, 'art. 690-D CPC'),
  PlazoLegal('cpc-eje-apelar', AreaPlazo.ejecucion, 'Apelar el auto que resuelve la contradicción', 3,
      'art. 691 CPC'),

  // Medios impugnatorios del CPC, aplicables en cualquier vía civil.
  PlazoLegal('cpc-reposicion', AreaPlazo.recursosCiviles, 'Interponer recurso de reposición', 3, 'art. 363 CPC'),
  PlazoLegal('cpc-apelar-auto', AreaPlazo.recursosCiviles, 'Apelar un auto', 3, 'arts. 376 y 377 CPC',
      nota: 'Regla general para autos dictados fuera de audiencia.'),
  PlazoLegal('cpc-queja', AreaPlazo.recursosCiviles, 'Interponer recurso de queja', 3, 'art. 403 CPC'),
  PlazoLegal('cpc-casacion', AreaPlazo.recursosCiviles, 'Interponer recurso de casación', 10, 'art. 387 CPC'),

  // Nueva Ley Procesal del Trabajo.
  PlazoLegal('nlpt-abr-contestar', AreaPlazo.laboral, 'Contestar la demanda en el proceso abreviado laboral', 10,
      'art. 49 Ley 29497',
      nota: 'En el proceso ordinario laboral se contesta en la audiencia de conciliación.'),
  PlazoLegal('nlpt-apelar', AreaPlazo.laboral, 'Apelar la sentencia', 5, 'art. 32 Ley 29497'),
  PlazoLegal('nlpt-casacion', AreaPlazo.laboral, 'Interponer recurso de casación', 10, 'art. 35 Ley 29497'),

  // Código de los Niños y Adolescentes.
  PlazoLegal('cna-contestar', AreaPlazo.familia, 'Contestar la demanda (alimentos, tenencia, visitas…)', 5,
      'Código de los Niños y Adolescentes, proceso único'),

  // Código Procesal Penal (D. Leg. 957).
  PlazoLegal('ncpp-reposicion', AreaPlazo.penal, 'Interponer recurso de reposición', 2, 'art. 414.1.d NCPP'),
  PlazoLegal('ncpp-apelar-auto', AreaPlazo.penal, 'Apelar un auto', 3, 'art. 414.1.c NCPP'),
  PlazoLegal('ncpp-queja', AreaPlazo.penal, 'Interponer recurso de queja', 3, 'art. 414.1.c NCPP'),
  PlazoLegal('ncpp-apelar-sentencia', AreaPlazo.penal, 'Apelar la sentencia', 5, 'art. 414.1.b NCPP',
      nota: 'En el proceso inmediato el plazo es menor: revisa la resolución.'),
  PlazoLegal('ncpp-casacion', AreaPlazo.penal, 'Interponer recurso de casación', 10, 'art. 414.1.a NCPP'),
  PlazoLegal('ncpp-acusacion', AreaPlazo.penal, 'Absolver el traslado de la acusación', 10, 'art. 350.1 NCPP'),

  // TUO de la Ley 27584 (D.S. 011-2019-JUS).
  PlazoLegal('pca-demanda', AreaPlazo.contencioso, 'Interponer la demanda contencioso administrativa', 3,
      'TUO de la Ley 27584', computo: Computo.meses,
      nota: 'Desde que se notificó o se conoció la actuación impugnada. Si vence en día inhábil, '
          'pasa al siguiente hábil (art. 183 del Código Civil).'),
  PlazoLegal('pca-excepciones', AreaPlazo.contencioso, 'Interponer excepciones o defensas (procedimiento especial)',
      5, 'TUO de la Ley 27584, procedimiento especial'),
  PlazoLegal('pca-contestar', AreaPlazo.contencioso, 'Contestar la demanda (procedimiento especial)', 10,
      'TUO de la Ley 27584, procedimiento especial'),
  PlazoLegal('pca-apelar', AreaPlazo.contencioso, 'Apelar la sentencia (procedimiento especial)', 5,
      'TUO de la Ley 27584, procedimiento especial'),

  // Nuevo Código Procesal Constitucional (Ley 31307).
  PlazoLegal('ncpc-amparo', AreaPlazo.constitucional, 'Interponer demanda de amparo', 60, 'art. 45 Ley 31307',
      nota: 'Desde que se conoció la afectación y se pudo interponer la demanda.'),
  PlazoLegal('ncpc-amparo-judicial', AreaPlazo.constitucional, 'Interponer amparo contra resolución judicial firme',
      30, 'art. 45 Ley 31307'),
  PlazoLegal('ncpc-rac', AreaPlazo.constitucional, 'Interponer recurso de agravio constitucional', 10,
      'art. 24 Ley 31307'),

  // TUO de la Ley 27444 (D.S. 004-2019-JUS).
  PlazoLegal('lpag-recurso', AreaPlazo.administrativo, 'Interponer reconsideración o apelación administrativa', 15,
      'art. 218.2 TUO Ley 27444', judicial: false, nota: 'Plazo perentorio.'),

  // Código Tributario.
  PlazoLegal('ct-reclamacion', AreaPlazo.tributario, 'Interponer reclamación', 20, 'art. 137 Código Tributario',
      judicial: false,
      nota: 'Contra resoluciones de determinación y de multa. Otros actos pueden tener plazos distintos.'),
  PlazoLegal('ct-apelacion', AreaPlazo.tributario, 'Apelar ante el Tribunal Fiscal', 15,
      'art. 146 Código Tributario', judicial: false),
];

PlazoLegal? plazoLegal(String? id) => plazosLegales.where((p) => p.id == id).firstOrNull;

String _sinTildes(String s) {
  const de = 'áéíóúüÁÉÍÓÚÜ';
  const a = 'aeiouuAEIOUU';
  final b = StringBuffer();
  for (final c in s.split('')) {
    final i = de.indexOf(c);
    b.write(i < 0 ? c : a[i]);
  }
  return b.toString().toLowerCase();
}

/// Áreas que corresponden al expediente, de la más a la menos probable.
/// Sin expediente o sin pistas (notarial, conciliación), una lista vacía y el
/// formulario ofrece todas.
List<AreaPlazo> areasSugeridas(Expediente? e) {
  if (e == null) return const [];
  final proceso = _sinTildes(e.procedimiento ?? '');
  final materia = _sinTildes(e.materia);
  final todo = '$proceso $materia ${_sinTildes(e.organo ?? '')}';
  final r = <AreaPlazo>[];
  void si(bool condicion, AreaPlazo a) {
    if (condicion && !r.contains(a)) r.add(a);
  }

  final laboral = materia == 'laboral' || proceso.contains('laboral');
  si(laboral, AreaPlazo.laboral);
  si(materia == 'penal', AreaPlazo.penal);
  si(materia.contains('contencioso'), AreaPlazo.contencioso);
  si(materia == 'constitucional' || proceso.contains('amparo') || proceso.contains('habeas'),
      AreaPlazo.constitucional);
  si(materia == 'administrativo', AreaPlazo.administrativo);
  si(todo.contains('tributari') || todo.contains('sunat') || todo.contains('tribunal fiscal'),
      AreaPlazo.tributario);

  final viasCiviles = !laboral &&
      (proceso.contains('conocimiento') ||
          proceso.contains('abreviado') ||
          proceso.contains('sumarisimo') ||
          proceso.contains('ejecuci') ||
          proceso.contains('ejecutiv'));
  si(materia == 'familia' && !viasCiviles, AreaPlazo.familia);
  if (!laboral) {
    si(proceso.contains('conocimiento'), AreaPlazo.conocimiento);
    si(proceso.contains('abreviado'), AreaPlazo.abreviado);
    si(proceso.contains('sumarisimo'), AreaPlazo.sumarisimo);
    si(proceso.contains('ejecuci') || proceso.contains('ejecutiv'), AreaPlazo.ejecucion);
  }

  // Materia civil sin vía indicada: las cuatro del CPC.
  final civil = materia == 'civil' || materia == 'comercial';
  if (civil && !viasCiviles) {
    for (final a in [AreaPlazo.conocimiento, AreaPlazo.abreviado, AreaPlazo.sumarisimo, AreaPlazo.ejecucion]) {
      si(true, a);
    }
  }
  // Los recursos del CPC rigen en las vías civiles y, de forma supletoria, en
  // familia y en el contencioso administrativo.
  si(civil || viasCiviles || materia == 'familia' || materia.contains('contencioso'), AreaPlazo.recursosCiviles);
  return r;
}

/// Resultado del cómputo: cuándo surtió efecto la notificación y el último día.
typedef Computado = ({DateTime efecto, DateTime vencimiento});

/// Calcula el último día de un plazo.
///
/// - [desde]: fecha de la notificación (o de ingreso a la casilla).
/// - [casilla]: notificación por casilla electrónica (SINOE). Surte efecto el
///   segundo día hábil siguiente a su ingreso y el plazo corre desde el día
///   siguiente (art. 155-C del TUO de la Ley Orgánica del Poder Judicial).
/// - [judicial]: si es falso, el 4 de agosto no se trata como inhábil.
Computado computarPlazo(
  CalendarioProcesal calendario,
  DateTime desde,
  int cantidad,
  Computo computo, {
  bool casilla = false,
  bool judicial = true,
}) {
  final cal = judicial ? calendario : calendario.sinDiaDelJuez();
  final efecto = casilla ? cal.vencimiento(desde, 2) : soloDia(desde);
  final vence = switch (computo) {
    Computo.habiles => cal.vencimiento(efecto, cantidad),
    Computo.naturales => cal.vencimiento(efecto, cantidad, habiles: false),
    Computo.meses => cal.vencimientoMeses(efecto, cantidad),
  };
  return (efecto: efecto, vencimiento: vence);
}
