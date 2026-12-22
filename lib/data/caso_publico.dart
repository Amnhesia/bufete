/// Lo que ve el cliente desde su enlace de consulta. Solo datos pensados para
/// él: nada de notas internas, honorarios, tareas del estudio ni archivos que
/// no se hayan compartido expresamente.
library;

import 'modelos.dart';

DateTime _fecha(Object? v) => DateTime.parse(v as String).toLocal();
DateTime? _fechaOpt(Object? v) => v == null ? null : _fecha(v);

class FechaCaso {
  const FechaCaso({required this.fecha, required this.todoElDia, required this.titulo, required this.tipo, this.lugar});

  final DateTime fecha;
  final bool todoElDia;
  final String titulo;

  /// Etiqueta: «Audiencia», «Reunión», «Vencimiento».
  final String tipo;
  final String? lugar;

  factory FechaCaso.fromJson(Map<String, dynamic> m) => FechaCaso(
        fecha: _fecha(m['fecha']),
        todoElDia: m['todo_el_dia'] as bool? ?? true,
        titulo: m['titulo'] as String,
        tipo: m['tipo'] as String? ?? '',
        lugar: m['lugar'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'fecha': fecha.toUtc().toIso8601String(),
        'todo_el_dia': todoElDia,
        'titulo': titulo,
        'tipo': tipo,
        'lugar': lugar,
      };
}

class NovedadCaso {
  const NovedadCaso({required this.fecha, required this.texto});

  final DateTime fecha;
  final String texto;

  factory NovedadCaso.fromJson(Map<String, dynamic> m) =>
      NovedadCaso(fecha: _fecha(m['fecha']), texto: m['texto'] as String);

  Map<String, dynamic> toJson() => {'fecha': fecha.toUtc().toIso8601String(), 'texto': texto};
}

class DocumentoCaso {
  const DocumentoCaso({
    required this.id,
    required this.nombre,
    required this.categoria,
    required this.tamano,
    this.fecha,
    this.url,
  });

  final String id;
  final String nombre;
  final String categoria;
  final int tamano;
  final DateTime? fecha;

  /// Dirección firmada y temporal para descargarlo (solo con servidor).
  final String? url;

  factory DocumentoCaso.fromJson(Map<String, dynamic> m) => DocumentoCaso(
        id: m['id'] as String,
        nombre: m['nombre'] as String,
        categoria: m['categoria'] as String? ?? '',
        tamano: (m['tamano'] as num?)?.toInt() ?? 0,
        fecha: m['fecha'] == null ? null : DateTime.parse(m['fecha'] as String),
        url: m['url'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'categoria': categoria,
        'tamano': tamano,
        'fecha': fecha?.toIso8601String().substring(0, 10),
        'url': url,
      };
}

class CasoPublico {
  const CasoPublico({
    required this.despacho,
    required this.referencia,
    required this.titulo,
    required this.estado,
    required this.consultado,
    this.cliente,
    this.autos,
    this.organo,
    this.materia,
    this.proceso,
    this.abogado,
    this.abogadoEmail,
    this.expira,
    this.proximas = const [],
    this.novedades = const [],
    this.documentos = const [],
  });

  final String despacho;
  final String referencia;
  final String titulo;
  final String estado;
  final String? cliente;
  final String? autos;
  final String? organo;
  final String? materia;
  final String? proceso;
  final String? abogado;
  final String? abogadoEmail;
  final DateTime? expira;
  final DateTime consultado;
  final List<FechaCaso> proximas;
  final List<NovedadCaso> novedades;
  final List<DocumentoCaso> documentos;

