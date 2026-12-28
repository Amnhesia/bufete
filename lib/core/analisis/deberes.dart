/// Lo que toca hacer a raíz de un actuado y en qué punto está el proceso.
library;

import '../../data/modelos.dart';
import 'actos.dart';
import 'vias.dart';

enum Etapa {
  inicio('Sin actuados que indiquen la etapa'),
  postulatoria('Etapa postulatoria'),
  saneamiento('Saneamiento y puntos controvertidos'),
  probatoria('Etapa probatoria'),
  decisoria('Pendiente de sentencia'),
  sentenciado('Sentencia de primera instancia'),
  impugnatoria('En segunda instancia'),
  sentenciaVista('Resuelto en segunda instancia'),
  casacion('En la instancia extraordinaria'),
  ejecucion('Ejecución'),
  preliminares('Diligencias preliminares'),
  investigacion('Investigación preparatoria'),
  intermedia('Etapa intermedia'),
  juicio('Juicio oral'),
  proteccion('Medidas de protección'),
  tramite('En trámite'),
  concluido('Concluido');

  const Etapa(this.etiqueta);
  final String etiqueta;
}

/// De dónde sale la fecha.
enum FuentePlazo {
  /// La escribe la propia resolución.
  resolucion,

  /// La fija la ley para ese acto.
  ley,

  /// Es la de una audiencia o diligencia señalada.
  citacion,

  /// No es un plazo: es el día en que conviene hacerlo.
  propuesta,

  /// Hay plazo, pero no se lee cuál es.
  sinPlazo,
}

enum EstadoDeber {
  pendiente,

  /// Contado desde la resolución ya habría vencido, pero no consta cuándo se
  /// notificó.
  porVerificar,

  /// Venció y no se ve que se haya cumplido.
  vencido,

  /// Hay un escrito posterior que parece cumplirlo, sin que conste de quién.
  quizaCumplido,

  cumplido,

  /// El proceso siguió: ya no hay nada que hacer.
  superado;

  bool get abierto => index <= quizaCumplido.index;
}

/// Algo que hacer, con su fecha y su fundamento.
class Deber {
  const Deber({
    required this.acto,
    required this.regla,
    required this.titulo,
    required this.para,
    required this.tipo,
    required this.fuente,
    required this.motivo,
    this.vence,
    this.conHora = false,
    this.plazo,
    this.base,
    this.notas = const [],
    this.porConfirmar = false,
    this.opcional = false,
    this.plantilla,
    this.lugar,
    this.estado = EstadoDeber.pendiente,
    this.cierre,
    this.propio,
    this.reemplaza,
  });

  final ActoLeido acto;

  /// Qué regla lo produjo: «contestar», «apelar-sentencia», «audiencia».
  final String regla;
  final String titulo;

  /// Lado al que le corresponde; nulo si la sumilla no lo dice.
  final Destino? para;
  final TipoPlazo tipo;
  final FuentePlazo fuente;

  /// Por qué toca: «La Res. CUATRO declara inadmisible la demanda».
  final String motivo;
  final DateTime? vence;
  final bool conHora;

  /// «3 días hábiles».
  final String? plazo;

  /// «art. 491.12 CPC».
  final String? base;
  final List<String> notas;

  /// Falta la fecha de notificación: [vence] se cuenta desde la resolución y
  /// es lo más pronto que puede vencer.
  final bool porConfirmar;

  /// Conviene o se puede hacer, pero no hacerlo no causa perjuicio directo.
  final bool opcional;

  /// Nombre del modelo de escrito que sirve.
  final String? plantilla;
  final String? lugar;
  final EstadoDeber estado;

  /// Qué lo cerró o qué cambió, si no está pendiente.
  final String? cierre;

  /// Si le corresponde al cliente; nulo si no se sabe.
  final bool? propio;

  /// Clave de la audiencia que esta sustituye.
  final String? reemplaza;

  /// Identifica el deber en la agenda, estable entre lecturas.
  String get clave => 'an:${acto.id}:$regla';

  bool get audiencia => fuente == FuentePlazo.citacion;

  /// Un día perdido aquí cuesta un derecho.
  bool get perentorio => !opcional && tipo == TipoPlazo.vencimiento;

  Deber con({EstadoDeber? estado, String? cierre, bool? propio, String? reemplaza, List<String>? notas}) => Deber(
    acto: acto,
    regla: regla,
    titulo: titulo,
    para: para,
    tipo: tipo,
    fuente: fuente,
    motivo: motivo,
    vence: vence,
    conHora: conHora,
    plazo: plazo,
    base: base,
    notas: notas ?? this.notas,
    porConfirmar: porConfirmar,
    opcional: opcional,
    plantilla: plantilla,
    lugar: lugar,
    estado: estado ?? this.estado,
    cierre: cierre ?? this.cierre,
    propio: propio ?? this.propio,
    reemplaza: reemplaza ?? this.reemplaza,
  );

