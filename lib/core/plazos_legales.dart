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
    this.traslada = true,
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

  /// Si vence en día inhábil, pasa al siguiente hábil. No ocurre con las
  /// medidas que afectan la libertad personal (art. 143 NCPP).
  final bool traslada;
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
  PlazoLegal('cpc-con-hechos-nuevos', AreaPlazo.conocimiento,
      'Ofrecer pruebas sobre los hechos nuevos de la contestación', 10, 'arts. 440 y 478.6 CPC'),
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
  PlazoLegal('cpc-abr-hechos-nuevos', AreaPlazo.abreviado,
      'Ofrecer pruebas sobre los hechos nuevos de la contestación', 5, 'arts. 440 y 491.6 CPC'),
  PlazoLegal('cpc-abr-reconvencion', AreaPlazo.abreviado, 'Contestar la reconvención', 10, 'art. 491.7 CPC'),
  PlazoLegal('cpc-abr-apelar', AreaPlazo.abreviado, 'Apelar la sentencia', 5, 'arts. 373 y 491.12 CPC'),

  // Proceso sumarísimo.
  PlazoLegal('cpc-sum-subsanar', AreaPlazo.sumarisimo, 'Subsanar la demanda', 3, 'art. 551 CPC'),
  PlazoLegal('cpc-sum-contestar', AreaPlazo.sumarisimo, 'Contestar la demanda', 5, 'art. 554 CPC',
      nota: 'Las excepciones y defensas previas se proponen al contestar (art. 552 CPC).'),
  PlazoLegal('cpc-sum-apelar', AreaPlazo.sumarisimo, 'Apelar la sentencia', 3, 'art. 556 CPC'),

  // Proceso único de ejecución.
  PlazoLegal('cpc-eje-contradecir', AreaPlazo.ejecucion, 'Contradecir el mandato ejecutivo', 5, 'art. 690-D CPC'),
  PlazoLegal('cpc-eje-contradecir-judicial', AreaPlazo.ejecucion,
      'Contradecir el mandato de ejecución (título judicial)', 3, 'art. 690-D CPC',
      nota: 'Solo por haber cumplido lo ordenado o por extinción de la obligación, con prueba instrumental.'),
  PlazoLegal('cpc-eje-absolver', AreaPlazo.ejecucion, 'Absolver la contradicción', 3, 'art. 690-E CPC'),
  PlazoLegal('cpc-eje-apelar', AreaPlazo.ejecucion, 'Apelar el auto que resuelve la contradicción', 3,
      'art. 691 CPC'),
  PlazoLegal('cpc-eje-tasacion', AreaPlazo.ejecucion, 'Observar la tasación', 3, 'art. 730 CPC'),
  PlazoLegal('cpc-eje-nulidad-remate', AreaPlazo.ejecucion, 'Pedir la nulidad del remate', 3, 'art. 743 CPC',
      nota: 'Se cuenta desde el día del remate y solo procede por defectos de forma.'),
  PlazoLegal('cpc-eje-adjudicacion', AreaPlazo.ejecucion,
      'Pedir la adjudicación directa si la tercera convocatoria queda desierta', 10, 'art. 742 CPC'),
  PlazoLegal('cpc-eje-liquidacion', AreaPlazo.ejecucion, 'Observar la liquidación', 3, 'art. 746 CPC'),

  // Medios impugnatorios del CPC, aplicables en cualquier vía civil.
  PlazoLegal('cpc-reposicion', AreaPlazo.recursosCiviles, 'Interponer recurso de reposición', 3, 'art. 363 CPC'),
  PlazoLegal('cpc-apelar-auto', AreaPlazo.recursosCiviles, 'Apelar un auto', 3, 'arts. 376 y 377 CPC',
      nota: 'Regla general para autos dictados fuera de audiencia.'),
  PlazoLegal('cpc-queja', AreaPlazo.recursosCiviles, 'Interponer recurso de queja', 3, 'art. 403 CPC'),
  PlazoLegal('cpc-casacion', AreaPlazo.recursosCiviles, 'Interponer recurso de casación', 10, 'art. 391 CPC'),
  PlazoLegal('cpc-absolver-apelacion', AreaPlazo.recursosCiviles, 'Absolver el traslado de la apelación', 10,
      'art. 373 CPC', nota: 'En conocimiento y abreviado. En los demás procesos no hay este traslado.'),
  PlazoLegal('cpc-adhesion', AreaPlazo.recursosCiviles, 'Adherirse a la apelación sin efecto suspensivo', 3,
      'art. 377 CPC'),
  PlazoLegal('cpc-nulidad', AreaPlazo.recursosCiviles, 'Absolver el pedido de nulidad', 3, 'art. 176 CPC'),
  PlazoLegal('cpc-puntos', AreaPlazo.recursosCiviles, 'Proponer los puntos controvertidos', 3, 'art. 468 CPC'),
  PlazoLegal('cpc-alegatos', AreaPlazo.recursosCiviles, 'Presentar alegatos', 5, 'art. 212 CPC',
      nota: 'Desde que concluye la audiencia de pruebas, en conocimiento y abreviado.'),
  PlazoLegal('cpc-pericia', AreaPlazo.recursosCiviles, 'Fundamentar las observaciones a la pericia', 3,
      'art. 266 CPC', nota: 'Desde la audiencia de pruebas.'),
  PlazoLegal('cpc-informe-oral', AreaPlazo.recursosCiviles, 'Pedir informe oral para la vista de la causa', 3,
      'art. 375 CPC'),
  PlazoLegal('cpc-oposicion-cautelar', AreaPlazo.recursosCiviles, 'Oponerse a la medida cautelar', 5,
      'art. 637 CPC', nota: 'Desde que se conoce la resolución cautelar. No suspende su ejecución.'),
  PlazoLegal('cpc-demanda-cautelar', AreaPlazo.recursosCiviles,
      'Presentar la demanda tras una medida cautelar fuera de proceso', 10, 'art. 636 CPC',
      nota: 'Desde que se ejecutó la medida. Si hace falta conciliar antes, el procedimiento se inicia dentro '
          'de los cinco días hábiles.'),
  PlazoLegal('cpc-nc-contradecir', AreaPlazo.recursosCiviles, 'Contradecir la solicitud (proceso no contencioso)', 5,
      'art. 753 CPC'),
  PlazoLegal('cpc-costas', AreaPlazo.recursosCiviles, 'Observar la liquidación de costas', 3, 'art. 417 CPC'),
  PlazoLegal('cpc-desistimiento', AreaPlazo.recursosCiviles, 'Pronunciarse sobre el desistimiento', 3,
      'art. 343 CPC'),

  // Nueva Ley Procesal del Trabajo.
  PlazoLegal('nlpt-subsanar', AreaPlazo.laboral, 'Subsanar la demanda', 5, 'art. 17 Ley 29497'),
  PlazoLegal('nlpt-apelar-improcedencia', AreaPlazo.laboral, 'Apelar la improcedencia de la demanda', 5,
      'art. 17 Ley 29497'),
  PlazoLegal('nlpt-abr-contestar', AreaPlazo.laboral, 'Contestar la demanda en el proceso abreviado laboral', 10,
      'art. 48 Ley 29497',
      nota: 'En el proceso ordinario laboral se contesta en la audiencia de conciliación.'),
  PlazoLegal('nlpt-apelar', AreaPlazo.laboral, 'Apelar la sentencia', 5, 'art. 32 Ley 29497',
      nota: 'Desde el día siguiente de la audiencia en que se dictó o de la fecha señalada para notificarla.'),
  PlazoLegal('nlpt-apelar-auto', AreaPlazo.laboral, 'Apelar un auto', 3, 'arts. 376 y 377 CPC (supletorio)'),
  PlazoLegal('nlpt-liquidacion', AreaPlazo.laboral, 'Observar la liquidación', 5, 'art. 63 Ley 29497'),
  PlazoLegal('nlpt-casacion', AreaPlazo.laboral, 'Interponer recurso de casación', 10, 'art. 35 Ley 29497'),

  // Código de los Niños y Adolescentes.
  PlazoLegal('cna-contestar', AreaPlazo.familia, 'Contestar la demanda (alimentos, tenencia, visitas…)', 5,
      'art. 168 Código de los Niños y Adolescentes',
      nota: 'Las excepciones, tachas y defensas previas se plantean en la audiencia única (art. 171).'),
  PlazoLegal('cna-apelar', AreaPlazo.familia, 'Apelar la sentencia o el auto que rechaza la demanda', 3,
      'art. 178 Código de los Niños y Adolescentes'),
  PlazoLegal('fam-devengados', AreaPlazo.familia, 'Observar la liquidación de pensiones devengadas', 3,
      'art. 568 CPC'),
  PlazoLegal('fam-proteccion', AreaPlazo.familia, 'Apelar las medidas de protección', 3,
      'art. 22 TUO Ley 30364', nota: 'También puede apelarse en la misma audiencia.'),
  PlazoLegal('fam-filiacion-oposicion', AreaPlazo.familia, 'Oponerse a la declaración de paternidad', 10,
      'art. 1 Ley 28457'),
  PlazoLegal('fam-filiacion-apelar', AreaPlazo.familia, 'Apelar la declaración judicial de filiación', 3,
      'art. 5 Ley 28457'),

  // Código Procesal Penal (D. Leg. 957).
  PlazoLegal('ncpp-reposicion', AreaPlazo.penal, 'Interponer recurso de reposición', 2, 'art. 414.1.d NCPP'),
  PlazoLegal('ncpp-apelar-auto', AreaPlazo.penal, 'Apelar un auto', 3, 'art. 414.1.c NCPP'),
  PlazoLegal('ncpp-queja', AreaPlazo.penal, 'Interponer recurso de queja', 3, 'art. 414.1.c NCPP'),
  PlazoLegal('ncpp-apelar-sentencia', AreaPlazo.penal, 'Apelar la sentencia', 5, 'art. 414.1.b NCPP',
      nota: 'En el proceso inmediato son tres días (art. 414.1.c).'),
  PlazoLegal('ncpp-apelar-inmediato', AreaPlazo.penal, 'Apelar la sentencia del proceso inmediato', 3,
      'art. 414.1.c NCPP'),
  PlazoLegal('ncpp-prision', AreaPlazo.penal, 'Apelar el auto de prisión preventiva', 3,
      'arts. 143 y 278 NCPP', computo: Computo.naturales, traslada: false,
      nota: 'Por afectar la libertad, se cuentan también los días inhábiles.'),
  PlazoLegal('ncpp-casacion', AreaPlazo.penal, 'Interponer recurso de casación', 10, 'art. 414.1.a NCPP'),
  PlazoLegal('ncpp-acusacion', AreaPlazo.penal, 'Absolver el traslado de la acusación', 10, 'art. 350.1 NCPP'),
  PlazoLegal('ncpp-sobreseimiento', AreaPlazo.penal, 'Oponerse al sobreseimiento', 10, 'art. 345 NCPP'),
  PlazoLegal('ncpp-elevacion', AreaPlazo.penal, 'Pedir la elevación de actuados al fiscal superior', 5,
      'art. 334.5 NCPP', nota: 'Contra la disposición que archiva o reserva la investigación.'),
  PlazoLegal('ncpp-absolver-apelacion', AreaPlazo.penal, 'Absolver el traslado de la apelación', 5,
      'arts. 420 y 421 NCPP'),
  PlazoLegal('ncpp-actor-civil', AreaPlazo.penal, 'Oponerse a la constitución en actor civil', 3,
      'art. 102.2 NCPP'),
  PlazoLegal('ncpp-investigacion', AreaPlazo.penal, 'Fin del plazo de la investigación preparatoria', 120,
      'art. 342.1 NCPP', computo: Computo.naturales,
      nota: 'Prorrogable una vez por 60 días. En investigaciones complejas son 8 meses.'),

  // TUO de la Ley 27584 (D.S. 011-2019-JUS).
  PlazoLegal('pca-demanda', AreaPlazo.contencioso, 'Interponer la demanda contencioso administrativa', 3,
      'art. 18 TUO de la Ley 27584', computo: Computo.meses,
      nota: 'Desde que se notificó o se conoció la actuación impugnada. Si vence en día inhábil, '
          'pasa al siguiente hábil (art. 183 del Código Civil).'),
  PlazoLegal('pca-excepciones', AreaPlazo.contencioso, 'Interponer excepciones o defensas (proceso ordinario)',
      5, 'art. 27.2.b TUO de la Ley 27584'),
  PlazoLegal('pca-contestar', AreaPlazo.contencioso, 'Contestar la demanda (proceso ordinario)', 10,
      'art. 27.2.c TUO de la Ley 27584'),
  PlazoLegal('pca-tachas', AreaPlazo.contencioso, 'Interponer tachas u oposiciones (proceso ordinario)', 3,
      'art. 27.2.a TUO de la Ley 27584'),
  PlazoLegal('pca-informe-oral', AreaPlazo.contencioso, 'Pedir informe oral antes de la sentencia', 3,
      'art. 27.2.d TUO de la Ley 27584'),
  PlazoLegal('pca-apelar', AreaPlazo.contencioso, 'Apelar la sentencia (proceso ordinario)', 5,
      'art. 27.2.f TUO de la Ley 27584'),
  PlazoLegal('pca-urg-contestar', AreaPlazo.contencioso, 'Absolver el traslado de la demanda (proceso urgente)', 3,
      'art. 26 TUO de la Ley 27584'),
  PlazoLegal('pca-urg-apelar', AreaPlazo.contencioso, 'Apelar la sentencia (proceso urgente)', 5,
      'art. 26 TUO de la Ley 27584'),

  // Nuevo Código Procesal Constitucional (Ley 31307).
  PlazoLegal('ncpc-amparo', AreaPlazo.constitucional, 'Interponer demanda de amparo', 60, 'art. 45 Ley 31307',
      nota: 'Desde que se conoció la afectación y se pudo interponer la demanda.'),
  PlazoLegal('ncpc-amparo-judicial', AreaPlazo.constitucional, 'Interponer amparo contra resolución judicial firme',
      30, 'art. 45 Ley 31307'),
  PlazoLegal('ncpc-subsanar', AreaPlazo.constitucional, 'Subsanar la demanda', 3, 'art. 49 Ley 31307'),
  PlazoLegal('ncpc-contestar', AreaPlazo.constitucional, 'Contestar la demanda (amparo, hábeas data, cumplimiento)',
      10, 'art. 12 Ley 31307'),
  PlazoLegal('ncpc-apelar', AreaPlazo.constitucional, 'Apelar (amparo, hábeas data, cumplimiento)', 3,
      'art. 22 Ley 31307'),
  PlazoLegal('ncpc-apelar-hc', AreaPlazo.constitucional, 'Apelar (hábeas corpus)', 2, 'art. 22 Ley 31307'),
  PlazoLegal('ncpc-informe-oral', AreaPlazo.constitucional, 'Pedir informe oral para la vista de la causa', 3,
      'art. 23 Ley 31307'),
  PlazoLegal('ncpc-queja', AreaPlazo.constitucional, 'Interponer queja ante el Tribunal Constitucional', 3,
      'art. 25 Ley 31307'),
  PlazoLegal('ncpc-rac', AreaPlazo.constitucional, 'Interponer recurso de agravio constitucional', 10,
      'art. 24 Ley 31307'),

  // TUO de la Ley 27444 (D.S. 006-2026-JUS).
  PlazoLegal('lpag-recurso', AreaPlazo.administrativo, 'Interponer reconsideración o apelación administrativa', 15,
      'art. 207.2 TUO Ley 27444', judicial: false, nota: 'Plazo perentorio.'),
  PlazoLegal('coactiva', AreaPlazo.administrativo, 'Pagar o pedir la suspensión de la ejecución coactiva', 7,
      'art. 14 TUO Ley 26979', judicial: false,
      nota: 'Vencido el plazo, el ejecutor puede trabar embargo. Revisa las causales de suspensión (art. 16).'),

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
/// - [diasCasilla]: en el contencioso administrativo la notificación
///   electrónica surte efecto al día siguiente (art. 28 del TUO de la Ley 27584).
/// - [judicial]: si es falso, el 4 de agosto no se trata como inhábil.
/// - [traslada]: si es falso, un plazo en días naturales vence aunque el
///   último día sea inhábil.
Computado computarPlazo(
  CalendarioProcesal calendario,
  DateTime desde,
  int cantidad,
  Computo computo, {
  bool casilla = false,
  bool judicial = true,
  int diasCasilla = 2,
  bool traslada = true,
}) {
  final cal = judicial ? calendario : calendario.sinDiaDelJuez();
  final efecto = casilla ? cal.vencimiento(desde, diasCasilla) : soloDia(desde);
  final vence = switch (computo) {
    Computo.habiles => cal.vencimiento(efecto, cantidad),
    Computo.naturales => traslada
        ? cal.vencimiento(efecto, cantidad, habiles: false)
        : DateTime(efecto.year, efecto.month, efecto.day + cantidad),
    Computo.meses => cal.vencimientoMeses(efecto, cantidad),
  };
  return (efecto: efecto, vencimiento: vence);
}
