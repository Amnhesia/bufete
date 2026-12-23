import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../core/archivos.dart';
import '../core/cej.dart';
import '../core/consulta.dart';
import 'caso_publico.dart';
import 'modelos.dart';

class ErrorDatos implements Exception {
  const ErrorDatos(this.mensaje);
  final String mensaje;

  @override
  String toString() => mensaje;
}

/// Tablas, tal como se llaman en la base de datos.
abstract final class T {
  static const perfiles = 'perfiles';
  static const clientes = 'clientes';
  static const expedientes = 'expedientes';
  static const plazos = 'plazos';
  static const actuaciones = 'actuaciones';
  static const plantillas = 'plantillas';
  static const escritos = 'escritos';
  static const horas = 'horas';
  static const notificaciones = 'notificaciones';
  static const membretes = 'membretes';
  static const archivos = 'archivos';
  static const enlaces = 'enlaces_cliente';
}

/// Acceso a datos común a Supabase y al modo demostración. Las
/// implementaciones solo tienen que resolver las operaciones básicas por tabla.
abstract class Repositorio {
  ValueListenable<Usuario?> get sesion;
  Usuario? get usuario => sesion.value;

  Future<void> iniciarSesion(String email, String clave);
  Future<void> cerrarSesion();
  Future<void> recuperarClave(String email);

  @protected
  Future<List<Map<String, dynamic>>> leer(String tabla, {String? filtro, Object? valor});
  @protected
  Future<Map<String, dynamic>> escribir(String tabla, Map<String, dynamic> fila);
  @protected
  Future<void> borrar(String tabla, String id);

  Future<void> invitarUsuario({required String nombre, required String email, required Rol rol});

  /// Envía un correo y lo deja registrado en el historial de notificaciones.
  Future<void> enviarCorreo({
    required String destinatario,
    required String asunto,
    required String cuerpo,
    String? expedienteId,
  });

  Future<Ajustes> ajustes();
  Future<void> guardarAjustes(Ajustes ajustes);

  /// Nombres por DNI y razón social y domicilio fiscal por RUC.
  Future<Identidad> consultarDocumento(TipoDocumento tipo, String numero);

  /// Guarda el Word en blanco que hace de hoja membretada.
  Future<Membrete> subirMembrete({required String nombre, String? descripcion, required Uint8List docx});
  Future<Uint8List> descargarMembrete(Membrete m);
  Future<void> eliminarMembrete(Membrete m);

  String nuevoId();

  /// Guarda, lee y borra el contenido de los archivos de expediente.
  @protected
  Future<void> guardarBytes(String ruta, Uint8List bytes, String tipo);
  @protected
  Future<Uint8List> leerBytes(String ruta);
  @protected
  Future<void> borrarBytes(List<String> rutas);

  /// Datos de solo lectura para el enlace del cliente. Lanza [ErrorDatos] si
  /// el enlace no existe, se anuló o venció.
  Future<CasoPublico> consultarCaso(String token);

  /// Contenido de un documento compartido, desde el enlace del cliente.
  Future<Uint8List> descargarDocumentoCaso(String token, String archivoId);

  Future<List<R>> _lista<R>(String tabla, R Function(Map<String, dynamic>) de,
          {String? filtro, Object? valor}) async =>
      (await leer(tabla, filtro: filtro, valor: valor)).map(de).toList();

  Future<List<Usuario>> usuarios() async =>
      (await _lista(T.perfiles, Usuario.fromMap))..sort((a, b) => a.nombre.compareTo(b.nombre));
  Future<void> guardarUsuario(Usuario u) => escribir(T.perfiles, u.toMap());

  Future<List<Cliente>> clientes() async =>
      (await _lista(T.clientes, Cliente.fromMap))..sort((a, b) => a.nombre.compareTo(b.nombre));
  Future<Cliente> guardarCliente(Cliente c) async =>
      Cliente.fromMap(await escribir(T.clientes, c.toMap()));
  Future<void> eliminarCliente(String id) => borrar(T.clientes, id);