  factory CasoPublico.fromJson(Map<String, dynamic> m) => CasoPublico(
        despacho: m['despacho'] as String? ?? '',
        referencia: m['referencia'] as String? ?? '',
        titulo: m['titulo'] as String? ?? '',
        estado: m['estado'] as String? ?? '',
        cliente: m['cliente'] as String?,
        autos: m['autos'] as String?,
        organo: m['organo'] as String?,
        materia: m['materia'] as String?,
        proceso: m['proceso'] as String?,
        abogado: m['abogado'] as String?,
        abogadoEmail: m['abogado_email'] as String?,
        expira: _fechaOpt(m['expira']),
        consultado: _fechaOpt(m['consultado']) ?? DateTime.now(),
        proximas: [
          for (final f in (m['proximas'] as List?) ?? const []) FechaCaso.fromJson((f as Map).cast()),
        ],
        novedades: [
          for (final n in (m['novedades'] as List?) ?? const []) NovedadCaso.fromJson((n as Map).cast()),
        ],
        documentos: [
          for (final d in (m['documentos'] as List?) ?? const []) DocumentoCaso.fromJson((d as Map).cast()),
        ],
      );

  Map<String, dynamic> toJson() => {
        'despacho': despacho,
        'referencia': referencia,
        'titulo': titulo,
        'estado': estado,
        'cliente': cliente,
        'autos': autos,
        'organo': organo,
        'materia': materia,
        'proceso': proceso,
        'abogado': abogado,
        'abogado_email': abogadoEmail,
        'expira': expira?.toUtc().toIso8601String(),
        'consultado': consultado.toUtc().toIso8601String(),
        'proximas': [for (final f in proximas) f.toJson()],
        'novedades': [for (final n in novedades) n.toJson()],
        'documentos': [for (final d in documentos) d.toJson()],
      };
}

/// Fechas que se enseñan al cliente: audiencias, reuniones y lo que el
/// abogado marcó con «avisar también al cliente». Las tareas internas y los
/// vencimientos del estudio no salen.
bool plazoParaCliente(Plazo p) =>
    p.tipo == TipoPlazo.audiencia || p.tipo == TipoPlazo.reunion || p.avisarCliente;

/// Arma el caso con las mismas reglas que la función `caso` del servidor.
CasoPublico armarCaso({
  required Ajustes ajustes,
  required Expediente expediente,
  required EnlaceCliente enlace,
  Cliente? cliente,
  Usuario? responsable,
  List<Plazo> plazos = const [],
  List<Actuacion> actuaciones = const [],
  List<Archivo> archivos = const [],
  DateTime? ahora,
}) {
  final momento = ahora ?? DateTime.now();
  final hoy = DateTime(momento.year, momento.month, momento.day);
  final proximas = plazos
      .where((p) => p.expedienteId == expediente.id && !p.completado && !p.fecha.isBefore(hoy))
      .where(plazoParaCliente)
      .toList()
    ..sort((a, b) => a.fecha.compareTo(b.fecha));
  final novedades = actuaciones.where((a) => a.expedienteId == expediente.id && a.visibleCliente).toList()
    ..sort((a, b) => b.fecha.compareTo(a.fecha));
  final documentos = archivos.where((a) => a.expedienteId == expediente.id && a.compartido).toList()
    ..sort((a, b) => (b.fecha ?? b.creado).compareTo(a.fecha ?? a.creado));

  return CasoPublico(
    despacho: ajustes.despacho,
    referencia: expediente.referencia,
    titulo: expediente.titulo,
    estado: expediente.estado.etiqueta,
    cliente: cliente?.nombre,
    autos: expediente.autos,
    organo: expediente.organo,
    materia: expediente.materia,
    proceso: expediente.procedimiento,
    abogado: responsable?.nombre,
    abogadoEmail: responsable?.email,
    expira: enlace.expira,
    consultado: momento,
    proximas: [
      for (final p in proximas.take(20))
        FechaCaso(fecha: p.fecha, todoElDia: p.todoElDia, titulo: p.titulo, tipo: p.tipo.etiqueta, lugar: p.lugar),
    ],
    novedades: [for (final a in novedades.take(50)) NovedadCaso(fecha: a.fecha, texto: a.texto)],
    documentos: [
      for (final a in documentos)
        DocumentoCaso(id: a.id, nombre: a.nombre, categoria: a.categoria.etiqueta, tamano: a.tamano, fecha: a.fecha),
    ],
  );
}
