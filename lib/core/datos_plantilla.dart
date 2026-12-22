import 'plantillas.dart';

/// Un dato que se puede poner en una plantilla, con un ejemplo de cómo queda
/// escrito en el documento.
class DatoPlantilla {
  const DatoPlantilla(this.marcador, this.descripcion, this.ejemplo);

  /// Lo que va entre llaves: `fecha_de_audiencia:fecha`.
  final String marcador;
  final String descripcion;
  final String ejemplo;

  String get clave => marcador.split(':').first;
  TipoCampo get tipo => TipoCampo.desde(marcador.split(':').elementAtOrNull(1));
  String get texto => '{{$marcador}}';
}

class GrupoDatos {
  const GrupoDatos(this.titulo, this.datos);

  final String titulo;
  final List<DatoPlantilla> datos;
}

/// Trozo de texto ya redactado con varios datos dentro.
class BloqueDatos {
  const BloqueDatos(this.titulo, this.descripcion, this.texto);

  final String titulo;
  final String descripcion;
  final String texto;
}

/// Datos que se completan solos con el expediente, su cliente, el abogado
/// responsable, los ajustes del estudio y la fecha del día.
const gruposAutomaticos = [
  GrupoDatos('Cliente', [
    DatoPlantilla('cliente.nombre', 'Nombre o razón social', 'María Elena Torres Vílchez'),
    DatoPlantilla('cliente.nombre_mayusculas', 'Nombre en mayúsculas', 'MARÍA ELENA TORRES VÍLCHEZ'),
    DatoPlantilla(
      'cliente.generales',
      'Generales completas: nombre, documento, estado civil, ocupación y domicilio',
      'MARÍA ELENA TORRES VÍLCHEZ, con DNI N° 45879632, de estado civil soltera, de ocupación docente, con domicilio real en…',
    ),
    DatoPlantilla('cliente.identificacion', 'Documento con su tipo', 'DNI N° 45879632'),
    DatoPlantilla('cliente.tipo_documento', 'Tipo de documento', 'DNI'),
    DatoPlantilla('cliente.documento', 'Número de DNI o RUC', '45879632'),
    DatoPlantilla('cliente.domicilio', 'Domicilio real o fiscal', 'Jr. Huallaga 345, Cercado de Lima'),
    DatoPlantilla('cliente.ocupacion', 'Ocupación', 'docente'),
    DatoPlantilla('cliente.estado_civil', 'Estado civil', 'soltera'),
    DatoPlantilla('cliente.representante', 'Representante legal (empresas)', 'Jorge Luis Salas Paredes'),
    DatoPlantilla('cliente.email', 'Correo del cliente', 'mtorres@correo.pe'),
    DatoPlantilla('cliente.telefono', 'Teléfono del cliente', '987 654 321'),
  ]),
  GrupoDatos('Expediente y proceso', [
    DatoPlantilla('expediente.numero', 'N° de expediente judicial', '04127-2026-0-1801-JR-CI-05'),
    DatoPlantilla(
      'expediente.juzgado',
      'Juzgado, sala o entidad, en mayúsculas',
      '5.° JUZGADO ESPECIALIZADO EN LO CIVIL DE LIMA',
    ),
    DatoPlantilla(
      'expediente.organo',
      'Juzgado, sala o entidad, tal como se registró',
      '5.° Juzgado Especializado en lo Civil de Lima',
    ),
    DatoPlantilla(
      'expediente.corte_superior',
      'Corte Superior, según el número del expediente',
      'Corte Superior de Justicia de Lima',
    ),
    DatoPlantilla('expediente.distrito_judicial', 'Distrito judicial, según el número del expediente', 'Lima'),
    DatoPlantilla('expediente.especialidad', 'Especialidad, según el número del expediente', 'Civil'),
    DatoPlantilla('expediente.año', 'Año del expediente judicial', '2026'),
    DatoPlantilla('expediente.especialista', 'Especialista legal', 'Patricia Rojas Medina'),
    DatoPlantilla('expediente.proceso', 'Proceso o vía procedimental', 'Proceso único de ejecución'),
    DatoPlantilla('expediente.pretension', 'Materia o pretensión, en minúsculas', 'obligación de dar suma de dinero'),
    DatoPlantilla('expediente.materia', 'Área del derecho', 'Civil'),
    DatoPlantilla('expediente.contraparte', 'Parte contraria', 'Constructora Los Andes S.A.C.'),
    DatoPlantilla(
      'expediente.contraparte_mayusculas',
      'Parte contraria en mayúsculas',
      'CONSTRUCTORA LOS ANDES S.A.C.',
    ),
    DatoPlantilla('expediente.referencia', 'Referencia interna del estudio', '2026-031'),
    DatoPlantilla('expediente.fecha_inicio', 'Fecha de apertura en el estudio', '3 de febrero de 2026'),
    DatoPlantilla('expediente.estado', 'Estado en el estudio', 'En trámite'),
    DatoPlantilla('expediente.estado_cej', 'Último estado visto en el CEJ', 'EN TRÁMITE'),
    DatoPlantilla('expediente.honorarios', 'Honorarios pactados', '3,500.00'),
    DatoPlantilla(
      'expediente.honorarios_letras',
      'Honorarios pactados, en letras',
      'TRES MIL QUINIENTOS Y 00/100 SOLES',
    ),
  ]),
  GrupoDatos('Agenda del expediente', [
    DatoPlantilla('agenda.proxima_audiencia', 'Fecha de la próxima audiencia', '15 de enero de 2027'),
    DatoPlantilla('agenda.hora_audiencia', 'Hora de la próxima audiencia', '09:45'),
    DatoPlantilla('agenda.lugar_audiencia', 'Lugar de la próxima audiencia', 'Sala de audiencias 3 — Sede laboral'),
    DatoPlantilla('agenda.proximo_plazo', 'Próximo plazo pendiente', 'Absolver excepciones'),
    DatoPlantilla('agenda.vence_el', 'Fecha en que vence ese plazo', '8 de enero de 2027'),
  ]),
  GrupoDatos('Abogado', [
    DatoPlantilla('abogado.nombre', 'Abogado responsable del expediente', 'Rosa Quispe Mendoza'),
    DatoPlantilla('abogado.nombre_mayusculas', 'Abogado responsable, en mayúsculas', 'ROSA QUISPE MENDOZA'),
    DatoPlantilla('abogado.colegiatura', 'Registro del colegio de abogados', 'CAL 45872'),
    DatoPlantilla('abogado.casilla', 'Casilla electrónica SINOE', '58741'),
    DatoPlantilla('abogado.email', 'Correo del abogado', 'rquispe@estudio.pe'),
  ]),
  GrupoDatos('Estudio', [
    DatoPlantilla('estudio.nombre', 'Nombre del estudio', 'Quispe & Huamán Abogados'),
    DatoPlantilla('estudio.ciudad', 'Ciudad del estudio', 'Lima'),
    DatoPlantilla(
      'estudio.domicilio_procesal',
      'Domicilio procesal del estudio',
      'Av. Arequipa 1250, oficina 504, Lince',
    ),
  ]),
  GrupoDatos('Fecha', [
    DatoPlantilla('fecha_escrito:fecha', 'Fecha del escrito (se puede cambiar al redactar)', '15 de marzo de 2027'),
    DatoPlantilla('fecha.hoy', 'Fecha de hoy', '15 de marzo de 2027'),
    DatoPlantilla('fecha.hoy_corta', 'Fecha de hoy, abreviada', '15/03/2027'),
    DatoPlantilla('fecha.lugar_y_fecha', 'Ciudad del estudio y fecha de hoy', 'Lima, 15 de marzo de 2027'),
    DatoPlantilla('fecha.año', 'Año en curso', '2027'),
  ]),
];