  Future<List<Expediente>> expedientes() async =>
      (await _lista(T.expedientes, Expediente.fromMap))
        ..sort((a, b) => b.referencia.compareTo(a.referencia));
  Future<Expediente> guardarExpediente(Expediente e) async =>
      Expediente.fromMap(await escribir(T.expedientes, e.toMap()));
  /// Borra el expediente y, después, el contenido de sus archivos.
  Future<void> eliminarExpediente(String id) async {
    final rutas = [for (final a in await archivos(expedienteId: id)) a.ruta];
    await borrar(T.expedientes, id);
    if (rutas.isNotEmpty) {
      try {
        await borrarBytes(rutas);
      } catch (e) {
        // El expediente ya no existe; un archivo huérfano no debe impedirlo.
        debugPrint('No se pudieron borrar archivos del expediente $id: $e');
      }
    }
  }

  Future<List<Plazo>> plazos() async =>
      (await _lista(T.plazos, Plazo.fromMap))..sort((a, b) => a.fecha.compareTo(b.fecha));
  Future<void> guardarPlazo(Plazo p) => escribir(T.plazos, p.toMap());
  Future<void> eliminarPlazo(String id) => borrar(T.plazos, id);

  Future<List<Actuacion>> actuaciones(String expedienteId) async =>
      (await _lista(T.actuaciones, Actuacion.fromMap, filtro: 'expediente_id', valor: expedienteId))
        ..sort((a, b) => b.fecha.compareTo(a.fecha));
  Future<List<Actuacion>> actuacionesRecientes() async =>
      (await _lista(T.actuaciones, Actuacion.fromMap))..sort((a, b) => b.fecha.compareTo(a.fecha));
  Future<void> guardarActuacion(Actuacion a) => escribir(T.actuaciones, a.toMap());
  Future<void> eliminarActuacion(String id) => borrar(T.actuaciones, id);

  /// Anota una revisión del CEJ: añade al historial los movimientos que aún
  /// no estaban y guarda la fecha y el estado. Un expediente recién abierto
  /// pasa a «En trámite». Devuelve los movimientos nuevos, del más reciente al
  /// más antiguo. [conArchivo] son las claves de los que tienen un archivo para
  /// descargar en el CEJ; nulo si no se sabe.
  Future<List<MovimientoCej>> registrarRevisionCej(
    Expediente e, {
    List<MovimientoCej> movimientos = const [],
    Set<String>? conArchivo,
    String? estado,
    String? especialista,
    String? organo,
    String? parte,
    String? autorId,
  }) async {
    final registrados = {for (final a in await actuaciones(e.id)) ?a.clave};
    final nuevos = <MovimientoCej>[];
    // Del más antiguo al más reciente, para que el historial quede en orden.
    for (final m in movimientos.reversed) {
      if (m.registradoEn(registrados)) continue;
      registrados.add(m.clave);
      await escribir(
        T.actuaciones,
        Actuacion(
          id: nuevoId(),
          expedienteId: e.id,
          fecha: m.fecha,
          texto: m.texto,
          autorId: autorId,
          origen: 'cej',
          clave: m.clave,
          documento: switch (conArchivo?.contains(m.clave)) {
            null => null,
            true => ArchivoEnCej.pendiente,
            false => ArchivoEnCej.ninguno,
          },
        ).toMap(),
      );
      nuevos.add(m);
    }
    // Sobre la versión guardada, no sobre la que tenía la pantalla.
    final filas = await leer(T.expedientes, filtro: 'id', valor: e.id);
    if (filas.isEmpty) throw const ErrorDatos('El expediente ya no existe.');
    final guardado = Expediente.fromMap(filas.first);
    await guardarExpediente(guardado.copyWith(
      estado: guardado.estado == EstadoExpediente.abierto && estado != null && !archivadoEnCej(estado)
          ? EstadoExpediente.tramite
          : null,
      cejRevisado: DateTime.now(),
      cejEstado: estado,
      cejParte: parte,
      especialista: especialista,
      organo: organo,
    ));
    return nuevos.reversed.toList();
  }

