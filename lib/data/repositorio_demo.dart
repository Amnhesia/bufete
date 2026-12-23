import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../core/almacen_local.dart';
import '../core/consulta.dart';
import '../core/formato.dart';
import 'caso_publico.dart';
import 'modelos.dart';
import 'plantillas_base.dart';
import 'repositorio.dart';

/// Datos locales para probar la aplicación sin servidor. Se guardan en el
/// navegador, así que los cambios sobreviven a una recarga.
class RepositorioDemo extends Repositorio {
  RepositorioDemo(this._prefs) {
    final guardado = _prefs.getString(_clave);
    if (guardado != null) {
      final datos = jsonDecode(guardado) as Map<String, dynamic>;
      datos.forEach((tabla, filas) {
        _tablas[tabla] = {
          for (final e in (filas as Map<String, dynamic>).entries)
            e.key: Map<String, dynamic>.from(e.value as Map),
        };
      });
    } else {
      _sembrar();
    }
    final idSesion = _prefs.getString('$_clave.sesion');
    final fila = idSesion == null ? null : _tablas[T.perfiles]?[idSesion];
    if (fila != null) _sesion.value = Usuario.fromMap(fila);
  }

  static const _clave = 'bufete.demo.v2';
  static const claveDemo = 'demo';
  static const _uuid = Uuid();

  final SharedPreferences _prefs;
  final _tablas = <String, Map<String, Map<String, dynamic>>>{};
  final _almacen = AlmacenLocal();
  final _sesion = ValueNotifier<Usuario?>(null);

  @override
  ValueListenable<Usuario?> get sesion => _sesion;

  Future<void> _persistir() => _prefs.setString(_clave, jsonEncode(_tablas));

  Future<void> restablecer() async {
    _tablas.clear();
    _sembrar();
    await _prefs.remove('$_clave.membretes');
    await _prefs.remove('$_clave.ajustes');
    await _prefs.remove('$_clave.archivos');
    _semilla = null;
    _semillaArchivos = null;
    await _almacen.vaciar();
    await _persistir();
  }

  /// La primera vez se cargan dos membretes de ejemplo y el primero queda
  /// como predeterminado. Los ajustes esperan a que termine, para que ya
  /// salgan con ese membrete.
  Future<void>? _semilla;
  Future<void> _sembrarMembretes() => _semilla ??= _cargarMembretesDeEjemplo();

  Future<void> _cargarMembretesDeEjemplo() async {
    if (_prefs.getBool('$_clave.membretes') != true) {
      await _prefs.setBool('$_clave.membretes', true);
      String? primero;
      for (final (nombre, archivo, descripcion) in const [
        ('Membrete institucional', 'institucional', 'logo, pie de página y marca de agua «CONFIDENCIAL»'),
        ('Hoja completa con banda', 'hoja-completa', 'fondo a página completa y cabecera de texto'),
      ]) {
        final datos = await rootBundle.load('assets/membretes/$archivo.docx');
        final m = await subirMembrete(
          nombre: nombre,
          descripcion: descripcion,
          docx: datos.buffer.asUint8List(datos.offsetInBytes, datos.lengthInBytes),
        );
        primero ??= m.id;
      }
      final a = _leerAjustes();
      if (a.membreteId == null) await guardarAjustes(a.copyWith(membreteId: primero));
    }
  }

  @override
  Future<List<Membrete>> membretes() async {
    await _sembrarMembretes();
    return super.membretes();
  }

  /// Dos documentos de ejemplo, la primera vez que se abren los archivos.
  Future<void>? _semillaArchivos;

  @override
  Future<List<Archivo>> archivos({String? expedienteId}) async {
    await (_semillaArchivos ??= _cargarArchivosDeEjemplo());
    return super.archivos(expedienteId: expedienteId);
  }

