import '../../data/modelos.dart';

/// Campos automáticos disponibles en las plantillas, con su descripción.
const camposAutomaticos = {
  'cliente.nombre': 'Nombre o razón social del cliente',
  'cliente.generales': 'Generales completas: nombre, documento, ocupación, domicilio y representante',
  'cliente.identificacion': 'Documento con su tipo, p. ej. «DNI N° 45879632»',
  'cliente.documento': 'Número de DNI o RUC',
  'cliente.domicilio': 'Domicilio real o fiscal',
  'cliente.ocupacion': 'Ocupación',
  'cliente.estado_civil': 'Estado civil',
  'cliente.representante': 'Representante legal (empresas)',
  'cliente.email': 'Correo del cliente',
  'cliente.telefono': 'Teléfono del cliente',
  'expediente.numero': 'N° de expediente judicial',
  'expediente.juzgado': 'Juzgado, sala o entidad (en mayúsculas)',
  'expediente.especialista': 'Especialista legal',
  'expediente.proceso': 'Proceso o vía procedimental',
  'expediente.pretension': 'Materia o pretensión del proceso',
  'expediente.contraparte': 'Parte contraria',
  'expediente.referencia': 'Referencia interna del estudio',
  'expediente.honorarios': 'Honorarios pactados',
  'abogado.nombre': 'Abogado responsable',
  'abogado.colegiatura': 'Registro del colegio, p. ej. «CAL 45872»',
  'abogado.casilla': 'Casilla electrónica SINOE',
  'estudio.nombre': 'Nombre del estudio',
  'estudio.ciudad': 'Ciudad del estudio',
  'estudio.domicilio_procesal': 'Domicilio procesal del estudio',
};

/// Párrafo de presentación del cliente tal como se escribe en un escrito:
/// «**MARÍA ELENA TORRES VÍLCHEZ**, con DNI N° 45879632, de ocupación docente,
/// con domicilio real en …».
String generales(Cliente c) {
  final b = StringBuffer('**${c.nombre.toUpperCase()}**');
  if (c.identificacion != null) b.write(', con ${c.identificacion}');
  if (c.esEmpresa || c.tipoDocumento == TipoDocumento.ruc) {
    if (c.domicilio != null) b.write(', con domicilio fiscal en ${c.domicilio}');
    if (c.representante != null) b.write(', debidamente representada por ${c.representante}');
  } else {
    if (c.estadoCivil != null) b.write(', de estado civil ${c.estadoCivil!.toLowerCase()}');
    if (c.ocupacion != null) b.write(', de ocupación ${c.ocupacion!.toLowerCase()}');
    if (c.domicilio != null) b.write(', con domicilio real en ${c.domicilio}');
  }
  return b.toString();
}

/// Valores de los campos automáticos para un expediente concreto.
Map<String, String> valoresAutomaticos({
  Expediente? expediente,
  Cliente? cliente,
  Usuario? abogado,
  Ajustes? ajustes,
}) {
  final v = <String, String?>{
    'cliente.nombre': cliente?.nombre,
    'cliente.generales': cliente == null ? null : generales(cliente),
    'cliente.identificacion': cliente?.identificacion,
    'cliente.documento': cliente?.documento,
    'cliente.domicilio': cliente?.domicilio,
    'cliente.ocupacion': cliente?.ocupacion,
    'cliente.estado_civil': cliente?.estadoCivil,
    'cliente.representante': cliente?.representante,
    'cliente.email': cliente?.email,
    'cliente.telefono': cliente?.telefono,
    'expediente.numero': expediente?.autos,
    'expediente.juzgado': expediente?.organo?.toUpperCase(),
    'expediente.especialista': expediente?.especialista,
    'expediente.proceso': expediente?.procedimiento,
    'expediente.pretension': expediente?.titulo.toLowerCase(),
    'expediente.contraparte': expediente?.contraparte,
    'expediente.referencia': expediente?.referencia,
    'expediente.honorarios': expediente?.honorarios?.toString(),
    'abogado.nombre': abogado?.nombre,
    'abogado.colegiatura': abogado?.colegiado,
    'abogado.casilla': abogado?.casilla,
    'estudio.nombre': ajustes?.despacho,
    'estudio.ciudad': ajustes?.ciudad,
    'estudio.domicilio_procesal': ajustes?.domicilioProcesal,
    'fecha_escrito': DateTime.now().toIso8601String().substring(0, 10),
  };
  return {
    for (final e in v.entries)
      if (e.value != null && e.value!.isNotEmpty) e.key: e.value!,
  };
}