  @override
  String toString() => '$regla ${para?.name} ${vence?.toIso8601String().substring(0, 16)} ${estado.name}';
}

/// Un actuado con lo que significa y lo que obliga a hacer.
class LecturaActo {
  const LecturaActo({
    required this.acto,
    required this.titular,
    required this.explicacion,
    required this.deberes,
    this.repetida = false,
  });

  final ActoLeido acto;

  /// «Demanda inadmisible», «Contestación de la demanda».
  final String titular;
  final String explicacion;
  final List<Deber> deberes;

  /// Una nota a mano sobre un actuado que ya está en el historial.
  final bool repetida;

  bool get reconocido =>
      acto.origen == OrigenActo.nota ||
      acto.hechos.isNotEmpty ||
      (acto.origen == OrigenActo.escrito && acto.tema != null) ||
      (acto.escritos.isNotEmpty && !acto.escritos.contains(ClaseEscrito.otro));
}

/// Lectura completa de un expediente.
class Analisis {
  const Analisis({
    required this.via,
    required this.etapa,
    required this.lecturas,
    required this.deberes,
    required this.espera,
    this.posicion,
    this.posicionDeducida,
    this.avisos = const [],
  });

  final ViaLeida via;
  final Etapa etapa;

  /// Del más reciente al más antiguo.
  final List<LecturaActo> lecturas;

  /// Todos los deberes, también los cerrados. Primero lo urgente.
  final List<Deber> deberes;

  /// Lo que normalmente viene después.
  final String espera;
  final Posicion? posicion;

  /// De qué actuado se dedujo la posición, si nadie la indicó.
  final String? posicionDeducida;
  final List<String> avisos;

  /// Último actuado del proceso, sin contar las notas internas.
  LecturaActo? get ultimo => lecturas.where((l) => l.acto.origen != OrigenActo.nota && !l.repetida).firstOrNull;

  /// Lo que le toca al cliente, o podría tocarle.
  /// Lo optativo que ya venció no cuenta: no queda nada que decidir.
  List<Deber> get pendientes => [
    for (final d in deberes)
      if (d.estado.abierto && d.propio != false && !(d.opcional && d.estado == EstadoDeber.vencido)) d,
  ];

  /// Plazos que corren para la otra parte.
  List<Deber> get contraparte => [
    for (final d in deberes)
      if (d.estado.abierto && d.propio == false && !d.opcional) d,
  ];

  /// Hay plazos de un solo lado y no se sabe cuál es el del cliente.
  bool get faltaPosicion =>
      posicion == null &&
      deberes.any(
        (d) => d.estado.abierto && d.propio == null && (d.para == Destino.actora || d.para == Destino.demandada),
      );

  Deber? deber(String clave) => deberes.where((d) => d.clave == clave).firstOrNull;

  LecturaActo? lectura(String actoId) => lecturas.where((l) => l.acto.id == actoId).firstOrNull;
}

/// Cómo se llama cada lado en esta vía.
String nombrePosicion(Via via, Posicion p) {
  final actora = p == Posicion.actora;
  return switch (via) {
    Via.penal || Via.penalInmediato => actora ? 'Agraviado o denunciante' : 'Investigado o acusado',
    Via.ejecucion || Via.laboralEjecucion => actora ? 'Ejecutante' : 'Ejecutado',
    Via.violencia => actora ? 'Víctima o denunciante' : 'Denunciado',
    Via.noContencioso || Via.notarial => actora ? 'Solicitante' : 'Emplazado',
    Via.conciliacion => actora ? 'Solicitante' : 'Invitado',
    Via.administrativo || Via.tributario => actora ? 'Administrado' : 'Entidad',
    _ => actora ? 'Demandante' : 'Demandado',
  };
}

/// Lo mismo dentro de una frase: «la parte demandada», «el administrado».
String nombreParte(Via via, Posicion p) {
  final actora = p == Posicion.actora;
  return switch (via) {
    Via.penal || Via.penalInmediato => actora ? 'la parte agraviada' : 'el investigado o acusado',
    Via.ejecucion || Via.laboralEjecucion => actora ? 'la parte ejecutante' : 'la parte ejecutada',
    Via.violencia => actora ? 'la víctima o denunciante' : 'la parte denunciada',
    Via.noContencioso || Via.notarial => actora ? 'la parte solicitante' : 'la parte emplazada',
    Via.conciliacion => actora ? 'la parte solicitante' : 'la parte invitada',
    Via.administrativo || Via.tributario => actora ? 'el administrado' : 'la entidad',
    _ => actora ? 'la parte demandante' : 'la parte demandada',
  };
}

/// «a» o «de» delante de [nombreParte], con su contracción.
String conPreposicion(String preposicion, String nombre) =>
    nombre.startsWith('el ') ? '${preposicion}l ${nombre.substring(3)}' : '$preposicion $nombre';