/// Datos frecuentes que escribe quien redacta. Los nombres coinciden con los
/// de los modelos incluidos, así que un mismo dato se llama igual en todos.
const gruposDeEjemplo = [
  GrupoDatos('Escrito', [
    DatoPlantilla('sumilla', 'Sumilla', 'Absuelvo traslado de excepciones'),
    DatoPlantilla('escrito_n', 'Número de escrito', '3'),
    DatoPlantilla('cuaderno', 'Cuaderno', 'Principal'),
    DatoPlantilla('calidad_procesal', 'Calidad en que se actúa', 'demandante'),
    DatoPlantilla('vía_procedimental', 'Vía procedimental', 'proceso abreviado'),
    DatoPlantilla('cuantía:moneda', 'Cuantía o monto del petitorio', '18,500.00'),
    DatoPlantilla(
      'petitorio:parrafo',
      'Lo que se pide al juez',
      'Se ordene a la demandada pagar la suma adeudada, más intereses legales, costas y costos.',
    ),
    DatoPlantilla(
      'fundamentos_de_hecho:parrafo',
      'Fundamentos de hecho',
      'Con fecha 10 de enero de 2026, las partes celebraron un contrato de mutuo…',
    ),
    DatoPlantilla(
      'fundamentos_de_derecho:parrafo',
      'Fundamentos de derecho',
      'Artículos 1219, 1242 y 1648 del Código Civil; artículo 424 del Código Procesal Civil.',
    ),
    DatoPlantilla(
      'medios_probatorios:parrafo',
      'Medios probatorios',
      '1. Copia del contrato de mutuo. 2. Carta notarial de requerimiento de pago.',
    ),
    DatoPlantilla('anexos:parrafo', 'Anexos', '1-A Copia del DNI. 1-B Copia del contrato.'),
    DatoPlantilla('otrosí_digo:parrafo', 'Otrosí digo', 'Que, autorizo al abogado a recabar los partes judiciales.'),
  ]),
  GrupoDatos('Resoluciones y notificaciones', [
    DatoPlantilla('resolución_n', 'Número de la resolución', '5'),
    DatoPlantilla('fecha_de_resolución:fecha', 'Fecha de la resolución', '12 de marzo de 2027'),
    DatoPlantilla('fecha_de_notificación:fecha', 'Fecha en que se notificó', '14 de marzo de 2027'),
    DatoPlantilla('lo_que_resuelve', 'Lo que dispone la resolución', 'admitir a trámite la demanda'),
    DatoPlantilla('resolución_impugnada', 'Resolución que se impugna', 'Resolución N° 8, que contiene la sentencia'),
    DatoPlantilla('plazo_en_días:numero', 'Plazo en días hábiles', '5'),
    DatoPlantilla('fojas', 'Fojas o folios', '125'),
  ]),
  GrupoDatos('Audiencias', [
    DatoPlantilla('tipo_de_audiencia', 'Tipo de audiencia', 'audiencia única'),
    DatoPlantilla('fecha_de_audiencia:fecha', 'Fecha de la audiencia', '20 de abril de 2027'),
    DatoPlantilla('hora_de_audiencia', 'Hora de la audiencia', '10:30'),
    DatoPlantilla('lugar_de_audiencia', 'Lugar de la audiencia', 'Sala 4, sede judicial Alzamora Valdez'),
    DatoPlantilla('enlace_de_audiencia', 'Enlace de la videoconferencia', 'https://meet.google.com/abc-defg-hij'),
    DatoPlantilla(
      'motivo_de_la_reprogramación:parrafo',
      'Motivo de la reprogramación',
      'cruce con otra diligencia programada con anterioridad',
    ),
  ]),
  GrupoDatos('Importes y pagos', [
    DatoPlantilla('monto:moneda', 'Importe en cifras', '12,500.00'),
    DatoPlantilla('monto:letras', 'El mismo importe, en letras', 'DOCE MIL QUINIENTOS Y 00/100 SOLES'),
    DatoPlantilla('intereses:moneda', 'Intereses', '1,250.00'),
    DatoPlantilla('tasa_de_interés', 'Tasa de interés', '1.5 % mensual'),
    DatoPlantilla('costas_y_costos:moneda', 'Costas y costos', '2,000.00'),
    DatoPlantilla('número_de_cuotas:numero', 'Número de cuotas', '12'),
    DatoPlantilla('fecha_de_vencimiento:fecha', 'Fecha de vencimiento', '30 de junio de 2027'),
    DatoPlantilla('forma_de_pago', 'Forma de pago', 'transferencia bancaria'),
    DatoPlantilla('banco', 'Banco', 'Banco de la Nación'),
    DatoPlantilla('número_de_cuenta', 'Número de cuenta', '191-12345678-0-12'),
    DatoPlantilla('cci', 'Código de cuenta interbancario', '002-191-112345678012-55'),
  ]),
  GrupoDatos('Partes', [
    DatoPlantilla('demandado_nombre', 'Nombre de la parte', 'Carlos Alberto Ríos Vega'),
    DatoPlantilla('demandado_dni:dni', 'DNI: consulta RENIEC y completa el nombre', '41256789'),
    DatoPlantilla('demandado_estado_civil', 'Estado civil', 'casado'),
    DatoPlantilla('demandado_ocupacion', 'Ocupación', 'comerciante'),
    DatoPlantilla('demandado_domicilio', 'Domicilio', 'Av. Brasil 1420, Jesús María'),
    DatoPlantilla('demandado_ruc:ruc', 'RUC: consulta SUNAT y completa razón social y domicilio', '20512345678'),
    DatoPlantilla('demandado_razon_social', 'Razón social', 'Constructora Los Andes S.A.C.'),
    DatoPlantilla('demandado_representante', 'Representante legal', 'Luis Fernando Gómez Salas'),
    DatoPlantilla('demandado_partida_electrónica', 'Partida del poder del representante', '12345678'),
  ]),
  GrupoDatos('Familia', [
    DatoPlantilla('nombre_del_menor', 'Nombre del menor', 'Luciana Torres Ramírez'),
    DatoPlantilla('edad_del_menor', 'Edad del menor', '7 años'),
    DatoPlantilla('fecha_de_nacimiento_del_menor:fecha', 'Fecha de nacimiento del menor', '4 de agosto de 2019'),
    DatoPlantilla('acta_de_nacimiento', 'Acta de nacimiento', '78451236'),
    DatoPlantilla('parentesco', 'Parentesco', 'hija'),
    DatoPlantilla('pensión:moneda', 'Pensión de alimentos', '800.00'),
    DatoPlantilla('porcentaje', 'Porcentaje de la remuneración', '30 %'),
    DatoPlantilla(
      'régimen_de_visitas:parrafo',
      'Régimen de visitas',
      'Sábados de 10:00 a 18:00 horas, en el domicilio de la madre.',
    ),
    DatoPlantilla('fecha_de_matrimonio:fecha', 'Fecha del matrimonio', '18 de mayo de 2015'),
    DatoPlantilla(
      'municipalidad_del_matrimonio',
      'Municipalidad donde se casaron',
      'Municipalidad Distrital de Miraflores',
    ),
    DatoPlantilla('último_domicilio_conyugal', 'Último domicilio conyugal', 'Calle Los Pinos 230, Santiago de Surco'),
  ]),
  GrupoDatos('Laboral', [
    DatoPlantilla('fecha_de_ingreso:fecha', 'Fecha de ingreso', '2 de marzo de 2021'),
    DatoPlantilla('fecha_de_cese:fecha', 'Fecha de cese', '30 de setiembre de 2026'),
    DatoPlantilla('cargo', 'Cargo', 'asistente contable'),
    DatoPlantilla('remuneración:moneda', 'Remuneración mensual', '2,800.00'),
    DatoPlantilla('régimen_laboral', 'Régimen laboral', 'régimen general de la actividad privada'),
    DatoPlantilla('motivo_del_cese', 'Motivo del cese', 'despido sin expresión de causa'),
    DatoPlantilla('tiempo_de_servicios', 'Tiempo de servicios', '5 años, 6 meses y 28 días'),
    DatoPlantilla('cts:moneda', 'CTS', '4,950.00'),
    DatoPlantilla('vacaciones:moneda', 'Vacaciones', '2,800.00'),
    DatoPlantilla('gratificaciones:moneda', 'Gratificaciones', '5,600.00'),
    DatoPlantilla('horas_extras:moneda', 'Horas extras', '1,320.00'),
  ]),
  GrupoDatos('Penal', [
    DatoPlantilla('carpeta_fiscal', 'Carpeta fiscal', '1506014500-2026-1234-0'),
    DatoPlantilla('fiscalía', 'Fiscalía', 'Tercera Fiscalía Provincial Penal Corporativa de Lima'),
    DatoPlantilla('distrito_fiscal', 'Distrito fiscal', 'Lima Centro'),
    DatoPlantilla('delito', 'Delito', 'estafa'),
    DatoPlantilla('agraviado', 'Agraviado', 'Inversiones Santa Rosa S.A.C.'),
    DatoPlantilla('imputado', 'Imputado', 'Mario Pérez Soto'),
    DatoPlantilla('fecha_de_los_hechos:fecha', 'Fecha de los hechos', '5 de noviembre de 2026'),
    DatoPlantilla('lugar_de_los_hechos', 'Lugar de los hechos', 'Av. Abancay cuadra 5, Cercado de Lima'),
    DatoPlantilla('calificación_jurídica:parrafo', 'Calificación jurídica', 'Artículo 196 del Código Penal.'),
    DatoPlantilla(
      'elementos_de_convicción:parrafo',
      'Elementos de convicción',
      '1. Declaración de la agraviada. 2. Acta de intervención.',
    ),
    DatoPlantilla('reparación_civil:moneda', 'Reparación civil', '5,000.00'),
  ]),
  GrupoDatos('Inmuebles y registros', [
    DatoPlantilla(
      'dirección_del_inmueble',
      'Dirección del inmueble',
      'Av. Javier Prado Este 2450, dpto. 302, San Borja',
    ),
    DatoPlantilla('distrito', 'Distrito', 'San Borja'),
    DatoPlantilla('provincia', 'Provincia', 'Lima'),
    DatoPlantilla('departamento', 'Departamento', 'Lima'),
    DatoPlantilla('área', 'Área en m²', '120.50'),
    DatoPlantilla('partida_electrónica', 'Partida electrónica', '49012345'),
    DatoPlantilla('zona_registral', 'Zona registral', 'Zona Registral N° IX – Sede Lima'),
    DatoPlantilla('asiento', 'Asiento registral', 'C00003'),
    DatoPlantilla(
      'linderos:parrafo',
      'Linderos y medidas perimétricas',
      'Por el frente, 8.00 ml con la avenida; por la derecha, 15.00 ml con el lote 12…',
    ),
    DatoPlantilla('valor_del_inmueble:moneda', 'Valor del inmueble', '350,000.00'),
  ]),
  GrupoDatos('Vehículos', [
    DatoPlantilla('placa', 'Placa', 'ABC-123'),
    DatoPlantilla('marca', 'Marca', 'Toyota'),
    DatoPlantilla('modelo', 'Modelo', 'Yaris'),
    DatoPlantilla('año_de_fabricación', 'Año de fabricación', '2021'),
    DatoPlantilla('color', 'Color', 'gris plata'),
    DatoPlantilla('número_de_serie', 'Número de serie', '9BRB29BT5M2123456'),
    DatoPlantilla('número_de_motor', 'Número de motor', '2NR1234567'),
  ]),
  GrupoDatos('Notarial, conciliación y administrativo', [
    DatoPlantilla('notario', 'Notario', 'Juan Carlos Ríos Ugarte'),
    DatoPlantilla('ciudad_de_la_notaría', 'Ciudad de la notaría', 'Lima'),
    DatoPlantilla('kardex', 'Kardex', '45872'),
    DatoPlantilla('centro_de_conciliación', 'Centro de conciliación', 'Centro de Conciliación Paz y Justicia'),
    DatoPlantilla('número_de_acta', 'Número del acta de conciliación', '125-2026'),
    DatoPlantilla('conciliador', 'Conciliador', 'Ana Lucía Paredes Ríos'),
    DatoPlantilla('entidad', 'Entidad', 'Municipalidad Metropolitana de Lima'),
    DatoPlantilla('expediente_administrativo', 'Expediente administrativo', '2026-0045871'),
    DatoPlantilla('autoridad', 'Autoridad a la que se dirige', 'Gerente de Fiscalización'),
  ]),
  GrupoDatos('Contratos y sociedades', [
    DatoPlantilla('fecha_del_contrato:fecha', 'Fecha del contrato', '10 de enero de 2026'),
    DatoPlantilla('objeto:parrafo', 'Objeto del contrato', 'EL ARRENDADOR da en arrendamiento el inmueble…'),
    DatoPlantilla('plazo', 'Plazo', 'un (1) año'),
    DatoPlantilla('fecha_de_inicio:fecha', 'Fecha de inicio', '1 de febrero de 2026'),
    DatoPlantilla('fecha_de_término:fecha', 'Fecha de término', '31 de enero de 2027'),
    DatoPlantilla('renta:moneda', 'Renta mensual', '1,800.00'),
    DatoPlantilla('garantía:moneda', 'Garantía', '3,600.00'),
    DatoPlantilla('día_de_pago', 'Día de pago', '5'),
    DatoPlantilla('penalidad:moneda', 'Penalidad', '500.00'),
    DatoPlantilla('denominación_social', 'Denominación social', 'Inversiones Andinas S.A.C.'),
    DatoPlantilla('objeto_social:parrafo', 'Objeto social', 'Dedicarse a la compra, venta e importación de…'),
    DatoPlantilla('capital:moneda', 'Capital social', '10,000.00'),
    DatoPlantilla('número_de_acciones:numero', 'Número de acciones', '10,000'),
    DatoPlantilla('valor_nominal:moneda', 'Valor nominal de cada acción', '1.00'),
    DatoPlantilla('domicilio_social', 'Domicilio social', 'Lima'),
    DatoPlantilla('fecha_de_junta:fecha', 'Fecha de la junta', '28 de marzo de 2027'),
    DatoPlantilla('acuerdos:parrafo', 'Acuerdos', 'Primero: aprobar los estados financieros del ejercicio 2026…'),
  ]),
];

