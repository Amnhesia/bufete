/// De qué trata un actuado que no abre un plazo por sí mismo.
///
/// Los plazos salen de los hechos de `actos.dart`. Aquí está lo demás que pasa
/// en un expediente de cualquier materia: se nombra y se explica, para no
/// mandar a leer el documento cuando la sumilla ya dice de qué va.
library;

class Tema {
  const Tema(this.patron, this.titulo, this.explicacion, {this.tramite = false, this.dudoso = false});

  /// Sobre el texto normalizado, con el tipo de acto delante.
  final String patron;
  final String titulo;
  final String explicacion;

  /// Impulsa o deja constancia: no decide nada.
  final bool tramite;

  /// Se menciona, pero no se sabe qué se decidió: hay que leer el documento.
  final bool dudoso;
}

/// El primero que encaja manda: lo concreto va antes que lo general.
const _temas = [
  // --- Familia y menores ---
  Tema(
    r'\bREDAM\b|DEUDOR\w* ALIMENTARI\w+',
    'Registro de deudores alimentarios',
    'Trata de la inscripción en el Registro de Deudores Alimentarios Morosos (REDAM).',
  ),
  Tema(
    r'(REMI|CURS|OFICI|DERIV)\w*[^.;]{0,60}(OMISION A LA ASISTENCIA|(MINISTERIO PUBLICO|FISCAL\w*)[^.;]{0,30}(PENAL|DENUNCIA))',
    'Remisión al fiscal penal',
    'Pasa el caso, o copias, al fiscal penal. Se abre una carpeta aparte: averigua su número.',
  ),
  Tema(
    r'DESCUENTO[^.;]{0,30}(PLANILLA|HABER|REMUNERACI)|RETENCION[^.;]{0,20}PENSION|RETEN\w+[^.;]{0,40}(REMUNERACI|HABERES)',
    'Descuento por planilla',
    'Ordena que el empleador descuente la pensión de la remuneración.',
  ),
  Tema(
    r'(APERTUR|ABR|HABILIT)\w*[^.;]{0,30}CUENTA[^.;]{0,15}AHORRO',
    'Cuenta para la pensión',
    'Ordena abrir la cuenta donde se depositará la pensión.',
  ),
  Tema(
    r'(PRORROG|EXONER|VARI|REDUC|AUMENT|EXTIN|CES)\w*[^.;]{0,40}\b(ALIMENT|PENSION)',
    'Cambio en la pensión de alimentos',
    'Trata de aumentar, reducir, prorrogar, variar o terminar la pensión de alimentos. Revisa desde cuándo rige.',
  ),
  Tema(
    r'REGIMEN DE VISITAS|\bTENENCIA\b|ENTREGA[^.;]{0,15}DE(L| LA| LOS| LAS)? (MENOR|NIN|ADOLESCENTE|HIJ)|EXTERNAMIENTO',
    'Tenencia o visitas',
    'Decide sobre la tenencia, las visitas o la entrega de un menor. Suele cumplirse de inmediato.',
  ),
  Tema(
    r'IMPEDIMENTO DE SALIDA',
    'Impedimento de salida del país',
    'Trata de la prohibición de salir del país. Si se dicta, se comunica a Migraciones.',
  ),
  Tema(
    r'VIAJE[^.;]{0,30}(MENOR|NIN|ADOLESCENTE|HIJ|EXTRANJERO)|AUTORIZACION DE VIAJE',
    'Viaje de un menor',
    'Decide sobre la autorización para que un menor viaje.',
  ),
  Tema(
    r'DESPROTECCION|RIESGO[^.;]{0,20}FAMILIAR|INVESTIGACION TUTELAR|ACOGIMIENTO|ESTADO DE ABANDONO',
    'Protección de un menor',
    'Decide sobre un menor en riesgo o desprotección familiar: quién lo cuida y qué medidas se toman.',
  ),
  Tema(r'ADOPCI', 'Adopción', 'Decide sobre la adopción. Si queda firme, se inscribe en el registro civil.'),
  Tema(
    r'PATERNIDAD|MATERNIDAD|FILIACI|\bADN\b',
    'Filiación',
    'Decide sobre la paternidad o la maternidad. Al quedar firme se inscribe en la partida y puede fijarse una pensión.',
  ),
  Tema(
    r'DISOLUCION DEL VINCULO|DISUELTO[^.;]{0,10}VINCULO|SEPARACION (DE CUERPOS|CONVENCIONAL)|DIVORCIO',
    'Divorcio o separación',
    'Trata de la separación o del divorcio. Al quedar firme se inscribe en el registro civil y el personal.',
  ),
  Tema(
    r'INTERDICCI|APOYOS?\b[^.;]{0,20}SALVAGUARD|SALVAGUARDIA|DESIGN\w+ APOYO',
    'Apoyos o interdicción',
    'Decide quién asiste o representa a una persona que lo necesita.',
  ),
  Tema(
    r'EVALUACI\w+ (PSICOLOG|SOCIAL|MEDIC|PSIQUI|MULTI)|VISITA SOCIAL|INFORME (SOCIAL|PSICOLOG|MULTIDISC)|PERICIA (PSICOLOG|PSIQUI)|EQUIPO MULTIDISCIPLINARIO',
    'Evaluación social o psicológica',
    'Trata de una evaluación del equipo del juzgado. Avisa a tu cliente: si lo citan, tiene que asistir.',
  ),
  Tema(
    r'SEGUIMIENTO[^.;]{0,20}(MEDIDAS|TRATAMIENTO)|TRATAMIENTO (PSICOLOG|TERAPEUT|REEDUCAT)',
    'Seguimiento de las medidas',
    'Controla si se cumplen las medidas de protección o el tratamiento ordenado.',
  ),
  Tema(
    r'SOCIOEDUCATIV|(ADOLESCENTE|MENOR) INFRACTOR|INFRACCION A LA LEY PENAL|LIBERTAD (ASISTIDA|RESTRINGIDA)|REMISION DEL PROCESO A FAVOR',
    'Adolescente en conflicto con la ley',
    'Decide en el proceso de responsabilidad penal de un adolescente.',
  ),
  // --- Sucesiones y no contencioso ---
  Tema(
    r'HEREDER|SUCESION INTESTADA|HERENCIA|TESTAMENTO|CAUSANTE',
    'Sucesión y herederos',
    'Trata de quiénes heredan. La declaración firme se inscribe en Registros Públicos.',
  ),
  Tema(
    r'RECTIFICACION DE[^.;]{0,10}(PARTIDA|ACTA|NOMBRE)|RECTIFI\w+[^.;]{0,30}(PARTIDA|ACTA DE)',
    'Rectificación de partida',
    'Decide sobre la corrección de una partida. Al quedar firme se comunica al registro civil o a RENIEC.',
  ),
  Tema(
    r'MUERTE PRESUNTA|DECLAR\w+[^.;]{0,12}\bAUSENCIA\b|DESAPARICI',
    'Ausencia o muerte presunta',
    'Decide sobre la situación de una persona desaparecida.',
  ),
  Tema(
    r'INVENTARIO|DIVISION Y PARTICION|PARTICION',
    'Inventario o partición',
    'Trata de identificar o repartir los bienes.',
  ),
  Tema(
    r'PRUEBA ANTICIPADA',
    'Prueba anticipada',
    'Trata de una prueba que se actúa antes del proceso. Al terminar se entregan los actuados a quien la pidió.',
  ),
  // --- Penal ---
  Tema(
    r'(LEVANT|SIN EFECTO|SUSPEN)\w*[^.;]{0,30}(CAPTURA|REQUISITORIA|CONTUMACIA)|CESE DE[^.;]{0,20}CONTUMACIA',
    'Levantamiento de la captura',
    'La orden de captura queda sin efecto. Confirma que se haya comunicado a la policía.',
  ),
  Tema(
    r'\bLIBERTAD\b[^.;]{0,30}(PROCESAD|IMPUTAD|SENTENCIAD|ACUSAD|INMEDIATA|INTERN)|INMEDIATA LIBERTAD|EXCARCELACI|PAPELETA DE LIBERTAD',
    'Libertad',
    'Se dispone la libertad. Haz seguimiento al oficio que va al penal.',
  ),
  Tema(
    r'EXTINGUID\w+[^.;]{0,20}(ACCION|PENA)|EXTINCION DE LA (ACCION|PENA)|PRESCRI\w+[^.;]{0,20}(ACCION PENAL|PENA)\b',
    'Extinción de la acción penal o la pena',
    'Trata de la extinción de la acción penal o de la pena. Quien no esté conforme puede apelar.',
  ),
  Tema(
    r'INCAUTACI|DECOMISO',
    'Incautación',
    'Trata de bienes incautados. Quien se diga dueño puede pedir su devolución o que se revise la medida.',
  ),
  Tema(
    r'SECRETO (BANCARIO|DE LAS COMUNICACIONES|TRIBUTARIO)|RESERVA TRIBUTARIA|INTERVENCION DE LAS COMUNICACIONES|ALLANAMIENTO[^.;]{0,30}(DESCERRAJE|INMUEBLE|DOMICILIO|REGISTRO)|VIDEOVIGILANCIA',
    'Medida de investigación',
    'Trata de una medida que limita derechos para buscar pruebas. Al notificarse se puede pedir que el juez la revise.',
  ),
  Tema(
    r'TUTELA DE DERECHOS',
    'Tutela de derechos',
    'Decide si se afectaron los derechos del imputado durante la investigación. Se puede apelar.',
  ),
  Tema(
    r'CONTROL DE(L)? PLAZO',
    'Control de plazo',
    'Decide si la investigación debe terminar. Si se ampara, el fiscal tiene que pronunciarse en el plazo que se le fije.',
  ),
  Tema(
    r'APERTURA DE INSTRUCCION|ABR\w+ INSTRUCCION|AUTO APERTORIO|APERTORIO DE INSTRUCCION',
    'Abre instrucción',
    'Empieza el proceso penal con el código antiguo. Revisa los cargos y la medida dictada contra el procesado.',
  ),
  Tema(
    r'DE MANIFIESTO',
    'Autos a disposición de las partes',
    'El expediente queda en secretaría para que las partes lo revisen y presenten sus alegatos.',
    tramite: true,
  ),
  Tema(
    r'DEFENSOR (PUBLICO|DE OFICIO)|DEFENSA (PUBLICA|NECESARIA|TECNICA)|ABOGADO DE OFICIO',
    'Defensa del imputado',
    'Trata de quién defiende al imputado.',
    tramite: true,
  ),
  Tema(
    r'RESERVA DEL (JUZGAMIENTO|PROCESO)',
    'Reserva del juzgamiento',
    'El juicio contra quien no se presentó queda en espera hasta que se le ubique.',
  ),
  Tema(
    r'RESERVA DEL FALLO',
    'Reserva del fallo condenatorio',
    'Hay responsabilidad, pero no se impone pena mientras se cumplan las reglas de conducta.',
  ),
  Tema(
    r'REGLAS DE CONDUCTA|BIOMETRIC|(CONTROL|REGISTRO) DE FIRMAS|AMONEST\w+|PERIODO DE (SUSPENSION|PRUEBA)|PRORROG\w+[^.;]{0,30}SUSPENSION[^.;]{0,12}PENA',
    'Control de las reglas de conducta',
    'Trata del cumplimiento de las reglas impuestas en la sentencia. Si se incumplen, la pena puede hacerse efectiva.',
  ),
  Tema(
    r'REHABILITA',
    'Rehabilitación',
    'Trata de la rehabilitación del sentenciado y de la anulación de sus antecedentes.',
  ),
  Tema(
    r'BOLETIN|TESTIMONIO\w* DE CONDENA|ANTECEDENTES (PENALES|JUDICIALES|POLICIALES)',
    'Registro de la condena',
    'Comunica la condena a los registros. No abre ningún plazo.',
    tramite: true,
  ),
  Tema(
    r'SEMILIBERTAD|LIBERACION CONDICIONAL|BENEFICIO PENITENCIARIO|REDENCION DE (LA )?PENA|VIGILANCIA ELECTRONICA',
    'Beneficio penitenciario',
    'Decide si el interno accede a un beneficio penitenciario. Se puede apelar.',
  ),
  Tema(
    r'CONVER\w+[^.;]{0,20}PENA|REFUNDICI|SUSTITUCION DE (LA )?PENA|SUSPEN\w+[^.;]{0,20}(CONDENA|EJECUCION (PROVISIONAL|DE LA PENA))|JORNADAS[^.;]{0,20}COMUNIDAD|ADECUACION DE (LA )?PENA',
    'Cambio en la pena',
    'Trata de convertir, sustituir o unificar penas.',
  ),
  Tema(r'REPARACION CIVIL', 'Reparación civil', 'Trata del pago de la reparación civil: cuánto, cómo y en qué plazo.'),
  Tema(
    r'CONDUC\w+[^.;]{0,25}(COMPULSIV|GRADO|FUERZA)',
    'Conducción por la fuerza pública',
    'La policía llevará ante el juzgado a quien no se presentó cuando fue citado.',
  ),
  Tema(
    r'DETENCION DOMICILIARIA|MANDATO DE COMPARECENCIA|COMPARECENCIA (CON|SIMPLE)|ARRESTO',
    'Medida contra el imputado',
    'Trata de la medida que cumple el imputado mientras dura el proceso. Revisa qué cambia y desde cuándo.',
  ),
  Tema(
    r'CONCLUSION ANTICIPADA|CONFORMIDAD',
    'Conclusión anticipada',
    'El proceso o el juicio termina antes, por acuerdo o conformidad. Revisa en qué términos.',
  ),
  Tema(
    r'PRINCIPIO DE OPORTUNIDAD|ACUERDO REPARATORIO',
    'Principio de oportunidad',
    'Permite terminar el caso reparando el daño. Hay que cumplir el pago en el plazo acordado.',
  ),
  Tema(r'COLABORA(CION|DOR) EFICAZ', 'Colaboración eficaz', 'Decide sobre un acuerdo de colaboración eficaz.'),
  Tema(
    r'QUIEBR|QUEBRAD',
    'Quiebre del juicio oral',
    'El juicio quedó sin efecto y tiene que empezar de nuevo. Espera la nueva fecha.',
  ),
  Tema(r'TERCERO CIVIL', 'Tercero civil', 'Trata de quien respondería por la reparación civil junto con el imputado.'),
  Tema(r'EXTRADICI', 'Extradición', 'Trata del pedido de extradición.'),
  Tema(
    r'EXTINCION DE DOMINIO',
    'Extinción de dominio',
    'Trata de la pérdida de bienes de origen ilícito a favor del Estado.',
  ),
  // --- Laboral y contra el Estado ---
  Tema(
    r'\bREPUEST[AO]\b|REPOSICION (LABORAL|PROVISIONAL|EN EL PUESTO|EN SU PUESTO|DEL (DEMANDANTE|TRABAJADOR))|REPON(ER|GA)[^.;]{0,30}(DEMANDANTE|TRABAJADOR|ACTOR|PUESTO)|(INCORPOR|INCLU)\w+[^.;]{0,30}PLANILLA',
    'Reposición en el trabajo',
    'Trata de que el trabajador vuelva a su puesto o quede en planilla. Coordina el acta de reposición.',
  ),
  Tema(
    r'(DESAPR|OBSERV)\w*[^.;]{0,25}(PERICIA|INFORME PERICIAL|INFORME REVISORIO)',
    'Rechaza la pericia',
    'No se aprueba el informe pericial: habrá que hacerlo de nuevo o corregirlo.',
  ),
  Tema(
    r'EXPEDIENTE ADMINISTRATIVO',
    'Expediente administrativo',
    'Trata del expediente que debe remitir la entidad.',
    tramite: true,
  ),
  Tema(
    r'ACTUACION INMEDIATA',
    'Actuación inmediata de la sentencia',
    'Trata de cumplir la sentencia aunque esté apelada.',
  ),
  Tema(r'ACTOS HOMOGENEOS', 'Represión de actos homogéneos', 'Decide si la agresión que motivó el proceso se repitió.'),
  Tema(
    r'ORGANO DE CONTROL|\bOCI\b|\bODECMA\b|\bANC\b|CONTROL INSTITUCIONAL',
    'Remite copias al órgano de control',
    'Pasa copias para que se investigue una falta. No abre un plazo en este proceso.',
    tramite: true,
  ),
  // --- Recursos y sala ---
  Tema(r'QUEJA', 'Recurso de queja', 'Trata de la queja por un recurso denegado. Si se ampara, el recurso pasa.'),
  Tema(
    r'DISCORDIA|DIRIM\w+[^.;]{0,20}(DISCORDIA|JUEZ)|JUEZ SUPERIOR DIRIMENTE|VOTO SINGULAR|VOTO EN MINORIA',
    'Discordia en la sala',
    'Los jueces no se pusieron de acuerdo: se llama a otro para decidir. Puede haber una nueva vista.',
    tramite: true,
  ),
  Tema(
    r'\bAL VOTO\b|CAUSA AL VOTO',
    'Causa al voto',
    'La sala terminó de oír a las partes y va a resolver.',
    tramite: true,
  ),
  Tema(
    r'COLEGIADO|(CONFORM|INTEGR)\w*[^.;]{0,20}\bSALA\b|SALA (QUEDA|ESTA) (CONFORMAD|INTEGRAD)',
    'Conformación de la sala',
    'Informa qué jueces verán el caso. Si alguno tiene impedimento, es el momento de recusarlo.',
    tramite: true,
  ),
  Tema(
    r'^(DICTAMEN|OPINION FISCAL)|DICTAMEN|VISTA FISCAL|OPINION FISCAL',
    'Dictamen fiscal',
    'Es la opinión del fiscal, o el pase para que la dé. No decide el caso.',
    tramite: true,
  ),
  Tema(
    r'(ELEV|REMI)\w*[^.;]{0,30}CONSULTA|EN CONSULTA',
    'Eleva en consulta',
    'El superior revisará la resolución aunque nadie apele. Hasta entonces no queda firme.',
    tramite: true,
  ),
  Tema(r'ADHERI|ADHESION', 'Adhesión a la apelación', 'La otra parte se suma a la apelación con sus propios agravios.'),
  Tema(
    r'(EXP[EI]D|EMIT|DICT)\w+ (UNA )?(NUEVA|NUEVO) (SENTENCIA|RESOLUCION|FALLO)|NUEVO PRONUNCIAMIENTO',
    'Nuevo pronunciamiento',
    'Hay que volver a resolver según lo que mandó el superior.',
  ),
  Tema(
    r'LLEGADA DE LOS AUTOS|REINGRES\w+',
    'Llegaron los autos',
    'El expediente llegó al juzgado o a la sala que sigue con el caso.',
    tramite: true,
  ),
  // --- Ejecución ---
  Tema(
    r'^ACTA[^.]*\. (DE |LA |DILIGENCIA (DE|DEL) )*(LANZAMIENTO|DESALOJO|MINISTRACION)|ACTA DE (LANZAMIENTO|DESALOJO|MINISTRACION|ENTREGA DE POSESION)',
    'Acta de lanzamiento',
    'Deja constancia de la diligencia de lanzamiento o entrega del bien. Revisa qué quedó anotado.',
    tramite: true,
  ),
  Tema(
    r'LANZAMIENTO|DESCERRAJE|DESOCUP|DESALOJ|MINISTRACION|FUERZA PUBLICA|CERRAJERO|ENTREGA[^.;]{0,15}(INMUEBLE|POSESION|PREDIO)',
    'Lanzamiento o entrega del bien',
    'Trata de sacar a los ocupantes o entregar el bien. Coordina la fecha y el apoyo policial.',
  ),
  Tema(
    r'MARTILLER|TASADOR|ORGANO DE AUXILIO|ADMINISTRADOR JUDICIAL|(DESIGN|NOMBR|SUBROG|ACEPT|JURAMENT)\w*[^.;]{0,30}(PERIT|INTERVENTOR|DEPOSITARI|ADMINISTRADOR JUDICIAL|VEEDOR)|PERIT\w*[^.;]{0,20}(NOMBRAD|DESIGNAD|SUBROG)',
    'Perito o auxiliar judicial',
    'Trata de quién hará la pericia, la tasación o el remate. Puede haber honorarios que pagar.',
  ),
  Tema(
    r'HONORARIOS',
    'Honorarios del perito o auxiliar',
    'Trata de cuánto se paga al perito o auxiliar y a quién le toca.',
  ),
  Tema(
    r'(APRUEB|APROB)\w*[^.;]{0,20}(TASACI|VALORIZACI)',
    'Aprueba la tasación',
    'Queda fijado el valor del bien. Lo que sigue es la convocatoria a remate.',
  ),
  Tema(
    r'ADJUDICATARI|(TRANSF|GRAVAMEN|GRAVAMENES|CARGAS)\w*[^.;]{0,40}(BIEN|INMUEBLE|SIN EFECTO|LEVANT)|LEVANT\w+[^.;]{0,20}(GRAVAM|CARGAS)',
    'Transferencia del bien rematado',
    'Trata de transferir el bien y dejar sin efecto sus cargas.',
  ),
  Tema(
    r'INSOLVENCIA|CONCURSAL|INDECOPI|QUIEBRA',
    'Situación concursal',
    'Trata de la insolvencia de una de las partes. Puede suspender el cobro.',
  ),
  Tema(
    r'(PONER|PONGA|PUEST)\w* A DISPOSICION[^.;]{0,40}(RETENID|SUMA|MONTO|DINERO|JUZGADO)|RETENID[AO]',
    'Entrega del dinero retenido',
    'Ordena poner a disposición del juzgado el dinero retenido. Lo que sigue es pedir su entrega.',
  ),
  Tema(
    r'EFECTIVO EL APERCIBIMIENTO',
    'Hace efectivo el apercibimiento',
    'Se aplica la consecuencia que se había anunciado por no cumplir.',
  ),
  Tema(
    r'CONTRACAUTELA|CAUCION',
    'Contracautela',
    'Trata de la garantía por los daños que podría causar la medida cautelar.',
  ),
  // --- Civil y trámite ---
  Tema(
    r'\bMULTA\b|\bURP\b',
    'Multa',
    'Trata de una multa. Si te afecta, se puede apelar o pedir que se deje sin efecto.',
  ),
  Tema(
    r'AUXILIO JUDICIAL',
    'Auxilio judicial',
    'Decide si se libra a una de las partes de pagar las tasas y gastos del proceso.',
  ),
  Tema(
    r'RECUSACI|ABSTENCI|ABSTENERSE|INHIBICION DEL JUEZ|LLAMADO POR LEY',
    'Recusación o abstención del juez',
    'Trata de si otro juez debe ver el caso.',
  ),
  Tema(
    r'CONTIENDA|CONFLICTO (NEGATIVO|POSITIVO)|\bCOMPETENCIA\b',
    'Qué juzgado es competente',
    'Decide qué juzgado llevará el caso.',
  ),
  Tema(
    r'CADUCIDAD|PRESCRI\w+',
    'Caducidad o prescripción',
    'Trata de si se perdió el derecho por el paso del tiempo. Si se declara, el proceso termina: se puede apelar.',
  ),
  Tema(
    r'\bACUMUL|DESACUMUL',
    'Acumulación de procesos',
    'Trata de unir o separar procesos o pretensiones. Comprueba con qué expediente sigue el caso.',
  ),
  Tema(
    r'(AMPLI|MODIFIC|RETIR)\w+[^.;]{0,12}\bDEMANDA\b',
    'Cambio en la demanda',
    'La demanda se amplía, se modifica o se retira. Si se corre traslado, hay un nuevo plazo para contestarla.',
  ),
  Tema(
    r'ADECU\w+|RECONDU\w+|VIA PROCEDIMENTAL',
    'Cambio de vía procesal',
    'El caso pasa a tramitarse por otra vía. Cambian los plazos: compruébalos.',
  ),
  Tema(
    r'PLAZOS[^.;]{0,30}SUSPEN|SUSPEN\w+[^.;]{0,30}PLAZOS|ESTADO DE EMERGENCIA|HUELGA',
    'Suspensión de plazos o labores',
    'Los plazos o las labores se suspendieron. Comprueba desde cuándo y hasta cuándo: puede mover tus vencimientos.',
    tramite: true,
  ),
  Tema(
    r'FALLECI|DEFUNCI|MUERTE DEL?',
    'Fallecimiento de una parte',
    'Una de las partes falleció. El proceso se detiene hasta que se incorporen sus herederos.',
  ),
  Tema(
    r'ASAMBLEA|JUNTA (GENERAL|DE ACCIONISTAS|OBLIGATORIA)',
    'Convocatoria a asamblea o junta',
    'Trata de convocar a los socios o asociados.',
  ),
  Tema(
    r'ESCRITURA PUBLICA|MINUTA',
    'Escritura pública',
    'Trata de otorgar la escritura pública. Si la otra parte no firma, puede hacerlo el juez.',
  ),
  Tema(
    r'ASIENTO REGISTRAL|PARTIDA REGISTRAL|INSCRI\w+[^.;]{0,30}(REGISTR|SUNARP)',
    'Inscripción registral',
    'Trata de inscribir o cancelar algo en Registros Públicos. Haz seguimiento al título.',
    tramite: true,
  ),
  Tema(
    r'ALLAN(ADO|ADA|AMIENTO)\b',
    'Allanamiento a la demanda',
    'La parte demandada acepta lo que se le pide. Suele seguir la sentencia.',
  ),
  Tema(
    r'EXTINCION DEL PROCESO|EXTINGUID\w+ EL PROCESO',
    'Extinción del proceso',
    'El proceso termina. Revisa por qué y si conviene apelar.',
  ),
  Tema(
    r'SIN EFECTO[^.;]{0,20}APERCIBIMIENTO',
    'Retira el apercibimiento',
    'Ya no se aplica la consecuencia que se había anunciado por no cumplir.',
  ),
  Tema(
    r'(DEJ\w+|QUED\w+) SIN EFECTO[^.;]{0,20}(RESOLUCION|AUTO|DECRETO|PROVEIDO)',
    'Deja sin efecto una resolución',
    'Una resolución anterior ya no vale. Mira cuál es y qué se decide en su lugar.',
  ),
  Tema(
    r'RECOMPOSICI|EXTRAVI|REHACER EL EXPEDIENTE',
    'Recomposición del expediente',
    'Se está rehaciendo un expediente perdido. Presenta las copias que tengas de tus escritos y resoluciones.',
  ),
  Tema(
    r'(TESTIG|TESTIMONIAL|EXHIBICI|MEDIOS? PROBATORI|MEDIOS? DE PRUEBA|PRUEBA DE OFICIO|COTEJO|INSPECCION JUDICIAL)',
    'Sobre las pruebas',
    'Decide qué pruebas se actúan o se dejan de lado. Revisa si afecta a alguna de las tuyas.',
  ),
  Tema(r'\bTACHA|OPOSICI', 'Tacha u oposición', 'Trata de una prueba o una medida que una de las partes cuestiona.'),
  Tema(
    r'HABILIT\w+[^.;]{0,30}(DIA|HORA|LUGAR|FERIADO|INHABIL)|DIAS? Y HORAS? INHABIL',
    'Habilita días y horas',
    'Permite hacer una diligencia en días u horas que no son hábiles.',
    tramite: true,
  ),
  Tema(
    r'EXHORTO|COMISION\w* AL JUZGADO',
    'Exhorto',
    'Se encarga una diligencia a otro juzgado. Haz seguimiento a su diligenciamiento y devolución.',
    tramite: true,
  ),
  Tema(
    r'\bPARTES? (JUDICIAL|DOBLE|CORRESPONDIENTE|REGISTRAL)|\bPARTES\b[^.;]{0,30}(REGISTR|SUNARP)|(FACCION|CURS|REMIT|REMIS|EXPID)\w*[^.;]{0,12}\bPARTES?\b',
    'Partes para Registros Públicos',
    'Se envían los documentos para inscribir lo resuelto. Haz seguimiento al título en SUNARP.',
    tramite: true,
  ),
  Tema(
    r'SOBRECART|CEDULA|NOTIFICADOR|NOTIFICA(CION|CIONES|R|RSE|DO|DA)\b|^[A-Z ]*\. NOTIFIQUESE|NOTIFIQUESE (EN|AL?|POR|NUEVAMENTE|CORRECTAMENTE)\b',
    'Notificaciones',
    'Trata de cómo o a quién se notifica. No abre ningún plazo por sí mismo.',
    tramite: true,
  ),
  Tema(
    r'DEVU\w+[^.;]{0,20}ANEXOS|DESGLOSE|ENTREG\w+[^.;]{0,20}(ANEXOS|DOCUMENTOS|ACTUADOS)',
    'Entrega de documentos',
    'Se devuelven o entregan documentos del expediente. Recógelos en el juzgado.',
    tramite: true,
  ),
  Tema(
    r'ARCHIVO (CENTRAL|MODULAR|GENERAL|PASIVO)|DESARCHIV',
    'Archivo central',
    'El expediente va al archivo central o vuelve de él. Para usarlo hay que pedir su desarchivamiento.',
    tramite: true,
  ),
  Tema(
    r'(CARECE|CARECIENDO|SIN|CARENTE)( DE)? OBJETO|HAG\w+ VALER|A SALVO SU DERECHO|OCURR(A|IR) (CONFORME|EN|A)|SOLICITELO|PIDALO|EN (LA VIA|SU OPORTUNIDAD) (Y MODO|CORRESPONDIENTE|PERTINENTE)',
    'No atiende el pedido',
    'El juzgado no resuelve el pedido: dice que ya no hace falta, o que se plantee en otra vía u otro momento.',
    tramite: true,
  ),
  Tema(
    r'\bIMPULS\w+',
    'Impulso del proceso',
    'Trata de quién tiene que dar el siguiente paso. Si le toca a tu parte, no dejes que el proceso se detenga.',
    tramite: true,
  ),
  Tema(
    r'EXHORTA|LLAM\w+[^.;]{0,12}ATENCION|BUENA FE|\bCELO\b',
    'Llamada de atención',
    'El juez recuerda a alguien cómo debe actuar. No abre ningún plazo.',
    tramite: true,
  ),
  Tema(
    r'\bAUDIOS?\b|\bVIDEOS?\b|GRABACI',
    'Audio o video de la audiencia',
    'Trata de la grabación de la audiencia. Pídela si la necesitas para un recurso.',
    tramite: true,
  ),
  Tema(r'RESERV(ESE|AR|A|ANDO)\b', 'Queda en reserva', 'El juzgado resolverá el escrito más adelante.', tramite: true),
  Tema(
    r'(PROS[IE]G|CONTIN[UU])\w+|SEGUN SU ESTADO',
    'El proceso sigue',
    'Se ordena continuar con el trámite.',
    tramite: true,
  ),
  Tema(
    r'REDISTRIBU|TRANSITORIO|CARGA PROCESAL|REASIGN',
    'Cambio de juzgado',
    'El expediente pasa a otro juzgado. Comprueba cuál es y quién es el nuevo especialista.',
    tramite: true,
  ),
  Tema(
    r'(REMI(T|S)|DERIV|DEVOLV|DEVUEL)\w*[^.;]{0,60}(JUZGADO|JUEZ|SALA|FISCALIA|CORTE)|REMISION DE (LOS )?(ACTUADOS|AUTOS)|AUTO DE REMISION',
    'Remite el expediente',
    'El expediente va a otro juzgado, sala o fiscalía. Averigua a cuál y con qué número sigue.',
    tramite: true,
  ),
  Tema(
    r'(SE ENCUENTRA|UBICA|ESTA|PASA|INGRES\w+|ENTREG\w+|RECIB\w+|DEVUEL\w+)[^.;]{0,30}(CASILLERO|BANDEJA|LEGAJO|MESA DE PARTES|SECRETARI|ESPECIALISTA|ASISTENTE|CDG|\bMPU\b|ANAQUEL|PAQUETE|CALIFICACI|DESPACHO)|EN CALIFICACION|FOTOCOPI|DIGITALIZ|LEGAJO|COSER|FOLIA',
    'Movimiento interno',
    'Dice dónde está el expediente o quién lo tiene. No abre ningún plazo.',
    tramite: true,
  ),
  Tema(
    r'(CERTIFICADO DE )?DEPOSITO (JUDICIAL|ADMINISTRATIVO)|CERTIFICADO DE DEPOSITO',
    'Depósito judicial',
    'Hay un depósito judicial en el expediente.',
    tramite: true,
  ),
  Tema(
    r'EXTREMO (DE LA|DE SU|REFERIDO|SOBRE)',
    'Parte de lo pedido',
    'Resuelve solo una parte de lo pedido; lo demás sigue su curso.',
  ),
  Tema(
    r'FORM(ESE|AR|ACION)\b[^.;]{0,20}(CUADERNO|TOMO|LEGAJO|EXPEDIENTE|INCIDENTE)|CUADERNO',
    'Cuaderno del expediente',
    'Se abre o se mueve un cuaderno aparte. No abre ningún plazo por sí mismo.',
    tramite: true,
  ),
  Tema(r'\bAPR(UEB|OB)\w*', 'Aprobación', 'El juzgado aprueba lo que se le presentó. Revisa si te perjudica.'),
  // --- Se menciona, sin decir qué se decidió ---
  Tema(
    r'CALIFICA(CION)?( DE)?( LA)? DEMANDA',
    'Calificación de la demanda',
    'El juzgado calificó la demanda, pero la sumilla no dice si la admitió. Compruébalo hoy: si es inadmisible, corre el plazo para subsanar.',
    dudoso: true,
  ),
  Tema(
    r'CASACION',
    'Sobre la casación',
    'Trata del recurso de casación, pero la sumilla no dice qué se decidió.',
    dudoso: true,
  ),
  Tema(
    r'APELACI|RECURSO|IMPUGNA',
    'Sobre un recurso',
    'Trata de un recurso, pero la sumilla no dice si se concede.',
    dudoso: true,
  ),
  Tema(
    r'EXCEPCI',
    'Sobre las excepciones',
    'Trata de las excepciones, pero la sumilla no dice si se amparan. Compruébalo: se puede apelar en tres días.',
    dudoso: true,
  ),
  Tema(
    r'NULIDAD',
    'Sobre una nulidad',
    'Trata de un pedido de nulidad, pero la sumilla no dice qué se decidió.',
    dudoso: true,
  ),
  Tema(
    r'CAUTELAR|EMBARGO|SECUESTRO',
    'Sobre la medida cautelar',
    'Trata de una medida cautelar, pero la sumilla no dice qué se decidió.',
    dudoso: true,
  ),
  Tema(
    r'LIQUIDACI|DEVENGAD|INTERESES|COSTAS|COSTOS',
    'Sobre la liquidación',
    'Trata de una liquidación, pero la sumilla no dice si se aprueba o se puede observar.',
    dudoso: true,
  ),
  Tema(
    r'PERIT|PERICI',
    'Sobre la pericia',
    'Trata del perito o de su informe, pero la sumilla no dice qué se ordena.',
    dudoso: true,
  ),
  Tema(
    r'\bTASAS?\b|ARANCEL',
    'Sobre una tasa judicial',
    'Trata de una tasa judicial. Comprueba si falta pagarla o presentar la constancia.',
    dudoso: true,
  ),
  Tema(
    r'EJECUCION',
    'Sobre la ejecución',
    'Trata de la ejecución, pero la sumilla no dice qué se ordena.',
    dudoso: true,
  ),
  Tema(
    r'\bDEMANDA\b',
    'Sobre la demanda',
    'Trata de la demanda, pero la sumilla no dice qué se decidió.',
    dudoso: true,
  ),
];

