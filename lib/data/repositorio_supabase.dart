import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import 'modelos.dart';
import 'repositorio.dart';

class RepositorioSupabase extends Repositorio {
  RepositorioSupabase(this._db) {
    _sub = _db.auth.onAuthStateChange.listen((e) => _cargarPerfil(e.session?.user));
    _cargarPerfil(_db.auth.currentUser);
  }

  final SupabaseClient _db;
  final _sesion = ValueNotifier<Usuario?>(null);
  late final StreamSubscription<AuthState> _sub;
  static const _uuid = Uuid();

  @override
  ValueListenable<Usuario?> get sesion => _sesion;

  Future<void> _cargarPerfil(User? user) async {
    if (user == null) {
      _sesion.value = null;
      return;
    }
    if (_sesion.value?.id == user.id) return;
    final fila = await _db.from(T.perfiles).select().eq('id', user.id).maybeSingle();
    final perfil = fila == null ? null : Usuario.fromMap(fila);
    if (perfil == null || !perfil.activo) {
      await _db.auth.signOut();
      _sesion.value = null;
      return;
    }
    _sesion.value = perfil;
  }

  @override
  Future<void> iniciarSesion(String email, String clave) async {
    try {
      final r = await _db.auth.signInWithPassword(email: email, password: clave);
      await _cargarPerfil(r.user);
      if (_sesion.value == null) {
        throw const ErrorDatos('Tu cuenta está desactivada. Habla con el administrador.');
      }
    } on AuthException catch (e) {
      throw ErrorDatos(e.code == 'invalid_credentials'
          ? 'Correo o contraseña incorrectos.'
          : e.message);
    }
  }

  @override
  Future<void> cerrarSesion() => _db.auth.signOut();

  @override
  Future<void> recuperarClave(String email) => _db.auth.resetPasswordForEmail(email);

  @override
  Future<List<Map<String, dynamic>>> leer(String tabla, {String? filtro, Object? valor}) async {
    final q = _db.from(tabla).select();
    return filtro == null ? await q : await q.eq(filtro, valor!);
  }

  @override
  Future<Map<String, dynamic>> escribir(String tabla, Map<String, dynamic> fila) async {
    try {
      // Los perfiles los crea el disparador de alta; aquí solo se editan.
      if (tabla == T.perfiles) {
        return await _db.from(tabla).update(fila).eq('id', fila['id'] as Object).select().single();
      }
      return await _db.from(tabla).upsert(fila).select().single();
    } on PostgrestException catch (e) {
      throw ErrorDatos(_traducir(e));
    }
  }

  @override
  Future<void> borrar(String tabla, String id) async {
    try {
      await _db.from(tabla).delete().eq('id', id);
    } on PostgrestException catch (e) {
      throw ErrorDatos(_traducir(e));
    }
  }

  String _traducir(PostgrestException e) => switch (e.code) {
        '23505' => 'Ya existe un registro con esos datos.',
        '23503' => 'No se puede borrar: hay otros registros que dependen de este.',
        '42501' => 'No tienes permiso para esta operación.',
        _ => e.message,
      };

  Future<void> _funcion(String nombre, Map<String, dynamic> cuerpo) async {
    try {
      await _db.functions.invoke(nombre, body: cuerpo);
    } on FunctionException catch (e) {
      final detalle = e.details;
      throw ErrorDatos(detalle is Map && detalle['error'] != null
          ? '${detalle['error']}'
          : 'El servidor no ha podido completar la operación.');
    }
  }

  @override
  Future<void> invitarUsuario({required String nombre, required String email, required Rol rol}) =>
      _funcion('invitar-usuario', {'nombre': nombre, 'email': email, 'rol': rol.name});

  @override
  Future<void> enviarCorreo({
    required String destinatario,
    required String asunto,
    required String cuerpo,
    String? expedienteId,
  }) =>
      _funcion('notificar', {
        'destinatario': destinatario,
        'asunto': asunto,
        'cuerpo': cuerpo,
        'expediente_id': expedienteId,
      });

  @override
  Future<Ajustes> ajustes() async {
    final fila = await _db.from('ajustes').select().eq('id', 1).maybeSingle();
    return fila == null ? const Ajustes() : Ajustes.fromMap(fila);
  }

  @override
  Future<void> guardarAjustes(Ajustes a) async {
    await _db.from('ajustes').upsert({'id': 1, ...a.toMap()});
  }

  @override
  String nuevoId() => _uuid.v4();

  void dispose() {
    _sub.cancel();
    _sesion.dispose();
  }
}
