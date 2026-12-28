/// Los textos: qué significa cada actuado y qué suele venir después.
library;

import '../../data/modelos.dart';
import '../formato.dart' as fmt;
import 'actos.dart';
import 'deberes.dart';
import 'vias.dart';

/// Lo más importante primero: decide el titular y el orden de la explicación.
const _relevancia = [
  Hecho.supremo,
  Hecho.casacionResuelta,
  Hecho.consultaAprobada,
  Hecho.sentenciaVista,
  Hecho.sentencia,
  Hecho.autoFinal,
  Hecho.autoVista,
  Hecho.prisionPreventiva, Hecho.ceseDenegado, Hecho.detencion, Hecho.penaRevocada, Hecho.contumacia, Hecho.sobreseido,
  Hecho.demandaInadmisible,
  Hecho.demandaRechazada,
  Hecho.contestacionInadmisible,
  Hecho.contestacionRechazada,
  Hecho.escritoInadmisible,
  Hecho.mandatoEjecutivo,
  Hecho.mandatoEjecucion,
  Hecho.demandaAdmitida,
  Hecho.excepcionFundada,
  Hecho.nulidad,
  Hecho.nulidadParcial,
  Hecho.abandono,
  Hecho.noFormaliza,
  Hecho.acusacion, Hecho.sobreseimientoPedido, Hecho.enjuiciamiento, Hecho.formalizacion, Hecho.terminacionAnticipada,
  Hecho.recursoDenegado, Hecho.casacionConcedida, Hecho.agravioConcedido, Hecho.apelacionConcedida, Hecho.consentida,
  Hecho.medidasProteccion, Hecho.cautelarConcedida, Hecho.cautelarDenegada, Hecho.viaAgotada, Hecho.coactiva,
  Hecho.excepcionInfundada, Hecho.excepcionesDeducidas, Hecho.reconvencionAdmitida, Hecho.rebeldia,
  Hecho.contestacionAdmitida,
  Hecho.conciliado,
  Hecho.sinAcuerdo,
  Hecho.desistimiento,
  Hecho.audienciaCitada,
  Hecho.remateConvocado,
  Hecho.remateDesierto,
  Hecho.adjudicado,
  Hecho.ejecucionForzada,
  Hecho.requerimientoPago,
  Hecho.liquidacionAprobada,
  Hecho.liquidacion,
  Hecho.tasacion,
  Hecho.cautelarLevantada,
  Hecho.acusacionDevuelta,
  Hecho.acusacionValida,
  Hecho.alegatos,
  Hecho.proponerPuntos,
  Hecho.puntosFijados,
  Hecho.juzgamientoAnticipado,
  Hecho.saneado,
  Hecho.pruebasAdmitidas,
  Hecho.pericia,
  Hecho.audienciaFrustrada, Hecho.audienciaRealizada, Hecho.enDespacho, Hecho.procesoInmediato, Hecho.actorCivil,
  Hecho.investigacionConcluida,
  Hecho.prorrogaInvestigacion,
  Hecho.preliminares,
  Hecho.instruccion,
  Hecho.libertad,
  Hecho.prisionDenegada,
  Hecho.incompetencia,
  Hecho.apercibimientoEfectivo,
  Hecho.parteNueva,
  Hecho.suspendido,
  Hecho.elevado,
  Hecho.bajada,
  Hecho.notificacionFallida,
  Hecho.edictos,
  Hecho.traslado,
  Hecho.requerimiento,
  Hecho.plazoAmpliado,
  Hecho.pedidoDenegado,
  Hecho.pedidoConcedido,
  Hecho.archivo,
  Hecho.avocamiento,
  Hecho.subsanado, //
  Hecho.deposito, Hecho.correccion, Hecho.conocimiento, Hecho.actoAdministrativo, Hecho.decision, Hecho.presente,
];

List<Hecho> _porRelevancia(Set<Hecho> hs) => [
  for (final h in _relevancia)
    if (hs.contains(h)) h,
];

/// «CUMPLIR CON PAGAR» → «Cumplir con pagar».
String enOracion(String s) {
  final t = s.trim().toLowerCase();
  return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
}

