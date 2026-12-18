import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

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

  static const _clave = 'bufete.demo.v1';
  static const claveDemo = 'demo';
  static const _uuid = Uuid();

  final SharedPreferences _prefs;
  final _tablas = <String, Map<String, Map<String, dynamic>>>{};
  final _sesion = ValueNotifier<Usuario?>(null);

  @override
  ValueListenable<Usuario?> get sesion => _sesion;

  Future<void> _persistir() => _prefs.setString(_clave, jsonEncode(_tablas));

  Future<void> restablecer() async {
    _tablas.clear();
    _sembrar();
    await _persistir();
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
      for (final t in [T.plazos, T.actuaciones, T.horas, T.escritos]) {
        _tablas[t]?.removeWhere((_, f) => f['expediente_id'] == id);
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
    final raw = _prefs.getString('$_clave.ajustes');
    return raw == null
        ? const Ajustes(despacho: 'Ibáñez & Ortega Abogados', ciudad: 'Madrid')
        : Ajustes.fromMap(jsonDecode(raw) as Map<String, dynamic>);
  }

  @override
  Future<void> guardarAjustes(Ajustes a) =>
      _prefs.setString('$_clave.ajustes', jsonEncode(a.toMap()));

  @override
  String nuevoId() => _uuid.v4();

  void _sembrar() {
    final hoy = DateTime.now();
    DateTime dia(int d, [int h = 0, int m = 0]) => DateTime(hoy.year, hoy.month, hoy.day + d, h, m);
    // Las vistas y vencimientos de ejemplo no deben caer en fin de semana.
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
      T.plantillas, T.escritos, T.horas, T.notificaciones,
    ]) {
      _tablas[t] = {};
    }

    const marta = 'u-marta', javier = 'u-javier', lucia = 'u-lucia';
    for (final u in const [
      Usuario(id: marta, nombre: 'Marta Ibáñez Roldán', email: 'marta@ibanezortega.es',
          rol: Rol.admin, colegiado: '84.512'),
      Usuario(id: javier, nombre: 'Javier Ortega Sanz', email: 'javier@ibanezortega.es',
          colegiado: '97.230'),
      Usuario(id: lucia, nombre: 'Lucía Fernández Prieto', email: 'lucia@ibanezortega.es',
          rol: Rol.asistente),
    ]) {
      poner(T.perfiles, u.toMap());
    }

    const clientes = [
      Cliente(id: 'c1', nombre: 'Construcciones Larrea, S.L.', documento: 'B-28417395',
          email: 'administracion@larrea.example', telefono: '914 220 318',
          domicilio: 'C/ Doctor Esquerdo 105, 28007 Madrid'),
      Cliente(id: 'c2', nombre: 'Andrés Molina Cuesta', documento: '50218743-K',
          email: 'andres.molina@correo.example', telefono: '655 410 287',
          domicilio: 'Av. de la Albufera 64, 3.º B, 28038 Madrid'),
      Cliente(id: 'c3', nombre: 'Elena Navarro Gil', documento: '02739215-P',
          email: 'elena.navarro@correo.example', telefono: '678 902 114',
          domicilio: 'C/ Bravo Murillo 233, 28020 Madrid'),
      Cliente(id: 'c4', nombre: 'Talleres Ugarte, S.A.', documento: 'A-80126544',
          email: 'gerencia@ugarte.example', telefono: '916 851 400',
          domicilio: 'Pol. Ind. Las Monjas, C/ Torneros 9, 28850 Torrejón de Ardoz'),
      Cliente(id: 'c5', nombre: 'C. P. Calle Alcalá 212', documento: 'H-81944210',
          email: 'administrador@fincasdelsur.example', telefono: '913 557 902',
          domicilio: 'C/ Alcalá 212, 28028 Madrid',
          notas: 'Administrador de fincas: Gestión Fincas del Sur.'),
    ];
    for (final c in clientes) {
      poner(T.clientes, c.toMap());
    }

    final expedientes = [
      Expediente(id: 'e1', referencia: '2026/031', clienteId: 'c1', materia: 'Civil',
          titulo: 'Reclamación de cantidad frente a Promociones Vega',
          estado: EstadoExpediente.tramite, autos: '412/2026', procedimiento: 'Juicio ordinario',
          organo: 'Juzgado de Primera Instancia n.º 7 de Madrid',
          contraparte: 'Promociones Vega Alta, S.L.', responsableId: marta, honorarios: 4800,
          apertura: dia(-96)),
      Expediente(id: 'e2', referencia: '2026/038', clienteId: 'c2', materia: 'Laboral',
          titulo: 'Despido disciplinario — Logística Henares',
          estado: EstadoExpediente.tramite, autos: '220/2026', procedimiento: 'Despido',
          organo: 'Juzgado de lo Social n.º 3 de Madrid',
          contraparte: 'Logística Henares, S.A.', responsableId: javier, honorarios: 1900,
          apertura: dia(-61)),
      Expediente(id: 'e3', referencia: '2026/041', clienteId: 'c3', materia: 'Familia',
          titulo: 'Modificación de medidas paternofiliales', autos: '1187/2026',
          procedimiento: 'Modificación de medidas',
          organo: 'Juzgado de Primera Instancia n.º 24 de Madrid (Familia)',
          contraparte: 'Rubén Castaño Ferrer', responsableId: marta, honorarios: 2400,
          apertura: dia(-40)),
      Expediente(id: 'e4', referencia: '2026/044', clienteId: 'c4',
          materia: 'Contencioso-administrativo',
          titulo: 'Recurso contra sanción de la Agencia Tributaria',
          procedimiento: 'Procedimiento abreviado', autos: '356/2026',
          organo: 'Juzgado de lo Contencioso-Administrativo n.º 12 de Madrid',
          contraparte: 'Agencia Estatal de Administración Tributaria', responsableId: javier,
          honorarios: 3500, apertura: dia(-22)),
      Expediente(id: 'e5', referencia: '2026/019', clienteId: 'c5', materia: 'Civil',
          titulo: 'Monitorio por cuotas impagadas (piso 4.º A)', procedimiento: 'Monitorio',
          autos: '88/2026', organo: 'Juzgado de Primera Instancia n.º 52 de Madrid',
          contraparte: 'Gonzalo Pardo Esteban', responsableId: javier,
          estado: EstadoExpediente.suspendido, honorarios: 650, apertura: dia(-170)),
      Expediente(id: 'e6', referencia: '2025/112', clienteId: 'c1', materia: 'Mercantil',
          titulo: 'Revisión de contrato de subcontratación', responsableId: marta,
          estado: EstadoExpediente.archivado, honorarios: 900, apertura: dia(-300)),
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

    plazo('e1', 'Contestación a la reconvención', laborable(-2), resp: marta);
    plazo('e1', 'Audiencia previa', laborable(9, 10, 30), tipo: TipoPlazo.vista, resp: marta,
        dia: false, lugar: 'C/ Capitán Haya 66, sala 4', cliente: true);
    plazo('e1', 'Aportar dictamen pericial', laborable(4), resp: marta);
    plazo('e2', 'Acto de conciliación y juicio', laborable(1, 9, 45), tipo: TipoPlazo.vista,
        resp: javier, dia: false, lugar: 'C/ Princesa 3, planta 2', cliente: true);
    plazo('e2', 'Preparar prueba testifical', laborable(0), tipo: TipoPlazo.tarea, resp: lucia);
    plazo('e3', 'Reunión con la clienta', laborable(3, 17), tipo: TipoPlazo.reunion, resp: marta,
        dia: false, lugar: 'Despacho');
    plazo('e3', 'Proposición de prueba', laborable(13), resp: marta);
    plazo('e4', 'Formalizar demanda', laborable(18), resp: javier);
    plazo('e4', 'Solicitar copia del expediente administrativo', laborable(-5),
        tipo: TipoPlazo.tarea, resp: lucia, hecho: true);
    plazo('e5', 'Revisar estado de la suspensión', laborable(25), tipo: TipoPlazo.tarea, resp: javier);
    plazo('e2', 'Recurso de suplicación (si procede)', laborable(31), resp: javier);

    var a = 0;
    void act(String exp, int d, String texto, String autor) => poner(T.actuaciones,
        Actuacion(id: 'a${a++}', expedienteId: exp, fecha: dia(d, 12), texto: texto, autorId: autor)
            .toMap());
    act('e1', -95, 'Apertura del expediente y hoja de encargo firmada.', marta);
    act('e1', -70, 'Presentada demanda de juicio ordinario.', marta);
    act('e1', -12, 'Recibida contestación con reconvención. Plazo de 20 días.', lucia);
    act('e2', -60, 'Papeleta de conciliación presentada en el SMAC.', javier);
    act('e2', -31, 'Conciliación sin avenencia. Se interpone demanda.', javier);
    act('e2', -3, 'Citación de testigos remitida al Juzgado.', lucia);
    act('e3', -39, 'Primera entrevista. Documentación recibida.', marta);
    act('e3', -8, 'Admitida a trámite la demanda.', marta);
    act('e4', -20, 'Recibida resolución sancionadora. Se estudia el recurso.', javier);
    act('e5', -30, 'Suspendido a petición de las partes por negociación.', javier);

    var h = 0;
    void horas(String exp, int d, int min, String concepto, String u) => poner(T.horas,
        RegistroHoras(id: 'h${h++}', expedienteId: exp, fecha: dia(d), minutos: min,
            concepto: concepto, usuarioId: u).toMap());
    horas('e1', -70, 240, 'Redacción de la demanda', marta);
    horas('e1', -10, 90, 'Estudio de la reconvención', marta);
    horas('e2', -32, 120, 'Asistencia a conciliación', javier);
    horas('e2', -2, 60, 'Preparación de interrogatorio', javier);
    horas('e3', -8, 75, 'Reunión y revisión de convenio', marta);
    horas('e4', -18, 150, 'Análisis de la resolución', javier);

    for (final (i, p) in plantillasBase.indexed) {
      poner(T.plantillas, {
        'id': 't$i',
        ...p,
        'actualizada': dia(-30 + i).toUtc().toIso8601String(),
      });
    }
  }
}
