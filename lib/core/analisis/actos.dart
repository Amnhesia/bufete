/// Qué dice cada actuado: quién lo emite, qué decide, a quién se dirige, qué
/// plazo da y para cuándo cita.
///
/// Lo que decide el órgano ([Hecho]) y lo que presenta una parte
/// ([ClaseEscrito]) se leen por separado: «solicita se declare rebelde» no es
/// una declaración de rebeldía.
library;

import '../../data/modelos.dart';
import 'lenguaje.dart';
import 'temas.dart';

/// Quién produjo el actuado.
enum OrigenActo { organo, escrito, nota }

/// A quién se dirige un mandato o quién presentó un escrito.
///
/// [tercero] es quien no es parte: el perito, el fiscal, un banco.
enum Destino { actora, demandada, ambas, contraria, tercero }

enum Hecho {
  demandaInadmisible('Demanda inadmisible'),
  demandaRechazada('Demanda rechazada'),
  demandaAdmitida('Admite la demanda'),
  mandatoEjecutivo('Mandato ejecutivo'),
  mandatoEjecucion('Mandato de ejecución'),
  contestacionInadmisible('Contestación inadmisible'),
  contestacionRechazada('Contestación rechazada'),
  contestacionAdmitida('Demanda contestada'),
  reconvencionAdmitida('Admite la reconvención'),
  excepcionesDeducidas('Traslado de excepciones'),
  excepcionInfundada('Excepción infundada'),
  excepcionFundada('Excepción fundada'),
  rebeldia('Declara la rebeldía'),
  escritoInadmisible('Escrito inadmisible'),
  subsanado('Mandato cumplido'),
  saneado('Proceso saneado'),
  proponerPuntos('Pide proponer puntos controvertidos'),
  puntosFijados('Fija los puntos controvertidos'),
  pruebasAdmitidas('Admite las pruebas'),
  juzgamientoAnticipado('Juzgamiento anticipado'),
  audienciaCitada('Cita a audiencia'),
  audienciaRealizada('Audiencia realizada'),
  audienciaFrustrada('Audiencia no realizada'),
  pericia('Informe pericial'),
  enDespacho('Expedito para resolver'),
  sentencia('Sentencia'),
  sentenciaVista('Sentencia de segunda instancia'),
  autoVista('Resolución de segunda instancia'),
  autoFinal('Auto que resuelve la ejecución'),
  consentida('Resolución firme'),
  apelacionConcedida('Concede la apelación'),
  recursoDenegado('Recurso denegado'),
  casacionConcedida('Concede la casación'),
  casacionResuelta('Casación resuelta'),
  supremo('Tribunal Constitucional'),
  consultaAprobada('Consulta aprobada'),
  agravioConcedido('Concede el agravio constitucional'),
  elevado('Eleva los autos'),
  bajada('Vuelve de la instancia superior'),
  cautelarConcedida('Concede la medida cautelar'),
  cautelarDenegada('Deniega la medida cautelar'),
  cautelarLevantada('Cambia la medida cautelar'),
  medidasProteccion('Medidas de protección'),
  requerimientoPago('Requiere el pago'),
  ejecucionForzada('Ejecución forzada'),
  liquidacion('Liquidación en traslado'),
  liquidacionAprobada('Aprueba la liquidación'),
  tasacion('Tasación en traslado'),
  remateConvocado('Convoca a remate'),
  remateDesierto('Remate desierto'),
  adjudicado('Bien adjudicado'),
  abandono('Declara el abandono'),
  archivo('Archivo del proceso'),
  conciliado('Acuerdo aprobado'),
  sinAcuerdo('Conciliación sin acuerdo'),
  desistimiento('Desistimiento'),
  suspendido('Proceso suspendido'),
  nulidad('Nulidad de lo actuado'),
  nulidadParcial('Anula una resolución'),
  incompetencia('Se declara incompetente'),
  avocamiento('Nuevo juez a cargo'),
  notificacionFallida('Notificación no diligenciada'),
  edictos('Notificación por edictos'),
  parteNueva('Cambio en las partes'),
  alegatos('Plazo para alegatos'),
  deposito('Depósito judicial'),
  apercibimientoEfectivo('Hace efectivo el apercibimiento'),
  correccion('Corrige o integra una resolución'),
  traslado('Traslado'),
  conocimiento('Puesta en conocimiento'),
  requerimiento('Requerimiento'),
  plazoAmpliado('Amplía el plazo'),
  pedidoDenegado('Pedido denegado'),
  pedidoConcedido('Pedido concedido'),
  // Penal.
  preliminares('Diligencias preliminares'),
  formalizacion('Formaliza la investigación'),
  noFormaliza('Archivo de la denuncia'),
  prorrogaInvestigacion('Prórroga de la investigación'),
  investigacionConcluida('Concluye la investigación'),
  acusacion('Acusación fiscal'),
  sobreseimientoPedido('Pedido de sobreseimiento'),
  sobreseido('Sobreseimiento'),
  enjuiciamiento('Auto de enjuiciamiento'),
  prisionPreventiva('Prisión preventiva'),
  prisionDenegada('Comparecencia'),
  contumacia('Contumacia o ausencia'),
  detencion('Orden de detención'),
  ceseDenegado('Deniega el cese de la prisión preventiva'),
  penaRevocada('Revoca la suspensión de la pena'),
  acusacionValida('Acusación saneada'),
  acusacionDevuelta('Devuelve la acusación al fiscal'),
  actorCivil('Actor civil constituido'),
  instruccion('Abre instrucción'),
  libertad('Ordena la libertad'),
  terminacionAnticipada('Terminación anticipada'),
  procesoInmediato('Proceso inmediato'),
  // Administrativo.
  actoAdministrativo('Resolución administrativa'),
  viaAgotada('Vía administrativa agotada'),
  coactiva('Ejecución coactiva'),
  // Sin consecuencias: de qué tratan lo dice su [Tema].
  decision('Decisión del juzgado'),
  presente('De trámite');

  const Hecho(this.etiqueta);
  final String etiqueta;
}

/// Lo que se pone en conocimiento de una parte.
enum Asunto {
  demanda('la demanda'),
  excepciones('las excepciones'),
  reconvencion('la reconvención'),
  tacha('la tacha u oposición'),
  nulidad('el pedido de nulidad'),
  apelacion('la apelación'),
  contradiccion('la contradicción'),
  liquidacion('la liquidación'),
  costas('la liquidación de costas y costos'),
  pericia('el informe pericial'),
  tasacion('la tasación'),
  desistimiento('el desistimiento'),
  reposicion('la reposición'),
  oposicion('la oposición'),
  acusacion('la acusación'),
  sobreseimiento('el pedido de sobreseimiento'),
  actorCivil('el pedido de constitución en actor civil'),
  abandono('el pedido de abandono'),
  medidas('las medidas solicitadas'),
  otro('lo presentado');

  const Asunto(this.nombre);
  final String nombre;
}

enum Fallo {
  fundada('Declara fundada la demanda'),
  fundadaEnParte('Declara fundada en parte la demanda'),
  infundada('Declara infundada la demanda'),
  improcedente('Declara improcedente la demanda'),
  condena('Condena'),
  absuelve('Absuelve'),
  confirma('Confirma lo resuelto'),
  confirmaEnParte('Confirma solo en parte lo resuelto'),
  revoca('Revoca lo resuelto'),
  anula('Anula lo resuelto');

  const Fallo(this.etiqueta);
  final String etiqueta;
}

enum ClaseEscrito {
  demanda('Demanda'),
  denuncia('Denuncia'),
  subsanacion('Subsanación'),
  contestacion('Contestación de la demanda'),
  excepciones('Excepciones'),
  reconvencion('Reconvención'),
  contradiccion('Contradicción'),
  absolucion('Absuelve traslado'),
  oposicion('Oposición'),
  tacha('Tacha u oposición a pruebas'),
  puntos('Propone puntos controvertidos'),
  pruebas('Ofrece o presenta pruebas'),
  alegatos('Alegatos'),
  informeOral('Pide informe oral'),
  apelacion('Apelación'),
  casacion('Casación'),
  agravio('Agravio constitucional'),
  queja('Queja'),
  reposicion('Reposición'),
  nulidad('Pide nulidad'),
  cautelar('Pide medida cautelar'),
  liquidacion('Presenta liquidación'),
  observacion('Observa la liquidación o pericia'),
  ejecucion('Pide la ejecución'),
  consentida('Pide que se declare consentida'),
  rebeldia('Pide que se declare la rebeldía'),
  impulso('Impulso procesal'),
  cumple('Cumple un mandato'),
  pago('Acredita un pago o depósito'),
  reprogramacion('Pide reprogramar una audiencia'),
  desistimiento('Desistimiento'),
  actorCivil('Constitución en actor civil'),
  elevacion('Pide elevar los actuados'),
  reconsideracion('Recurso administrativo'),
  reclamacion('Reclamación tributaria'),
  apersonamiento('Apersonamiento'),
  copias('Pide copias'),
  otro('Escrito');

  const ClaseEscrito(this.etiqueta);
  final String etiqueta;
}

enum ClaseAudiencia {
  controlAcusacion('Audiencia de control de acusación', r'CONTROL DE (LA )?ACUSACION|AUDIENCIA PRELIMINAR'),
  controlSobreseimiento('Audiencia de control de sobreseimiento', r'(CONTROL|AUDIENCIA) DE(L)? SOBRESEIMIENTO'),
  controlPlazo('Audiencia de control de plazo', r'CONTROL DE(L)? PLAZO'),
  prision('Audiencia de prisión preventiva', r'(AUDIENCIA|REQUERIMIENTO)[^.;]{0,30}PRISION PREVENTIVA'),
  tutela('Audiencia de tutela de derechos', r'TUTELA DE DERECHOS'),
  terminacion('Audiencia de terminación anticipada', r'TERMINACION ANTICIPADA'),
  incoacion('Audiencia de proceso inmediato', r'(INCOACION|JUICIO INMEDIATO|PROCESO INMEDIATO)'),
  lectura('Lectura de sentencia', r'LECTURA (INTEGRAL )?DE (LA )?SENTENCIA'),
  notificacion('Notificación de la sentencia', r'(NOTIFICACION|ENTREGA) DE (LA )?SENTENCIA'),
  juicio('Juicio oral', r'JUICIO ORAL|JUZGAMIENTO ORAL|CITACION A JUICIO|INICIO DE(L)? JUICIO'),
  conciliacion(
    'Audiencia de conciliación',
    r'(AUDIENCIA|SESION|DILIGENCIA)[^.;]{0,25}CONCILIACION|INVITACION[^.;]{0,20}CONCILI',
  ),
  juzgamiento('Audiencia de juzgamiento', r'JUZGAMIENTO'),
  unica('Audiencia única', r'AUDIENCIA UNICA|UNICA AUDIENCIA|AUDIENCIA (VIRTUAL |ESPECIAL )?UNICA'),
  pruebas(
    'Audiencia de pruebas',
    r'AUDIENCIA (VIRTUAL )?DE (ACTUACION DE )?PRUEBAS|ACTUACION DE PRUEBAS|SESION DE PRUEBAS',
  ),
  saneamiento('Audiencia de saneamiento', r'AUDIENCIA[^.;]{0,20}SANEAMIENTO'),
  casacion('Audiencia de casación', r'(AUDIENCIA|VISTA)[^.;]{0,25}CASACION'),
  apelacion('Audiencia de apelación', r'AUDIENCIA[^.;]{0,20}APELACION'),
  vista('Vista de la causa', r'VISTA DE LA CAUSA|FECHA (DE|PARA LA) VISTA|\bVISTA\b[^.;]{0,20}(DIA|FECHA)'),
  remate('Remate', r'REMATE|SUBASTA|CONVOCATORIA'),
  lanzamiento('Lanzamiento', r'LANZAMIENTO|DESCERRAJE|DESOCUPACION'),
  adn('Toma de muestras de ADN', r'TOMA DE MUESTRA|PRUEBA (DE )?(BIOLOGICA|ADN)|\bADN\b'),
  inspeccion('Inspección judicial', r'INSPECCION'),
  visita(
    'Visita o evaluación social o psicológica',
    r'(VISITA|EVALUACION|INFORME) (SOCIAL|PSICOLOGIC\w+)|EVALUAD[AO]S?\b|MULTIDISCIPLINARIO',
  ),
  informeOral('Informe oral', r'INFORME ORAL'),
  declaracion(
    'Declaración',
    r'DECLARACION|\bA DECLARAR\b|TESTIMONIAL|MANIFESTACION|REFERENCIAL|ENTREVISTA|CAMARA GESELL',
  ),
  especial('Audiencia', r'AUDIENCIA'),
  diligencia('Diligencia', r'DILIGENCIA|COMPARECENCIA|CITACION|JUNTA');

  const ClaseAudiencia(this.etiqueta, this.patron);
  final String etiqueta;
  final String patron;
}

/// Convocatoria a una audiencia o diligencia.
class Citacion {
  const Citacion(this.clase, {this.fecha, this.conHora = false, this.lugar, this.reprogramada = false, this.reparo});

  final ClaseAudiencia clase;

  /// Sin fecha, el texto no la dice.
  final DateTime? fecha;
  final bool conHora;
  final String? lugar;
  final bool reprogramada;

  /// Algo que no cuadra: el día de la semana, más de una fecha…
  final String? reparo;
}

/// Un actuado ya leído.
class ActoLeido {
  ActoLeido._({
    required this.id,
    required this.fecha,
    required this.texto,
    required this.normal,
    required this.origen,
    required this.hechos,
    required this.escritos,
    required this.terminos,
    this.notificado,
    this.casilla = false,
    this.resolucion,
    this.citaciones = const [],
    this.destino,
    this.autor,
    this.propio = false,
    this.asunto,
    this.fallo,
    this.apercibimiento,
    this.efectoSuspensivo,
    this.manual = false,
    this.decidido = '',
    this.acto = '',
    this.tema,
    this.archivo,
    this.delArchivo = false,
    this.ilegible = false,
  });

  final String id;
  final DateTime fecha;
  final String texto;
  final String normal;

  /// El texto sin lo condicional, los pedidos ni los apercibimientos.
  final String decidido;
  final OrigenActo origen;
  final Set<Hecho> hechos;
  final Set<ClaseEscrito> escritos;
  final List<Termino> terminos;

  /// Cuándo se notificó, si consta.
  final DateTime? notificado;
  final bool casilla;

  /// «CUATRO», «12».
  final String? resolucion;
  final List<Citacion> citaciones;
  final Destino? destino;

  /// Quién presentó el escrito; [Destino.contraria], si la nota dice «la
  /// contraparte».
  final Destino? autor;

  /// Lo presentó este estudio (lo dice una nota propia).
  final bool propio;
  final Asunto? asunto;
  final Fallo? fallo;
  final String? apercibimiento;
  final bool? efectoSuspensivo;

  /// Anotado a mano en el historial, no traído del CEJ.
  final bool manual;

  /// «AUTO», «DECRETO», «NOTA»…, como lo llama el CEJ.
  final String acto;

  /// De qué trata, si no abre plazos por sí mismo.
  final Tema? tema;

  /// Si su documento está aquí, falta traerlo o el CEJ no lo ofrece.
  final ArchivoEnCej? archivo;

  /// La sumilla no bastaba y se leyó la resolución adjunta.
  final bool delArchivo;

  /// Se miró el archivo y no se pudo sacar lo que decide.
  final bool ilegible;

  /// A quién se dirige la parte del actuado que trata de [mandato]. El mismo
  /// decreto puede mandar una cosa a cada uno.
  Destino? destinoDe(RegExp mandato) {
    final suyas = decidido.split(RegExp('[.;]')).where(mandato.hasMatch);
    return suyas.isEmpty ? destino : _leerDestino(suyas.join('; '));
  }

  /// El mismo actuado, con la fecha de notificación que consta en otra parte.
  ActoLeido conNotificacion(DateTime dia, {required bool casilla}) =>
      _con(this, notificado: dia, casilla: casilla, delArchivo: delArchivo);

