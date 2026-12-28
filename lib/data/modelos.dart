import '../core/margenes.dart';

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
    this.casilla,
    this.activo = true,
    this.avisosCorreo = true,
  });

  final String id;
  final String nombre;
  final String email;
  final Rol rol;

  /// Registro en el colegio de abogados, p. ej. `CAL 45872`.
  final String? colegiado;

  /// Casilla electrónica del Poder Judicial (SINOE).
  final String? casilla;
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
        casilla: _texto(m['casilla']),
        activo: m['activo'] as bool? ?? true,
        avisosCorreo: m['avisos_correo'] as bool? ?? true,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'nombre': nombre,
        'email': email,
        'rol': rol.name,
        'colegiado': colegiado,
        'casilla': casilla,
        'activo': activo,
        'avisos_correo': avisosCorreo,
      };

  Usuario copyWith({
    String? nombre,
    Rol? rol,
    String? colegiado,
    String? casilla,
    bool? activo,
    bool? avisosCorreo,
  }) =>
      Usuario(
        id: id,
        nombre: nombre ?? this.nombre,
        email: email,
        rol: rol ?? this.rol,
        colegiado: colegiado ?? this.colegiado,
        casilla: casilla ?? this.casilla,
        activo: activo ?? this.activo,
        avisosCorreo: avisosCorreo ?? this.avisosCorreo,
      );
}

enum TipoDocumento {
  dni('DNI', 8),
  ruc('RUC', 11),
  ce('Carné de extranjería', null),
  pasaporte('Pasaporte', null);

  const TipoDocumento(this.etiqueta, this.digitos);
  final String etiqueta;

  /// Longitud fija, si la tiene. Con ella se lanza la consulta automática.
  final int? digitos;

  String get corta => this == ce ? 'C.E.' : etiqueta;

  static TipoDocumento desde(String? s) =>
      values.firstWhere((t) => t.name == s, orElse: () => TipoDocumento.dni);
}

const estadosCiviles = ['Soltero(a)', 'Casado(a)', 'Viudo(a)', 'Divorciado(a)', 'Conviviente'];

class Cliente {
  const Cliente({
    required this.id,
    required this.nombre,
    this.tipoDocumento = TipoDocumento.dni,
    this.documento,
    this.email,
    this.telefono,
    this.domicilio,
    this.ocupacion,
    this.estadoCivil,
    this.representante,
    this.notas,
    this.avisosCorreo = true,
  });

  final String id;

  /// Nombre completo o razón social.
  final String nombre;
  final TipoDocumento tipoDocumento;
  final String? documento;
  final String? email;
  final String? telefono;
  final String? domicilio;
  final String? ocupacion;
  final String? estadoCivil;

  /// Representante legal, si el cliente es una empresa.
  final String? representante;
  final String? notas;
  final bool avisosCorreo;

  bool get esEmpresa => tipoDocumento == TipoDocumento.ruc && (documento?.startsWith('20') ?? false);

  /// `DNI N° 45879632`.
  String? get identificacion => documento == null ? null : '${tipoDocumento.corta} N° $documento';

  factory Cliente.fromMap(Map<String, dynamic> m) => Cliente(
        id: m['id'] as String,
        nombre: m['nombre'] as String,
        tipoDocumento: TipoDocumento.desde(m['tipo_documento'] as String?),
        documento: _texto(m['documento']),
        email: _texto(m['email']),
        telefono: _texto(m['telefono']),
        domicilio: _texto(m['domicilio']),
        ocupacion: _texto(m['ocupacion']),
        estadoCivil: _texto(m['estado_civil']),
        representante: _texto(m['representante']),
        notas: _texto(m['notas']),
        avisosCorreo: m['avisos_correo'] as bool? ?? true,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'nombre': nombre,
        'tipo_documento': tipoDocumento.name,
        'documento': documento,
        'email': email,
        'telefono': telefono,
        'domicilio': domicilio,
        'ocupacion': ocupacion,
        'estado_civil': estadoCivil,
        'representante': representante,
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
  'Familia',
  'Laboral',
  'Penal',
  'Contencioso administrativo',
  'Constitucional',
  'Comercial',
  'Notarial',
  'Conciliación',
  'Administrativo',
];

/// En qué lado del proceso está el cliente: quien demanda, denuncia o ejecuta,
/// o aquel contra quien se dirige.
enum Posicion {
  actora,
  demandada;