  /// De los movimientos leídos, los que tienen archivo en el CEJ
  /// ([conArchivo], por su clave) y les falta en su actuado: primero los que
  /// nunca se pidieron y al final los que fallaron. Un archivo que ya estaba
  /// suelto en el expediente se engancha a su actuado sin volver a traerlo. En
  /// los demás actuados se anota que el CEJ no tiene archivo.
  Future<List<(Actuacion, MovimientoCej)>> archivosPorTraer(
      String expedienteId, List<MovimientoCej> leidos, Set<String> conArchivo) async {
    final ofrecidos = [for (final m in leidos) if (conArchivo.contains(m.clave)) m];
    final porClave = {for (final a in await actuaciones(expedienteId)) ?a.clave: a};
    final guardados = await archivos(expedienteId: expedienteId);
    final yaTienen = {for (final x in guardados) ?x.actuacionId};
    final sueltos = [for (final x in guardados) if (x.actuacionId == null) x];
    final nuevos = <(Actuacion, MovimientoCej)>[], fallidos = <(Actuacion, MovimientoCej)>[];
    final sinAnotar = <Actuacion>[];
    Actuacion? actoDe(MovimientoCej m) => m.claves.map((c) => porClave[c]).nonNulls.firstOrNull;
    for (final m in ofrecidos) {
      final a = actoDe(m);
      if (a == null || a.documento == ArchivoEnCej.traido) continue;
      if (!yaTienen.contains(a.id)) {
        final suelto = _sueltoDe(m, sueltos, ofrecidos);
        if (suelto == null) {
          if (a.documento == null || a.documento == ArchivoEnCej.ninguno) sinAnotar.add(a.copyWith(documento: ArchivoEnCej.pendiente));
          (a.documento == ArchivoEnCej.fallido ? fallidos : nuevos).add((a, m));
          continue;
        }
        sueltos.remove(suelto);
        await guardarArchivo(suelto.copyWith(actuacionId: a.id));
      }
      await marcarArchivoCej(a.id, ArchivoEnCej.traido);
    }
    final conOferta = {for (final m in ofrecidos) ?actoDe(m)?.id};
    for (final m in leidos) {
      final a = actoDe(m);
      if (a == null || conOferta.contains(a.id)) continue;
      if (a.documento == ArchivoEnCej.ninguno || a.documento == ArchivoEnCej.traido) continue;
      sinAnotar.add(a.copyWith(documento: ArchivoEnCej.ninguno));
    }
    // La primera vez pueden ser cientos: por tandas, para no esperar uno a uno.
    for (var i = 0; i < sinAnotar.length; i += 8) {
      await Future.wait(sinAnotar.skip(i).take(8).map(guardarActuacion));
    }
    return [...nuevos, ...fallidos];
  }

  /// El archivo suelto que se trajo de [m]: mismo nombre y misma sumilla. Si
  /// el estudio cambió la nota, basta el nombre cuando no hay otro igual.
  static Archivo? _sueltoDe(MovimientoCej m, List<Archivo> sueltos, List<MovimientoCej> ofrecidos) {
    final nombres = nombresDocumentoCej(m);
    final iguales = [
      for (final a in sueltos)
        if (nombres.any((n) => nombreLimpio('$n.${extensionDe(a.nombre)}') == a.nombre)) a,
    ];
    final exacto = iguales.where((a) => a.notas == m.sumilla).firstOrNull;
    if (exacto != null || iguales.length != 1) return exacto;
    final rivales = ofrecidos.where((o) => nombresDocumentoCej(o).any(nombres.contains)).length;
    return rivales == 1 ? iguales.single : null;
  }

  /// Anota cómo va el archivo del CEJ de un actuado. Sobre la versión guardada:
  /// mientras llegan los archivos alguien pudo cambiarlo o borrarlo.
  Future<void> marcarArchivoCej(String actuacionId, ArchivoEnCej estado) async {
    final filas = await leer(T.actuaciones, filtro: 'id', valor: actuacionId);
    if (filas.isEmpty) return;
    final a = Actuacion.fromMap(filas.first);
    if (a.documento != estado) await guardarActuacion(a.copyWith(documento: estado));
  }

  Future<List<Plantilla>> plantillas() async =>
      (await _lista(T.plantillas, Plantilla.fromMap))..sort((a, b) => a.nombre.compareTo(b.nombre));
  Future<Plantilla> guardarPlantilla(Plantilla p) async =>
      Plantilla.fromMap(await escribir(T.plantillas, p.toMap()));
  Future<void> eliminarPlantilla(String id) => borrar(T.plantillas, id);

  Future<List<Escrito>> escritos({String? expedienteId}) async =>
      (await _lista(T.escritos, Escrito.fromMap,
          filtro: expedienteId == null ? null : 'expediente_id', valor: expedienteId))
        ..sort((a, b) => b.creado.compareTo(a.creado));
  Future<Escrito> guardarEscrito(Escrito e) async =>
      Escrito.fromMap(await escribir(T.escritos, e.toMap()));
  Future<void> eliminarEscrito(String id) => borrar(T.escritos, id);

