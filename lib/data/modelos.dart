DateTime _fecha(Object? v) => v is DateTime ? v : DateTime.parse(v as String).toLocal();
DateTime? _fechaOpt(Object? v) => v == null ? null : _fecha(v);
String? _texto(Object? v) => (v as String?)?.isEmpty ?? true ? null : v as String;

enum Rol {
  admin('Administrador'),
  abogado('Abogado'),
  asistente('Asistente');

  const Rol(this.etiqueta);
  final String etiqueta;

  static Rol desde(String? s) =>
      values.firstWhere((r) => r.name == s, orElse: () => Rol.asistente);
}

class Usuario {
  const Usuario({
    required this.id,
    required this.nombre,
    required this.email,
    this.rol = Rol.abogado,
    this.colegiado,
    this.activo = true,
    this.avisosCorreo = true,
  });

  final String id;
  final String nombre;
  final String email;
  final Rol rol;
  final String? colegiado;
  final bool activo;
  final bool avisosCorreo;

  bool get esAdmin => rol == Rol.admin;
  bool get puedeEditarPlantillas => rol != Rol.asistente;

  factory Usuario.fromMap(Map<String, dynamic> m) => Usuario(
        id: m['id'] as String,
        nombre: m['nombre'] as String? ?? '',
        email: m['email'] as String? ?? '',
        rol: Rol.desde(m['rol'] as String?),
        colegiado: _texto(m['colegiado']),
        activo: m['activo'] as bool? ?? true,
        avisosCorreo: m['avisos_correo'] as bool? ?? true,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'nombre': nombre,
        'email': email,
        'rol': rol.name,
        'colegiado': colegiado,
        'activo': activo,
        'avisos_correo': avisosCorreo,
      };

  Usuario copyWith({String? nombre, Rol? rol, String? colegiado, bool? activo, bool? avisosCorreo}) =>
      Usuario(
        id: id,
        nombre: nombre ?? this.nombre,
        email: email,
        rol: rol ?? this.rol,
        colegiado: colegiado ?? this.colegiado,
        activo: activo ?? this.activo,
        avisosCorreo: avisosCorreo ?? this.avisosCorreo,
      );
}

class Cliente {
  const Cliente({
    required this.id,
    required this.nombre,
    this.documento,
    this.email,
    this.telefono,
    this.domicilio,
    this.notas,
    this.avisosCorreo = true,
  });

  final String id;
  final String nombre;

  /// DNI, NIE o CIF.
  final String? documento;
  final String? email;
  final String? telefono;
  final String? domicilio;
  final String? notas;
  final bool avisosCorreo;

  factory Cliente.fromMap(Map<String, dynamic> m) => Cliente(
        id: m['id'] as String,
        nombre: m['nombre'] as String,
        documento: _texto(m['documento']),
        email: _texto(m['email']),
        telefono: _texto(m['telefono']),
        domicilio: _texto(m['domicilio']),
        notas: _texto(m['notas']),
        avisosCorreo: m['avisos_correo'] as bool? ?? true,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'nombre': nombre,
        'documento': documento,
        'email': email,
        'telefono': telefono,
        'domicilio': domicilio,
        'notas': notas,
        'avisos_correo': avisosCorreo,
      };
}

enum EstadoExpediente {
  abierto('Abierto'),
  tramite('En trámite'),
  suspendido('Suspendido'),
  archivado('Archivado');

  const EstadoExpediente(this.etiqueta);
  final String etiqueta;

  static EstadoExpediente desde(String? s) =>
      values.firstWhere((e) => e.name == s, orElse: () => EstadoExpediente.abierto);
}

const materias = [
  'Civil',
  'Penal',
  'Laboral',
  'Contencioso-administrativo',
  'Familia',
  'Mercantil',
  'Extrajudicial',
];

class Expediente {
  const Expediente({
    required this.id,
    required this.referencia,
    required this.titulo,
    required this.clienteId,
    required this.materia,
    required this.apertura,
    this.estado = EstadoExpediente.abierto,
    this.autos,
    this.organo,
    this.procedimiento,
    this.contraparte,
    this.responsableId,
    this.honorarios,
    this.notas,
  });

  final String id;

  /// Referencia interna del despacho, p. ej. `2026/014`.
  final String referencia;
  final String titulo;
  final String clienteId;
  final String materia;
  final DateTime apertura;
  final EstadoExpediente estado;

  /// Número de procedimiento en el juzgado.
  final String? autos;
  final String? organo;
  final String? procedimiento;
  final String? contraparte;
  final String? responsableId;
  final double? honorarios;
  final String? notas;

  bool get activo => estado != EstadoExpediente.archivado;