  static Posicion? desde(String? s) => values.where((p) => p.name == s).firstOrNull;

  Posicion get contraria => this == actora ? demandada : actora;
}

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
    this.especialista,
    this.procedimiento,
    this.contraparte,
    this.responsableId,
    this.honorarios,
    this.notas,
    this.cejRevisado,
    this.cejEstado,
    this.cejParte,
    this.posicion,
  });

  final String id;

  /// Referencia interna del estudio, p. ej. `2026-014`.
  final String referencia;
  final String titulo;
  final String clienteId;
  final String materia;
  final DateTime apertura;
  final EstadoExpediente estado;

  /// Número de expediente judicial, p. ej. `00412-2026-0-1801-JR-CI-05`.
  final String? autos;

  /// Juzgado, sala, notaría, centro de conciliación o entidad.
  final String? organo;
  final String? especialista;

  /// Proceso o vía procedimental.
  final String? procedimiento;
  final String? contraparte;
  final String? responsableId;
  final double? honorarios;
  final String? notas;

  /// Última vez que se revisó en la Consulta de Expedientes Judiciales.
  final DateTime? cejRevisado;

  /// Estado y etapa procesal según el CEJ en esa revisión.
  final String? cejEstado;

  /// Apellido o razón social con que el CEJ encontró el expediente.
  final String? cejParte;

  /// Lado del cliente en el proceso. De él depende qué toca hacer.
  final Posicion? posicion;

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
        especialista: _texto(m['especialista']),
        procedimiento: _texto(m['procedimiento']),
        contraparte: _texto(m['contraparte']),
        responsableId: m['responsable_id'] as String?,
        honorarios: (m['honorarios'] as num?)?.toDouble(),
        notas: _texto(m['notas']),
        cejRevisado: _fechaOpt(m['cej_revisado']),
        cejEstado: _texto(m['cej_estado']),
        cejParte: _texto(m['cej_parte']),
        posicion: Posicion.desde(m['posicion'] as String?),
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
        'especialista': especialista,
        'procedimiento': procedimiento,
        'contraparte': contraparte,
        'responsable_id': responsableId,
        'honorarios': honorarios,
        'notas': notas,
        'cej_revisado': cejRevisado?.toUtc().toIso8601String(),
        'cej_estado': cejEstado,
        'cej_parte': cejParte,
        'posicion': posicion?.name,
      };

  Expediente copyWith({
    EstadoExpediente? estado,
    DateTime? cejRevisado,
    String? cejEstado,
    String? cejParte,
    String? especialista,
    String? organo,
    Posicion? posicion,
  }) =>
      Expediente.fromMap({
        ...toMap(),
        'estado': (estado ?? this.estado).name,
        if (cejRevisado != null) 'cej_revisado': cejRevisado.toUtc().toIso8601String(),
        'cej_estado': ?cejEstado,
        'cej_parte': ?cejParte,
        'especialista': ?especialista,
        'organo': ?organo,
        'posicion': ?posicion?.name,
      });
}

enum TipoPlazo {
  vencimiento('Vencimiento'),
  audiencia('Audiencia'),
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
    this.clave,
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