  /// Con el texto y los datos de [otro], que es el mismo actuado leído de otra
  /// parte.
  ActoLeido _con(
    ActoLeido otro, {
    Set<Hecho>? hechos,
    DateTime? notificado,
    bool? casilla,
    Tema? tema,
    required bool delArchivo,
  }) => ActoLeido._(
    id: id,
    fecha: fecha,
    texto: texto,
    normal: otro.normal,
    decidido: otro.decidido,
    origen: origen,
    hechos: hechos ?? otro.hechos,
    escritos: escritos,
    terminos: otro.terminos,
    notificado: notificado ?? this.notificado,
    casilla: casilla ?? this.casilla,
    resolucion: resolucion ?? otro.resolucion,
    citaciones: otro.citaciones,
    destino: otro.destino ?? destino,
    autor: autor,
    propio: propio,
    asunto: otro.asunto ?? asunto,
    fallo: otro.fallo ?? fallo,
    apercibimiento: otro.apercibimiento ?? apercibimiento,
    efectoSuspensivo: otro.efectoSuspensivo ?? efectoSuspensivo,
    manual: manual,
    acto: acto,
    tema: tema ?? otro.tema ?? this.tema,
    archivo: archivo,
    delArchivo: delArchivo,
    ilegible: ilegible,
  );

  Citacion? get citacion => citaciones.firstOrNull;
  bool get delOrgano => origen == OrigenActo.organo;
  bool tiene(Hecho h) => hechos.contains(h);
  bool alguno(Set<Hecho> hs) => hechos.any(hs.contains);

  /// Para nombrarlo: «la Res. CUATRO», «el escrito del 10/12/2026».
  String get nombre =>
      resolucion == null ? (origen == OrigenActo.escrito ? 'el escrito' : 'el actuado') : 'la Res. $resolucion';
}

bool _hay(String s, String patron) => RegExp(patron).hasMatch(s);

final _propio = RegExp(
  r'^(SE )?(PRESENT(E|AMOS|O|ADA|ADO|ADAS|ADOS)|INGRES(E|AMOS|O|ADA|ADO)|INTERPUS(E|IMOS|O)|INTERPUEST[AO]|ENVI(E|AMOS|O|ADA|ADO)|'
  r'REMIT(I|IMOS|IO|IDA|IDO|IDAS|IDOS)|CONTEST(E|AMOS|ADA)|APEL(E|AMOS)|SUBSAN(E|AMOS|ADA|ADO)|ABSOLV(I|IMOS)|ABSUELT[AO]|CUMPL(I|IMOS)|'
  r'SOLICIT(E|AMOS|ADA|ADO)|PEDI(MOS|DO|DA)?|FORMUL(E|AMOS|ADA|ADO)|NOS APERSONAMOS|ME APERSONE|SEGUNDO ENVIO|'
  r'(DEMANDA|CONTESTACION|APELACION|DENUNCIA|ESCRITO|RECURSO|SUBSANACION)[^.;:]{0,60}(PRESENTAD|INGRESAD|INTERPUEST|ENVIAD)[AO])',
);
final _ajeno = RegExp(
  r'(CONTRAPARTE|CONTRARIA|OTRA PARTE|DEMANDAD[AO]|DEMANDANTE|EMPLAZAD[AO]|EJECUTAD[AO]|FISCAL\w*|DENUNCIAD[AO]|IMPUTAD[AO])\s+'
  r'(YA )?(PRESENT|CONTEST|APEL|INTERPUS|ABSOLV|SUBSAN|DEDUJ|SOLICIT|FORMUL|INGRES)',
);
final _notifica = RegExp(
  r'(?<!SIN )(?<!NO )NOTIFICAD[AO]S?\b|\b(NOS|ME) NOTIFIC|\bNOTIFICARON\b|SE NOTIFICO|RECIB(I|IMOS|IDA|IDO|IO)[^.;]{0,30}(CEDULA|RESOLUCION|SENTENCIA|'
  r'NOTIFICACION|AUTO|DISPOSICION|CARTA|MULTA|PAPELETA|MANDATO|DEMANDA)|'
  r'LLEGO[^.;]{0,20}(CEDULA|RESOLUCION|SENTENCIA|NOTIFICACION|AUTO|MANDATO|ADMISORIO|CARTA|MULTA|PAPELETA|CITACION|DEMANDA)|INGRESO A (LA )?CASILLA|'
  r'^(CEDULA DE )?NOTIFICACION (DE|DEL)\b',
);
final _organo = RegExp(
  r'\b(SALIO|LLEGO|EMITIERON|EMITIO|HAY|DICTARON)( LA| UNA| UN| EL)?( NUEVA| NUEVO)? (RESOLUCION|AUTO|SENTENCIA|DECRETO|MANDATO|PROVEIDO)\b|'
  r'^INVITACION\b|\bCITACION\b|^MANDATO\b|^ADMISORIO\b|'
  r'\bRES(OLUCION)?\b\.? ?(N|NRO|NUM|JUDICIAL|DIRECTORAL|DE)|\b(AUTO|DECRETO|PROVEIDO|DISPOSICION|PROVIDENCIA|SENTENCIA|CEDULA|JUZGADO|JUEZ|JUEZA|SALA|FISCAL(IA)?)\b|'
  r'\bSE (CITA|ADMITE|DECLARA|CORRE|CONCEDE|FIJA|PROGRAMA|REPROGRAMA|SENALA|DISPONE|ORDENA|REQUIERE|SUSPENDE|RESUELVE|TIENE)\b|'
  r'\b(ADMITID[AO]|DECLARAD[AO]|CONCEDID[AO]|PROGRAMAD[AO]|REPROGRAMAD[AO]|CITAD[AO]S?|FIJAD[AO]|SENALAD[AO])\b|'
  r'\bNOTIFICAD[AO]|\bAUDIENCIA\b|\bINADMISIBLE\b|\bIMPROCEDENTE\b|\bTRASLADO\b|\bREMATE\b|\bACTA DE\b|\bVISTA DE LA CAUSA\b|\bCOACTIV',
);
final _sinRelevancia = RegExp(
  r'^(REUNION|LLAMADA|LLAME|ENTREVISTA|PRIMERA ENTREVISTA|APERTURA|CONTRATO|CLIENTE|SE CONVERSO|COORDINACION|WHATSAPP|CORREO|PAGO DE HONORARIOS|'
  r'HONORARIOS|REVISION DEL|VISITA AL)',
);

/// Lee un actuado del historial. Si la sumilla no basta y se tiene la parte
/// resolutiva de su documento, se completa con ella.
ActoLeido leerActo(Actuacion a) {
  final sumilla = _leer(a);
  final extracto = a.extracto ?? '';
  if (extracto.isEmpty || !sumilla.delOrgano) return sumilla;
  return _completar(sumilla, _leer(a, documento: extracto));
}

/// Si conviene mirar el documento: la sumilla no dice qué se decide, o se calla
/// el plazo, la fecha o el sentido.
bool faltaDocumento(Actuacion a) {
  final s = _leer(a);
  if (!s.delOrgano || _interno.hasMatch(s.acto)) return false;
  return s.hechos.every(_generico.contains) ||
      s.fallo == null && s.alguno(_conFallo) ||
      s.tiene(Hecho.audienciaCitada) && s.citaciones.every((c) => c.fecha == null) ||
      s.terminos.isEmpty && s.alguno(_conPlazo);
}

const _conFallo = {Hecho.sentencia, Hecho.sentenciaVista, Hecho.autoVista};

/// Dicen poco: que hay un trámite, o que se decidió algo.
const _generico = {Hecho.presente, Hecho.decision, Hecho.conocimiento, Hecho.actoAdministrativo};

/// Los que mandan hacer algo en un plazo.
const _conPlazo = {
  Hecho.demandaInadmisible,
  Hecho.contestacionInadmisible,
  Hecho.escritoInadmisible,
  Hecho.demandaAdmitida,
  Hecho.mandatoEjecutivo,
  Hecho.mandatoEjecucion,
  Hecho.traslado,
  Hecho.requerimiento,
  Hecho.requerimientoPago,
  Hecho.liquidacion,
  Hecho.tasacion,
  Hecho.pericia,
  Hecho.plazoAmpliado,
  Hecho.alegatos,
};

/// La sumilla manda: el documento solo cubre lo que ella calla.
ActoLeido _completar(ActoLeido s, ActoLeido d) {
  if (s.hechos.every(_generico.contains)) {
    // Un oficio o una nota no deciden, diga lo que diga lo que llevan adjunto.
    if (_interno.hasMatch(s.acto)) return s;
    if (d.hechos.any((h) => !_generico.contains(h))) return s._con(d, delArchivo: true);
    final tema = s.tema == null || s.tema!.dudoso ? d.tema : null;
    if (tema == null || tema.dudoso) return s;
    return s._con(s, hechos: s.hechos.isEmpty ? d.hechos : s.hechos, tema: tema, delArchivo: true);
  }
  final comunes = s.hechos.intersection(d.hechos);
  final faltaFallo = s.fallo == null && d.fallo != null && s.alguno(_conFallo);
  final faltaFecha =
      s.citaciones.every((c) => c.fecha == null) && d.citaciones.any((c) => c.fecha != null && c.conHora);
  final faltaPlazo = s.terminos.isEmpty && d.terminos.isNotEmpty && comunes.any(_conPlazo.contains);
  if (!faltaFallo && !faltaFecha && !faltaPlazo) return s;
  // Los hechos siguen siendo los de la sumilla, salvo la audiencia que fija.
  return s._con(d, hechos: {...s.hechos, if (faltaFecha) Hecho.audienciaCitada}, delArchivo: true);
}

/// Actos que dejan constancia o llevan el expediente de un sitio a otro: no
/// deciden nada, aunque nombren una sentencia.
final _interno = RegExp(
  r'^(NOTA|OFICIO|RAZON|CONSTANCIA|CARGO|INFORME|CERTIFICA\w*|NOTIFICACION|CEDULA|LEGAJO|GUIA|HOJA|DICTAMEN|OPINION|VOTO|REMISION|ENTREGA|'
  r'RECEPCION|EXHORTO|CUADERNO|PARTE|BOLETIN|LISTADO|ESCANEO|DIGITALIZACION)\b',
);

/// Lo que uno de esos actos sí puede contar.
const _deInternos = {
  Hecho.elevado,
  Hecho.bajada,
  Hecho.enDespacho,
  Hecho.audienciaCitada,
  Hecho.audienciaFrustrada,
  Hecho.audienciaRealizada,
  Hecho.remateConvocado,
  Hecho.notificacionFallida,
  Hecho.edictos,
  Hecho.deposito,
  Hecho.avocamiento,
  Hecho.pericia,
};

ActoLeido _leer(Actuacion a, {String? documento}) {
  var texto = a.texto.trim();
  String? acto, resolucion;
  final cej = a.delCej || texto.startsWith('CEJ · ');
  if (cej) {
    // «CEJ · AUTO · Res. CUATRO — sumilla. descripción (fojas 3)».
    final corte = texto.indexOf(' — ');
    final cabeza = (corte < 0 ? texto : texto.substring(0, corte)).split(' · ').skip(1).toList();
    // El acto va primero, y puede llamarse también «RESOLUCIÓN».
    if (cabeza.length > 1) {
      (acto, resolucion) = (cabeza.first, cabeza.last);
    } else if (cabeza.firstOrNull case final unico?) {
      final numero = RegExp(r'^Res(oluci[oó]n)?\.? \S', caseSensitive: false).hasMatch(unico);
      (acto, resolucion) = numero ? (null, unico) : (unico, null);
    }
    texto = corte < 0 ? '' : texto.substring(corte + 3).replaceFirst(RegExp(r'\s*\(fojas [^)]*\)$'), '');
    // Quién del juzgado lo subió al sistema no dice nada del proceso.
    texto = texto.replaceFirst(RegExp(r'\b(INGRESADO|DESCARGADO) POR:.*$', caseSensitive: false), '').trim();
    resolucion = resolucion
        ?.replaceFirst(RegExp(r'^Res(oluci[oó]n)?\.?\s*(N[°º.]*\s*)?', caseSensitive: false), '')
        .trim();
  }
  if (documento != null) texto = documento;
  final normalActo = normalizar(acto ?? '');
  final cuerpo = normalizar(texto);
  final normal = [normalActo, cuerpo].where((s) => s.isNotEmpty).join('. ');
  resolucion ??= RegExp(r'\bRES(?:OLUCION)?\b\.?\s*(?:N\b\.?|NRO\b\.?|NUMERO)?\s*(\d{1,4}|[A-Z]+)\b')
      .firstMatch(cuerpo)
      ?.group(1);
  if (resolucion != null && !RegExp(r'^\d+$').hasMatch(resolucion) && !cej) {
    // «resolución que agota la vía» no lleva número.
    if (!_numeroResolucion.hasMatch(resolucion)) resolucion = null;
  }

  // El organigrama: escrito de parte, resolución del órgano o nota suelta.
  final OrigenActo origen;
  var propio = false;
  if (cej) {
    origen =
        normalActo.startsWith('ESCRITO') || normalActo.startsWith('DEMANDA') || normalActo.startsWith('OFICIO DE PARTE')
        ? OrigenActo.escrito
        : OrigenActo.organo;
  } else if (_sinRelevancia.hasMatch(cuerpo) && !_notifica.hasMatch(cuerpo)) {
    origen = OrigenActo.nota;
  } else if (_notifica.hasMatch(cuerpo)) {
    origen = OrigenActo.organo;
  } else if (_ajeno.hasMatch(cuerpo)) {
    origen = OrigenActo.escrito;
  } else if (_propio.hasMatch(cuerpo)) {
    origen = OrigenActo.escrito;
    propio = true;
  } else if (_organo.hasMatch(cuerpo)) {
    origen = OrigenActo.organo;
  } else {
    origen = OrigenActo.nota;
  }

  if (origen != OrigenActo.organo) {
    return ActoLeido._(
      id: a.id,
      fecha: a.fecha,
      texto: a.texto,
      normal: normal,
      origen: origen,
      manual: !cej,
      hechos: const {},
      escritos: origen != OrigenActo.escrito
          ? const {}
          : switch (_leerEscrito(cuerpo.isEmpty ? normal : cuerpo)) {
              final e when normalActo.startsWith('DEMANDA') => {
                ...e.difference(const {ClaseEscrito.otro}),
                ClaseEscrito.demanda,
              },
              final e => e,
            },
      terminos: const [],
      resolucion: resolucion,
      autor: origen != OrigenActo.escrito
          ? null
          : !cej && !propio && _hay(cuerpo, r'CONTRAPARTE|CONTRARIA|OTRA PARTE')
          ? Destino.contraria
          : _autor(cuerpo),
      propio: propio,
      acto: normalActo,
      archivo: a.documento,
      ilegible: a.extracto == '',
      tema: origen == OrigenActo.escrito ? temaDeEscrito(cuerpo.isEmpty ? normal : cuerpo) : null,
    );
  }

  // «Bajo apercibimiento de declararse rebelde» es una amenaza, no un hecho; y
  // lo que alguien solicita tampoco está decidido.
  String? apercibimiento;
  final decide = normal
      .replaceAllMapped(RegExp(r'BAJO\s+(?:EXPRESO\s+)?APERCIBIMIENTO(?:\s+(DE|QUE)\s+([^.;]*)|\s+[^.;,]*)?'), (m) {
        apercibimiento ??= m[2]?.trim();
        return ' ';
      })
      // «Consentida que sea la presente, archívese»: aún no ha pasado.
      .replaceAll(
        RegExp(
          r'\b(Y )?(ORDEN\w+ |DISPON\w+ )?(EL )?ARCHIV(ESE|AR|O|AMIENTO)\b[^.;]{0,60}?(?=\b(UNA VEZ|CONSENTIDA|FIRME|EJECUTORIADA|DE QUEDAR|SI NO FUER)\b)',
        ),
        ' ',
      )
      .replaceAll(
        RegExp(
          r'\b(UNA VEZ( QUE)? |DE |SI )?(SE ENCUENTRE |QUEDE |QUEDAR |SEA )?(CONSENTIDA|FIRME|EJECUTORIADA)( (Y/O|O|Y) (EJECUTORIADA|CONSENTIDA|FIRME))?( (QUE )?(SEA|FUERE|QUEDE|ESTE))[^.;]*|'
          r'\b(UNA VEZ( QUE)?( SE ENCUENTRE| QUEDE| SEA)?|DE QUEDAR|SI NO FUER[AE] APELADA|DE NO SER APELADA)\b[^.;]*',
        ),
        ' ',
      )
      // «A la solicitud de consentida: no ha lugar».
      .replaceAll(
        RegExp(
          r'\b(A LA SOLICITUD|AL PEDIDO|A LO SOLICITADO|EN CUANTO AL PEDIDO|RESPECTO (AL|DEL) PEDIDO|RESPECTO (A|DE) LA SOLICITUD)\b[^.;:]{0,80}:(?![^.;]{0,20}TRASLADO)',
        ),
        ' ',
      )
      .replaceAll(
        RegExp(
          r'(?<!(COMO|CONFORME)( LO)?( SE)? )\b(SOLICIT(A|AN|ANDO|O|ARON)|PID(E|EN|IENDO|IO)|PETICIONA)\b[^.;:]*?(?=[.;:]|$|\bTRASLADO\b|\bTENGASE\b|\bNO HA LUGAR\b|\bA CONOCIMIENTO\b|\bIMPROCEDENTE\b|\bINFUNDAD)',
        ),
        ' ',
      );

  final fechas = leerFechas(normal, a.fecha);
  final citaciones = _leerCitaciones(decide, normal, fechas, a.fecha);
  // «Al segundo otrosí: improcedente» no rechaza la demanda que se admite en
  // el mismo auto: lo accesorio se lee aparte y no toca lo principal.
  final accesorio = [for (final m in _accesorio.allMatches(decide)) m[0]!];
  final sinAccesorio = decide.replaceAll(_accesorio, ' ');
  final principal = RegExp('[A-Z]{3}').hasMatch(sinAccesorio) ? sinAccesorio : decide;
  final fallo = _leerFallo(principal);
  final terminos = leerTerminos(normal);
  final asunto = _leerAsunto(principal) ?? _leerAsunto(decide);
  Set<Hecho> leer(String s, {String acto = '', required bool conPlazo, bool apercibido = false}) => _leerHechos(
    s,
    acto: acto,
    fallo: _leerFallo(s),
    citada: citaciones.isNotEmpty,
    hayPlazo: conPlazo,
    apercibido: apercibido,
    asunto: _leerAsunto(s),
  );
  bool conPlazo(String s) => leerTerminos(s).any((t) => t.unidad != UnidadPlazo.meses);
  final hechos = leer(
    principal,
    acto: normalActo,
    apercibido: apercibimiento != null || normal.contains('APERCIBIMIENTO'),
    conPlazo: accesorio.isEmpty ? terminos.any((t) => t.unidad != UnidadPlazo.meses) : conPlazo(principal),
  );
  if (principal != decide) {
    for (final x in accesorio) {
      final suyos = leer(x, conPlazo: conPlazo(x))..remove(Hecho.audienciaCitada);
      hechos.addAll(hechos.every(_menudo.contains) ? suyos : suyos.difference(_menudo));
    }
    if (hechos.length > 1) hechos.remove(Hecho.presente);
  }
  final interno = _interno.hasMatch(normalActo);
  if (interno) {
    hechos.retainAll(_deInternos);
    if (hechos.isEmpty) hechos.add(Hecho.presente);
  }

  // Lo que no encaja en ninguna regla se nombra al menos por su tema. En una
  // nota a mano solo sirve para el nombre: no se sabe quién la decide.
  var tema = temaDe(decide) ?? temaDe(normal);
  if (tema != null) {
    final soloTramite = hechos.isEmpty || hechos.length == 1 && hechos.contains(Hecho.presente);
    if (tema.dudoso) {
      const pedidos = {Hecho.pedidoDenegado, Hecho.pedidoConcedido};
      if (!hechos.every(pedidos.contains)) tema = null;
    } else if (soloTramite && cej) {
      hechos
        ..clear()
        ..add(tema.tramite || interno || normalActo.startsWith('DECRETO') ? Hecho.presente : Hecho.decision);
    }
  }

  // La fecha de notificación: la registrada, o la que dice la nota.
  DateTime? notificado = a.notificado;
  if (notificado == null && !cej && _notifica.hasMatch(cuerpo)) {
    // «Notificada el 7/12», «nos notificaron la sentencia el 7/12»; pero en
    // «notificada la resolución del 5/12» la fecha es de la resolución.
    final m = RegExp(r'NOTIFIC(AD[AO]S?|O|ARON)|RECIBID[AO]|RECIBI(MOS|O)?\b|LLEGO|CASILLA').firstMatch(cuerpo);
    final dicha = m == null
        ? null
        : leerFechas(cuerpo, a.fecha)
              .where(
                (f) =>
                    f.inicio >= m.end &&
                    f.inicio - m.end < 60 &&
                    !f.dia.isAfter(a.fecha) &&
                    RegExp(r'(\bEL( DIA( \w+)?)?|\b(CON|EN) FECHA|\bHOY,?)\s*$')
                        .hasMatch(cuerpo.substring(0, f.inicio)),
              )
              .firstOrNull;
    notificado = dicha?.dia ?? a.fecha;
  }

  return ActoLeido._(
    id: a.id,
    fecha: a.fecha,
    texto: a.texto,
    normal: normal,
    decidido: decide,
    origen: origen,
    manual: !cej,
    hechos: hechos,
    escritos: const {},
    terminos: terminos,
    resolucion: resolucion,
    notificado: notificado,
    casilla: a.notificado != null ? a.casilla : !cej && _hay(cuerpo, r'CASILLA|SINOE'),
    citaciones: citaciones,
    destino: _leerDestino(decide),
    asunto: asunto,
    fallo: fallo,
    apercibimiento: apercibimiento,
    efectoSuspensivo: _hay(decide, 'SIN EFECTO SUSPENSIVO')
        ? false
        : _hay(decide, 'EFECTO SUSPENSIVO')
        ? true
        : null,
    acto: normalActo,
    tema: tema,
    archivo: a.documento,
    ilegible: a.extracto == '',
  );
}

