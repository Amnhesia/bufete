import 'package:flutter/foundation.dart';

import '../core/consulta.dart';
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
  Future<void> eliminarExpediente(String id) => borrar(T.expedientes, id);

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

  Future<List<Notificacion>> notificaciones({String? expedienteId}) async =>
      (await _lista(T.notificaciones, Notificacion.fromMap,
          filtro: expedienteId == null ? null : 'expediente_id', valor: expedienteId))
        ..sort((a, b) => b.enviada.compareTo(a.enviada));
}