/// Partes e intervinientes habituales: cada una da nombre a un grupo de datos
/// (`vendedor_nombre`, `vendedor_dni`…) que el formulario muestra junto.
const rolesDePartes = [
  'demandante', 'demandado', 'denunciante', 'denunciado', 'agraviado', 'imputado', 'vendedor', 'comprador', //
  'arrendador', 'arrendatario', 'poderdante', 'apoderado', 'donante', 'donatario', 'mutuante', 'mutuatario',
  'acreedor', 'deudor', 'fiador', 'empleador', 'trabajador', 'cónyuge', 'heredero', 'causante', 'invitado',
  'testigo', 'tercero',
];

/// Generales de una persona natural que interviene como [rol].
String generalesPersona(String rol) =>
    '**{{${rol}_nombre}}**, identificado(a) con DNI N° {{${rol}_dni:dni}}, de estado civil '
    '{{${rol}_estado_civil}}, de ocupación {{${rol}_ocupacion}}, con domicilio en {{${rol}_domicilio}}';

/// Generales de una empresa que interviene como [rol].
String generalesEmpresa(String rol) =>
    '**{{${rol}_razon_social}}**, con RUC N° {{${rol}_ruc:ruc}}, con domicilio fiscal en {{${rol}_domicilio}}, '
    'debidamente representada por {{${rol}_representante}}, según poder inscrito en la Partida Electrónica '
    'N° {{${rol}_partida_electrónica}}';