  /// Actuado y regla de los que salió, si lo propuso la lectura del
  /// expediente. Evita marcar lo mismo dos veces.
  final String? clave;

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
        clave: _texto(m['clave']),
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
        'clave': clave,
      };

  Plazo copyWith({bool? completado, String? descripcion, bool? avisarCliente}) => Plazo.fromMap({
        ...toMap(),
        'completado': completado ?? this.completado,
        'descripcion': descripcion ?? this.descripcion,
        'avisar_cliente': avisarCliente ?? this.avisarCliente,
      });
}

/// El archivo que el CEJ ofrece en un actuado. Si no consta, no se sabe: el
/// actuado se pegó a mano o aún no se ha vuelto a leer el CEJ.
enum ArchivoEnCej {
  /// El CEJ no tiene archivo de este actuado: pasa con los escritos y las
  /// notas, que solo se anotan.
  ninguno,

  /// Está en el CEJ y aún no se ha traído.
  pendiente,

  /// Se pidió y no se pudo traer. Se vuelve a pedir al actualizar.
  fallido,

  /// Ya se trajo. Si el estudio lo borra, no se vuelve a pedir solo.
  traido;

  static ArchivoEnCej? desde(String? s) => values.where((v) => v.name == s).firstOrNull;
}

class Actuacion {
  const Actuacion({
    required this.id,
    required this.expedienteId,
    required this.fecha,
    required this.texto,
    this.autorId,
    this.visibleCliente = false,
    this.origen = 'manual',
    this.clave,
    this.notificado,
    this.casilla = false,
    this.documento,
    this.extracto,
  });

  final String id;
  final String expedienteId;
  final DateTime fecha;
  final String texto;
  final String? autorId;

  /// Se muestra en el enlace de consulta del cliente.
  final bool visibleCliente;

  /// `manual` o `cej` (importada del seguimiento del CEJ).
  final String origen;

  /// Huella del movimiento del CEJ, para no importarlo dos veces.
  final String? clave;

  /// Día en que se notificó. El CEJ no lo dice: lo confirma el estudio y desde
  /// ahí se cuentan los plazos.
  final DateTime? notificado;

  /// Llegó por casilla electrónica: [notificado] es el día en que ingresó.
  final bool casilla;

  /// Nulo si el CEJ no ofrece archivo, o no se sabe.
  final ArchivoEnCej? documento;

  /// Lo que resuelve, sacado de su archivo. Vacío si el archivo no tiene texto
  /// que leer; nulo si aún no se ha mirado.
  final String? extracto;

  bool get delCej => origen == 'cej';

  bool get faltaArchivo => documento == ArchivoEnCej.pendiente || documento == ArchivoEnCej.fallido;

  factory Actuacion.fromMap(Map<String, dynamic> m) => Actuacion(
        id: m['id'] as String,
        expedienteId: m['expediente_id'] as String,
        fecha: _fecha(m['fecha']),
        texto: m['texto'] as String,
        autorId: m['autor_id'] as String?,
        visibleCliente: m['visible_cliente'] as bool? ?? false,
        origen: m['origen'] as String? ?? 'manual',
        clave: _texto(m['clave']),
        notificado: _fechaOpt(m['notificado']),
        casilla: m['casilla'] as bool? ?? false,
        documento: ArchivoEnCej.desde(m['documento'] as String?),
        extracto: m['extracto'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'expediente_id': expedienteId,
        'fecha': fecha.toUtc().toIso8601String(),
        'texto': texto,
        'autor_id': autorId,
        'visible_cliente': visibleCliente,
        'origen': origen,
        'clave': clave,
        'notificado': notificado?.toIso8601String().substring(0, 10),
        'casilla': casilla,
        'documento': documento?.name,
        'extracto': extracto,
      };

  Actuacion copyWith({bool? visibleCliente, ArchivoEnCej? documento, String? extracto}) => Actuacion.fromMap({
        ...toMap(),
        'visible_cliente': visibleCliente ?? this.visibleCliente,
        'documento': (documento ?? this.documento)?.name,
        'extracto': extracto ?? this.extracto,
      });

  /// Con la fecha de notificación confirmada, o sin ella si [dia] es nulo.
  Actuacion conNotificacion(DateTime? dia, {bool casilla = false}) => Actuacion.fromMap({
        ...toMap(),
        'notificado': dia?.toIso8601String().substring(0, 10),
        'casilla': dia != null && casilla,
      });
}

enum CategoriaArchivo {
  resolucion('Resolución'),
  cedula('Cédula o notificación'),
  escrito('Escrito presentado'),
  prueba('Prueba o anexo'),
  contrato('Documento del cliente'),
  otro('Otro');