final _numeroResolucion = RegExp(
  r'^(UNO|DOS|TRES|CUATRO|CINCO|SEIS|SIETE|OCHO|NUEVE|DIEZ|ONCE|DOCE|TRECE|CATORCE|QUINCE|DIECI\w+|VEINT\w+|TREINTA|CUARENTA|CINCUENTA)$',
);

const _actora =
    r'(DEMANDANTES?|ACTORA?|ACCIONANTES?|EJECUTANTES?|DENUNCIANTES?|AGRAVIAD[AO]S?|SOLICITANTES?|TRABAJADORA?|PARTE CIVIL|ACTOR CIVIL|ALIMENTISTA|VICTIMA)';
const _demandada =
    r'(DEMANDAD[AO]S?|EMPLAZAD[AO]S?|EJECUTAD[AO]S?|OBLIGAD[AO]S?|CODEMANDAD[AO]S?|DENUNCIAD[AO]S?|IMPUTAD[AO]S?|ACUSAD[AO]S?|INVESTIGAD[AO]S?|REQUERID[AO]S?|ENTIDAD|PROCURADUR\w+)';
const _tercero =
    r'(PERIT[AO]S?|FISCAL(IA)?|MINISTERIO PUBLICO|OFICINA|POLICIA|COMISARIA|SUNARP|REGISTR\w+|BANCO|SECRETARI[AO]|ESPECIALISTA|ASISTENTE|EQUIPO|MARTILLER[AO]|TASADOR(ES)?|POSTOR(ES)?|ADJUDICATARI[AO]|CURADORA?|NOTARI[AO]|CENTRAL|MUNICIPALIDAD|RENIEC|SUNAT)';

Destino? _leerDestino(String s) {
  // Quien acepta el cargo es un perito, un curador o un martillero.
  if (_hay(s, r'ACEPT\w+[^.;]{0,12}\bCARGO') && !_hay(s, 'TRASLADO')) return Destino.tercero;
  // Se mira junto al mandato, no en todo el texto: la sumilla nombra a menudo
  // a las dos partes.
  final m = RegExp(
    r'(TRASLADO|REQUI\w+|REQUER\w+|REITER\w+|CUMPLA\w*|CONCED\w+|OTORG\w+|NOTIFIQUESE|CONOCIMIENTO|PRECIS\w+|SUBSAN\w+|PLAZO|ORDEN\w+|DISPON\w+|ABSUELVA|PRESENTE|PAGUE|ABONE|INDIQUE|ADJUNTE|ACREDITE|ACLARE|EXPRESE)\b[^.;]{0,110}',
  ).allMatches(s).map((m) => m[0]!).join(' | ');
  if (m.isEmpty) return null;
  // «Cumpla la secretaría con notificar a las partes»: es cosa del juzgado.
  if (RegExp(
    r'^(REQUI\w+|REQUER\w+|REITER\w+|CUMPLA\w*)( NUEVAMENTE)? (AL?|LA|EL|LOS)( (LA|LOS|EL))?( SENORA?)? (SECRETARI\w+|ESPECIALISTA|ASISTENTE|PERIT\w+|MARTILLER\w+|CENTRAL|EQUIPO|NOTIFICADOR\w*|CURSOR\w*|SALA|JUZGADO|FISCALIA|COMISARIA)\b',
  ).hasMatch(m)) {
    return Destino.tercero;
  }
  if (_hay(
    m,
    r'\b(LAS|AMBAS|A LAS) PARTES|SUJETOS PROCESALES|PARTES PROCESALES|PARTES APERSONADAS|DEMAS PARTES|ABOGADOS DE LAS PARTES',
  )) {
    return Destino.ambas;
  }
  if (_hay(m, r'\b(PARTE )?CONTRARIA\b|\bOTRA PARTE\b|\bCONTRAPARTE\b')) return Destino.contraria;
  final a = RegExp('\\b(?:AL|A LA|A LOS|A LAS|LA|EL|DEL|DE LA)\\s+(?:PARTE\\s+)?$_actora\\b').firstMatch(m);
  final d = RegExp('\\b(?:AL|A LA|A LOS|A LAS|LA|EL|DEL|DE LA)\\s+(?:PARTE\\s+)?$_demandada\\b').firstMatch(m);
  // «A LA PARTE …» señala al destinatario mejor que «DE LA PARTE …».
  // «Cumpla la demandada con reponer al trabajador»: manda el sujeto.
  final directo = RegExp(
    '\\b(?:CUMPLA\\w*|REQUI\\w+|REQUER\\w+|REITER\\w+|TRASLADO|CONCED\\w+|OTORG\\w+|PLAZO|ABSUELVA|PRECISE|SUBSANE|PAGUE|ABONE|INDIQUE|ADJUNTE|ACREDITE|ACLARE|EXPRESE|PRESENTE|(?:ORDEN|DISPON)\\w+ QUE)'
    '(?: (?:NUEVAMENTE|POR \\w+ VEZ|QUE|PARA QUE))? (?:AL|A LA|A LOS|A LAS|EL|LA|LOS|LAS) (?:PARTE )?(?:($_actora)|($_demandada))\\b',
  ).firstMatch(m);
  if (directo != null) return directo[1] != null ? Destino.actora : Destino.demandada;
  if (a == null && d == null) {
    // «Cumpla el perito con aceptar el cargo»: no es para las partes.
    final t = RegExp(
      '^(REQUI\\w+|REQUER\\w+|CUMPLA\\w*)( (NUEVAMENTE|POR SEGUNDA VEZ))? (AL|A LA|A LOS|EL|LA|LOS)( SENORA?)? $_tercero\\b',
    ).hasMatch(m);
    return t ? Destino.tercero : null;
  }
  int peso(RegExpMatch m) => (m[0]!.startsWith('A') ? 0 : 1000) + m.start;
  if (a != null && d != null) return peso(a) <= peso(d) ? Destino.actora : Destino.demandada;
  if (a != null) return Destino.actora;
  if (d != null) return Destino.demandada;
  return null;
}

Destino? _autor(String s) {
  final m = RegExp(
    '^(?:ESCRITO\\s*(?:N?\\s*\\S+)?\\s*[:.-]?\\s*)?(?:DE LA |DEL |LA |EL )?(?:PARTE )?(?:($_actora)|($_demandada))\\b(?! (DE|CONTRA|EN)\b)',
  ).firstMatch(s);
  if (m != null) return m[1] != null ? Destino.actora : Destino.demandada;
  final por = RegExp(
    '(?:PRESENTAD[AO]|FORMULAD[AO]|INTERPUEST[AO]) POR (?:LA |EL )?(?:PARTE )?(?:($_actora)|($_demandada))',
  ).firstMatch(s);
  if (por != null) return por[1] != null ? Destino.actora : Destino.demandada;
  return null;
}

Asunto? _leerAsunto(String s) {
  final m = RegExp(r'TRASLADO|A? ?CONOCIMIENTO|PRONUNCIAMIENTO DE').firstMatch(s);
  if (m == null) return null;
  Asunto? en(String t) {
    for (final (patron, asunto) in [
      (r'EXCEPCI|DEFENSAS? PREVIA', Asunto.excepciones),
      (r'RECONVENCI|RECONVIEN', Asunto.reconvencion),
      (r'CONTRADICCI', Asunto.contradiccion),
      (r'COSTAS|COSTOS', Asunto.costas),
      (r'LIQUIDACI|DEVENGAD|INTERESES LEGALES', Asunto.liquidacion),
      (r'TASACI', Asunto.tasacion),
      (r'PERICI|DICTAMEN|PERITO|INFORME (PSICOLOG|SOCIAL|REVISORIO|CONTABLE)', Asunto.pericia),
      (r'ACUSACI|ACUSATORI', Asunto.acusacion),
      (r'SOBRESEI', Asunto.sobreseimiento),
      (r'ACTOR CIVIL', Asunto.actorCivil),
      (r'APELACI|EXPRESION DE AGRAVIOS|RECURSO IMPUGNATORIO', Asunto.apelacion),
      (r'NULIDAD', Asunto.nulidad),
      (r'TACHA', Asunto.tacha),
      (r'DESISTI', Asunto.desistimiento),
      (r'REPOSICI', Asunto.reposicion),
      (r'ABANDONO', Asunto.abandono),
      (r'OPOSICI', Asunto.oposicion),
      (r'(MEDIDAS? DE PROTECCION|VARIACION|LEVANTAMIENTO)', Asunto.medidas),
      (r'\bDEMANDA\b(?! RECONVENCIONAL)', Asunto.demanda),
    ]) {
      if (RegExp(patron).hasMatch(t)) return asunto;
    }
    return null;
  }

  // Primero lo que sigue al «traslado»; si no, lo que lo precede en la frase.
  final despues = s.substring(m.end).split(RegExp(r'[.;]')).first;
  final antes = s.substring(0, m.start).split(RegExp(r'[;]')).last;
  return en(despues) ?? en(antes) ?? Asunto.otro;
}

Fallo? _leerFallo(String s) {
  // El recurso de nulidad del proceso penal antiguo.
  if (_hay(s, r'\bNO HA(BER|Y) NULIDAD EN')) return Fallo.confirma;
  if (_hay(s, r'\bHA(BER|Y) NULIDAD EN')) return Fallo.revoca;
  if (_hay(s, r'\bCONFIRM(A|AN|AR|ARON|ANDO|ESE|ADA|O)\b')) {
    return _hay(s, r'\bREVOC(A|AN|AR|ARON|ANDO)\b|CONFIRM\w+ (EN PARTE|PARCIALMENTE)|\bMODIFIC\w+')
        ? Fallo.confirmaEnParte
        : Fallo.confirma;
  }
  if (_hay(s, r'DE VISTA') && _hay(s, r'\bREVOC\w+') ||
      _hay(
        s,
        r'\bREVOC(A|AN|AR|ARON|ANDO|ESE|O)\b( EN PARTE)?,?( LA| EL)? (SENTENCIA|RESOLUCION|AUTO|APELAD|RECURRID|IMPUGNAD|VENID|EXTREMO|DECISION)',
      )) {
    return Fallo.revoca;
  }
  if (_hay(
    s,
    r'(NULA|INSUBSISTENTE|NULIDAD DE)( LA)? SENTENCIA|ANUL\w+[^.;]{0,20}SENTENCIA|DESAPR(UEB|OB)\w+[^.;]{0,25}(SENTENCIA|CONSULTA)',
  )) {
    return Fallo.anula;
  }
  if (_hay(s, r'\bCONDEN(A|AN|AR|ANDO|ATORIA|O|ESE)\b(?! (EN |DE |AL PAGO DE )?(COSTAS|COSTOS))')) return Fallo.condena;
  if (_hay(
    s,
    r'ABSOLUTORIA|\bABS(UELVE|OLVER|OLVIENDO|OLVIO)\b[^.;]{0,30}(ACUSAD|IMPUTAD|PROCESAD|DE LA ACUSACION|CARGOS)',
  )) {
    return Fallo.absuelve;
  }
  if (_hay(s, r'\bFUNDAD[AO] (SOLO )?EN PARTE|FUNDAD[AO] PARCIALMENTE|PARCIALMENTE FUNDAD[AO]|EN PARTE FUNDAD[AO]')) {
    return Fallo.fundadaEnParte;
  }
  // Una sentencia resuelve varias cosas: manda lo que dice de la demanda, no
  // de la excepción o la reconvención.
  final fallos = RegExp(r'\b(INFUNDAD|FUNDAD|IMPROCEDENTE)\w*').allMatches(s).toList();
  if (fallos.isEmpty) {
    return _hay(s, r'DISUELTO EL VINCULO|DISOLUCION DEL VINCULO|DECLAR\w+( EL)? DIVORCIO') ? Fallo.fundada : null;
  }
  Fallo de(RegExpMatch m) => switch (m[1]) {
    'FUNDAD' => Fallo.fundada,
    'INFUNDAD' => Fallo.infundada,
    _ => Fallo.improcedente,
  };
  final deLaDemanda = {
    for (final (i, m) in fallos.indexed)
      if (_hay(
        s.substring(m.end, i + 1 < fallos.length ? fallos[i + 1].start : s.length).split(RegExp(r'[.;]')).first,
        r'\b(DEMANDA|PRETENSION|ACCION|AMPARO|HABEAS)\b(?! RECONVENCIONAL)',
      ))
        de(m),
  };
  if (deLaDemanda.contains(Fallo.fundada)) return deLaDemanda.length == 1 ? Fallo.fundada : Fallo.fundadaEnParte;
  return deLaDemanda.firstOrNull ?? de(fallos.first);
}