  Future<void> _cargarArchivosDeEjemplo() async {
    if (_prefs.getBool('$_clave.archivos') == true) return;
    await _prefs.setBool('$_clave.archivos', true);
    final hoy = DateTime.now();
    for (final (exp, archivo, nombre, categoria, dias, compartido) in const [
      ('e1', 'cedula-excepciones', 'Cédula - traslado de excepciones.pdf', CategoriaArchivo.cedula, -12, false),
      ('e3', 'resolucion-1', 'Resolución 1 - admite demanda de alimentos.pdf', CategoriaArchivo.resolucion, -8,
          true),
    ]) {
      if (_tablas[T.expedientes]?[exp] == null) continue;
      try {
        final datos = await rootBundle.load('assets/ejemplos/$archivo.pdf');
        final a = await subirArchivo(
          expedienteId: exp,
          nombre: nombre,
          bytes: datos.buffer.asUint8List(datos.offsetInBytes, datos.lengthInBytes),
          categoria: categoria,
          fecha: DateTime(hoy.year, hoy.month, hoy.day + dias),
        );
        if (compartido) await guardarArchivo(a.copyWith(compartido: true));
      } catch (e) {
        debugPrint('No se pudo cargar el ejemplo $archivo: $e');
      }
    }
  }

  @override
  Future<void> guardarBytes(String ruta, Uint8List bytes, String tipo) async {
    try {
      await _almacen.guardar(ruta, bytes);
    } on StateError catch (e) {
      throw ErrorDatos(e.message);
    }
  }

  @override
  Future<Uint8List> leerBytes(String ruta) async {
    final bytes = await _almacen.leer(ruta);
    if (bytes == null) throw const ErrorDatos('El archivo no está en este navegador.');
    return bytes;
  }

  @override
  Future<void> borrarBytes(List<String> rutas) async {
    for (final r in rutas) {
      await _almacen.borrar(r);
    }
  }

  /// Enlace en vigor con ese token, o el motivo por el que no vale.
  Map<String, dynamic> _enlaceVigente(String token) {
    final fila = _tablas[T.enlaces]?.values.where((e) => e['token'] == token).firstOrNull;
    if (fila == null) throw const ErrorDatos('Este enlace no existe o el estudio lo anuló.');
    final enlace = EnlaceCliente.fromMap(fila);
    if (enlace.revocado) throw const ErrorDatos('Este enlace no existe o el estudio lo anuló.');
    if (!enlace.vigente()) {
      throw ErrorDatos('Este enlace venció el ${fechaCorta(enlace.expira!)}. Pide uno nuevo a tu abogado.');
    }
    if (_tablas[T.expedientes]?[enlace.expedienteId] == null) {
      throw const ErrorDatos('El expediente ya no está disponible.');
    }
    return fila;
  }

