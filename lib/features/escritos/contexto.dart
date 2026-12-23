import '../../core/cej.dart';
import '../../core/formato.dart';
import '../../core/plantillas.dart';
import '../../data/modelos.dart';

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

/// Fecha como se escribe en un escrito: «15 de marzo de 2027».
String _enLetras(DateTime d) => formatearValor(DateTime(d.year, d.month, d.day).toIso8601String(), TipoCampo.fecha);

/// «Corte Superior de Justicia de Lima», «… del Callao», «… del Santa».
String? _corteSuperior(NumeroCej? n) {
  final nombre = n == null ? null : distritoJudicial(n.distrito);
  if (nombre == null) return null;
  final de = switch (nombre) {
    'Callao' || 'Santa' => 'del',
    'Selva Central' => 'de la',
    _ => 'de',
  };
  return 'Corte Superior de Justicia $de $nombre';
}

/// Valores de los campos automáticos para un expediente concreto.
/// [plazos] puede traer los de todo el estudio: se usan los del expediente.
Map<String, String> valoresAutomaticos({
  Expediente? expediente,
  Cliente? cliente,
  Usuario? abogado,
  Ajustes? ajustes,
  List<Plazo> plazos = const [],
  DateTime? hoy,
}) {
  final ahora = hoy ?? DateTime.now();
  final dia = DateTime(ahora.year, ahora.month, ahora.day);
  final cej = NumeroCej.leer(expediente?.autos);
  final honorarios = expediente?.honorarios;

  // Lo que queda pendiente en la agenda del expediente, lo más próximo primero.
  final pendientes = expediente == null
      ? const <Plazo>[]
      : (plazos.where((p) => p.expedienteId == expediente.id && !p.completado && !p.fecha.isBefore(dia)).toList()
          ..sort((a, b) => a.fecha.compareTo(b.fecha)));
  final audiencia = pendientes.where((p) => p.tipo == TipoPlazo.audiencia).firstOrNull;
  final plazo = pendientes.where((p) => p.tipo == TipoPlazo.vencimiento).firstOrNull;

  final v = <String, String?>{
    'cliente.nombre': cliente?.nombre,
    'cliente.nombre_mayusculas': cliente?.nombre.toUpperCase(),
    'cliente.generales': cliente == null ? null : generales(cliente),
    'cliente.identificacion': cliente?.identificacion,
    'cliente.tipo_documento': cliente?.documento == null ? null : cliente!.tipoDocumento.corta,
    'cliente.documento': cliente?.documento,
    'cliente.domicilio': cliente?.domicilio,
    'cliente.ocupacion': cliente?.ocupacion?.toLowerCase(),
    'cliente.estado_civil': cliente?.estadoCivil?.toLowerCase(),
    'cliente.representante': cliente?.representante,
    'cliente.email': cliente?.email,
    'cliente.telefono': cliente?.telefono,
    'expediente.numero': expediente?.autos,
    'expediente.juzgado': expediente?.organo?.toUpperCase(),
    'expediente.organo': expediente?.organo,
    'expediente.corte_superior': _corteSuperior(cej),
    'expediente.distrito_judicial': cej == null ? null : distritoJudicial(cej.distrito),
    'expediente.especialidad': cej?.especialidadNombre,
    'expediente.año': cej?.anio,
    'expediente.especialista': expediente?.especialista,
    'expediente.proceso': expediente?.procedimiento,
    'expediente.pretension': expediente?.titulo.toLowerCase(),
    'expediente.materia': expediente?.materia,
    'expediente.contraparte': expediente?.contraparte,
    'expediente.contraparte_mayusculas': expediente?.contraparte?.toUpperCase(),
    'expediente.referencia': expediente?.referencia,
    'expediente.fecha_inicio': expediente == null ? null : _enLetras(expediente.apertura),
    'expediente.estado': expediente?.estado.etiqueta,
    'expediente.estado_cej': expediente?.cejEstado,
    'expediente.honorarios': honorarios == null ? null : formatearValor('$honorarios', TipoCampo.moneda),
    'expediente.honorarios_letras': honorarios == null ? null : formatearValor('$honorarios', TipoCampo.letras),
    'agenda.proxima_audiencia': audiencia == null ? null : _enLetras(audiencia.fecha),
    'agenda.hora_audiencia': audiencia == null || audiencia.todoElDia ? null : hora(audiencia.fecha),
    'agenda.lugar_audiencia': audiencia?.lugar,
    'agenda.proximo_plazo': plazo?.titulo,
    'agenda.vence_el': plazo == null ? null : _enLetras(plazo.fecha),
    'abogado.nombre': abogado?.nombre,
    'abogado.nombre_mayusculas': abogado?.nombre.toUpperCase(),
    'abogado.colegiatura': abogado?.colegiado,
    'abogado.casilla': abogado?.casilla,
    'abogado.email': abogado?.email,
    'estudio.nombre': ajustes?.despacho,
    'estudio.ciudad': ajustes?.ciudad,
    'estudio.domicilio_procesal': ajustes?.domicilioProcesal,
    'fecha_escrito': dia.toIso8601String().substring(0, 10),
    'fecha.hoy': _enLetras(dia),
    'fecha.hoy_corta': fechaCorta(dia),
    'fecha.lugar_y_fecha': [if (ajustes?.ciudad case final c? when c.trim().isNotEmpty) c.trim(), _enLetras(dia)].join(', '),
    'fecha.año': '${dia.year}',
  };
  return {
    for (final e in v.entries)
      if (e.value != null && e.value!.trim().isNotEmpty) e.key: e.value!,
  };
}