List<Citacion> _leerCitaciones(String s, String normal, List<FechaLeida> todas, DateTime actoFecha) {
  final base = DateTime(actoFecha.year, actoFecha.month, actoFecha.day);
  final acto = RegExp(
    r'AUDIENCIA|VISTA DE LA CAUSA|\bVISTA\b|JUICIO ORAL|JUZGAMIENTO|INFORME ORAL|DILIGENCIA|INSPECCION|REMATE|SUBASTA|CONVOCATORIA|LANZAMIENTO|'
    r'CITACION A JUICIO|DESCERRAJE|TOMA DE MUESTRA|DECLARACION|TESTIMONIAL|MANIFESTACION|ENTREVISTA|LECTURA|INVITACION|COMPARECENCIA|SESION|JUNTA|EVALUACION|VISITA|\bADN\b',
  );
  final convoca = RegExp(
    r'\b(RE)?PROGRAM\w*|\bCITA\b|\bCITAR\b|\bCITE\w*|\bCITANDO\b|\bCITAD[AO]S?\b|\bCITACION\w*|\bSENAL\w*|\bFIJ\w*|\bCONVOC\w*|\bCONVOQ\w*|\bINVIT\w*|'
    r'PARA EL (DIA )?|A REALIZARSE|A LLEVARSE A CABO|SE REALIZARA|SE LLEVARA A CABO|SE LLEVE A CABO|TENDRA LUGAR|NUEVA FECHA|FECHA PARA|DIA Y HORA',
  );
  final reprogramada = _hay(s, r'REPROGRAM|NUEVA FECHA|NUEVO DIA');
  final noRealizada = _hay(
    s,
    r'\b(NO|SIN)( SE)?( HA| HUBO| PUDO| HABIENDOSE| HABERSE| HABER| HABIENDO)?( SIDO)? (REALIZA|LLEVA|REALIZO|LLEVO|INSTALA|INSTALO)\w*',
  );
  final realizada =
      !noRealizada &&
      _hay(
        s,
        r'(SE (LLEVO A CABO|REALIZO)|REALIZAD[AO]|ACTA (DE|DE LA)|CONCLUID[AO]|CULMINAD[AO])[^.;]{0,30}AUDIENCIA|AUDIENCIA[^.;]{0,40}(REALIZADA|SE REALIZO|SE LLEVO A CABO|CONCLUIDA)|SE (ACTUARON|ACTUO|ORALIZARON|DEBATIO|SANEO|DEBATIERON)',
      );
  final futuras = [
    for (final f in todas)
      if (!f.dia.isBefore(base)) f,
  ];
  // Una fecha igual a la del acto suele ser la suya propia, no la de la
  // audiencia, salvo que no haya otra.
  final posteriores = futuras.where((f) => f.dia.isAfter(base)).toList();
  final hora = leerHora(sinFechas(normal, todas));
  final candidatas = posteriores.isNotEmpty
      ? posteriores
      : futuras.where((f) => hora != null && convoca.hasMatch(normal)).toList();
  // «DECRETO: audiencia», sin más: cita, aunque no diga cuándo.
  final escueta = RegExp(
    r'^(AUTO|DECRETO|RESOLUCION|PROVIDENCIA)[^.]*\. ((SE )?((SENAL|FIJ|PROGRAM|REPROGRAM|CIT)\w* ?)?(A )?((LA |NUEVA )?FECHA( Y HORA)?|LAS PARTES|REPROGRAMACION)?( ?(DE |PARA )?(LA )?)?(AUDIENCIA|VISTA DE LA CAUSA)?|(AUDIENCIA|DILIGENCIA) (DE|PARA) [A-Z ]{3,60})\.?$',
  );
  if (candidatas.isEmpty &&
      escueta.hasMatch(s) &&
      _hay(s, 'AUDIENCIA|DILIGENCIA|FECHA|REPROGRAMACION|VISTA DE LA CAUSA|CIT(A|ESE|AR) A LAS PARTES')) {
    final clase = ClaseAudiencia.values.where((c) => _hay(s, c.patron)).firstOrNull;
    return [Citacion(clase ?? ClaseAudiencia.especial, reprogramada: reprogramada)];
  }
  // «No ha lugar a fijar audiencia», «suspéndase la audiencia programada»,
  // «tercera convocatoria: remate desierto».
  // «Cítese a declarar al investigado para el 18/12 a las 10».
  // Una fecha futura con hora es siempre una cita, diga lo que diga el resto.
  if (!acto.hasMatch(s) && (candidatas.isEmpty || hora == null)) return const [];
  final niega =
      candidatas.isEmpty &&
      !reprogramada &&
      _hay(
        s,
        r'(NO HA LUGAR|PRESCIND\w+|CARECE DE OBJETO|SIN EFECTO|SUSPEN\w+|CANCEL\w+|FRUSTR\w+)[^.;]{0,50}(AUDIENCIA|VISTA|DILIGENCIA|REMATE)|'
        r'(AUDIENCIA|VISTA|DILIGENCIA|REMATE)[^.;]{0,50}(SIN EFECTO|SUSPEND\w+|CANCEL\w+|FRUSTR\w+|NO SE (REALIZO|LLEVO))|DESIERT',
      );
  if (niega || (candidatas.isEmpty && (!convoca.hasMatch(s) || realizada))) return const [];
  if (candidatas.isEmpty &&
      !_hay(
        s,
        r'AUDIENCIA|VISTA DE LA CAUSA|JUICIO ORAL|CITACION A JUICIO|REMATE|INFORME ORAL|LANZAMIENTO|TOMA DE MUESTRA|INSPECCION|\bADN\b',
      )) {
    return const [];
  }

  ClaseAudiencia? claseEn(String t) => ClaseAudiencia.values.where((c) => RegExp(c.patron).hasMatch(t)).firstOrNull;
  final general = claseEn(s) ?? claseEn(normal) ?? ClaseAudiencia.diligencia;
  // Un acta nombra la audiencia que acaba y la que viene: manda la frase en
  // que está la fecha.
  ClaseAudiencia claseDe(FechaLeida? f) {
    if (f == null) return general;
    final antes = normal.substring(0, f.inicio);
    final desde = RegExp(r'[.;:] ').allMatches(antes).lastOrNull?.end ?? 0;
    final resto = normal.substring(f.fin);
    final hasta = f.fin + (RegExp(r'[.;] ').firstMatch(resto)?.start ?? resto.length);
    final propia = claseEn(normal.substring(desde, hasta));
    return propia == null || propia.index >= ClaseAudiencia.especial.index ? general : propia;
  }

  final lugar = _hay(normal, r'GOOGLE ?MEET|MEET\b')
      ? 'Virtual (Google Meet)'
      : _hay(normal, r'\bZOOM\b')
      ? 'Virtual (Zoom)'
      : _hay(normal, r'VIRTUAL|VIDEOCONFERENCIA|VIDEOLLAMADA')
      ? 'Virtual'
      : RegExp(r'SALA (DE AUDIENCIAS )?(N\.? ?|NRO\.? ?)?\d+[^,.;]{0,30}')
            .firstMatch(normal)
            ?.group(0)
            ?.replaceFirstMapped(RegExp(r'^(.)(.*)$'), (m) => '${m[1]}${m[2]!.toLowerCase()}');

  Citacion con(FechaLeida? f, {String? reparo, int? propia}) {
    final h = propia ?? hora;
    return Citacion(
      claseDe(f),
      fecha: f == null
          ? null
          : h == null
          ? f.dia
          : DateTime(f.dia.year, f.dia.month, f.dia.day, h ~/ 60, h % 60),
      conHora: f != null && h != null,
      lugar: lugar,
      reprogramada: reprogramada,
      reparo:
          reparo ??
          (f?.diaSemana == null
              ? null
              : 'El texto dice ${f!.diaSemana!.toLowerCase()}, pero esa fecha cae en otro día: compruébala.'),
    );
  }

  if (candidatas.isEmpty) return [con(null)];
  // Un remate puede traer la fecha de cada convocatoria.
  if (general == ClaseAudiencia.remate && candidatas.length > 1) return [for (final f in candidatas) con(f)];
  // «Conciliación el 4 de febrero y juzgamiento el 12 de marzo»: son dos.
  final clases = {for (final f in candidatas) claseDe(f)};
  if (!reprogramada && candidatas.length > 1 && clases.length == candidatas.length) {
    return [
      for (final (i, f) in candidatas.indexed)
        con(
          f,
          propia: leerHora(
            normal.substring(f.fin, i + 1 < candidatas.length ? candidatas[i + 1].inicio : normal.length),
          ),
        ),
    ];
  }
  final distintas = {for (final f in candidatas) f.dia};
  if (distintas.length == 1) return [con(candidatas.first)];
  // «La del 10 se reprograma para el 20»: vale la que sigue al verbo.
  final verbo = RegExp(r'REPROGRAM\w*|NUEVA FECHA|PARA EL|SENAL\w*|FIJ\w*|\bCITA\w*|PROGRAM\w*|CONVOC\w*')
      .allMatches(normal)
      .toList();
  FechaLeida? elegida;
  if (reprogramada) {
    final ultimo = RegExp(r'PARA EL|REPROGRAM\w*[^.;]{0,30}\bAL?\b|NUEVA FECHA').allMatches(normal).lastOrNull;
    elegida = candidatas.where((f) => ultimo != null && f.inicio >= ultimo.end - 1).firstOrNull ?? candidatas.last;
  } else {
    elegida = verbo.isEmpty
        ? candidatas.first
        : candidatas.where((f) => f.inicio >= verbo.first.start).firstOrNull ?? candidatas.first;
  }
  return [con(elegida, reparo: 'El texto trae más de una fecha: compruébala.')];
}

/// Lo que se provee de paso: los otrosíes, el domicilio, el cambio de juez.
final _accesorio = RegExp(
  r'\b(AL?|A LOS?|EN CUANTO AL|DEL|RESPECTO (AL|DEL))( [A-Z]+){0,2} OTROSI(ES)?\b[^.;]*|'
  r'\b(TENGASE|TENER|TIENE|TENIENDO)(SE)? POR (VARIAD|SENALAD)[AO][^.;]*(DOMICILIO|CASILLA)[^.;]*|'
  r'\bAVOC(ANDOSE|ARSE|ASE|A|AR|O|ANDO|ADO|ADA)\b[^.;]*',
);

/// Lo que un otrosí no añade a lo que ya decidió el auto.
const _menudo = {
  Hecho.pedidoDenegado,
  Hecho.pedidoConcedido,
  Hecho.presente,
  Hecho.conocimiento,
  Hecho.actoAdministrativo,
};

/// Desde que se cita hasta el final de la frase, salvo que en medio empiece
/// una decisión: «en la audiencia de la fecha, declara fundado…».
final _citacionEntera = RegExp(
  r'\b(CIT(A|AR|ESE|EN|ANDO|ANDOSE|ACION|ARON)|SENAL\w+|PROGRAM\w+|REPROGRAM\w+|CONVO(C|QU)\w+|FIJ\w+ (NUEVA )?(FECHA|DIA|HORA|AUDIENCIA)|(VIDEO)?AUDIENCIA|VISTA DE LA CAUSA)\b'
  r'((?!(?<!PARA )(?<!DE )\b(DECLARA|DECLARO|DECLARAR|DECLARARON|RESUELVE|RESOLVIO|DICTA|DICTO|DICTAR|IMPONE|IMPUSO|IMPONER|ORDENA|ORDENO|DISPONE|DISPUSO)\b)[^.;])*',
);

