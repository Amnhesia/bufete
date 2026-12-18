/// Plantillas con las que arranca un despacho nuevo. Los marcadores con punto
/// se rellenan solos a partir del expediente seleccionado.
const plantillasBase = <Map<String, String>>[
  {
    'nombre': 'Escrito de personación',
    'categoria': 'Trámite',
    'descripcion': 'Personación del procurador y la dirección letrada en un procedimiento en curso.',
    'cuerpo': '''AL {{expediente.organo}}

{{procurador}}, Procurador de los Tribunales, en nombre y representación de {{cliente.nombre}}, con {{cliente.documento}}, según acredito mediante {{acreditación_representación}}, bajo la dirección letrada de {{abogado.nombre}}, colegiado n.º {{abogado.colegiado}}, ante el Juzgado comparezco en los autos de {{expediente.procedimiento}} n.º {{expediente.autos}} y, como mejor proceda en Derecho, DIGO:

Que, por medio del presente escrito, me persono en las actuaciones en la representación indicada, solicitando que se me tenga por parte y se entiendan conmigo las sucesivas diligencias y notificaciones.

Por lo expuesto,

SUPLICO AL JUZGADO que tenga por presentado este escrito, se sirva admitirlo, me tenga por personado y parte en la representación que ostento y acuerde que en lo sucesivo se entiendan conmigo las diligencias que hayan de practicarse.

En {{despacho.ciudad}}, a {{fecha_escrito:fecha}}.''',
  },
  {
    'nombre': 'Solicitud de suspensión de vista',
    'categoria': 'Trámite',
    'descripcion': 'Petición de nuevo señalamiento por coincidencia con otra vista.',
    'cuerpo': '''AL {{expediente.organo}}

{{procurador}}, Procurador de los Tribunales, en nombre de {{cliente.nombre}}, en los autos de {{expediente.procedimiento}} n.º {{expediente.autos}}, ante el Juzgado comparezco y DIGO:

PRIMERO.- Que se encuentra señalada la celebración de la vista para el día {{fecha_vista:fecha}}.

SEGUNDO.- Que el letrado que suscribe, {{abogado.nombre}}, tiene señalada para la misma fecha y hora la vista del procedimiento {{otro_procedimiento}}, seguido ante {{otro_organo}}, cuya citación es anterior a la recibida en estos autos, según se acredita con la copia que se acompaña.

TERCERO.- Que, de conformidad con el artículo 188.1.6.º de la Ley de Enjuiciamiento Civil, procede la suspensión y el nuevo señalamiento.

Por lo expuesto,

SUPLICO AL JUZGADO que acuerde la suspensión de la vista señalada y proceda a un nuevo señalamiento.

En {{despacho.ciudad}}, a {{fecha_escrito:fecha}}.''',
  },
  {
    'nombre': 'Demanda de juicio verbal (reclamación de cantidad)',
    'categoria': 'Demandas',
    'descripcion': 'Reclamación de cantidad hasta 15.000 €.',
    'cuerpo': '''AL JUZGADO DE PRIMERA INSTANCIA DE {{partido_judicial}} QUE POR TURNO CORRESPONDA

{{procurador}}, Procurador de los Tribunales, en nombre y representación de {{cliente.nombre}}, con {{cliente.documento}} y domicilio en {{cliente.domicilio}}, bajo la dirección letrada de {{abogado.nombre}}, ante el Juzgado comparezco y, como mejor proceda en Derecho, DIGO:

Que mediante el presente escrito formulo DEMANDA DE JUICIO VERBAL en reclamación de {{importe:moneda}} contra {{expediente.contraparte}}, con domicilio en {{domicilio_demandado}}, en base a los siguientes

HECHOS

PRIMERO.- {{hechos:parrafo}}

SEGUNDO.- Pese a los requerimientos extrajudiciales efectuados, el último de ellos el {{fecha_requerimiento:fecha}}, la parte demandada no ha atendido el pago de la cantidad adeudada.

FUNDAMENTOS DE DERECHO

I. Jurisdicción y competencia: artículos 45 y 50 de la Ley de Enjuiciamiento Civil.

II. Procedimiento: juicio verbal por razón de la cuantía, artículo 250.2 LEC.

III. Fondo: artículos 1088, 1091, 1100 y 1108 del Código Civil.

IV. Costas: artículo 394 LEC.

Por lo expuesto,

SUPLICO AL JUZGADO que, teniendo por presentado este escrito con sus documentos, se sirva admitirlo y tener por formulada demanda de juicio verbal contra {{expediente.contraparte}} y, previos los trámites legales, dicte sentencia por la que se condene a la demandada a abonar a mi mandante la cantidad de {{importe:moneda}}, más los intereses legales desde la fecha de la reclamación, con expresa imposición de costas.

En {{despacho.ciudad}}, a {{fecha_escrito:fecha}}.''',
  },
  {
    'nombre': 'Requerimiento de pago (burofax)',
    'categoria': 'Extrajudicial',
    'descripcion': 'Requerimiento fehaciente previo a la reclamación judicial.',
    'cuerpo': '''{{despacho.nombre}}
{{despacho.ciudad}}, {{fecha_escrito:fecha}}

A la atención de {{expediente.contraparte}}
{{domicilio_deudor}}

Asunto: requerimiento de pago

Muy señores nuestros:

Nos dirigimos a ustedes en nombre y representación de {{cliente.nombre}} para requerirles formalmente el pago de {{importe:moneda}}, correspondiente a {{concepto_deuda}}, cantidad vencida y exigible desde el {{fecha_vencimiento:fecha}}.

Les concedemos un plazo de {{días_pago:numero}} días naturales desde la recepción de esta comunicación para que procedan al abono mediante transferencia a la cuenta {{cuenta_bancaria}}.

Transcurrido dicho plazo sin que se haya efectuado el pago, iniciaremos sin más aviso las acciones judiciales oportunas en reclamación de la deuda, intereses y costas.

Atentamente,

{{abogado.nombre}}
Abogado, colegiado n.º {{abogado.colegiado}}''',
  },
  {
    'nombre': 'Hoja de encargo profesional',
    'categoria': 'Despacho',
    'descripcion': 'Encargo y presupuesto de honorarios para firma del cliente.',
    'cuerpo': '''HOJA DE ENCARGO PROFESIONAL

En {{despacho.ciudad}}, a {{fecha_escrito:fecha}}.

REUNIDOS

De una parte, {{cliente.nombre}}, con {{cliente.documento}} y domicilio en {{cliente.domicilio}}, en adelante el CLIENTE.

De otra, {{abogado.nombre}}, abogado colegiado n.º {{abogado.colegiado}}, en nombre de {{despacho.nombre}}, en adelante el DESPACHO.

ACUERDAN

PRIMERO. Objeto. El CLIENTE encarga al DESPACHO la dirección letrada en el asunto: {{expediente.titulo}}.

SEGUNDO. Alcance. El encargo comprende {{alcance:parrafo}}. Cualquier actuación no incluida, incluidos los recursos, se presupuestará aparte.

TERCERO. Honorarios. Se fijan en {{expediente.honorarios:moneda}} más IVA, a abonar {{forma_pago}}. No incluyen derechos de procurador, tasas ni otros suplidos.

CUARTO. Protección de datos. Los datos del CLIENTE se tratarán con la única finalidad de prestar el servicio encargado, conforme al Reglamento (UE) 2016/679.

Y en prueba de conformidad, firman por duplicado.

EL CLIENTE                                        EL DESPACHO''',
  },
];