const bloquesDeEjemplo = [
  BloqueDatos(
    'Cabecera del escrito',
    'Expediente, especialista, cuaderno, número de escrito y sumilla',
    '>>Expediente: {{expediente.numero}}\n>>Especialista: {{expediente.especialista}}\n>>Cuaderno: {{cuaderno}}\n'
        '>>Escrito N°: {{escrito_n}}\n>>**Sumilla: {{sumilla}}**\n',
  ),
  BloqueDatos('Saludo al juez', 'Dirigido al juzgado del expediente', '**SEÑOR JUEZ DEL {{expediente.juzgado}}:**'),
  BloqueDatos(
    'Presentación del cliente',
    'Generales del cliente y el proceso en que se actúa',
    '{{cliente.generales}}, en el proceso seguido con {{expediente.contraparte}} sobre {{expediente.pretension}}; '
        'a usted respetuosamente digo:',
  ),
  BloqueDatos(
    'Importe en cifras y letras',
    'Un solo dato que se escribe de las dos formas',
    'S/ {{monto:moneda}} ({{monto:letras}})',
  ),
  BloqueDatos(
    'Datos de la audiencia',
    'Tipo, fecha, hora y lugar',
    '{{tipo_de_audiencia}} programada para el {{fecha_de_audiencia:fecha}}, a las {{hora_de_audiencia}} horas, '
        'en {{lugar_de_audiencia}}',
  ),
  BloqueDatos(
    'Domicilio procesal y casilla',
    'Los del estudio y el abogado responsable',
    'Señalo como domicilio procesal {{estudio.domicilio_procesal}} y como casilla electrónica la N° '
        '{{abogado.casilla}} del Sistema de Notificaciones Electrónicas (SINOE) del Poder Judicial.',
  ),
  BloqueDatos(
    'Lugar, fecha y firma del abogado',
    'Cierre del escrito',
    '>>{{fecha.lugar_y_fecha}}\n\n\n\n^^…………………………………………\n^^**{{abogado.nombre}}**\n'
        '^^Abogado — {{abogado.colegiatura}}',
  ),
];