  factory Expediente.fromMap(Map<String, dynamic> m) => Expediente(
        id: m['id'] as String,
        referencia: m['referencia'] as String,
        titulo: m['titulo'] as String,
        clienteId: m['cliente_id'] as String,
        materia: m['materia'] as String? ?? materias.first,
        apertura: _fecha(m['apertura']),
        estado: EstadoExpediente.desde(m['estado'] as String?),
        autos: _texto(m['autos']),
        organo: _texto(m['organo']),
        procedimiento: _texto(m['procedimiento']),
        contraparte: _texto(m['contraparte']),
        responsableId: m['responsable_id'] as String?,
        honorarios: (m['honorarios'] as num?)?.toDouble(),
        notas: _texto(m['notas']),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'referencia': referencia,
        'titulo': titulo,
        'cliente_id': clienteId,
        'materia': materia,
        'apertura': apertura.toIso8601String().substring(0, 10),
        'estado': estado.name,
        'autos': autos,
        'organo': organo,
        'procedimiento': procedimiento,
        'contraparte': contraparte,
        'responsable_id': responsableId,
        'honorarios': honorarios,
        'notas': notas,
      };

  Expediente copyWith({EstadoExpediente? estado}) => Expediente.fromMap({
        ...toMap(),
        'estado': (estado ?? this.estado).name,
      });
}

enum TipoPlazo {
  vencimiento('Vencimiento'),
  vista('Vista / juicio'),
  reunion('Reunión'),
  tarea('Tarea');

  const TipoPlazo(this.etiqueta);
  final String etiqueta;

  static TipoPlazo desde(String? s) =>
      values.firstWhere((t) => t.name == s, orElse: () => TipoPlazo.vencimiento);
}

class Plazo {
  const Plazo({
    required this.id,
    required this.titulo,
    required this.fecha,
    this.tipo = TipoPlazo.vencimiento,
    this.expedienteId,
    this.responsableId,
    this.todoElDia = true,
    this.lugar,
    this.descripcion,
    this.completado = false,
    this.avisoDias = 3,
    this.avisarCliente = false,
  });

  final String id;
  final String titulo;
  final DateTime fecha;
  final TipoPlazo tipo;
  final String? expedienteId;
  final String? responsableId;
  final bool todoElDia;
  final String? lugar;
  final String? descripcion;
  final bool completado;

  /// Días de antelación con que se envía el recordatorio por correo.
  final int avisoDias;
  final bool avisarCliente;

  bool vencido([DateTime? ahora]) {
    if (completado) return false;
    final ref = ahora ?? DateTime.now();
    if (!todoElDia) return fecha.isBefore(ref);
    return DateTime(fecha.year, fecha.month, fecha.day)
        .isBefore(DateTime(ref.year, ref.month, ref.day));
  }

  factory Plazo.fromMap(Map<String, dynamic> m) => Plazo(
        id: m['id'] as String,
        titulo: m['titulo'] as String,
        fecha: _fecha(m['fecha']),
        tipo: TipoPlazo.desde(m['tipo'] as String?),
        expedienteId: m['expediente_id'] as String?,
        responsableId: m['responsable_id'] as String?,
        todoElDia: m['todo_el_dia'] as bool? ?? true,
        lugar: _texto(m['lugar']),
        descripcion: _texto(m['descripcion']),
        completado: m['completado'] as bool? ?? false,
        avisoDias: m['aviso_dias'] as int? ?? 3,
        avisarCliente: m['avisar_cliente'] as bool? ?? false,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'titulo': titulo,
        'fecha': fecha.toUtc().toIso8601String(),
        'tipo': tipo.name,
        'expediente_id': expedienteId,
        'responsable_id': responsableId,
        'todo_el_dia': todoElDia,
        'lugar': lugar,
        'descripcion': descripcion,
        'completado': completado,
        'aviso_dias': avisoDias,
        'avisar_cliente': avisarCliente,
      };

  Plazo copyWith({bool? completado}) =>
      Plazo.fromMap({...toMap(), 'completado': completado ?? this.completado});
}

class Actuacion {
  const Actuacion({
    required this.id,
    required this.expedienteId,
    required this.fecha,
    required this.texto,
    this.autorId,
  });

  final String id;
  final String expedienteId;
  final DateTime fecha;
  final String texto;
  final String? autorId;

  factory Actuacion.fromMap(Map<String, dynamic> m) => Actuacion(
        id: m['id'] as String,
        expedienteId: m['expediente_id'] as String,
        fecha: _fecha(m['fecha']),
        texto: m['texto'] as String,
        autorId: m['autor_id'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'expediente_id': expedienteId,
        'fecha': fecha.toUtc().toIso8601String(),
        'texto': texto,
        'autor_id': autorId,
      };
}

class Plantilla {
  const Plantilla({
    required this.id,
    required this.nombre,
    required this.categoria,
    required this.cuerpo,
    this.descripcion,
    this.actualizada,
  });

  final String id;
  final String nombre;
  final String categoria;
  final String cuerpo;
  final String? descripcion;
  final DateTime? actualizada;