String _minuscula(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

/// Qué es un acto del que la sumilla no dice nada más.
String _claseDeActo(String acto) => switch (acto) {
  '' => 'Actuado',
  _ when acto.startsWith('NOTA') => 'Nota del juzgado',
  _ when acto.startsWith('RAZON') => 'Razón del secretario',
  _ when acto.startsWith('CONSTANCIA') => 'Constancia',
  _ when RegExp('^(AUTO|DECRETO|OFICIO|ACTA)\$').hasMatch(acto) => enOracion(acto),
  _ when RegExp('^(PROVEIDO|PROVIDENCIA)').hasMatch(acto) => 'Decreto',
  _ when acto.startsWith('RESOLUCION') => 'Resolución',
  _ when acto.startsWith('DISPOSICION') => 'Disposición',
  _ => enOracion(acto),
};

bool _deJuzgado(String acto) =>
    RegExp('^(AUTO|DECRETO|PROVEIDO|PROVIDENCIA|RESOLUCION|DISPOSICION|ACTA|SENTENCIA)').hasMatch(acto);

/// En dos o tres palabras, qué es el actuado.
String titularDe(ActoLeido a) {
  switch (a.origen) {
    case OrigenActo.nota:
      return 'Nota del estudio';
    case OrigenActo.escrito:
      final c = a.escritos.where((c) => c != ClaseEscrito.otro).take(2).map((c) => c.etiqueta).toList();
      return c.isEmpty
          ? a.tema?.titulo ?? 'Escrito'
          : c.length == 1
          ? c.first
          : '${c.first} y ${c.last.toLowerCase()}';
    case OrigenActo.organo:
      final h = _porRelevancia(a.hechos);
      if (h.isEmpty) return a.tema?.titulo ?? _claseDeActo(a.acto);
      if (h.first == Hecho.presente || h.first == Hecho.decision) {
        return a.tema?.titulo ?? (_deJuzgado(a.acto) || a.acto.isEmpty ? h.first.etiqueta : _claseDeActo(a.acto));
      }
      if ((h.first == Hecho.pedidoDenegado || h.first == Hecho.pedidoConcedido || h.first == Hecho.libertad) &&
          a.tema != null) {
        final t = a.tema!.titulo;
        if (h.first == Hecho.libertad) return t;
        return '${h.first.etiqueta}: ${_minuscula(t.replaceFirst(RegExp('^Sobre (la|una|un|las|los|el) '), ''))}';
      }
      if (h.first == Hecho.casacionResuelta && RegExp(r'\bHA(BER|Y) NULIDAD EN').hasMatch(a.normal)) {
        return 'Recurso de nulidad resuelto';
      }
      if (h.first == Hecho.sentencia && a.fallo != null) return 'Sentencia: ${a.fallo!.etiqueta.toLowerCase()}';
      if (h.first == Hecho.sentenciaVista && a.fallo != null) {
        return 'Segunda instancia: ${a.fallo!.etiqueta.toLowerCase()}';
      }
      if (h.first == Hecho.traslado && a.asunto != null && a.asunto != Asunto.otro) {
        return 'Traslado ${conPreposicion('de', a.asunto!.nombre)}';
      }
      if (h.first == Hecho.audienciaCitada) return a.citacion?.clase.etiqueta ?? h.first.etiqueta;
      return h.first.etiqueta;
  }
}

/// Por qué toca hacer algo, citando el actuado.
String motivoDe(ActoLeido a) {
  final quien = a.resolucion == null ? 'Actuado' : 'Res. ${a.resolucion}';
  final donde = a.delArchivo ? ' Sale de leer su archivo: compruébalo.' : '';
  return '$quien del ${fmt.fecha(a.fecha)}: ${titularDe(a).toLowerCase()}.$donde';
}

String _aQuien(Destino? d, Via via) => switch (d) {
  Destino.actora => ' ${conPreposicion('a', nombreParte(via, Posicion.actora))}',
  Destino.demandada => ' ${conPreposicion('a', nombreParte(via, Posicion.demandada))}',
  Destino.ambas => ' a las partes',
  Destino.contraria => ' a la parte contraria',
  Destino.tercero => ' a quien no es parte del proceso',
  null => '',
};

/// Qué significa el actuado, en una o dos frases.
/// [proveido]: el órgano ya se pronunció después de este escrito.
String explicar(ActoLeido a, Via via, Posicion? posicion, {bool proveido = false}) {
  switch (a.origen) {
    case OrigenActo.nota:
      return 'Nota interna: no abre ningún plazo.';
    case OrigenActo.escrito:
      final quien = a.propio
          ? 'Escrito del estudio.'
          : switch (a.autor ?? autorPorClase(a.escritos)) {
              Destino.actora => 'Escrito ${conPreposicion('de', nombreParte(via, Posicion.actora))}.',
              Destino.demandada => 'Escrito ${conPreposicion('de', nombreParte(via, Posicion.demandada))}.',
              Destino.contraria => 'Escrito de la parte contraria.',
              _ => 'Escrito de una de las partes; la sumilla no dice de cuál.',
            };
      return proveido ? quien : '$quien Falta que el órgano lo provea.';
    case OrigenActo.organo:
      final hs = _porRelevancia(a.hechos);
      if (hs.isEmpty) {
        return [
          if (a.tema case final t?)
            t.explicacion
          else if (a.normal == a.acto)
            'El CEJ no trae la sumilla de este actuado.'
          else if (_soloFormula.hasMatch(a.normal))
            'La sumilla no dice qué se decide.'
          else
            'No encaja en ninguna regla de plazos: lee la sumilla completa.',
          if (a.tema == null && a.acto.startsWith('AUTO')) 'Un auto suele poder apelarse en pocos días.',
          if (a.terminos.isNotEmpty) 'Menciona un plazo de ${a.terminos.first}.',
          _dondeLeerlo(a),
        ].join(' ');
      }
      final frases = <String>[];
      for (final h in hs) {
        final f = _frase(h, a, via, posicion);
        if (f != null && !frases.contains(f)) frases.add(f);
        if (frases.length == 3) break;
      }
      return frases.join(' ');
  }
}

/// «Auto: se resuelve», «Decreto: resolución número ocho»…: solo la fórmula.
final _soloFormula = RegExp(
  r'^([A-Z ]+\. )?((RES(OLUCION|UELVE|UELVO)?|N|NRO|NUMERO|SE|DISPONE|DECLAR\w*|VISTOS?|AUTOS?|CONSIDERANDO|SOLICITADO|LO|LA|EL|POR|Y|'
  r'ESC(RITO)?|DEMANDANTE|DEMANDAD[AO]|UNO|DOS|TRES|CUATRO|CINCO|SEIS|SIETE|OCHO|NUEVE|DIEZ|ONCE|DOCE|TRECE|CATORCE|QUINCE|DIECI\w+|VEINT\w+|TREINTA|CUARENTA)\b|[^A-Z])+$',
);

/// Dónde ver lo que la sumilla no dice.
String _dondeLeerlo(ActoLeido a) => switch (a.archivo) {
  _ when a.ilegible => 'Su archivo no se pudo leer solo, por ejemplo porque es un escaneo: ábrelo y léelo.',
  ArchivoEnCej.traido => 'Abre su archivo y léelo.',
  ArchivoEnCej.pendiente || ArchivoEnCej.fallido => 'Falta traer su archivo: pulsa «Actualizar».',
  ArchivoEnCej.ninguno => 'El CEJ no ofrece su archivo: míralo en tu casilla electrónica o en el juzgado.',
  null => 'Abre el documento y léelo.',
};

String? _frase(Hecho h, ActoLeido a, Via via, Posicion? p) {
  final resultado = switch (a.fallo) {
    Fallo.fundada => 'Declara fundada la demanda: gana quien demandó.',
    Fallo.fundadaEnParte => 'Declara fundada en parte la demanda: concede solo algunos pedidos.',
    Fallo.infundada => 'Declara infundada la demanda: gana la parte demandada.',
    Fallo.improcedente => 'Declara improcedente la demanda, sin resolver el fondo.',
    Fallo.condena => 'Condena al acusado.',
    Fallo.absuelve => 'Absuelve al acusado.',
    Fallo.confirma => 'El superior confirma lo que resolvió la primera instancia.',
    Fallo.confirmaEnParte => 'El superior confirma una parte de lo resuelto y cambia otra. Lee qué cambió.',
    Fallo.revoca => 'El superior revoca lo que resolvió la primera instancia.',
    Fallo.anula =>
      'El superior anula lo resuelto: el proceso vuelve a primera instancia para un nuevo pronunciamiento.',
    null => null,
  };
  return switch (h) {
    Hecho.sentencia =>
      resultado ??
          'Hay sentencia, pero la sumilla no dice en qué sentido. Léela cuanto antes: corre el plazo para apelar.',
    Hecho.sentenciaVista ||
    Hecho.autoVista => resultado ?? 'El superior ya resolvió. Lee la resolución para saber en qué sentido.',
    Hecho.autoFinal => 'Resuelve la contradicción y si la ejecución sigue adelante.',
    Hecho.demandaInadmisible =>
      'La demanda tiene defectos que se pueden corregir. Si no se subsanan a tiempo, se rechaza.',
    Hecho.demandaRechazada => 'La demanda no pasa a trámite.',
    Hecho.demandaAdmitida => 'La demanda pasa a trámite y se corre traslado a la parte demandada.',
    Hecho.mandatoEjecutivo => 'Ordena cumplir la obligación del título, bajo apercibimiento de ejecución forzada.',
    Hecho.mandatoEjecucion => 'Ordena cumplir lo que dispone el título de ejecución.',
    Hecho.contestacionInadmisible => 'La contestación tiene defectos que hay que subsanar.',
    Hecho.contestacionRechazada => 'La contestación no se admite.',
    Hecho.contestacionAdmitida => 'La demanda está contestada.',
    Hecho.reconvencionAdmitida => 'La parte demandada también demanda: la demandante debe contestar.',
    Hecho.excepcionesDeducidas =>
      'La parte demandada cuestiona el proceso con excepciones; la demandante puede absolverlas.',
    Hecho.excepcionInfundada => 'Se desestiman las excepciones: el proceso sigue.',
    Hecho.excepcionFundada => 'Se ampara una excepción: según cuál sea, el proceso se suspende o termina.',
    Hecho.rebeldia =>
      'Se declara rebelde a quien no contestó. Hay presunción relativa de verdad de los hechos de la demanda.',
    Hecho.escritoInadmisible => 'El escrito tiene defectos que hay que subsanar.',
    Hecho.subsanado => 'Se tiene por cumplido lo que se había pedido.',
    Hecho.saneado => 'La relación procesal es válida: queda resuelto lo formal y se pasa al fondo.',
    Hecho.proponerPuntos => 'Se pide a las partes proponer qué se va a discutir.',
    Hecho.puntosFijados => 'Queda definido qué se va a discutir y probar.',
    Hecho.pruebasAdmitidas => 'Se admiten medios probatorios. Revisa que no falte ninguno de los tuyos.',
    Hecho.juzgamientoAnticipado => 'No habrá audiencia de pruebas: el juez resolverá con lo que hay en autos.',
    Hecho.audienciaCitada => _cita(a),
    Hecho.audienciaRealizada =>
      'La audiencia ya se realizó. Revisa el acta: puede haber mandatos o plazos dados en ella.',
    Hecho.audienciaFrustrada => 'La audiencia no se realizó o quedó sin efecto.',
    Hecho.pericia => 'Se pone en conocimiento un informe pericial, que se puede observar.',
    Hecho.enDespacho => 'El expediente está listo para que el juez resuelva.',
    Hecho.consentida => 'Lo resuelto quedó firme: ya no se puede impugnar.',
    Hecho.apelacionConcedida =>
      a.efectoSuspensivo == null
          ? 'Se concede la apelación.'
          : a.efectoSuspensivo!
          ? 'Se concede la apelación con efecto suspensivo: lo apelado no se ejecuta mientras se resuelve.'
          : 'Se concede la apelación sin efecto suspensivo: lo apelado se cumple mientras se resuelve.',
    Hecho.recursoDenegado => 'El recurso no pasa.',
    Hecho.casacionConcedida => 'Se concede el recurso de casación y el expediente va a la Corte Suprema.',
    Hecho.agravioConcedido => 'El expediente va al Tribunal Constitucional.',
    Hecho.supremo =>
      'Ya resolvió el Tribunal Constitucional: no cabe otro recurso en el país. Lee qué hay que cumplir.',
    Hecho.casacionResuelta when RegExp(r'\bHA(BER|Y) NULIDAD EN').hasMatch(a.normal) =>
      RegExp(r'\bNO HA(BER|Y) NULIDAD').hasMatch(a.normal)
          ? 'La Corte Suprema mantuvo la sentencia: queda firme.'
          : 'La Corte Suprema cambió la sentencia. Lee en qué parte.',
    Hecho.casacionResuelta =>
      RegExp(r'\bINFUNDAD|NO CASAR').hasMatch(a.normal)
          ? 'La Corte Suprema desestimó la casación: queda firme la sentencia de segunda instancia.'
          : 'La Corte Suprema amparó la casación. Lee si resolvió el fondo o mandó dictar una nueva sentencia.',
    Hecho.consultaAprobada => 'El superior aprobó la sentencia elevada en consulta: queda firme.',
    Hecho.cautelarLevantada => 'La medida cautelar se levanta, se cambia o caduca.',
    Hecho.parteNueva => 'Cambia quiénes son parte en el proceso.',
    Hecho.alegatos => 'Las partes pueden presentar sus alegatos.',
    Hecho.deposito => 'Hay un depósito judicial en el expediente.',
    Hecho.apercibimientoEfectivo => 'Se aplica la consecuencia que se había anunciado por no cumplir.',
    Hecho.correccion => 'Corrige, aclara o integra una resolución anterior. Revisa si el cambio te afecta.',
    Hecho.conocimiento =>
      'Se pone algo en conocimiento${_aQuien(a.destino, via)}. No exige respuesta, pero puedes pronunciarte.',
    Hecho.contumacia => 'Se declara contumaz o ausente al acusado y puede ordenarse su captura.',
    Hecho.penaRevocada => 'La pena suspendida pasa a cumplirse de forma efectiva.',
    Hecho.acusacionValida => 'La acusación pasó el control formal.',
    Hecho.acusacionDevuelta => 'El juez devolvió la acusación para que el fiscal la corrija.',
    Hecho.elevado => 'El expediente se remite al superior.',
    Hecho.bajada => 'El expediente volvió del superior: toca cumplir lo que resolvió.',
    Hecho.cautelarConcedida => 'Se concede la medida cautelar. Se ejecuta aunque la otra parte se oponga.',
    Hecho.cautelarDenegada => 'No se concede la medida cautelar.',
    Hecho.medidasProteccion => 'Se dictan medidas de protección, de cumplimiento inmediato.',
    Hecho.requerimientoPago => 'Se ordena pagar${a.apercibimiento == null ? '' : ', bajo apercibimiento'}.',
    Hecho.ejecucionForzada => 'Empieza la ejecución forzada: embargo, tasación y remate, o la medida que corresponda.',
    Hecho.liquidacion => 'Se pone en conocimiento una liquidación, que se puede observar.',
    Hecho.liquidacionAprobada => 'La liquidación queda aprobada y se puede exigir.',
    Hecho.tasacion => 'Se pone en conocimiento la tasación del bien.',
    Hecho.remateConvocado => _cita(a),
    Hecho.remateDesierto => 'No hubo postores en el remate.',
    Hecho.adjudicado => 'El bien se adjudicó.',
    Hecho.abandono => 'El proceso concluye por falta de impulso.',
    Hecho.archivo => 'El expediente se archiva.',
    Hecho.conciliado => 'El acuerdo pone fin al proceso y se puede ejecutar si no se cumple.',
    Hecho.sinAcuerdo =>
      via == Via.conciliacion
          ? 'No hubo acuerdo: con el acta queda abierta la vía judicial.'
          : 'No hubo acuerdo: el proceso sigue.',
    Hecho.desistimiento => 'Se acepta el desistimiento.',
    Hecho.suspendido => 'El trámite queda suspendido.',
    Hecho.nulidad =>
      a.alguno(const {Hecho.archivo, Hecho.excepcionFundada, Hecho.abandono})
          ? 'Se anula lo actuado.'
          : 'Se anula lo actuado: el proceso vuelve al punto que indique la resolución.',
    Hecho.nulidadParcial => 'Se anula una resolución: lo que dependía de ella queda sin efecto.',
    Hecho.detencion => 'Hay una orden de detención o captura.',
    Hecho.ceseDenegado => 'La prisión preventiva se mantiene. El plazo para apelar es corto e incluye días inhábiles.',
    Hecho.incompetencia => 'El juzgado se considera incompetente y el expediente puede pasar a otro.',
    Hecho.avocamiento => 'Asume un nuevo juez. No abre ningún plazo.',
    Hecho.notificacionFallida => 'No se pudo notificar: el proceso no avanza hasta tener un domicilio válido.',
    Hecho.edictos => 'La notificación se hará por edictos.',
    Hecho.traslado =>
      'Se corre traslado${a.asunto == null || a.asunto == Asunto.otro ? '' : ' ${conPreposicion('de', a.asunto!.nombre)}'}${_aQuien(a.destino, via)}.',
    Hecho.requerimiento => 'Se ordena algo${_aQuien(a.destino, via)}${a.terminos.isEmpty ? '' : ', con plazo'}.',
    Hecho.plazoAmpliado => 'Se concede más plazo.',
    Hecho.pedidoDenegado => 'No se concede lo que se había pedido.',
    Hecho.pedidoConcedido => 'Se concede lo que se había pedido.',
    Hecho.instruccion =>
      'Empieza el proceso penal con el código antiguo. Revisa los cargos y la medida dictada contra el procesado.',
    Hecho.libertad => a.tema?.explicacion ?? 'Se dispone la libertad. Haz seguimiento al oficio que va al penal.',
    Hecho.decision => a.tema?.explicacion ?? 'El juzgado decide algo que no abre un plazo por sí mismo.',
    Hecho.preliminares =>
      'El fiscal investiga si hay base para formalizar. La ley da 60 días, que el fiscal puede ampliar según el caso.',
    Hecho.formalizacion => 'Empieza la investigación preparatoria, ya con control del juez.',
    Hecho.noFormaliza => 'El fiscal no formaliza y archiva la denuncia.',
    Hecho.prorrogaInvestigacion => 'La investigación se amplía. Anota el nuevo plazo que da la disposición.',
    Hecho.investigacionConcluida => 'Terminó la investigación: el fiscal tiene 15 días para acusar o pedir el sobreseimiento (30 en casos complejos).',
    Hecho.acusacion => 'El fiscal acusa y se corre traslado a las partes.',
    Hecho.sobreseimientoPedido => 'El fiscal pide cerrar el caso; el agraviado puede oponerse.',
    Hecho.sobreseido => 'El juez cierra el caso.',
    Hecho.enjuiciamiento => 'El caso pasa a juicio oral.',
    Hecho.prisionPreventiva => 'Se dicta prisión preventiva. El plazo para apelar es corto e incluye días inhábiles.',
    Hecho.prisionDenegada => 'No hay prisión preventiva; revisa si se fijaron reglas de conducta.',
    Hecho.actorCivil => 'El agraviado queda constituido en actor civil.',
    Hecho.terminacionAnticipada => 'El proceso termina por acuerdo con el fiscal, aprobado por el juez.',
    Hecho.procesoInmediato => 'El caso va por proceso inmediato: los plazos se acortan.',
    Hecho.actoAdministrativo => 'Resolución de la entidad.',
    Hecho.viaAgotada => 'Ya no hay más recursos ante la entidad: queda la demanda contencioso administrativa.',
    Hecho.coactiva => 'La entidad exige el pago por la vía coactiva.',
    Hecho.presente =>
      a.tema?.explicacion ??
          (_deJuzgado(a.acto) || a.acto.isEmpty
              ? 'Resolución de trámite: no abre ningún plazo.'
              : 'Movimiento interno del expediente: no abre ningún plazo.'),
  };
}

String _cita(ActoLeido a) {
  final c = a.citacion;
  if (c == null) return 'Se cita a las partes.';
  final que = c.clase.etiqueta;
  if (c.fecha == null) return '$que: la sumilla no trae la fecha.';
  final hora = c.conHora ? ' a las ${fmt.hora(c.fecha!)}' : '';
  return '$que ${c.reprogramada ? 'reprogramada para el' : 'el'} ${fmt.fechaLarga(c.fecha!)}$hora.';
}

/// Lo que conviene saber antes de una audiencia.
List<String> notasDeAudiencia(ClaseAudiencia c, Via via, Posicion? p) => switch (c) {
  ClaseAudiencia.conciliacion when via.laboral => const [
    'El demandado entrega aquí la contestación. Quien no asiste, o va sin poder para conciliar, queda en rebeldía.',
  ],
  ClaseAudiencia.unica when via.familia => const [
    'Lleva las pruebas y los testigos: se sanea, se concilia, se prueba y puede sentenciarse en el acto.',
  ],
  ClaseAudiencia.unica => const ['Todo se concentra en este acto: lleva las pruebas y prepara el alegato.'],
  ClaseAudiencia.juzgamiento => const ['Se actúan las pruebas y se alega. Prepara los testigos y el alegato final.'],
  ClaseAudiencia.pruebas => const ['Si ninguna de las partes concurre, el proceso concluye (art. 203 CPC).'],
  ClaseAudiencia.juicio ||
  ClaseAudiencia.controlAcusacion ||
  ClaseAudiencia.prision => const ['Es inaplazable: si no va el abogado, puede ser reemplazado.'],
  ClaseAudiencia.lectura => const [
    'Al terminar la lectura hay que decir si se apela o se reserva la decisión (art. 401 NCPP).',
  ],
  ClaseAudiencia.notificacion => const ['El plazo para apelar corre desde ese día: acude o revisa la casilla.'],
  ClaseAudiencia.apelacion when via.esPenal => const ['Si no asiste quien apeló, se declara inadmisible el recurso.'],
  ClaseAudiencia.remate => const [
    'Quien ejecuta puede participar como postor. El ejecutado puede pagar antes de la adjudicación.',
  ],
  ClaseAudiencia.adn => const ['Coordina con el cliente: hay que llevar el documento de identidad.'],
  _ => const [],
};

/// Qué suele venir después.
String queEsperar(Etapa etapa, Via via, List<ActoLeido> actos) {
  bool hubo(Hecho h) => actos.any((a) => a.tiene(h));
  final contestado = hubo(Hecho.contestacionAdmitida) || hubo(Hecho.rebeldia);
  return switch (etapa) {
    Etapa.inicio =>
      actos.any((a) => a.delOrgano)
          ? 'Lee el último actuado: su sumilla no dice en qué etapa está el proceso.'
          : 'Todavía no hay actuados del órgano.',
    Etapa.postulatoria when actos.where((a) => a.delOrgano).isEmpty => 'Que el juzgado califique la demanda.',
    Etapa.postulatoria => switch (via) {
      _
          when !hubo(Hecho.demandaAdmitida) &&
              !hubo(Hecho.mandatoEjecutivo) &&
              !hubo(Hecho.mandatoEjecucion) &&
              !contestado =>
        'Que el juzgado califique la demanda.',
      Via.sumarisimo ||
      Via.alimentos ||
      Via.familiaUnico => 'Contestada la demanda o vencido el plazo, la audiencia única.',
      Via.laboralOrdinario => 'La audiencia de conciliación y, si no hay acuerdo, la de juzgamiento.',
      Via.laboralAbreviado => 'Contestada la demanda o vencido el plazo, la audiencia única.',
      Via.ejecucion || Via.laboralEjecucion =>
        'Que se conteste el mandato o venza el plazo; luego, el auto que ordena llevar adelante la ejecución.',
      Via.amparo || Via.habeasCorpus => 'La audiencia única o la sentencia.',
      Via.contencioso || Via.contenciosoUrgente => 'Contestada la demanda, el saneamiento y la sentencia.',
      Via.filiacion => 'Si hay oposición, la prueba de ADN; si no, la declaración judicial.',
      _ when contestado => 'El saneamiento del proceso y los puntos controvertidos.',
      _ => 'La contestación de la demanda o la declaración de rebeldía.',
    },
    Etapa.saneamiento => 'La fijación de puntos controvertidos y la audiencia de pruebas, o el juzgamiento anticipado.',
    Etapa.probatoria => 'Terminada la prueba, los alegatos y la sentencia.',
    Etapa.decisoria => 'La sentencia.',
    Etapa.sentenciado => 'La apelación o, si nadie apela, que se declare consentida.',
    Etapa.impugnatoria => 'La vista de la causa y la resolución de segunda instancia.',
    Etapa.sentenciaVista =>
      via.constitucional
          ? 'El agravio constitucional o la devolución del expediente.'
          : 'La casación, si procede, o la devolución del expediente para ejecutar.',
    Etapa.casacion when hubo(Hecho.casacionResuelta) =>
      'La nueva resolución o la devolución del expediente, según lo que decidió la Corte Suprema.',
    Etapa.casacion => 'La calificación del recurso y, si procede, su resolución.',
    Etapa.ejecucion => 'El cumplimiento de lo resuelto o las medidas de ejecución forzada.',
    Etapa.preliminares => 'Que el fiscal formalice la investigación o archive la denuncia.',
    Etapa.investigacion => 'La conclusión de la investigación y la acusación o el sobreseimiento.',
    Etapa.intermedia => 'La audiencia de control y, si se admite la acusación, el auto de enjuiciamiento.',
    Etapa.juicio => 'El juicio oral y la sentencia.',
    Etapa.proteccion => 'El cumplimiento de las medidas y la investigación penal, si corresponde.',
    Etapa.tramite => via.administrativa ? 'El pronunciamiento de la entidad.' : 'El siguiente actuado.',
    Etapa.concluido => 'Nada más, salvo que se impugne o haya que ejecutar lo acordado.',
  };
}