/// Lo que presenta una parte y no es ninguna de las clases que cierran plazos.
const _temasEscrito = [
  Tema(r'ENDOS|ENTREGA[^.;]{0,20}(CERTIFICADO|DEPOSITO|DINERO|CONSIGNA)|COBRO', 'Pide el cobro de un depósito', ''),
  Tema(
    r'(LEVANT|VARIA|CANCEL|SUSTITU|DESAFECT|REDUC)\w*[^.;]{0,30}(CAUTELAR|EMBARGO|MEDIDA)',
    'Pide cambiar o levantar la medida cautelar',
    '',
  ),
  Tema(r'CONTRACAUTELA|CAUCION', 'Contracautela', ''),
  Tema(r'REDAM|DEUDOR\w* ALIMENTARI', 'Pide la inscripción en el REDAM', ''),
  Tema(r'DESARCHIV', 'Pide el desarchivamiento', ''),
  Tema(r'ARCHIV', 'Pide el archivo', ''),
  Tema(r'ABANDONO', 'Pide que se declare el abandono', ''),
  Tema(r'ACUMUL', 'Pide la acumulación', ''),
  Tema(
    r'CORRECCION|CORRIJA|ACLARACI|\bACLAR|INTEGRACION|\bINTEGR|RECTIFI',
    'Pide corregir o aclarar una resolución',
    '',
  ),
  Tema(r'DESGLOSE|DEVOLUCION DE ANEXOS', 'Pide el desglose de documentos', ''),
  Tema(r'LANZAMIENTO|DESALOJO|DESCERRAJE|MINISTRACION', 'Pide el lanzamiento', ''),
  Tema(r'SUCESI|SUCESOR|FALLECI|DEFUNCI|MUERTE', 'Fallecimiento o sucesión procesal', ''),
  Tema(r'CURADOR', 'Pide un curador procesal', ''),
  Tema(r'EDICTO', 'Sobre los edictos', ''),
  Tema(r'SOBRECART|NOTIFI|CEDULA', 'Sobre las notificaciones', ''),
  Tema(
    r'(PRORR?OGA|AMPLIACION|MAYOR|ADICIONAL)[^.;]{0,20}PLAZO|PLAZO[^.;]{0,15}(ADICIONAL|AMPLIATORIO)',
    'Pide más plazo',
    '',
  ),
  Tema(r'(CONCLUSION|CONCLUI|SUSTRACCION)[^.;]{0,30}', 'Pide que concluya el proceso', ''),
  Tema(r'(PERITO|PERITA)[^.;]{0,20}ACEPT|ACEPT\w+[^.;]{0,20}CARGO', 'El perito acepta el cargo', ''),
  Tema(r'INFORME PERICIAL|PERICIA|PERIT|TASACI', 'Informe o pedido sobre la pericia', ''),
  Tema(r'RENUNCI', 'Renuncia a la defensa o a un derecho', ''),
  Tema(r'RECUS', 'Recusación', ''),
  Tema(r'TERCERIA', 'Tercería', ''),
  Tema(r'PENSION|ALIMENTO|DEVENGAD', 'Sobre la pensión de alimentos', ''),
  Tema(r'\bTASAS?\b|ARANCEL', 'Presenta una tasa judicial', ''),
  Tema(r'EXPEDIENTE ADMINISTRATIVO', 'Remite el expediente administrativo', ''),
  Tema(r'DICTAMEN|FISCAL', 'Escrito o dictamen del fiscal', ''),
  Tema(r'ALLANA', 'Se allana a la demanda', ''),
  Tema(r'TRANSACC|CONCILI|ACUERDO', 'Propone o presenta un acuerdo', ''),
  Tema(r'AUXILIO JUDICIAL', 'Pide auxilio judicial', ''),
  Tema(
    r'CES(E|ACION)[^.;]{0,20}PRISION|VARIACION[^.;]{0,20}(PRISION|COMPARECENCIA|DETENCION)',
    'Pide el cese de la prisión preventiva',
    '',
  ),
  Tema(r'TUTELA DE DERECHOS', 'Pide tutela de derechos', ''),
  Tema(r'CONTROL DE(L)? PLAZO', 'Pide el control de plazo', ''),
  Tema(r'REHABILIT|ANTECEDENTES', 'Pide la rehabilitación', ''),
  Tema(r'BENEFICIO PENIT|SEMILIBERTAD|LIBERACION CONDICIONAL', 'Pide un beneficio penitenciario', ''),
  Tema(r'LECTURA', 'Pide leer el expediente', ''),
  Tema(r'AVOCAMIENTO|AVOQ|AVOC', 'Pide el avocamiento del juez', ''),
  Tema(r'(FECHA|PROGRAM\w+|SENAL\w+)[^.;]{0,30}(AUDIENCIA|VISTA|DILIGENCIA)|AUDIENCIA', 'Sobre la audiencia', ''),
  Tema(r'SANEA', 'Pide el saneamiento del proceso', ''),
  Tema(r'\bOFICI|EXHORTO|\bPARTES\b', 'Pide que se cursen oficios o partes', ''),
  Tema(r'INHIBI|INCOMPETEN|DECLINA', 'Cuestiona la competencia', ''),
  Tema(r'DOMICILIO|DIRECCION', 'Señala o cambia el domicilio', ''),
  Tema(r'LITISCONSO|INTERVENCION|TERCERO|CESION|SUSTITUCION', 'Pide incorporarse o que se incorpore a alguien', ''),
  Tema(r'INFORMA|COMUNICA|HACE DE CONOCIMIENTO|PONE EN CONOCIMIENTO', 'Informa algo al juzgado', ''),
  Tema(r'TENGA(SE)? PRESENTE|TENER PRESENTE', 'Pide que se tenga presente algo', ''),
];

final _compilados = [for (final t in _temas) (RegExp(t.patron), t)];
final _compiladosEscrito = [for (final t in _temasEscrito) (RegExp(t.patron), t)];

/// De qué trata lo que emite el órgano; nulo si no se reconoce.
Tema? temaDe(String normal) => _compilados.where((t) => t.$1.hasMatch(normal)).firstOrNull?.$2;

/// De qué trata un escrito.
Tema? temaDeEscrito(String normal) => _compiladosEscrito.where((t) => t.$1.hasMatch(normal)).firstOrNull?.$2;

/// Para saber si algún patrón está mal escrito.
Iterable<Tema> get todosLosTemas => [..._temas, ..._temasEscrito];