  const CategoriaArchivo(this.etiqueta);
  final String etiqueta;

  static CategoriaArchivo desde(String? s) =>
      values.firstWhere((c) => c.name == s, orElse: () => CategoriaArchivo.otro);

  /// Primera suposición a partir del nombre del archivo.
  static CategoriaArchivo segun(String nombre) {
    final n = nombre.toLowerCase();
    bool hay(List<String> palabras) => palabras.any(n.contains);
    if (hay(['cedula', 'cédula', 'notificacion', 'notificación', 'sinoe'])) return cedula;
    if (hay(['resolucion', 'resolución', 'sentencia', 'auto ', 'decreto', 'res.', 'res_', 'res-'])) {
      return resolucion;
    }
    if (hay(['escrito', 'demanda', 'contestacion', 'contestación', 'apelacion', 'apelación', 'recurso',
      'alegato', 'cargo'])) {
      return escrito;
    }
    if (hay(['contrato', 'poder', 'dni', 'partida', 'vigencia', 'ficha', 'minuta', 'escritura'])) return contrato;
    if (hay(['anexo', 'prueba', 'boleta', 'factura', 'recibo', 'foto', 'pericia', 'informe'])) return prueba;
    return otro;
  }
}

/// Documento guardado en un expediente.
class Archivo {
  const Archivo({
    required this.id,
    required this.expedienteId,
    required this.nombre,
    required this.tipo,
    required this.tamano,
    required this.ruta,
    required this.creado,
    this.categoria = CategoriaArchivo.otro,
    this.fecha,
    this.notas,
    this.compartido = false,
    this.subidoPor,
    this.actuacionId,
  });

  final String id;
  final String expedienteId;
  final String nombre;

  /// Tipo MIME.
  final String tipo;

  /// En bytes.
  final int tamano;

  /// Ruta en el almacenamiento (en la demo, la clave local).
  final String ruta;
  final DateTime creado;
  final CategoriaArchivo categoria;

  /// Fecha del documento (de la resolución, de la notificación…).
  final DateTime? fecha;
  final String? notas;

  /// El cliente lo puede ver y descargar desde su enlace de consulta.
  final bool compartido;
  final String? subidoPor;

  /// El actuado al que pertenece, si vino con él del CEJ.
  final String? actuacionId;

  factory Archivo.fromMap(Map<String, dynamic> m) => Archivo(
        id: m['id'] as String,
        expedienteId: m['expediente_id'] as String,
        nombre: m['nombre'] as String,
        tipo: m['tipo'] as String? ?? 'application/octet-stream',
        tamano: (m['tamano'] as num?)?.toInt() ?? 0,
        ruta: m['ruta'] as String,
        creado: _fecha(m['creado']),
        categoria: CategoriaArchivo.desde(m['categoria'] as String?),
        fecha: _fechaOpt(m['fecha']),
        notas: _texto(m['notas']),
        compartido: m['compartido'] as bool? ?? false,
        subidoPor: m['subido_por'] as String?,
        actuacionId: m['actuacion_id'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'expediente_id': expedienteId,
        'nombre': nombre,
        'tipo': tipo,
        'tamano': tamano,
        'ruta': ruta,
        'creado': creado.toUtc().toIso8601String(),
        'categoria': categoria.name,
        'fecha': fecha?.toIso8601String().substring(0, 10),
        'notas': notas,
        'compartido': compartido,
        'subido_por': subidoPor,
        'actuacion_id': actuacionId,
      };

  Archivo copyWith({
    String? nombre,
    CategoriaArchivo? categoria,
    DateTime? fecha,
    bool quitarFecha = false,
    String? notas,
    bool? compartido,
    String? actuacionId,
  }) =>
      Archivo.fromMap({
        ...toMap(),
        'nombre': ?nombre,
        if (categoria != null) 'categoria': categoria.name,
        if (fecha != null || quitarFecha) 'fecha': fecha?.toIso8601String().substring(0, 10),
        'notas': ?notas,
        'compartido': ?compartido,
        'actuacion_id': ?actuacionId,
      });
}

/// Enlace de solo lectura con el que el cliente consulta su expediente.
class EnlaceCliente {
  const EnlaceCliente({
    required this.id,
    required this.expedienteId,
    required this.token,
    required this.creado,
    this.creadoPor,
    this.expira,
    this.revocado = false,
    this.ultimoAcceso,
    this.accesos = 0,
  });