  factory Plantilla.fromMap(Map<String, dynamic> m) => Plantilla(
        id: m['id'] as String,
        nombre: m['nombre'] as String,
        categoria: m['categoria'] as String? ?? 'General',
        cuerpo: m['cuerpo'] as String? ?? '',
        descripcion: _texto(m['descripcion']),
        actualizada: _fechaOpt(m['actualizada']),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'nombre': nombre,
        'categoria': categoria,
        'cuerpo': cuerpo,
        'descripcion': descripcion,
      };
}

class Escrito {
  const Escrito({
    required this.id,
    required this.titulo,
    required this.contenido,
    required this.creado,
    this.expedienteId,
    this.plantillaId,
    this.datos = const {},
    this.autorId,
  });

  final String id;
  final String titulo;
  final String contenido;
  final DateTime creado;
  final String? expedienteId;
  final String? plantillaId;
  final Map<String, String> datos;
  final String? autorId;

  factory Escrito.fromMap(Map<String, dynamic> m) => Escrito(
        id: m['id'] as String,
        titulo: m['titulo'] as String,
        contenido: m['contenido'] as String,
        creado: _fecha(m['creado']),
        expedienteId: m['expediente_id'] as String?,
        plantillaId: m['plantilla_id'] as String?,
        datos: (m['datos'] as Map?)?.map((k, v) => MapEntry('$k', '$v')) ?? const {},
        autorId: m['autor_id'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'titulo': titulo,
        'contenido': contenido,
        'expediente_id': expedienteId,
        'plantilla_id': plantillaId,
        'datos': datos,
        'autor_id': autorId,
      };
}

class RegistroHoras {
  const RegistroHoras({
    required this.id,
    required this.expedienteId,
    required this.fecha,
    required this.minutos,
    required this.concepto,
    this.usuarioId,
    this.facturable = true,
  });

  final String id;
  final String expedienteId;
  final DateTime fecha;
  final int minutos;
  final String concepto;
  final String? usuarioId;
  final bool facturable;

  factory RegistroHoras.fromMap(Map<String, dynamic> m) => RegistroHoras(
        id: m['id'] as String,
        expedienteId: m['expediente_id'] as String,
        fecha: _fecha(m['fecha']),
        minutos: m['minutos'] as int,
        concepto: m['concepto'] as String,
        usuarioId: m['usuario_id'] as String?,
        facturable: m['facturable'] as bool? ?? true,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'expediente_id': expedienteId,
        'fecha': fecha.toIso8601String().substring(0, 10),
        'minutos': minutos,
        'concepto': concepto,
        'usuario_id': usuarioId,
        'facturable': facturable,
      };
}

class Notificacion {
  const Notificacion({
    required this.id,
    required this.destinatario,
    required this.asunto,
    required this.enviada,
    this.estado = 'enviada',
    this.expedienteId,
    this.plazoId,
  });

  final String id;
  final String destinatario;
  final String asunto;
  final DateTime enviada;
  final String estado;
  final String? expedienteId;
  final String? plazoId;

  factory Notificacion.fromMap(Map<String, dynamic> m) => Notificacion(
        id: m['id'] as String,
        destinatario: m['destinatario'] as String,
        asunto: m['asunto'] as String,
        enviada: _fecha(m['creada']),
        estado: m['estado'] as String? ?? 'enviada',
        expedienteId: m['expediente_id'] as String?,
        plazoId: m['plazo_id'] as String?,
      );
}

class Ajustes {
  const Ajustes({
    this.despacho = 'Mi despacho',
    this.ciudad = '',
    this.agostoInhabil = true,
    this.navidadInhabil = true,
    this.festivos = const [],
    this.avisoDias = 3,
    this.resumenSemanal = true,
  });

  final String despacho;
  final String ciudad;
  final bool agostoInhabil;
  final bool navidadInhabil;
  final List<DateTime> festivos;
  final int avisoDias;

  /// Correo los lunes con la agenda de la semana a cada abogado.
  final bool resumenSemanal;

  factory Ajustes.fromMap(Map<String, dynamic> m) => Ajustes(
        despacho: m['despacho'] as String? ?? 'Mi despacho',
        ciudad: m['ciudad'] as String? ?? '',
        agostoInhabil: m['agosto_inhabil'] as bool? ?? true,
        navidadInhabil: m['navidad_inhabil'] as bool? ?? true,
        festivos: [
          for (final f in (m['festivos'] as List?) ?? const []) DateTime.parse('$f'),
        ],
        avisoDias: m['aviso_dias'] as int? ?? 3,
        resumenSemanal: m['resumen_semanal'] as bool? ?? true,
      );

  Map<String, dynamic> toMap() => {
        'despacho': despacho,
        'ciudad': ciudad,
        'agosto_inhabil': agostoInhabil,
        'navidad_inhabil': navidadInhabil,
        'festivos': [for (final f in festivos) f.toIso8601String().substring(0, 10)],
        'aviso_dias': avisoDias,
        'resumen_semanal': resumenSemanal,
      };
}