Set<Hecho> _leerHechos(
  String s, {
  required String acto,
  required Fallo? fallo,
  required bool citada,
  required bool hayPlazo,
  required bool apercibido,
  required Asunto? asunto,
}) {
  final r = <Hecho>{};
  bool hay(String p) => RegExp(p).hasMatch(s);
  void si(bool c, Hecho h) {
    if (c) r.add(h);
  }

  // Un mismo auto puede decidir algo y citar a una audiencia. «Audiencia de
  // prisión preventiva» no dicta la prisión, pero lo que se resuelve en las
  // demás frases sí cuenta: aquí queda el texto sin la citación.
  final decidido = citada ? s.replaceAll(_citacionEntera, ' ') : s;
  bool decide(String p) => RegExp(p).hasMatch(decidido);

  final sentencia =
      (acto.startsWith('SENTENCIA') ||
          hay(
            r'^SENTENCIA\b|\bSENTENCIA (N\b|NRO|NUM|DE VISTA|QUE (DECLARA|RESUELVE|CONDENA|ABSUELVE|ORDENA)|DECLAR|CONDENATORIA|ABSOLUTORIA|CONFORMADA|ANTICIPADA|FUNDADA|INFUNDADA|EMITIDA|DE PRIMERA|DE SEGUNDA)|'
            r'(?<!PARA )(?<!DE )(?<!SIN )(?<!HABIENDOSE )(?<!HABERSE )(?<!HABER )(?<!SE HA )\b(EMITE|EMITO|EMITID[AO]|EMITIO|EXPIDE|EXPIDO|EXPIDIO|EXPEDID[AO]|DICTA|DICTO|DICTADA|PRONUNCIA|LEYO|LEIDA)\s+(LA\s+)?SENTENCIA|\bFALLA\b|\bFALLO:|(NOTIFICAD|RECIBID)\w+[^.;]{0,20}\bSENTENCIA\b|LLEGO[^.;]{0,15}SENTENCIA|\bNOTIFIC(ARON|O)[^.;]{0,30}\bSENTENCIA\b(?! APELAD)|'
            r'\bFUNDAD[AO]( EN PARTE)?,?( LA)? DEMANDA|\bINFUNDADA( LA)? DEMANDA',
          )) &&
      !hay(r'^[^.;]{0,40}(PARA|DEJ\w+|EXPEDIT\w+)[^.;]{0,30}SENTENCIA') &&
      !(!acto.startsWith('SENTENCIA') &&
          hay(r'\b(CORR[EI]\w+|ACLAR\w+|INTEGR\w+|INSCRI\w+|CONSULTA\w*)[^.;]{0,40}SENTENCIA'));
  final vista =
      hay(r'SENTENCIA DE VISTA|AUTO DE VISTA|SALA (CIVIL|LABORAL|PENAL|SUPERIOR|MIXTA|DE FAMILIA|CONSTITUCIONAL)') ||
      fallo == Fallo.confirma ||
      fallo == Fallo.confirmaEnParte ||
      fallo == Fallo.revoca;
  final inadmisible = hay(r'INADMISIBLE|INADMISIBILIDAD');
  final rechaza = hay(
    r'\bRECHA[ZC]\w+|\bIMPROCEDEN\w+|\bNO (SE )?ADMIT\w+|POR NO (PRESENTAD|INTERPUEST|OFRECID|CONTESTAD|DEDUCID|PROPUEST|FORMULAD|SUBSANAD)\w+|DENIEG\w+|DENEG\w+|DESESTIM\w+',
  );

  // Recursos.
  const recurso = r'(APELACION|CASACION|RECURSO|QUEJA|AGRAVIO CONSTITUCIONAL|MEDIO IMPUGNATORIO)';
  final sobreRecurso = RegExp(
    '(INADMISIBLE|IMPROCEDEN\\w+|RECHA[ZC]\\w+|DENIEG\\w+|DENEG\\w+|NO CONCED\\w+|INFUNDAD\\w+)(?:(?! Y CONCED|, CONCED)[^.;]){0,45}$recurso|'
    'CASACION\\W{1,3}(INADMISIBLE|IMPROCEDEN\\w+|RECHA[ZC]\\w+)|^(AUTO )?CALIFICATORIO[^.]*\\. (INADMISIBLE|IMPROCEDEN\\w+|RECHA[ZC]\\w+)',
  ).firstMatch(s);
  // La queja no la concede quien denegó el recurso: solo la tramita.
  final soloQueja = hay('QUEJA') && !hay(r'CONCED\w+[^.;]{0,30}(APELACION|CASACION)');
  final anulado = hay(
    r'\bMAL CONCEDID|\bNUL(O|A|IDAD)\b[^.;]{0,45}(CONCESORIO|CONCESION|QUE CONCED)|(SIN EFECTO|INSUBSISTEN)\w*[^.;]{0,20}CONCES',
  );
  final concede = soloQueja || anulado
      ? null
      : RegExp(
          '(CONCED\\w+|ADMIT\\w+|TENGASE POR INTERPUEST\\w+|SE CONCEDE)[^.;]{0,60}$recurso|$recurso[^.;]{0,30}CALIDAD DE DIFERID|$recurso[^.;]{0,40}\\bCONCED\\w+|CONCED\\w+[^.;]{0,20}EFECTO SUSPENSIVO|'
          '(?<!IM)\\bPROCEDENTE\\b[^.;]{0,20}CASACION|\\bCONCESORIO\\b',
        ).firstMatch(s);
  final previo = hay(r'POR INTERPUEST\w+') && !hay('CONCED') && hay(r'SUBSAN|PREVIAMENTE|CUMPLA');
  if (hay(r'\b(IN)?FUNDAD\w+[^.;]{0,30}CASACION|\b(NO )?CASAR(ON)?\b') ||
      acto.contains('CASACION') && hay(r'\b(IN)?FUNDAD[AO]\b') ||
      hay(r'\bHA(BER|Y) NULIDAD EN')) {
    r.add(Hecho.casacionResuelta);
  } else if (hay(
    r'^(SENTENCIA|AUTO|RESOLUCION)( INTERLOCUTORIA)?\W{1,3}((SENTENCIA|AUTO|RESOLUCION)\W)?((DEL|EL) )?(TC|TRIBUNAL CONSTITUCIONAL)\b',
  )) {
    r.add(Hecho.supremo);
  } else if (anulado) {
    // La sala deja sin valor el concesorio: el recurso no llega a verse.
    if (!acto.startsWith('AUTO DE VISTA')) r.add(Hecho.recursoDenegado);
  } else if (previo) {
    r.add(Hecho.escritoInadmisible);
  } else if (sobreRecurso != null && !sentencia) {
    // Con plazo para subsanar, el recurso sigue vivo.
    r.add(inadmisible && (hayPlazo || hay('SUBSAN')) ? Hecho.escritoInadmisible : Hecho.recursoDenegado);
  } else if (concede != null) {
    si(
      true,
      hay('CASACION')
          ? Hecho.casacionConcedida
          : hay('AGRAVIO')
          ? Hecho.agravioConcedido
          : Hecho.apelacionConcedida,
    );
  }
  final recursoResuelto = r.isNotEmpty || anulado;

  // Sentencias.
  if (r.contains(Hecho.casacionResuelta) || r.contains(Hecho.supremo)) {
    // La Corte Suprema no dicta otra sentencia de vista: se lee aparte.
  } else if (hay(r'(APROB|APRUEB)\w+[^.;]{0,30}(SENTENCIA|RESOLUCION)? ?(CONSULTAD|ELEVADA EN CONSULTA|EN CONSULTA)')) {
    // «Desaprueba la sentencia consultada» la deja sin valor.
    r.add(hay(r'DESAPR(UEB|OB)') ? Hecho.sentenciaVista : Hecho.consultaAprobada);
  } else if (sentencia || (vista && fallo != null)) {
    if (vista) {
      r.add(
        sentencia || acto.startsWith('SENTENCIA') || hay(r'(CONFIRM|REVOC|ANUL|NULA)\w*[^.;]{0,25}SENTENCIA')
            ? Hecho.sentenciaVista
            : Hecho.autoVista,
      );
    } else {
      r.add(Hecho.sentencia);
    }
  }
  if (r.isEmpty && (acto.startsWith('AUTO DE VISTA') || acto.startsWith('RESOLUCION DE VISTA'))) {
    r.add(Hecho.autoVista);
  }
  final conSentencia = r.contains(Hecho.sentencia) || r.contains(Hecho.sentenciaVista) || r.contains(Hecho.autoVista);

  // Demanda.
  final cautelar = hay(
    r'DESAFECTA\w*|MEDIDA CAUTELAR|SOLICITUD CAUTELAR|\bEMBARGO\b|SECUESTRO|MEDIDA (INNOVATIVA|DE NO INNOVAR|TEMPORAL)|ANOTACION DE (LA )?DEMANDA|ASIGNACION ANTICIPADA|INHIBICION|(REGIMEN|TENENCIA|VISITAS)[^.;]{0,15}PROVISIONAL',
  );
  final contestacion = RegExp(
    r'\bA LA CONTESTACION[^.;:]{0,30}:[^;]{0,120}(SUBSAN|PREVIAMENTE)|(INADMISIBLE|RECHA[ZC]\w+|IMPROCEDEN\w+|POR NO)[^.;]{0,30}CONTESTA',
  ).hasMatch(s);
  final reconviene = hay(r'(INADMISIBLE|RECHA[ZC]\w+|IMPROCEDEN\w+)[^.;]{0,30}RECONVEN');
  if ((inadmisible || hay(r'\bA LA CONTESTACION[^.;:]{0,30}:[^;]{0,120}(SUBSAN|PREVIAMENTE)')) && !recursoResuelto) {
    if (contestacion) {
      r.add(Hecho.contestacionInadmisible);
    } else if (hay(r'INADMISIBLE[^.;]{0,45}\bDEMANDA\b') && !reconviene) {
      r.add(Hecho.demandaInadmisible);
    } else if (cautelar ||
        reconviene ||
        hay(
          r'INADMISIBLE[^.;]{0,45}(ESCRITO|EXCEPCI|TACHA|OPOSICI|CONTRADICCI|SOLICITUD|PEDIDO|NULIDAD|OFRECIMIENTO|ABSOLUCION)',
        )) {
      r.add(Hecho.escritoInadmisible);
    } else if (hay(r'INADMISIBLE[^.;]{0,25}(RECUSACI|ABSTENCI|INHIBI)')) {
      r.add(Hecho.pedidoDenegado);
    } else {
      r.add(Hecho.demandaInadmisible);
    }
  }
  if (rechaza && !recursoResuelto && !conSentencia && !inadmisible) {
    if (contestacion) {
      r.add(Hecho.contestacionRechazada);
    } else if (cautelar) {
      r.add(Hecho.cautelarDenegada);
    } else if (hay(
              r'(RECHA[ZC]\w+|IMPROCEDEN\w+|NO (SE )?ADMIT\w+|POR NO (PRESENTAD|SUBSANAD)\w+)[^.;]{0,40}\b(DEMANDA|QUERELLA|TERCERIA)\b(?! RECONVENCIONAL)',
            ) &&
            // «Improcedente el extremo de la demanda sobre…»: lo demás sigue.
            !hay(r'(RECHA[ZC]\w+|IMPROCEDEN\w+)[^.;]{0,15}\bEXTREMO') ||
        hay(r'RECHA[ZC]\w+ Y ARCHIV')) {
      r.add(Hecho.demandaRechazada);
    } else if (hay(r'IMPROCEDEN\w+[^.;]{0,30}(EXCEPCI|DEFENSAS? PREVIA)')) {
      r.add(Hecho.excepcionInfundada);
    } else {
      r.add(Hecho.pedidoDenegado);
    }
  }
  if (!inadmisible && !rechaza && !recursoResuelto) {
    final admite = hay(r'\bADMIT(E|IR|ESE|IDA|IENDO|EN|IO|IENDOSE|ASE)\b|\bADMISORIO\b|\bADMISION\b|ADMITIENDO');
    // «AUTO: admite a trámite» o «y admitirla»: la demanda se da por dicha.
    final admiteSola =
        RegExp(r'^AUTO[^.]*\. (RESUELVE:? )?(SE )?ADMI(TE|TIR|TASE|SION)( A TRAMITE)?( LA)?\.?$').hasMatch(s) ||
        hay(
          r'DEMANDA\b[^.;]{0,30}\bADMIT(IRLA|ASELA|ESELA|IENDOLA|ESE)\b|(DEMANDA|QUERELLA|TERCERIA)\b[^.;]{0,12}\bSE ADMIT',
        );
    si(admite && hay(r'RECONVENCI'), Hecho.reconvencionAdmitida);
    si(
      admiteSola ||
          // «Modificar el auto admisorio», «nulo el admisorio»: no admite nada nuevo.
          hay(r'\bADMISORIO\b|AUTO (DE )?ADMI') &&
              !hay(r'(MODIFI|CORR[EI][GJ]|INTEGR|ACLAR|\bNUL|CONTRA|SIN EFECTO)\w*[^.;]{0,30}ADMISORIO') ||
          hay(r'EMPLA(C|Z)\w+ ([A-Z]+ ){0,2}DEMANDAD\w+[^.;]{0,70}(CONTEST|OPOSICION|COMPARE|APERSON)') ||
          hay(r'\bADMIT(E|IR|ESE|IDA|IENDO|EN|IO|ASE)\b[^.;]{0,60}\bDEMANDA\b') &&
              !hay(r'ADMIT\w+[^.;]{0,25}CONTESTACI') ||
          hay(r'(\bDEMANDA\b[^.;]{0,30}ADMITIDA|ADMISION (A TRAMITE )?DE LA DEMANDA)') ||
          hay(
            r'\bADMIT(E|IR|ESE|IDA|IDO|EN|IO|ASE)\b( A TRAMITE)?,?( EL| LA| LAS)?( ACCION DE| PROCESO DE)? (PROCESO|ACCION|PRETENSION|HABEAS|AMPARO|TERCERIA|QUERELLA|DENUNCIA POR VIOLENCIA|EJECUCION DE|'
            r'SOLICITUD DE (SUCESION|RECTIFICACION|ADOPCION|INVENTARIO|INSCRIPCION|INTERDICCION|DESIGNACION|APOYO|SEPARACION|DIVORCIO|AUTORIZACION|PRUEBA ANTICIPADA|CAMBIO|ADICION|COMPROBACION|DECLARACION|CONVOCATORIA|PATRIMONIO|OFRECIMIENTO|CURATELA|TUTELA|DESAPARICION|AUSENCIA|MUERTE))',
          ),
      Hecho.demandaAdmitida,
    );
    si(
      admite && hay(r'(MEDIOS? PROBATORIOS?|MEDIOS? DE PRUEBA|PRUEBAS)') && !r.contains(Hecho.demandaAdmitida),
      Hecho.pruebasAdmitidas,
    );
  }
  si(
    (hay(r'TRASLADO[^.;]{0,30}\bDEMANDA\b') && asunto == Asunto.demanda && !hay('ABSUEL') ||
            // «Notificada la demanda»: si se notifica, es que se admitió.
            hay(r'\bNOTIFIC(AD[AO]S?|ARON|O)( DE| CON)?( LA)? DEMANDA\b')) &&
        !conSentencia &&
        !rechaza &&
        !inadmisible,
    Hecho.demandaAdmitida,
  );
  if (hay(r'MANDATO EJECUTIVO') &&
      !hay(r'(CONTRA|CONTRADICCION|NULIDAD|APELACION)[^.;]{0,20}MANDATO EJECUTIVO') &&
      !conSentencia) {
    r
      ..remove(Hecho.demandaAdmitida)
      ..add(Hecho.mandatoEjecutivo);
  } else if (hay(r'AUTO DE PAGO|PUESTA A COBRO') && !conSentencia) {
    r.add(Hecho.mandatoEjecutivo);
  } else if (hay(r'MANDATO DE EJECUCION') && !hay(r'CONTRADICCI') && !conSentencia) {
    r
      ..remove(Hecho.demandaAdmitida)
      ..add(Hecho.mandatoEjecucion);
  }
  si(
    hay(
          r'(POR|SIDO|DEMANDA) CONTESTAD[AO]\b|ADMIT\w+[^.;]{0,25}CONTESTACI|NOTIFICAD[AO] (DE |CON )?(LA )?CONTESTACI|(TRASLADO|TENGASE)[^.;]{0,25}CONTESTACI|CONTESTACION (DE (LA )?DEMANDA )?(ADMITIDA|CON EXCEPCION)',
        ) &&
        !hay(r'(NO|SIN) (HABER|HABERSE|HABIENDO|HABIENDOSE|HA|SE HA)?\s*(SIDO )?CONTESTA|POR NO CONTESTAD'),
    Hecho.contestacionAdmitida,
  );

  // Excepciones.
  if (hay(r'EXCEPCION(ES)?\b|DEFENSAS? PREVIA')) {
    final ampara = hay(
      r'\bFUNDAD\w+[^.;]{0,60}(EXCEPCI|DEFENSA)|(EXCEPCI|DEFENSA)[^.;]{0,40}\bFUNDAD\w+(?!( EN PARTE)? (LA DEMANDA|LA RECONVENCION|LA PRETENSION|EL RECURSO))',
    );
    final desestima = hay(
      r'\b(INFUNDAD|IMPROCEDENTE)\w*[^.;]{0,60}(EXCEPCI|DEFENSA)|(EXCEPCI|DEFENSA)[^.;]{0,60}INFUNDAD',
    );
    si(ampara, Hecho.excepcionFundada);
    si(desestima, Hecho.excepcionInfundada);
    if (!ampara &&
        !desestima &&
        !r.contains(Hecho.excepcionInfundada) &&
        !hay(
          r'POR ABSUELT|ABSUELTO|POR NO (DEDUC|PROPUEST|FORMULAD|PRESENTAD|INTERPUEST)|\bNO (HAY|EXISTEN|SE HAN) ',
        ) &&
        // El admisorio que recuerda el plazo para proponerlas no dice que existan.
        !(r.contains(Hecho.demandaAdmitida) && !hay(r'(DEDUC|PROPUEST|FORMULAD|INTERPUEST|DEDUJ)\w*')) &&
        (asunto == Asunto.excepciones ||
            hay(r'(DEDUC|PROP|FORMUL|INTERPUEST|DEDUJ|CON|DE LAS?) ?\w* ?(LAS? )?EXCEPCI') ||
            hayPlazo)) {
      r.add(Hecho.excepcionesDeducidas);
    }
    if (r.contains(Hecho.excepcionInfundada) || r.contains(Hecho.excepcionFundada)) {
      // Salvo que la sentencia resuelva de paso la excepción.
      if (!acto.startsWith('SENTENCIA')) r.remove(Hecho.sentencia);
      r.remove(Hecho.pedidoDenegado);
    }
    if (acto.startsWith('SENTENCIA')) r.removeAll(const {Hecho.excepcionInfundada, Hecho.excepcionesDeducidas});
  }

  si(
    hay(r'(?<!EN )REBELD') && !hay(r'(LEVANT|CES[AE]|SIN EFECTO|NO HA LUGAR|CONCLU)\w*[^.;]{0,30}REBELD'),
    Hecho.rebeldia,
  );
  si(
    hay(
      r'POR (SUBSANAD|CUMPLID|ABSUELT)[AO]S?|ABSUELTO EL TRASLADO|DAD[AO] POR CUMPLID|(DECLAR|TIEN|TENG)\w* CUMPLID[AO]',
    ),
    Hecho.subsanado,
  );
  final sanea = hay(
    r'SANEAD[AO]( EL)?( PRESENTE)? PROCESO|(DECLAR\w+|AUTO( DE)?|EXPID\w+) SANEA|SANEAMIENTO PROCESAL|RELACION (JURIDICA )?(PROCESAL )?(JURIDICA )?VALIDA|PROCESO SANEADO|SE SANEO|^AUTO[^.]*\. SANEAMIENTO( DEL PROCESO)?\.?$',
  );
  si(sanea && !hay(r'AUDIENCIA DE SANEAMIENTO'), Hecho.saneado);
  final puntos = hay(r'PUNTOS? CONTROVERTIDOS?');
  final proponer =
      puntos &&
      hay(r'(PROP(ONGA|ONER|ONGAN|OSICION|UESTA)\w*|PRESENT\w+|ALCANC\w+|FORMUL\w+)[^.;]{0,40}PUNTOS? CONTROVERTIDOS?');
  si(proponer, Hecho.proponerPuntos);
  si(
    puntos &&
        !proponer &&
        hay(
          r'(FIJ\w+|FIJACION|ESTABLEC\w+|DETERMIN\w+)[^.;]{0,40}PUNTOS? CONTROVERTIDOS?|PUNTOS? CONTROVERTIDOS?[^.;]{0,20}(FIJAD|:)',
        ),
    Hecho.puntosFijados,
  );
  si(hay(r'JUZGAMIENTO ANTICIPADO|PURO DERECHO|PRESCIND\w+[^.;]{0,40}AUDIENCIA'), Hecho.juzgamientoAnticipado);

  // Audiencias.
  final frustrada = hay(
    r'(FRUSTRAD|SUSPEND|SIN EFECTO|CANCEL|INCONCURRENCIA)\w*[^.;]{0,45}(AUDIENCIA|VISTA|DILIGENCIA|REMATE)|'
    r'(AUDIENCIA|VISTA DE LA CAUSA|DILIGENCIA)[^.;]{0,45}(NO SE (REALIZO|LLEVO|PUDO)|FRUSTR|SUSPEND|SIN EFECTO|CANCEL|INCONCURRENCIA)|'
    r'NO HABIENDOSE (REALIZAD|LLEVAD|INSTALAD)\w+|\bNO SE (REALIZO|LLEVO A CABO|INSTALO)[^.;]{0,20}(AUDIENCIA|VISTA|DILIGENCIA)',
  );
  si(frustrada, Hecho.audienciaFrustrada);
  final remate = hay(r'\bREMATE\b|SUBASTA|PRIMERA CONVOCATORIA|SEGUNDA CONVOCATORIA|TERCERA CONVOCATORIA');
  final desierto = remate && hay(r'DESIERT|SIN POSTOR|NO (HUBO|SE PRESENTARON) POSTOR');
  si(desierto, Hecho.remateDesierto);
  if (citada) r.add(remate && !hay('AUDIENCIA') ? Hecho.remateConvocado : Hecho.audienciaCitada);
  si(
    // El acta que cita a la siguiente prueba que esta se hizo.
    (!citada || acto.startsWith('ACTA') && !hay(r'REPROGRAM')) &&
        !frustrada &&
        !desierto &&
        !hay(
          r'\b(NO|SIN)( SE)?( HA| HUBO| PUDO| HABIENDOSE| HABERSE| HABER| HABIENDO)?( SIDO)? (REALIZA|LLEVA|REALIZO|LLEVO|INSTALA|INSTALO)',
        ) &&
        (hay(
              r'(INSTALAD?A LA|ACTA|SE (LLEVO A CABO|REALIZO)|REALIZAD[AO]|CONCLUID[AO]|CULMINAD[AO]|ASIST\w+ A)[^.;]{0,35}(AUDIENCIA|VISTA DE LA CAUSA|JUICIO)|'
              r'(AUDIENCIA|VISTA DE LA CAUSA)[^.;]{0,40}(REALIZADA|SE REALIZO|SE LLEVO A CABO|CONCLUIDA|CULMINADA)',
            ) ||
            (acto.startsWith('ACTA') || acto.startsWith('AUDIENCIA')) &&
                !hay(
                  r'SENTENCIA|INASISTENCIA|INCONCURRENCIA|CONTROL BIOMETRICO|\bENTREGA\b|LANZAMIENTO|DESALOJO|MINISTRACION|EMBARGO|INVENTARIO|NACIMIENTO|MATRIMONIO|DEFUNCION',
                )),
    Hecho.audienciaRealizada,
  );
  si(asunto == Asunto.pericia, Hecho.pericia);
  si(
    !conSentencia &&
        hay(
          r'(PARA|EXPEDITO\w*|LISTO\w*)[^.;]{0,25}(SENTENCIAR|EMITIR SENTENCIA|EXPEDIR SENTENCIA|DICTAR SENTENCIA|SENTENCIA\b|RESOLVER|SER RESUELT|EMITIR (EL )?(AUTO|PRONUNCIAMIENTO))|'
          r'(DEJ|PONG|INGRES|PAS)\w+[^.;]{0,30}DESPACHO|A DESPACHO|DEJ\w+ EN DESPACHO|AUTOS PARA|\bAL VOTO\b',
        ) &&
        !citada,
    Hecho.enDespacho,
  );

  // Firmeza e instancias.
  si(
    hay(r'CONSENTID[AO]|EJECUTORIAD[AO]|QUED\w+ FIRME|(CALIDAD|AUTORIDAD) DE COSA JUZGADA|DECLAR\w+ FIRME') &&
        !hay(r'NO (HA QUEDADO|ESTA|SE ENCUENTRA|HABER QUEDADO) (CONSENTID|FIRME|EJECUTORIAD)'),
    Hecho.consentida,
  );
  if (acto.startsWith('SENTENCIA')) r.remove(Hecho.consentida);
  if (r.contains(Hecho.consentida) &&
      hay(
        r'(NO HA LUGAR|IMPROCEDENTE)[^.;]*(CONSENTID|EJECUTORIAD)|(CONSENTID|EJECUTORIAD)[^.;]*(NO HA LUGAR|IMPROCEDENTE)|PENDIENTE DE NOTIFICA',
      )) {
    r.remove(Hecho.consentida);
  }
  if (r.contains(Hecho.consentida)) {
    r
      ..remove(Hecho.sentencia)
      ..remove(Hecho.subsanado);
  }
  si(
    (hay(r'\bELEV\w+[^.;]{0,60}(SUPERIOR|SALA|AUTOS|ACTUADOS|EXPEDIENTE|CUADERNO|CORTE|TRIBUNAL)') ||
            RegExp(r'\. (SE )?ELEV(ESE|ENSE|AR|A|ACION)\.?$').hasMatch(s)) &&
        !hay('CONSULTA'),
    Hecho.elevado,
  );
  si(
    hay(
          r'(DEVUEL\w+|DEVOLU\w+|BAJA\w*|POR RECIBID\w+|RETORN\w+)[^.;]{0,50}(SUPERIOR|SALA|AUTOS|INSTANCIA|CUADERNO|EXPEDIENTE)|CUMPLASE (CON )?(LO )?(EJECUTORIADO|DISPUESTO POR|RESUELTO POR|ORDENADO POR (EL|LA))|DEVUEL\w+[^.;]{0,40}ORIGEN',
        ) &&
        // Lo que vuelve del archivo, de la entidad o lo que aún se espera no es
        // el fallo del superior.
        !hay(
          r'ARCHIVO (CENTRAL|MODULAR|GENERAL)|EXPEDIENTE ADMINISTRATIVO|(HASTA|SOLICIT\w+|REQUI\w+|REITER\w+|PENDIENTE)[^.;]{0,40}DEVOLUCI|ANEXOS',
        ),
    Hecho.bajada,
  );

  // Cautelares y protección.
  if (cautelar && !r.contains(Hecho.cautelarDenegada) && !r.contains(Hecho.escritoInadmisible)) {
    if (hay(r'\bINFUNDAD\w+[^.;]{0,40}(MEDIDA|SOLICITUD|EMBARGO)') && !hay('OPOSICI')) {
      r
        ..add(Hecho.cautelarDenegada)
        ..remove(Hecho.sentencia);
    } else if (hay(
          r'(^|\. )(AUTO[^.]{0,12}\. )?(RESUELVE:? )?(EMBARGO|SECUESTRO) EN FORMA DE|\b(CONCED|DICT|OTORG|FUNDAD|FIJ|AMPLI|TRAB|TRAV|ADMIT|ORDEN|DISPON|DECRET|RENOV|PROCEDENTE)\w*[^.;]{0,60}(MEDIDA CAUTELAR|SOLICITUD CAUTELAR|EMBARGO|SECUESTRO|INNOVA|TEMPORAL|ANOTACION DE|ASIGNACION ANTICIPADA|INHIBICION|PROVISIONAL)',
        ) &&
        !hay(r'(LEVANT|OPOSICI|CADUC|CONVER)\w*|VARIA\w*[^.;]{0,45}(MEDIDA|EMBARGO|SECUESTRO|CAUTELAR|FORMA)')) {
      r.add(Hecho.cautelarConcedida);
      // El auto admisorio de alimentos puede fijar de paso la asignación
      // anticipada: la demanda sigue admitida y corre el plazo para contestar.
      final tambienDemanda = RegExp(
        r'\bADMIT\w*[^.;]{0,60}\bDEMANDA\b|TRASLADO[^.;]{0,30}\bDEMANDA\b|CONTEST\w+[^.;]{0,15}\bDEMANDA\b',
      ).hasMatch(s.replaceAll(RegExp(r'ANOTACION DE (LA )?DEMANDA'), 'ANOTACION'));
      if (!tambienDemanda) r.remove(Hecho.demandaAdmitida);
      if (!acto.startsWith('SENTENCIA')) {
        r.remove(Hecho.sentencia);
      } else if (r.contains(Hecho.sentencia)) {
        // La sentencia de alimentos suele cerrar la asignación provisional.
        r.remove(Hecho.cautelarConcedida);
      }
    }
  }
  si(
    decide(
          r'(DICT|OTORG|CONCED|DISPON|ORDEN|RATIFIC|PRORR|AMPLI|EMIT|FIJ|PROCEDENTE)\w*[^.;]{0,45}(MEDIDAS? DE PROTECCION|IMPEDIMENTO DE ACERCAMIENTO)|PROHI\w+[^.;]{0,30}ACERCA|CESE DE LA VIOLENCIA|^(AUTO[^.;]{0,15}\. ?)?MEDIDAS DE PROTECCION',
        ) &&
        !hay(r'(NO HA LUGAR|IMPROCEDENTE|LEVANT)[^.;]{0,40}PROTECCION'),
    Hecho.medidasProteccion,
  );

  // La sala se pronuncia sobre lo ya decidido, no lo decide de nuevo.
  if (r.contains(Hecho.autoVista) || r.contains(Hecho.sentenciaVista)) {
    r.removeAll(const {
      Hecho.cautelarConcedida,
      Hecho.cautelarDenegada,
      Hecho.demandaAdmitida,
      Hecho.excepcionesDeducidas,
    });
  }

  if (cautelar || hay(r'MEDIDAS? DE PROTECCION')) {
    si(
      decide(
            r'DESAFECTA|(LEVANT|VARI|CONVER|CONVIERT|CADUC|SUSTITU|DEJ\w* SIN EFECTO|CANCEL)\w*[^.;]{0,45}(MEDIDA|EMBARGO|SECUESTRO)|(?<!IN)FUNDAD\w+[^.;]{0,20}OPOSICI',
          ) &&
          !hay(r'(IMPROCEDENTE|INFUNDAD|NO HA LUGAR|DENIEG|INADMISIBLE)') &&
          !r.contains(Hecho.cautelarConcedida) &&
          asunto == null,
      Hecho.cautelarLevantada,
    );
  }

  // Ejecución.
  final requiere = hay(
    r'REITER\w+[^.;]{0,40}CUMPLIMIENTO|\bREQUI\w+|\bREQUERIR\w*|\bCUMPLA[N]?\b|CUMPLASE CON\b(?! LO (EJECUTORIADO|RESUELTO POR|DISPUESTO POR|ORDENADO POR))',
  );
  si(
    hay(r'LIQUIDACI') &&
        !hay(r'(APRUEB|APROB|DESAPR)\w+[^.;]{0,30}LIQUIDACI') &&
        (asunto == Asunto.liquidacion || hay(r'LIQUIDACI[^.;]{0,60}(OBSERV|CONOCIMIENTO)')),
    Hecho.liquidacion,
  );
  si(
    hay(
          r'\b(APRUEB|APROB)\w+[^.;]{0,40}(LIQUIDACI|COSTAS|COSTOS|DEVENGAD|INTERESES|INFORME (PERICIAL|REVISORIO)|PERICIA)|LIQUIDACI[^.;]{0,25}\bAPROBAD|'
          r'\b(FIJ|REGUL|DETERMIN)\w*[^.;]{0,20}\b(COSTAS|COSTOS)\b',
        ) &&
        !conSentencia,
    Hecho.liquidacionAprobada,
  );
  si(hay(r'DESAPR\w+[^.;]{0,40}LIQUIDACI'), Hecho.pedidoDenegado);
  si(
    hay(
          r'\bENDOS\w+|(ENTREG|GIR)\w+[^.;]{0,30}(DEPOSITO|CERTIFICADO|CONSIGNA|CHEQUE|ORDEN DE PAGO)|(CONSIGNAD|DEPOSITAD)[AO][^.;]{0,30}|DEPOSITO JUDICIAL',
        ) &&
        !requiere,
    Hecho.deposito,
  );
  si(
    requiere &&
            // Pagar una tasa no es pagar lo que se debe.
            RegExp(
              r'(REQUI\w+|REQUERIR\w*|CUMPLA[N]?|CUMPLASE)[^.;]{0,90}\b(PAG(AR|UE|O|UEN)|ABON(AR|E|O)|DEPOSIT\w+|CANCEL(AR|E))\b[^.;]*',
            ).allMatches(s).any((m) => !RegExp(r'\b(TASAS?|ARANCEL\w*)\b').hasMatch(m[0]!)) ||
        requiere && r.contains(Hecho.liquidacionAprobada) ||
        RegExp(r'^[A-Z ]+\. REQUERIMIENTO DE PAGO\b').hasMatch(s),
    Hecho.requerimientoPago,
  );
  si(asunto == Asunto.tasacion || hay(r'TASACION[^.;]{0,40}(CONOCIMIENTO|OBSERV)'), Hecho.tasacion);
  si(hay(r'ADJUDI(CA|CAR|CACION|CADO|CADA|CANDO|QUESE|CO)\b') && !desierto && !citada, Hecho.adjudicado);
  si(
    hay(
      r'(LLEV\w+ ADELANTE|SEGUIR ADELANTE|PROSIG\w+)[^.;]{0,20}EJECUCION|(INFUNDAD|FUNDAD|IMPROCEDENTE|INADMISIBLE)\w*[^.;]{0,30}CONTRADICCI|^AUTO[^.]*\. AUTO FINAL|^AUTO FINAL|LLEV\w+ ADELANTE\b',
    ),
    Hecho.autoFinal,
  );
  if (r.contains(Hecho.mandatoEjecutivo)) r.remove(Hecho.requerimientoPago);
  si(
    hay(r'(ORDEN|INICI|DISPON|PROCED)\w*[^.;]{0,30}EJECUCION FORZADA') && !r.contains(Hecho.mandatoEjecutivo),
    Hecho.ejecucionForzada,
  );
  if (r.contains(Hecho.autoFinal)) {
    r
      ..remove(Hecho.sentencia)
      ..remove(Hecho.pedidoDenegado)
      ..remove(Hecho.demandaRechazada)
      // «Hasta que el ejecutado cumpla con pagar» no es un requerimiento.
      ..remove(Hecho.requerimientoPago)
      ..remove(Hecho.demandaInadmisible);
  }

  // Formas de terminar.
  si(
    hay(
          r'(DECLAR\w+|OPERAD[AO]|PRODUCID[AO]|CONSUMAD[AO])[^.;]{0,30}ABANDONO(?! (MORAL|FAMILIAR|DE FAMILIA|DE HOGAR|DEL HOGAR|MATERIAL))',
        ) &&
        asunto != Asunto.abandono,
    Hecho.abandono,
  );
  si(
    hay(
          r'(APRUEB|APROB|HOMOLOG)\w+[^.;]{0,40}(CONCILIACI|ACUERDO|TRANSACCI)|CONCILIACION TOTAL|ACUERDO (CONCILIATORIO )?TOTAL|ARRIB\w+ A (UN )?(ACUERDO|CONCILIACION)|CON ACUERDO TOTAL|'
          r'(CONCLU\w+)[^.;]{0,25}POR (CONCILIACION|TRANSACCION|ACUERDO)',
        ) &&
        !hay(r'\bNO (SE )?(ARRIB|LLEG)\w+|\b(NINGUN|SIN) ACUERDO|COLABORACION EFICAZ'),
    Hecho.conciliado,
  );
  si(
    hay(
      r'(SIN|FALTA DE|NO (HUBO|SE LLEGO A|SE LLEGA A|LLEGARON A|LLEGAN A|ARRIBARON A|ARRIBAN A)( UN| NINGUN)?) ACUERDO|FRUSTR\w+[^.;]{0,20}CONCILIACI|ACTA[^;]{0,40}INASISTENCIA',
    ),
    Hecho.sinAcuerdo,
  );
  si(
    hay(r'(TENGASE|TENER|APRUEB|APROB|POR|DECLAR|ACEPT)\w*[^.;]{0,35}DESISTI') && asunto != Asunto.desistimiento,
    Hecho.desistimiento,
  );
  si(
    hay(r'(SUSPEND?|INTERRU)\w*[^.;]{0,25}\b(PROCESO|TRAMITACION|PROCEDIMIENTO)\b|SUSPENSION DEL PROCESO') &&
        !hay('SIN SUSPENDER'),
    Hecho.suspendido,
  );
  final anula = hay(
    r'\bNUL[AO]S? (LO|TODO|LA|LOS|EL|E INSUBSISTENTE)|DECLAR\w+ (LA )?(NULIDAD|NUL[AO])|\bFUNDAD\w+[^.;]{0,20}NULIDAD',
  );
  // «Fundada la demanda; nula la resolución administrativa» es una sentencia.
  if (anula &&
      !hay(r'INFUNDAD\w+[^.;]{0,40}NULIDAD') &&
      fallo != Fallo.anula &&
      !acto.startsWith('SENTENCIA') &&
      !hay('CONCESORIO')) {
    r
      ..remove(Hecho.sentencia)
      ..remove(Hecho.apelacionConcedida)
      ..add(hay(r'(TODO|LO) (LO )?ACTUADO|NULIDAD DE ACTUADOS') ? Hecho.nulidad : Hecho.nulidadParcial);
    // «Nulo todo lo actuado hasta el auto admisorio» no admite nada.
    if (!hay(r'\bADMITIR\b|\bADMITE\b')) r.remove(Hecho.demandaAdmitida);
  }
  si(
    hay(r'\bINHIB(E|IR|ESE|IENDOSE|IRSE|ITORIA)\b(?! DEL JUEZ)|INCOMPETEN(TE|CIA)|DECLIN\w+[^.;]{0,20}COMPETENCIA') &&
        !hay(r'EXCEPCI[^.;]{0,20}INCOMPETENCIA'),
    Hecho.incompetencia,
  );
  si(hay(r'CAMBIO DE JUEZ|AVOC(A|AN|AR|ASE|ANDOSE|AMIENTO|ESE|ADO)\b'), Hecho.avocamiento);

  // Notificaciones.
  si(
    !hay(r'CARGO') &&
        hay(
          r'(DEVUEL|DEVOL)\w*[^.;]{0,30}(CEDULA|NOTIFICACI)|(CEDULA|NOTIFICACI)[^.;]{0,40}(DEVUELT|NO DILIGENCIAD|SIN DILIGENCIAR|NEGATIVA|INFRUCTUOSA)|'
          r'NO (SE )?(PUDO|HA PODIDO|HA SIDO POSIBLE|FUE POSIBLE)[^.;]{0,20}NOTIFICA|DEMANDAD\w+[^.;]{0,20}\bNO (DOMICILIA|RESIDE|VIVE)\b|DOMICILIO[^.;]{0,20}(NO UBICAD|INEXISTENTE|NO EXISTE|DESCONOCID|INCOMPLET)|(PRECIS|INDI|SENAL|PROPORCION)\w+[^.;]{0,30}(DOMICILIO|DIRECCION)( REAL)? (DEL|DE LA|DE LOS) (PARTE )?(DEMANDAD|EMPLAZAD|EJECUTAD|CODEMANDAD)',
        ),
    Hecho.notificacionFallida,
  );
  si(hay('EDICTO') && !hay(r'(AGREG|PUBLICAD|ADJUNT|PRESENTAD|ACREDIT)\w*'), Hecho.edictos);

  // Penal.
  si(
    hay(
      r'(DISPON|INICI|ABR|APERTUR|AMPLI)\w*[^.;]{0,60}(DILIGENCIAS PRELIMINARES|INVESTIGACION PRELIMINAR)|^DILIGENCIAS PRELIMINARES',
    ),
    Hecho.preliminares,
  );
  final archivaDenuncia =
      hay(
        r'ABST\w+[^.;]{0,20}EJER\w+[^.;]{0,15}ACCION PENAL|NO (PROCEDE|HA LUGAR|CORRESPONDE|HAY MERITO)( A)?( PARA)? FORMALIZ|NO FORMALIZ\w+|ARCHIV\w+[^.;]{0,35}(DENUNCIA|INVESTIGACI|CARPETA)|ARCHIVO (LIMINAR|PRELIMINAR)|RESERVA PROVISIONAL',
      ) ||
      (acto.startsWith('DISPOSICION') && hay(r'ARCHIV(ESE|AR|O|AMIENTO)\b'));
  si(archivaDenuncia && !hay('SOBRESEI'), Hecho.noFormaliza);
  si(
    hay(
          r'FORMALIZ\w+[^.;]{0,70}(INVESTIGACI|PREPARATORIA)|DISPOSICION DE FORMALIZACION|(DISPON|COMUNIC)\w*[^.;]{0,30}FORMALIZACION',
        ) &&
        !r.contains(Hecho.noFormaliza),
    Hecho.formalizacion,
  );
  si(
    hay(
          r'(PRORR?OG|AMPLI|COMPLEJ)\w*[^.;]{0,50}(INVESTIGACI|INSTRUCCION)|INVESTIGACI[^.;]{0,40}COMPLEJ|CASO COMPLEJO|PROCESO COMPLEJO',
        ) &&
        !r.contains(Hecho.preliminares),
    Hecho.prorrogaInvestigacion,
  );
  si(
    hay(
      r'(CONCLU|DA POR CONCLUIDA|TERMIN)\w*[^.;]{0,30}INVESTIGACION PREPARATORIA|INVESTIGACION PREPARATORIA[^.;]{0,20}CONCLUID',
    ),
    Hecho.investigacionConcluida,
  );
  si(
    decide(
          r'(REQUERIMIENTO|FORMUL\w+|TRASLADO|NOTIFI\w+|SUBSAN\w+|PRESENT\w+)[^.;]{0,35}(ACUSACION|ACUSATORIO)|^ACUSACION',
        ) &&
        !hay(r'NULIDAD[^.;]{0,60}ACUSA') &&
        !conSentencia &&
        !r.contains(Hecho.enjuiciamiento),
    Hecho.acusacion,
  );
  si(
    decide(r'(AUTO DE|FUNDAD\w+|DECLAR\w+|DICT\w+)[^.;]{0,45}SOBRESEI|NO HA(BER|Y) MERITO[^.;]{0,20}JUICIO') &&
        asunto != Asunto.sobreseimiento &&
        !hay(r'INFUNDAD\w+[^.;]{0,40}SOBRESEI'),
    Hecho.sobreseido,
  );
  si(
    decide('SOBRESEI') &&
        !r.contains(Hecho.sobreseido) &&
        !hay(
          r'(INFUNDAD|IMPROCEDENTE|NO HA LUGAR|ELEV|FISCAL SUPERIOR)\w*[^.;]{0,40}SOBRESEI|SOBRESEI[^.;]{0,40}FISCAL SUPERIOR',
        ),
    Hecho.sobreseimientoPedido,
  );
  if (r.contains(Hecho.sobreseido)) r.remove(Hecho.sentencia);
  si(
    hay(
      r'AUTO (SUPERIOR )?DE ENJUICIAMIENTO|DICT\w+[^.;]{0,20}ENJUICIAMIENTO|(?<!NO )\bHA(BER|Y) MERITO[^.;]{0,20}JUICIO',
    ),
    Hecho.enjuiciamiento,
  );
  si(
    hay(r'APERTURA DE INSTRUCCION|\bABR(IR|E|ASE|IERON) INSTRUCCION|AUTO APERTORIO|APERTORIO DE INSTRUCCION'),
    Hecho.instruccion,
  );
  si(
    decide(r'\bLIBERTAD\b[^.;]{0,30}(PROCESAD|IMPUTAD|SENTENCIAD|ACUSAD|INTERN)|INMEDIATA LIBERTAD|EXCARCELACI') &&
            hay(r'DISPON|ORDEN|DECRET|INMEDIATA|CURS|OFICI') &&
            !hay(r'PENA PRIVATIVA|(IMPROCEDENTE|INFUNDAD|NO HA LUGAR|DENIEG)') &&
            !conSentencia ||
        hay(r'(LEVANT|SIN EFECTO)\w*[^.;]{0,30}(CAPTURA|REQUISITORIA)'),
    Hecho.libertad,
  );
  si(decide(r'(DICT|IMPON|FIJ|DISPON|ORDEN|VARI)\w*[^.;]{0,20}COMPARECENCIA( CON| SIMPLE|$)'), Hecho.prisionDenegada);
  si(
    hay(r'(DISPON|DICT|ORDEN|DECLAR|FUNDAD|LIBR)\w*[^.;]{0,60}(DETENCION|CAPTURA|INTERNAMIENTO)') &&
        !hay(r'(LEVANT|SIN EFECTO|INFUNDAD|IMPROCEDENTE|LIBERTAD|VARIACION|VARIAR|\bCES(E|ACION)\b)') &&
        !hay('CONTUMA') &&
        !hay('PRISION PREVENTIVA'),
    Hecho.detencion,
  );
  si(
    hay(r'\b(CONTUMA\w+|REO AUSENTE|AUSENTE AL)\b') && !hay(r'(LEVANT|SIN EFECTO|CES)\w*[^.;]{0,30}CONTUMA'),
    Hecho.contumacia,
  );
  si(
    hay(r'REVOC\w+[^.;]{0,30}(SUSPENSION|CONDICIONALIDAD|PENA|COMPARECENCIA|SEMILIBERTAD|BENEFICIO)') &&
        !hay(r'(INFUNDAD|IMPROCEDENTE|NO HA LUGAR|DENIEG)') &&
        !hay('PRISION PREVENTIVA') &&
        !conSentencia,
    Hecho.penaRevocada,
  );
  if (hay(r'(VALIDEZ|SANEA)\w*[^.;]{0,30}ACUSACION')) {
    r
      ..remove(Hecho.acusacion)
      ..remove(Hecho.saneado)
      ..add(Hecho.acusacionValida);
  } else if (hay(r'(DEVOL|DEVUEL|OBSERV)\w*[^.;]{0,30}ACUSACION')) {
    r
      ..remove(Hecho.acusacion)
      ..add(Hecho.acusacionDevuelta);
  }
  if (decide('PRISION PREVENTIVA')) {
    if (decide(r'\b(CES(E|ACION|AR)|REVISION|REVOCA\w*|VARIA\w*|SUSTITU\w*)\b[^.;]{0,30}PRISION') &&
        decide(r'INFUNDAD|IMPROCEDENTE|RECHAZ|DENIEG|DENEG|NO HA LUGAR')) {
      r.add(Hecho.ceseDenegado);
    } else if (decide(
          r'(VARI|REVOC)\w*[^.;]{0,40}COMPARECENCIA[^.;]{0,30}\b(POR|DICT|IMPON|ORDEN)\w*[^.;]{0,25}PRISION',
        ) &&
        !decide(r'INFUNDAD|IMPROCEDENTE|DENIEG|NO HA LUGAR')) {
      r.add(Hecho.prisionPreventiva);
    } else if (decide(
      r'(INFUNDAD|IMPROCEDENTE|RECHAZ|DENIEG)\w*[^.;]{0,60}PRISION PREVENTIVA|CES\w+[^.;]{0,20}PRISION|COMPARECENCIA|(REVOC|VARI|SUSTITU)\w* ((DE|EL|LA|DEL|MANDATO|MEDIDA) )*PRISION PREVENTIVA',
    )) {
      r.add(Hecho.prisionDenegada);
    } else if (decide(r'(FUNDAD|DICT|IMPON|IMPUS|ORDEN|PROLONG|DECLAR)\w*[^.;]{0,60}PRISION PREVENTIVA')) {
      r.add(Hecho.prisionPreventiva);
    }
    r
      ..remove(Hecho.sentencia)
      ..remove(Hecho.pedidoDenegado);
  }
  si(
    hay(r'(CONSTITUI|TENGASE|TENER|FUNDAD|ADMIT|DECLAR)\w*[^.;]{0,50}ACTOR CIVIL') && asunto != Asunto.actorCivil,
    Hecho.actorCivil,
  );
  if (r.contains(Hecho.actorCivil)) r.remove(Hecho.sentencia);
  if (hay(r'(APRUEB|APROB)\w+[^.;]{0,40}TERMINACION ANTICIPADA|SENTENCIA (DE TERMINACION )?ANTICIPADA')) {
    r
      ..removeAll(const {Hecho.sentencia, Hecho.conciliado})
      ..add(Hecho.terminacionAnticipada);
  }
  si(
    hay(r'(INCO|APERTUR|FUNDAD|PROCEDENTE)\w*[^.;]{0,40}PROCESO INMEDIATO') &&
        !hay(r'(INFUNDAD|IMPROCEDENTE)\w*[^.;]{0,40}PROCESO INMEDIATO'),
    Hecho.procesoInmediato,
  );

  // Administrativo.
  si(hay(r'AGOTAD?\w*[^.;]{0,20}VIA ADMINISTRATIVA|VIA ADMINISTRATIVA[^.;]{0,15}AGOTAD'), Hecho.viaAgotada);
  // «Acredite el agotamiento de la vía administrativa» es un requisito.
  if (hay(r'(ACREDIT|CUMPL|PRECIS|FALTA|SUBSAN)\w*[^.;]{0,40}AGOTA|AGOTAMIENTO')) r.remove(Hecho.viaAgotada);
  si(hay('COACTIV'), Hecho.coactiva);

  si(
    hay(
          r'ARCHIV(ESE|AR|ANDOSE|AMIENTO|ADO|O DEFINITIVO|O PROVISIONAL|A)\b|(ORDEN|DISPON|DISPUS)\w* (EL|SU) ARCHIVO|CONCLUID[AO]( EL| LA)?( PRESENTE)? (PROCESO|EJECUCION|CAUSA)|CONCLUSION (ANTICIPADA )?DEL PROCESO|CANCELADA LA (OBLIGACION|DEUDA)|'
          r'DECLAR\w+[^.;]{0,20}(CONCLUSION|CONCLUID[AO])[^.;]{0,20}(INASISTENCIA|INCONCURRENCIA)|SUSTRACCION DE (LA )?MATERIA|^(AUTO|DECRETO)[^.]*\. (EL )?ARCHIVO( DEL PROCESO| DEFINITIVO)?\.?$',
        ) &&
        !r.contains(Hecho.noFormaliza) &&
        !hay(r'(DESARCHIV|RECHA[ZC])\w+') &&
        !r.contains(Hecho.demandaRechazada),
    Hecho.archivo,
  );

  si(
    hay(
          r'LITISCONSO|INTERVENCION (COADYUV|LITIS|EXCLUY)|TERCERO (COADYUV|LEGITIM)|SUCESION PROCESAL|SUCESORES? PROCESAL|SUCESION (DEL|DE LA) (PARTE )?(DEMANDAD|DEMANDANTE|EJECUTAD)|CESION DE (DERECHOS|CREDITO)|CESIONARI|SUBROGACION DEL ACREEDOR|CURADOR PROCESAL|DENUNCIA CIVIL|EXTROM',
        ) &&
        !rechaza &&
        !inadmisible,
    Hecho.parteNueva,
  );
  // Emplazar a quien se incorpora no reabre el plazo de quien ya era parte.
  if (r.contains(Hecho.parteNueva)) r.remove(Hecho.demandaAdmitida);
  si(
    decide(r'ALEGATO|DE MANIFIESTO') &&
        !hay(r'(TENGASE|PRESENTAD|AGREG)\w*[^.;]{0,30}ALEGATO') &&
        (hayPlazo || decide(r'(CONCED|PRESENT|FORMUL)\w*[^.;]{0,40}ALEGATO')),
    Hecho.alegatos,
  );
  si(
    hay(r'EFECTIVO EL APERCIBIMIENTO|EFECTIVIZ\w+[^.;]{0,20}APERCIBIMIENTO') && !r.contains(Hecho.rebeldia),
    Hecho.apercibimientoEfectivo,
  );
  si(
    hay(
          r'SUBSANAR DE OFICIO|REGULARIZ(AR|ESE) (EL|LA) (PROCEDIMIENTO|PROCESO|TRAMITE)|\b(MODIFI(C|Q)\w+|PRECISAR|CORRIJ\w+|CORREG\w+|CORRECCION|RECTIFIQ\w+|ACLAR(AR|ESE|A|ACION)|INTEGR(AR|ESE|ACION))\b[^.;]{0,40}(SENTENCIA|RESOLUCION|AUTO|ERROR|DECRETO)',
        ) &&
        !rechaza &&
        !hayPlazo,
    Hecho.correccion,
  );

  // Traslados y mandatos sueltos.
  final confiere = RegExp(r'TRASLADO|(PONG|PON|PUEST)\w*[^.;]{0,20}CONOCIMIENTO|A CONOCIMIENTO DE').allMatches(s).any((
    m,
  ) {
    final antes = s.substring(0, m.start);
    return !RegExp(
      r'(ABSUEL\w*|ABSOLV\w*|ABSOLUCION|SIN|VENCIDO|PLAZO DE|PLAZO DEL|CUMPLIDO|CONTESTAD\w)( EL| DEL| DE| LA)?\s*$',
    ).hasMatch(antes);
  });
  const conTrasladoPropio = {
    Hecho.demandaAdmitida,
    Hecho.mandatoEjecutivo,
    Hecho.mandatoEjecucion,
    Hecho.reconvencionAdmitida,
    Hecho.liquidacion,
    Hecho.tasacion, Hecho.acusacion, Hecho.sobreseimientoPedido, Hecho.pericia, //
  };
  // «Contestada la demanda; de las excepciones, traslado» ya está dicho.
  // «A conocimiento de las partes», sin plazo ni asunto que contestar, no
  // exige respuesta.
  final soloConocimiento =
      !hay('TRASLADO') &&
      !hayPlazo &&
      (asunto == Asunto.otro || hay('CONOCIMIENTO (DEL?|AL?)( LA)?( SENORA?)? $_tercero'));
  si(
    confiere && !r.any(conTrasladoPropio.contains) && !r.contains(Hecho.excepcionesDeducidas),
    soloConocimiento ? Hecho.conocimiento : Hecho.traslado,
  );
  final mandato =
      requiere ||
      hay(
        r'\b(PRECIS[EA]N?|ACLAR[EA]N?|ADJUNT[EA]N?|EXPRES[EA]N?|(?<!(TENGASE|TENER|TIENE|TENGA|TENIENDO|TENIENDOSE) )PRESENTEN?(?! (RESOLUCION|PROCESO|AUTO|SENTENCIA|CAUSA|DECRETO|MES|ANO|EXPEDIENTE))|ACREDIT[EA]N?|REINTEGR[EA]|INTEGR[EA]|SUBSAN(E|EN|AR|ACION)|EXHIBA|INFORMEN?|REMITA)\b|(CONCED|OTORG)\w+[^.;]{0,30}PLAZO',
      );
  // Un imperativo al empezar la frase manda aunque no traiga plazo.
  final ordena = hay(
    r'(^|[.;:] |PREVIAMENTE,? |ANTES DE PROVEER,? )(PREVIAMENTE,? )?(PRECISE|ACLARE|ADJUNTE|ACREDITE|SUBSANE|LEGALICE|REGULARICE|INDIQUE|CUMPLA|REINTEGRE|EXHIBA|DEVUELVA|EXPRESE|FUNDAMENTE|PAGUE|ABONE|RECOJA|RATIFIQUESE|'
    r'PRESENTE (EL|LA|LOS|LAS|NUEV\w+|COPIA\w*|SU|ARANCEL\w*|TASA\w*|CEDULA\w*|DOCUMENT\w+)|SENALE (EL|LA|SU|NUEV\w+|DOMICILIO|CASILLA|BIEN\w*))\b|'
    r'^(AUTO|DECRETO)[^.]*\. REQUERIMIENTO\.?$',
  );
  final amplia =
      hay(r'(PRORR?OG|AMPLI)\w*[^.;]{0,25}PLAZO|PLAZO (ADICIONAL|AMPLIATORIO|EXCEPCIONAL)') &&
      // El plazo del fiscal, del juez instructor o del perito no es de las partes.
      !r.contains(Hecho.prorrogaInvestigacion) &&
      !r.contains(Hecho.preliminares) &&
      !hay(r'PLAZO[^.;]{0,50}(INSTRUCCION|DILIGENCIAS PRELIMINARES|INVESTIGACI|PERICIAL|PERIT)');
  si(amplia, Hecho.plazoAmpliado);
  const explicados = {
    Hecho.demandaInadmisible,
    Hecho.contestacionInadmisible,
    Hecho.escritoInadmisible,
    Hecho.demandaAdmitida,
    Hecho.mandatoEjecutivo,
    Hecho.mandatoEjecucion,
    Hecho.requerimientoPago,
    Hecho.excepcionesDeducidas,
    Hecho.traslado,
    Hecho.liquidacion,
    Hecho.tasacion,
    Hecho.acusacion,
    Hecho.sobreseimientoPedido,
    Hecho.pericia,
    Hecho.reconvencionAdmitida,
    Hecho.proponerPuntos,
    Hecho.sentencia,
    Hecho.sentenciaVista,
    Hecho.autoVista,
    Hecho.notificacionFallida,
    Hecho.alegatos,
    Hecho.adjudicado,
    Hecho.acusacionDevuelta,
    Hecho.apercibimientoEfectivo,
    Hecho.autoFinal,
    Hecho.coactiva,
    Hecho.viaAgotada,
    Hecho.preliminares,
    Hecho.formalizacion, //
  };
  si(
    !amplia &&
        !r.any(explicados.contains) &&
        (ordena || mandato && (hayPlazo || apercibido || requiere) || (hayPlazo && r.isEmpty)),
    Hecho.requerimiento,
  );

  si(
    hay(r'\bNO HA LUGAR\b') && !r.any(const {Hecho.noFormaliza, Hecho.pedidoDenegado, Hecho.cautelarDenegada}.contains),
    Hecho.pedidoDenegado,
  );
  si(r.isEmpty && fallo == Fallo.infundada, Hecho.pedidoDenegado);
  si(
    r.isEmpty &&
        (fallo == Fallo.fundada ||
            hay(
              r'\bHA LUGAR\b|ACCED\w+|CONCED\w+|\bAUTORICESE|\bAUTORIZA\b|\bAUTORIZAR(ON)?\b|(?<!IM)\bPROCEDENTE\b|(COMO|CONFORME)( LO)?( SE)? (SOLICITA|PIDE)\b',
            )),
    Hecho.pedidoConcedido,
  );
  si(
    r.isEmpty &&
        hay(
          r'RESOLUCION( DE)? (\w+ )?(DIRECTORAL|GERENCIAL|SUBGERENCIAL|JEFATURAL|ADMINISTRATIVA|MINISTERIAL|VICEMINISTERIAL|RECTORAL|ALCALDIA|INTENDENCIA|SANCION|MULTA|DETERMINACION|GERENCIA|SUBGERENCIA)|ACTO ADMINISTRATIVO|PAPELETA(?! DE LIBERTAD)|ORDEN DE PAGO(?! ELECTRONIC)',
        ),
    Hecho.actoAdministrativo,
  );
  si(
    r.isEmpty &&
        hay(
          r'PRESENTE|ANTECEDENTES|AGREG\w+|A LOS AUTOS|APERSONAD|VARIAD[AO]|DOMICILIO|COPIAS|ESTESE|OFICI\w+|CURSESE|NOTIFIQUESE|\bRAZON\b|CONSTANCIA|'
          r'EXPIDA\w*|INFORME|TENGASE|TENER POR|TIENE POR|HACE SABER|SE INFORMA|DESARCHIV\w+|DERIV\w+|PRACTI\w+|PRESCIND\w+|JUSTIFICAD|ACUMUL|CURSE\w+|INSCRI\w+|RECIBID|EXHORTO|CARGO|NOTIFICACI|CERTIFIC|DESGLOSE|LECTURA DEL? EXPEDIENTE|\bDESE\b|RECABE|REMIT\w+|REMISION|FORMESE|CUADERNO|A SUS|DECRETO DE|HAG\w+ SABER|PROVEASE|DESE CUENTA|FACCION\w+|SOLICITESE|RECABESE|PIDASE|'
          r'PROS[IE]G\w+|CONTINUESE|SUBROG\w+|APERSONAMIENTO|DEVUELVA(N)?SE|POR (DEVUELT|PRESENTAD|OFRECID|RECIBID)[AO]S?',
        ),
    Hecho.presente,
  );
  return r;
}