  @override
  Future<CasoPublico> consultarCaso(String token) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    final fila = _enlaceVigente(token);
    final enlace = EnlaceCliente.fromMap(fila);
    fila['ultimo_acceso'] = DateTime.now().toUtc().toIso8601String();
    fila['accesos'] = enlace.accesos + 1;
    await _persistir();
    final e = Expediente.fromMap(_tablas[T.expedientes]![enlace.expedienteId]!);
    Map<String, dynamic>? una(String tabla, String? id) => id == null ? null : _tablas[tabla]?[id];
    final cliente = una(T.clientes, e.clienteId);
    final responsable = una(T.perfiles, e.responsableId);
    return armarCaso(
      ajustes: await ajustes(),
      expediente: e,
      enlace: enlace,
      cliente: cliente == null ? null : Cliente.fromMap(cliente),
      responsable: responsable == null ? null : Usuario.fromMap(responsable),
      plazos: [for (final f in await leer(T.plazos, filtro: 'expediente_id', valor: e.id)) Plazo.fromMap(f)],
      actuaciones: [
        for (final f in await leer(T.actuaciones, filtro: 'expediente_id', valor: e.id)) Actuacion.fromMap(f),
      ],
      archivos: await archivos(expedienteId: e.id),
    );
  }

  @override
  Future<Uint8List> descargarDocumentoCaso(String token, String archivoId) async {
    final enlace = EnlaceCliente.fromMap(_enlaceVigente(token));
    final fila = _tablas[T.archivos]?[archivoId];
    if (fila == null) throw const ErrorDatos('El documento ya no está disponible.');
    final a = Archivo.fromMap(fila);
    if (a.expedienteId != enlace.expedienteId || !a.compartido) {
      throw const ErrorDatos('El documento ya no está disponible.');
    }
    return leerBytes(a.ruta);
  }

  @override
  Future<void> iniciarSesion(String email, String clave) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final fila = _tablas[T.perfiles]!.values
        .where((u) => (u['email'] as String).toLowerCase() == email.trim().toLowerCase())
        .firstOrNull;
    if (fila == null || clave != claveDemo) {
      throw const ErrorDatos('Correo o contraseña incorrectos.');
    }
    final u = Usuario.fromMap(fila);
    if (!u.activo) {
      throw const ErrorDatos('Tu cuenta está desactivada. Habla con el administrador.');
    }
    await _prefs.setString('$_clave.sesion', u.id);
    _sesion.value = u;
  }

  @override
  Future<void> cerrarSesion() async {
    await _prefs.remove('$_clave.sesion');
    _sesion.value = null;
  }

  @override
  Future<void> recuperarClave(String email) async {}

  @override
  Future<List<Map<String, dynamic>>> leer(String tabla, {String? filtro, Object? valor}) async {
    final filas = _tablas[tabla]?.values ?? const <Map<String, dynamic>>[];
    return [
      for (final f in filas)
        if (filtro == null || f[filtro] == valor) Map.of(f),
    ];
  }

  @override
  Future<Map<String, dynamic>> escribir(String tabla, Map<String, dynamic> fila) async {
    final t = _tablas.putIfAbsent(tabla, () => {});
    final id = fila['id'] as String;
    final ahora = DateTime.now().toUtc().toIso8601String();
    final nueva = {...?t[id], ...fila};
    if (tabla == T.escritos) nueva['creado'] ??= ahora;
    if (tabla == T.plantillas) nueva['actualizada'] = ahora;
    if (tabla == T.clientes || tabla == T.expedientes) _comprobarUnico(tabla, nueva);
    t[id] = nueva;
    if (tabla == T.perfiles && id == _sesion.value?.id) {
      _sesion.value = Usuario.fromMap(nueva);
    }
    await _persistir();
    return Map.of(nueva);
  }

  void _comprobarUnico(String tabla, Map<String, dynamic> fila) {
    final campo = tabla == T.expedientes ? 'referencia' : 'documento';
    final valor = fila[campo];
    if (valor == null || '$valor'.isEmpty) return;
    final repetido = _tablas[tabla]!.values.any((f) => f[campo] == valor && f['id'] != fila['id']);
    if (repetido) throw const ErrorDatos('Ya existe un registro con esos datos.');
  }

  @override
  Future<void> borrar(String tabla, String id) async {
    if (tabla == T.clientes &&
        _tablas[T.expedientes]!.values.any((e) => e['cliente_id'] == id)) {
      throw const ErrorDatos('No se puede borrar: el cliente tiene expedientes.');
    }
    if (tabla == T.expedientes) {
      for (final t in [T.plazos, T.actuaciones, T.horas, T.escritos, T.archivos, T.enlaces]) {
        _tablas[t]?.removeWhere((_, f) => f['expediente_id'] == id);
      }
    }
    if (tabla == T.actuaciones) {
      // El archivo se queda en el expediente, sin actuado.
      for (final a in _tablas[T.archivos]?.values ?? const <Map<String, dynamic>>[]) {
        if (a['actuacion_id'] == id) a['actuacion_id'] = null;
      }
    }
    _tablas[tabla]?.remove(id);
    await _persistir();
  }

  @override
  Future<void> invitarUsuario({required String nombre, required String email, required Rol rol}) async {
    final existe = _tablas[T.perfiles]!.values
        .any((u) => (u['email'] as String).toLowerCase() == email.toLowerCase());
    if (existe) throw const ErrorDatos('Ya hay un usuario con ese correo.');
    await escribir(T.perfiles, Usuario(id: nuevoId(), nombre: nombre, email: email, rol: rol).toMap());
    await _registrarCorreo(email, 'Invitación a ${(await ajustes()).despacho}');
  }

  @override
  Future<void> enviarCorreo({
    required String destinatario,
    required String asunto,
    required String cuerpo,
    String? expedienteId,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await _registrarCorreo(destinatario, asunto, expedienteId: expedienteId);
  }

  Future<void> _registrarCorreo(String destinatario, String asunto, {String? expedienteId}) =>
      escribir(T.notificaciones, {
        'id': nuevoId(),
        'destinatario': destinatario,
        'asunto': asunto,
        'estado': 'simulada',
        'expediente_id': expedienteId,
        'creada': DateTime.now().toUtc().toIso8601String(),
      });

  @override
  Future<Ajustes> ajustes() async {
    await _sembrarMembretes();
    return _leerAjustes();
  }

  Ajustes _leerAjustes() {
    final raw = _prefs.getString('$_clave.ajustes');
    return raw == null
        ? const Ajustes(
            despacho: 'Quispe & Huamán Abogados',
            domicilioProcesal: 'Av. Abancay 210, oficina 504, Cercado de Lima',
          )
        : Ajustes.fromMap(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> guardarAjustes(Ajustes a) =>
      _prefs.setString('$_clave.ajustes', jsonEncode(a.toMap()));

  @override
  Future<Identidad> consultarDocumento(TipoDocumento tipo, String numero) {
    final config = ConfigConsulta.leer(_prefs);
    if (!config.configurada) {
      throw const ErrorConsulta('Configura la API de consulta en Ajustes → Consulta DNI y RUC.');
    }
    return config.consultar(tipo, numero);
  }

  @override
  Future<Membrete> subirMembrete({required String nombre, String? descripcion, required Uint8List docx}) async {
    final m = Membrete(
      id: nuevoId(),
      nombre: nombre,
      descripcion: descripcion,
      archivo: base64Encode(docx),
      creado: DateTime.now(),
    );
    await escribir(T.membretes, m.toMap());
    return m;
  }

  @override
  Future<Uint8List> descargarMembrete(Membrete m) async => base64Decode(m.archivo);

  @override
  Future<void> eliminarMembrete(Membrete m) => borrar(T.membretes, m.id);

  @override
  String nuevoId() => _uuid.v4();

  void _sembrar() {
    final hoy = DateTime.now();
    DateTime dia(int d, [int h = 0, int m = 0]) => DateTime(hoy.year, hoy.month, hoy.day + d, h, m);
    // Las audiencias y vencimientos de ejemplo no deben caer en fin de semana.
    DateTime laborable(int d, [int h = 0, int m = 0]) {
      var f = dia(d, h, m);
      while (f.weekday > DateTime.friday) {
        f = DateTime(f.year, f.month, f.day + 1, h, m);
      }
      return f;
    }
    void poner(String tabla, Map<String, dynamic> fila) =>
        _tablas.putIfAbsent(tabla, () => {})[fila['id'] as String] = fila;

    for (final t in [
      T.perfiles, T.clientes, T.expedientes, T.plazos, T.actuaciones,
      T.plantillas, T.escritos, T.horas, T.notificaciones, T.membretes, T.archivos, T.enlaces,
    ]) {
      _tablas[t] = {};
    }

    const rosa = 'u-rosa', carlos = 'u-carlos', milagros = 'u-milagros';
    for (final u in const [
      Usuario(id: rosa, nombre: 'Rosa Quispe Mendoza', email: 'rosa@estudio-demo.pe',
          rol: Rol.admin, colegiado: 'CAL 45872', casilla: '84512'),
      Usuario(id: carlos, nombre: 'Carlos Huamán Torres', email: 'carlos@estudio-demo.pe',
          colegiado: 'CAL 61230', casilla: '90217'),
      Usuario(id: milagros, nombre: 'Milagros Paredes Ríos', email: 'milagros@estudio-demo.pe',
          rol: Rol.asistente),
    ]) {
      poner(T.perfiles, u.toMap());
    }

    const clientes = [
      Cliente(id: 'c1', nombre: 'Inversiones Santa Rosa S.A.C.', tipoDocumento: TipoDocumento.ruc,
          documento: '20601234565', email: 'administracion@santarosa.example', telefono: '(01) 422 0318',
          domicilio: 'Av. Javier Prado Este 4200, Santiago de Surco, Lima',
          representante: 'Jorge Luis Salazar Peña'),
      Cliente(id: 'c2', nombre: 'Luis Alberto Ramírez Chávez', documento: '41258963',
          email: 'luis.ramirez@correo.example', telefono: '987 410 287',
          domicilio: 'Jr. Huáscar 1452, Jesús María, Lima', ocupacion: 'Ingeniero civil',
          estadoCivil: 'Casado(a)'),
      Cliente(id: 'c3', nombre: 'María Elena Torres Vílchez', documento: '45879632',
          email: 'maria.torres@correo.example', telefono: '956 902 114',
          domicilio: 'Calle Los Pinos 230, Urb. Santa Patricia, La Molina, Lima', ocupacion: 'Docente',
          estadoCivil: 'Soltero(a)'),
      Cliente(id: 'c4', nombre: 'Transportes El Rápido E.I.R.L.', tipoDocumento: TipoDocumento.ruc,
          documento: '20509876542', email: 'gerencia@elrapido.example', telefono: '(01) 451 8400',
          domicilio: 'Av. Argentina 3250, Callao', representante: 'Pedro Pablo Cárdenas Lozano'),
      Cliente(id: 'c5', nombre: 'Junta de Propietarios del Edificio Los Álamos',
          tipoDocumento: TipoDocumento.ruc, documento: '20512345671',
          email: 'administracion@losalamos.example', telefono: '(01) 265 7902',
          domicilio: 'Av. Arequipa 2780, Lince, Lima', representante: 'Ana Lucía Benavides Soto',
          notas: 'La presidenta de la junta firma los acuerdos.'),
    ];
    for (final c in clientes) {
      poner(T.clientes, c.toMap());
    }

    final expedientes = [
      Expediente(id: 'e1', referencia: '2026-031', clienteId: 'c1', materia: 'Civil',
          titulo: 'Obligación de dar suma de dinero',
          estado: EstadoExpediente.tramite, autos: '04127-2026-0-1801-JR-CI-05',
          procedimiento: 'Proceso abreviado', organo: '5.° Juzgado Especializado en lo Civil de Lima',
          especialista: 'Karina Vásquez Soto', contraparte: 'Constructora Vega Alta S.A.C.',
          posicion: Posicion.actora, responsableId: rosa, honorarios: 8500, apertura: dia(-96)),
      Expediente(id: 'e2', referencia: '2026-038', clienteId: 'c2', materia: 'Laboral',
          titulo: 'Pago de beneficios sociales',
          estado: EstadoExpediente.tramite, autos: '02210-2026-0-1801-JR-LA-03',
          procedimiento: 'Proceso ordinario laboral',
          organo: '3.° Juzgado Especializado de Trabajo Permanente de Lima',
          especialista: 'Renzo Gutiérrez Lira', contraparte: 'Logística Andina S.A.',
          posicion: Posicion.actora, responsableId: carlos, honorarios: 4500, apertura: dia(-61),
          cejRevisado: dia(-9), cejEstado: 'EN TRÁMITE'),
      Expediente(id: 'e3', referencia: '2026-041', clienteId: 'c3', materia: 'Familia',
          titulo: 'Alimentos', autos: '01187-2026-0-3207-JP-FC-02',
          procedimiento: 'Proceso único', organo: '2.° Juzgado de Paz Letrado de San Juan de Lurigancho',
          especialista: 'Diana Rojas Céspedes', contraparte: 'Raúl Fernando Castañeda Ruiz',
          posicion: Posicion.actora, responsableId: rosa, honorarios: 2500, apertura: dia(-40),
          cejRevisado: dia(-3), cejEstado: 'EN TRÁMITE'),
      Expediente(id: 'e4', referencia: '2026-044', clienteId: 'c4', materia: 'Contencioso administrativo',
          titulo: 'Nulidad de resolución administrativa', autos: '03562-2026-0-1801-JR-CA-12',
          procedimiento: 'Proceso especial',
          organo: '12.° Juzgado Especializado en lo Contencioso Administrativo de Lima',
          contraparte: 'Superintendencia de Transporte Terrestre de Personas, Carga y Mercancías',
          posicion: Posicion.actora, responsableId: carlos, honorarios: 6000, apertura: dia(-22)),
      Expediente(id: 'e5', referencia: '2026-019', clienteId: 'c5', materia: 'Conciliación',
          titulo: 'Cobro de cuotas de mantenimiento',
          procedimiento: 'Conciliación extrajudicial', organo: 'Centro de Conciliación Paz y Concordia',
          contraparte: 'Gonzalo Pardo Espinoza', posicion: Posicion.actora, responsableId: carlos,
          estado: EstadoExpediente.suspendido, honorarios: 900, apertura: dia(-170)),
      Expediente(id: 'e6', referencia: '2025-112', clienteId: 'c1', materia: 'Notarial',
          titulo: 'Compraventa de local comercial', procedimiento: 'Escritura pública',
          organo: 'Notaría Ríos Delgado', responsableId: rosa,
          estado: EstadoExpediente.archivado, honorarios: 1800, apertura: dia(-300)),
    ];
    for (final e in expedientes) {
      poner(T.expedientes, e.toMap());
    }

    var n = 0;
    void plazo(String exp, String titulo, DateTime f,
        {TipoPlazo tipo = TipoPlazo.vencimiento, String? resp, bool dia = true,
        String? lugar, bool hecho = false, bool cliente = false}) {
      poner(T.plazos, Plazo(
        id: 'p${n++}', expedienteId: exp, titulo: titulo, fecha: f, tipo: tipo,
        responsableId: resp, todoElDia: dia, lugar: lugar, completado: hecho,
        avisarCliente: cliente,
      ).toMap());
    }

    plazo('e1', 'Absolver excepciones', laborable(-2), resp: rosa);
    plazo('e1', 'Audiencia única', laborable(9, 10, 30), tipo: TipoPlazo.audiencia, resp: rosa,
        dia: false, lugar: 'Sede judicial Alzamora Valdez, piso 7', cliente: true);
    plazo('e1', 'Presentar pericia contable', laborable(4), resp: rosa);
    plazo('e2', 'Audiencia de conciliación', laborable(1, 9, 45), tipo: TipoPlazo.audiencia,
        resp: carlos, dia: false, lugar: 'Sala de audiencias 3 — Sede laboral', cliente: true);
    plazo('e2', 'Preparar liquidación de beneficios', laborable(0), tipo: TipoPlazo.tarea, resp: milagros);
    plazo('e3', 'Reunión con la clienta', laborable(3, 17), tipo: TipoPlazo.reunion, resp: rosa,
        dia: false, lugar: 'Oficina');
    plazo('e3', 'Ofrecer medios probatorios adicionales', laborable(13), resp: rosa);
    plazo('e4', 'Interponer demanda contencioso administrativa', laborable(18), resp: carlos);
    plazo('e4', 'Pedir copia del expediente administrativo', laborable(-5),
        tipo: TipoPlazo.tarea, resp: milagros, hecho: true);
    plazo('e5', 'Segunda sesión de conciliación', laborable(25, 16), tipo: TipoPlazo.audiencia,
        resp: carlos, dia: false, lugar: 'Centro de Conciliación Paz y Concordia');
    plazo('e2', 'Recurso de apelación (si procede)', laborable(31), resp: carlos);

    var a = 0;
    void act(String exp, int d, String texto, String autor, {bool cliente = false}) => poner(T.actuaciones,
        Actuacion(id: 'a${a++}', expedienteId: exp, fecha: dia(d, 12), texto: texto, autorId: autor,
                visibleCliente: cliente)
            .toMap());
    // Movimientos tal como los deja el seguimiento del CEJ.
    void cej(String exp, int d, String acto, String sumilla, {String? res}) => poner(T.actuaciones,
        Actuacion(id: 'a${a++}', expedienteId: exp, fecha: dia(d, 12), origen: 'cej', clave: 'demo-$a',
                texto: 'CEJ · $acto${res == null ? '' : ' · Res. $res'} — $sumilla')
            .toMap());
    String enNumeros(DateTime f) => '${'${f.day}'.padLeft(2, '0')}/${'${f.month}'.padLeft(2, '0')}/${f.year}';
    act('e1', -95, 'Apertura del expediente y contrato de locación de servicios firmado.', rosa);
    act('e1', -70, 'Presentada la demanda por mesa de partes electrónica.', rosa, cliente: true);
    act('e1', -12, 'Notificada la contestación con excepciones. Plazo de 5 días para absolver.', milagros);
    act('e2', -60, 'Acta de conciliación sin acuerdo en el MTPE.', carlos, cliente: true);
    cej('e2', -40, 'ESCRITO', 'DEMANDANTE: INTERPONE DEMANDA DE PAGO DE BENEFICIOS SOCIALES');
    cej('e2', -31, 'AUTO ADMISORIO',
        'ADMITIR A TRÁMITE LA DEMANDA EN LA VÍA DEL PROCESO ORDINARIO LABORAL; CÍTESE A LAS PARTES A AUDIENCIA DE '
        'CONCILIACIÓN PARA EL DÍA ${enNumeros(laborable(1))} A LAS 09:45 HORAS EN LA SALA DE AUDIENCIAS 3',
        res: 'UNO');
    cej('e2', -5, 'DECRETO',
        'CUMPLA LA PARTE DEMANDANTE CON PRECISAR EL PERÍODO LABORADO EN EL PLAZO DE CINCO DÍAS, BAJO APERCIBIMIENTO '
        'DE RESOLVERSE CON LO ACTUADO',
        res: 'DOS');
    act('e2', -3, 'Remitidas boletas de pago y liquidación al juzgado.', milagros);
    act('e3', -39, 'Primera entrevista. Partida de nacimiento y gastos recibidos.', rosa);
    act('e3', -8, 'Resolución N° 1: se admite a trámite la demanda.', rosa, cliente: true);
    act('e4', -20, 'Notificada la resolución que agota la vía administrativa.', carlos);
    act('e5', -30, 'Se suspende la conciliación a pedido de ambas partes.', carlos);

    var h = 0;
    void horas(String exp, int d, int min, String concepto, String u) => poner(T.horas,
        RegistroHoras(id: 'h${h++}', expedienteId: exp, fecha: dia(d), minutos: min,
            concepto: concepto, usuarioId: u).toMap());
    horas('e1', -70, 240, 'Redacción de la demanda', rosa);
    horas('e1', -10, 90, 'Estudio de las excepciones', rosa);
    horas('e2', -32, 120, 'Asistencia a la conciliación administrativa', carlos);
    horas('e2', -2, 60, 'Preparación de la teoría del caso', carlos);
    horas('e3', -8, 75, 'Reunión y cálculo de la pensión', rosa);
    horas('e4', -18, 150, 'Análisis de la resolución de multa', carlos);

    for (final (i, p) in plantillasBase.indexed) {
      poner(T.plantillas, {
        'id': 't$i',
        ...p,
        'actualizada': dia(-30 + i).toUtc().toIso8601String(),
      });
    }
  }
}