/// Dato automático → descripción.
final camposAutomaticos = {
  for (final g in gruposAutomaticos)
    for (final d in g.datos) d.clave: d.descripcion,
};

/// Clave → dato. Si una clave sale con varios tipos (`monto:moneda` y
/// `monto:letras`), vale la primera, que es la que pide la casilla.
final Map<String, DatoPlantilla> _porClave = () {
  final m = <String, DatoPlantilla>{};
  for (final g in [...gruposAutomaticos, ...gruposDeEjemplo]) {
    for (final d in g.datos) {
      m.putIfAbsent(d.clave, () => d);
    }
  }
  return m;
}();

/// Ejemplo para los datos de cada parte que no están en el catálogo
/// (`vendedor_domicilio`, `socio_1_nombre`…).
const _ejemploPorSufijo = {
  'nombre': 'Juan Carlos Pérez Rojas',
  'domicilio': 'Av. Brasil 1420, Jesús María',
  'estado_civil': 'casado',
  'ocupacion': 'comerciante',
  'ocupación': 'comerciante',
  'nacionalidad': 'peruana',
  'razon_social': 'Inversiones Andinas S.A.C.',
  'razón_social': 'Inversiones Andinas S.A.C.',
  'representante': 'Luis Fernando Gómez Salas',
  'partida_electrónica': '12345678',
  'partida_electronica': '12345678',
  'teléfono': '987 654 321',
  'telefono': '987 654 321',
  'correo': 'nombre@correo.pe',
  'edad': '45 años',
  'cargo': 'gerente general',
};

/// Dato del catálogo con esa clave, si lo hay.
DatoPlantilla? datoDelCatalogo(String clave) => _porClave[clave];

/// Ejemplo de lo que se escribe en un dato, para orientar al rellenarlo.
String? ejemploDe(String clave) {
  final d = _porClave[clave];
  if (d != null) return d.ejemplo;
  for (final e in _ejemploPorSufijo.entries) {
    if (clave.endsWith('_${e.key}')) return e.value;
  }
  return null;
}
