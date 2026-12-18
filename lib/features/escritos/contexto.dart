import '../../data/modelos.dart';

/// Campos automáticos disponibles en las plantillas, con su descripción.
const camposAutomaticos = {
  'cliente.nombre': 'Nombre o razón social del cliente',
  'cliente.documento': 'DNI / NIE / CIF del cliente',
  'cliente.domicilio': 'Domicilio del cliente',
  'cliente.email': 'Correo del cliente',
  'expediente.titulo': 'Asunto',
  'expediente.referencia': 'Referencia interna',
  'expediente.autos': 'N.º de autos',
  'expediente.procedimiento': 'Tipo de procedimiento',
  'expediente.organo': 'Juzgado o tribunal',
  'expediente.contraparte': 'Parte contraria',
  'expediente.honorarios': 'Honorarios pactados',
  'abogado.nombre': 'Letrado responsable',
  'abogado.colegiado': 'N.º de colegiado',
  'despacho.nombre': 'Nombre del despacho',
  'despacho.ciudad': 'Ciudad del despacho',
};

/// Valores de los campos automáticos para un expediente concreto.
Map<String, String> valoresAutomaticos({
  Expediente? expediente,
  Cliente? cliente,
  Usuario? abogado,
  Ajustes? ajustes,
}) {
  final v = <String, String?>{
    'cliente.nombre': cliente?.nombre,
    'cliente.documento': cliente?.documento,
    'cliente.domicilio': cliente?.domicilio,
    'cliente.email': cliente?.email,
    'expediente.titulo': expediente?.titulo,
    'expediente.referencia': expediente?.referencia,
    'expediente.autos': expediente?.autos,
    'expediente.procedimiento': expediente?.procedimiento,
    'expediente.organo': expediente?.organo?.toUpperCase(),
    'expediente.contraparte': expediente?.contraparte,
    'expediente.honorarios': expediente?.honorarios?.toString(),
    'abogado.nombre': abogado?.nombre,
    'abogado.colegiado': abogado?.colegiado,
    'despacho.nombre': ajustes?.despacho,
    'despacho.ciudad': ajustes?.ciudad,
    'fecha_escrito': DateTime.now().toIso8601String().substring(0, 10),
  };
  return {
    for (final e in v.entries)
      if (e.value != null && e.value!.isNotEmpty) e.key: e.value!,
  };
}