  final String id;
  final String expedienteId;

  /// Secreto aleatorio que va en la dirección.
  final String token;
  final DateTime creado;
  final String? creadoPor;
  final DateTime? expira;
  final bool revocado;
  final DateTime? ultimoAcceso;
  final int accesos;

  bool vigente([DateTime? ahora]) => !revocado && (expira == null || expira!.isAfter(ahora ?? DateTime.now()));

  factory EnlaceCliente.fromMap(Map<String, dynamic> m) => EnlaceCliente(
        id: m['id'] as String,
        expedienteId: m['expediente_id'] as String,
        token: m['token'] as String,
        creado: _fecha(m['creado']),
        creadoPor: m['creado_por'] as String?,
        expira: _fechaOpt(m['expira']),
        revocado: m['revocado'] as bool? ?? false,
        ultimoAcceso: _fechaOpt(m['ultimo_acceso']),
        accesos: (m['accesos'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'expediente_id': expedienteId,
        'token': token,
        'creado': creado.toUtc().toIso8601String(),
        'creado_por': creadoPor,
        'expira': expira?.toUtc().toIso8601String(),
        'revocado': revocado,
        'ultimo_acceso': ultimoAcceso?.toUtc().toIso8601String(),
        'accesos': accesos,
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
    this.delta,
    this.membreteId,
    this.margenes,
    this.autorId,
  });

  final String id;
  final String titulo;

  /// Texto plano, para buscar y copiar.
  final String contenido;

  /// Documento con formato (operaciones Delta del editor).
  final List<dynamic>? delta;
  final String? membreteId;

  /// Null: los del membrete o los de defecto.
  final Margenes? margenes;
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
        delta: m['delta'] as List<dynamic>?,
        membreteId: m['membrete_id'] as String?,
        margenes: Margenes.desde(m['margenes']),
        autorId: m['autor_id'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'titulo': titulo,
        'contenido': contenido,
        'expediente_id': expedienteId,
        'plantilla_id': plantillaId,
        'datos': datos,
        'delta': delta,
        'membrete_id': membreteId,
        'margenes': margenes?.toMap(),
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

/// Modelo de hoja con membrete o marca de agua, subido como Word en blanco.
class Membrete {
  const Membrete({
    required this.id,
    required this.nombre,
    required this.archivo,
    this.descripcion,
    this.creado,
  });

  final String id;
  final String nombre;

  /// Ruta en el almacenamiento (o el propio .docx en base64 en la demo).
  final String archivo;
  final String? descripcion;
  final DateTime? creado;

  factory Membrete.fromMap(Map<String, dynamic> m) => Membrete(
        id: m['id'] as String,
        nombre: m['nombre'] as String,
        archivo: m['archivo'] as String,
        descripcion: _texto(m['descripcion']),
        creado: _fechaOpt(m['creado']),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'nombre': nombre,
        'archivo': archivo,
        'descripcion': descripcion,
        if (creado != null) 'creado': creado!.toUtc().toIso8601String(),
      };
}

/// Fuentes que ofrece el editor. Se dibujan con las dos familias incluidas:
/// las de palo seco con Public Sans y las romanas con Source Serif.
const fuentesDocumento = ['Arial', 'Calibri', 'Times New Roman', 'Bookman Old Style', 'Cambria', 'Garamond'];

bool fuenteConSerifa(String? f) => switch (f) {
      'Times New Roman' || 'Bookman Old Style' || 'Cambria' || 'Garamond' => true,
      _ => false,
    };

class Ajustes {
  const Ajustes({
    this.despacho = 'Mi estudio',
    this.ciudad = 'Lima',
    this.domicilioProcesal = '',
    this.diaDelJuez = true,
    this.festivos = const [],
    this.avisoDias = 3,
    this.resumenSemanal = true,
    this.fuente = 'Arial',
    this.tamano = 12,
    this.membreteId,
    this.cejDias = 7,
    this.agendaAuto = true,
  });

  /// Nombre del estudio jurídico.
  final String despacho;
  final String ciudad;

  /// Domicilio procesal que se señala en los apersonamientos.
  final String domicilioProcesal;

  /// 4 de agosto inhábil.
  final bool diaDelJuez;
  final List<DateTime> festivos;
  final int avisoDias;

  /// Correo los lunes con la agenda de la semana a cada abogado.
  final bool resumenSemanal;

  /// Fuente y tamaño (pt) con que se abren los escritos.
  final String fuente;
  final double tamano;

  /// Membrete que se propone por defecto.
  final String? membreteId;

  /// Cada cuántos días hay que revisar en el CEJ los expedientes judiciales
  /// en trámite. 0 desactiva el aviso.
  final int cejDias;

  /// Marcar en la agenda, sin preguntar, los plazos y audiencias que se leen
  /// en los actuados nuevos.
  final bool agendaAuto;

  factory Ajustes.fromMap(Map<String, dynamic> m) => Ajustes(
        despacho: m['despacho'] as String? ?? 'Mi estudio',
        ciudad: m['ciudad'] as String? ?? 'Lima',
        domicilioProcesal: m['domicilio_procesal'] as String? ?? '',
        diaDelJuez: m['dia_del_juez'] as bool? ?? true,
        festivos: [
          for (final f in (m['festivos'] as List?) ?? const []) DateTime.parse('$f'),
        ],
        avisoDias: m['aviso_dias'] as int? ?? 3,
        resumenSemanal: m['resumen_semanal'] as bool? ?? true,
        fuente: m['fuente'] as String? ?? 'Arial',
        tamano: (m['tamano'] as num?)?.toDouble() ?? 12,
        membreteId: m['membrete_id'] as String?,
        cejDias: (m['cej_dias'] as num?)?.toInt() ?? 7,
        agendaAuto: m['agenda_auto'] as bool? ?? true,
      );

  Map<String, dynamic> toMap() => {
        'despacho': despacho,
        'ciudad': ciudad,
        'domicilio_procesal': domicilioProcesal,
        'dia_del_juez': diaDelJuez,
        'festivos': [for (final f in festivos) f.toIso8601String().substring(0, 10)],
        'aviso_dias': avisoDias,
        'resumen_semanal': resumenSemanal,
        'fuente': fuente,
        'tamano': tamano,
        'membrete_id': membreteId,
        'cej_dias': cejDias,
        'agenda_auto': agendaAuto,
      };

  Ajustes copyWith({String? membreteId, bool quitarMembrete = false, bool? agendaAuto}) => Ajustes.fromMap({
        ...toMap(),
        'agenda_auto': agendaAuto ?? this.agendaAuto,
        'membrete_id': quitarMembrete ? null : membreteId ?? this.membreteId,
      });
}