Set<ClaseEscrito> _leerEscrito(String s) {
  final r = <ClaseEscrito>{};
  void si(String patron, ClaseEscrito c) {
    if (RegExp(patron).hasMatch(s)) r.add(c);
  }

  si(r'\bSUBSAN', ClaseEscrito.subsanacion);
  si(r'CONTEST\w+[^.;]{0,20}\bDEMANDA\b|CONTESTACION|\bCONTESTA\b|CONTESTAMOS|CONTESTE\b', ClaseEscrito.contestacion);
  if (!RegExp(r'(ABSUELV|ABSOLV|ABSOLUCI)\w*[^.;]{0,40}(EXCEPCI|DEFENSAS? PREVIA)').hasMatch(s)) {
    si(r'EXCEPCI|DEFENSAS? PREVIA', ClaseEscrito.excepciones);
  }
  si(r'RECONV', ClaseEscrito.reconvencion);
  si(r'CONTRADIC|CONTRADICE', ClaseEscrito.contradiccion);
  si(r'ABSUELV|ABSOLV|ABSOLUCION|ABSUELT', ClaseEscrito.absolucion);
  si(r'\bTACHA|OPOSICION A[^.;]{0,20}(PRUEBA|MEDIO|EXHIBI|DECLARACION|PERICIA)', ClaseEscrito.tacha);
  si(r'OPOSICI|\bSE OPONE|OPONGO|OPONEMOS|FORMULA OPOSICION', ClaseEscrito.oposicion);
  si(r'PUNTOS? CONTROVERTIDO', ClaseEscrito.puntos);
  si(r'ALEGATO', ClaseEscrito.alegatos);
  si(r'INFORME ORAL|USO DE LA PALABRA', ClaseEscrito.informeOral);
  si(r'\bAPEL(A|O|ACION|AMOS|E|ADA|ADO)\b|EXPRES\w+ (DE )?AGRAVIOS', ClaseEscrito.apelacion);
  si(r'CASACION', ClaseEscrito.casacion);
  si(r'AGRAVIO CONSTITUCIONAL', ClaseEscrito.agravio);
  si(r'\bQUEJA', ClaseEscrito.queja);
  si(r'REPOSICION', ClaseEscrito.reposicion);
  si(r'NULIDAD', ClaseEscrito.nulidad);
  if (!RegExp(r'(LEVANT|VARIA|CANCEL|SUSTITU|DESAFECT|OPOSICI)\w*[^.;]{0,30}(CAUTELAR|EMBARGO|MEDIDA)').hasMatch(s)) {
    si(r'(MEDIDA|SOLICITUD) CAUTELAR|\bEMBARGO', ClaseEscrito.cautelar);
  }
  si(r'OBSERV', ClaseEscrito.observacion);
  if (!r.contains(ClaseEscrito.observacion)) si(r'LIQUIDACI', ClaseEscrito.liquidacion);
  si(
    r'(EJECUCION|EJECUT\w+)[^.;]{0,25}(SENTENCIA|FORZADA|ACTA|ACUERDO)|(REQUI\w+|SOLICIT\w+)[^.;]{0,40}\bPAGO\b|EFECTIVO EL APERCIBIMIENTO|\bREMATE\b',
    ClaseEscrito.ejecucion,
  );
  si(r'CONSENTID|EJECUTORIAD', ClaseEscrito.consentida);
  si(r'REBELD', ClaseEscrito.rebeldia);
  si(
    r'IMPULS|SOLICITA SENTENCIA|SE (EXPIDA|EMITA|DICTE|RESUELVA|PROVEA)|PRONTO DESPACHO|SE SENALE (NUEVA )?FECHA',
    ClaseEscrito.impulso,
  );
  si(r'\bCUMPL(E|O|IMOS|IMIENTO|I|ASE)\b', ClaseEscrito.cumple);
  if (!RegExp('ENDOS|ENTREGA|COBRO').hasMatch(s)) {
    si(r'\b(DEPOSITO|CONSIGN\w+|VOUCHER|CONSTANCIA DE PAGO|ACREDITA PAGO|PAGO EFECTUADO)', ClaseEscrito.pago);
  }
  si(r'REPROGRAM|SUSPENSION DE (LA )?AUDIENCIA|JUSTIFIC\w+ INASISTENCIA', ClaseEscrito.reprogramacion);
  si(r'DESIST', ClaseEscrito.desistimiento);
  si(r'ACTOR CIVIL', ClaseEscrito.actorCivil);
  si(r'ELEV\w+[^.;]{0,30}(ACTUAD|ACTUACION|FISCAL SUPERIOR)', ClaseEscrito.elevacion);
  si(r'RECONSIDERACION|APELACION ADMINISTRATIVA|RECURSO ADMINISTRATIVO', ClaseEscrito.reconsideracion);
  si(r'RECLAMACION', ClaseEscrito.reclamacion);
  si(r'APERSON|DELEG|SENALA DOMICILIO|DOMICILIO PROCESAL|CASILLA', ClaseEscrito.apersonamiento);
  si(r'COPIAS', ClaseEscrito.copias);
  si(
    r'MEDIOS? PROBATORIO|PRUEBAS?\b|OFREC(?!\w* (LA |UNA )?(CONTRA)?CAU)|BOLETAS|ANEXO|DOCUMENTOS',
    ClaseEscrito.pruebas,
  );
  si(r'\bDENUNCIA\b', ClaseEscrito.denuncia);
  // «Demanda», cuando es la demanda misma y no algo sobre ella.
  if (r.every(
        const {
          ClaseEscrito.cautelar,
          ClaseEscrito.pruebas,
          ClaseEscrito.pago,
          ClaseEscrito.apersonamiento,
          ClaseEscrito.denuncia,
        }.contains,
      ) &&
      RegExp(
        r'^(ESCRITO[^A-Z]*)?((LA |EL )?(PARTE )?(DEMANDANTES?|ACCIONANTES?|EJECUTANTES?|ACTORA?)\W{1,3})?(SE )?(INTERPONE |PRESENTA |PRESENTADA |PRESENTO |PRESENTE |PRESENTAMOS |INGRESADA |INTERPUESTA |INTERPUSIMOS |INTERPUSE |INGRESAMOS |ENVIADA )?(LA |UNA )?DEMANDA\b',
      ).hasMatch(s)) {
    r.add(ClaseEscrito.demanda);
  }
  if (r.isEmpty) r.add(ClaseEscrito.otro);
  return r;
}

/// Un escrito de esa clase solo lo presenta una de las partes.
Destino? autorPorClase(Set<ClaseEscrito> clases) {
  if (clases.contains(ClaseEscrito.absolucion)) return null;
  if (clases.any(const {ClaseEscrito.contestacion, ClaseEscrito.excepciones, ClaseEscrito.contradiccion}.contains)) {
    return Destino.demandada;
  }
  if (clases.any(
    const {ClaseEscrito.demanda, ClaseEscrito.denuncia, ClaseEscrito.actorCivil, ClaseEscrito.rebeldia}.contains,
  )) {
    return Destino.actora;
  }
  return null;
}