  Future<List<RegistroHoras>> horas({String? expedienteId}) async =>
      (await _lista(T.horas, RegistroHoras.fromMap,
          filtro: expedienteId == null ? null : 'expediente_id', valor: expedienteId))
        ..sort((a, b) => b.fecha.compareTo(a.fecha));
  Future<void> guardarHoras(RegistroHoras h) => escribir(T.horas, h.toMap());
  Future<void> eliminarHoras(String id) => borrar(T.horas, id);

  Future<List<Membrete>> membretes() async =>
      (await _lista(T.membretes, Membrete.fromMap))..sort((a, b) => a.nombre.compareTo(b.nombre));

  Future<List<Archivo>> archivos({String? expedienteId}) async =>
      (await _lista(T.archivos, Archivo.fromMap,
          filtro: expedienteId == null ? null : 'expediente_id', valor: expedienteId))
        ..sort((a, b) => (b.fecha ?? b.creado).compareTo(a.fecha ?? a.creado));

  /// Sube un archivo al expediente. Si falla el registro, borra lo subido.
  Future<Archivo> subirArchivo({
    required String expedienteId,
    required String nombre,
    required Uint8List bytes,
    CategoriaArchivo? categoria,
    DateTime? fecha,
    String? notas,
    String? actuacionId,
  }) async {
    final limpio = nombreLimpio(nombre);
    final motivo = validarArchivo(limpio, bytes.length);
    if (motivo != null) throw ErrorDatos(motivo);
    final id = nuevoId();
    final ext = extensionDe(limpio);
    final tipo = tipoMime(limpio)!;
    final ruta = '$expedienteId/$id.$ext';
    await guardarBytes(ruta, bytes, tipo);
    try {
      return Archivo.fromMap(await escribir(T.archivos, Archivo(
        id: id,
        expedienteId: expedienteId,
        nombre: limpio,
        tipo: tipo,
        tamano: bytes.length,
        ruta: ruta,
        creado: DateTime.now(),
        categoria: categoria ?? CategoriaArchivo.segun(limpio),
        fecha: fecha,
        notas: notas,
        subidoPor: usuario?.id,
        actuacionId: actuacionId,
      ).toMap()));
    } catch (_) {
      await borrarBytes([ruta]).catchError((Object _) {});
      rethrow;
    }
  }

  Future<Archivo> guardarArchivo(Archivo a) async => Archivo.fromMap(await escribir(T.archivos, a.toMap()));

  Future<Uint8List> descargarArchivo(Archivo a) => leerBytes(a.ruta);

  /// Primero el registro (es lo que controla los permisos), luego el contenido.
  Future<void> eliminarArchivo(Archivo a) async {
    await borrar(T.archivos, a.id);
    try {
      await borrarBytes([a.ruta]);
    } catch (e) {
      debugPrint('No se pudo borrar ${a.ruta}: $e');
    }
  }

  Future<List<EnlaceCliente>> enlaces(String expedienteId) async =>
      (await _lista(T.enlaces, EnlaceCliente.fromMap, filtro: 'expediente_id', valor: expedienteId))
        ..sort((a, b) => b.creado.compareTo(a.creado));

  /// Crea un enlace nuevo y anula los anteriores: solo hay uno en vigor.
  Future<EnlaceCliente> crearEnlace(String expedienteId, {DateTime? expira}) async {
    for (final e in await enlaces(expedienteId)) {
      if (!e.revocado) await revocarEnlace(e);
    }
    return EnlaceCliente.fromMap(await escribir(T.enlaces, EnlaceCliente(
      id: nuevoId(),
      expedienteId: expedienteId,
      token: nuevoToken(),
      creado: DateTime.now(),
      creadoPor: usuario?.id,
      expira: expira,
    ).toMap()));
  }

  Future<void> revocarEnlace(EnlaceCliente e) => escribir(T.enlaces, {...e.toMap(), 'revocado': true});

  /// 24 bytes aleatorios en base64url: 32 caracteres, imposibles de adivinar.
  static String nuevoToken() {
    final r = Random.secure();
    return base64UrlEncode([for (var i = 0; i < 24; i++) r.nextInt(256)]);
  }

  Future<List<Notificacion>> notificaciones({String? expedienteId}) async =>
      (await _lista(T.notificaciones, Notificacion.fromMap,
          filtro: expedienteId == null ? null : 'expediente_id', valor: expedienteId))
        ..sort((a, b) => b.enviada.compareTo(a.enviada));
}
