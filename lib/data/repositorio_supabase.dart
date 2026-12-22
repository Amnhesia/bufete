import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../core/consulta.dart';
import 'caso_publico.dart';
import 'modelos.dart';
import 'repositorio.dart';

class RepositorioSupabase extends Repositorio {
  RepositorioSupabase(this._db, this._prefs) {
    _sub = _db.auth.onAuthStateChange.listen((e) => _cargarPerfil(e.session?.user));
    _cargarPerfil(_db.auth.currentUser);
  }

  final SupabaseClient _db;
  final SharedPreferences _prefs;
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

  Future<dynamic> _funcion(String nombre, Map<String, dynamic> cuerpo) async {
    try {
      return (await _db.functions.invoke(nombre, body: cuerpo)).data;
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

  /// Si en este navegador hay una conexión propia, se usa; si no, la función
  /// del servidor, que guarda el token como secreto.
  @override
  Future<Identidad> consultarDocumento(TipoDocumento tipo, String numero) async {
    final local = ConfigConsulta.leer(_prefs);
    if (local.configurada) return local.consultar(tipo, numero);
    try {
      final r = await _funcion('consulta-documento', {'tipo': tipo.name, 'numero': numero});
      return interpretarRespuesta(tipo, numero, r);
    } on ErrorDatos catch (e) {
      throw ErrorConsulta(e.mensaje);
    }
  }

  static const _cubo = 'membretes';

  @override
  Future<Membrete> subirMembrete({required String nombre, String? descripcion, required Uint8List docx}) async {
    final id = nuevoId();
    final ruta = '$id.docx';
    try {
      await _db.storage.from(_cubo).uploadBinary(ruta, docx,
          fileOptions: const FileOptions(
              contentType: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'));
    } on StorageException catch (e) {
      throw ErrorDatos(e.message);
    }
    return Membrete.fromMap(await escribir(T.membretes, {
      'id': id,
      'nombre': nombre,
      'descripcion': descripcion,
      'archivo': ruta,
    }));
  }

  @override
  Future<Uint8List> descargarMembrete(Membrete m) => _db.storage.from(_cubo).download(m.archivo);

  @override
  Future<void> eliminarMembrete(Membrete m) async {
    await borrar(T.membretes, m.id);
    await _db.storage.from(_cubo).remove([m.archivo]);
  }

  static const _cuboArchivos = 'expedientes';

  @override
  Future<void> guardarBytes(String ruta, Uint8List bytes, String tipo) async {
    try {
      await _db.storage.from(_cuboArchivos).uploadBinary(ruta, bytes, fileOptions: FileOptions(contentType: tipo));
    } on StorageException catch (e) {
      throw ErrorDatos(e.statusCode == '413' ? 'El archivo supera el tamaño permitido.' : e.message);
    }
  }

  @override
  Future<Uint8List> leerBytes(String ruta) async {
    try {
      return await _db.storage.from(_cuboArchivos).download(ruta);
    } on StorageException catch (e) {
      throw ErrorDatos(e.statusCode == '404' ? 'El archivo ya no está en el servidor.' : e.message);
    }
  }

  @override
  Future<void> borrarBytes(List<String> rutas) async {
    await _db.storage.from(_cuboArchivos).remove(rutas);
  }

  /// La función `caso` es pública: valida el token con la clave de servicio y
  /// devuelve solo lo que el cliente puede ver.
  @override
  Future<CasoPublico> consultarCaso(String token) async {
    final r = await _funcion('caso', {'token': token});
    if (r is! Map) throw const ErrorDatos('Respuesta inesperada del servidor.');
    return CasoPublico.fromJson(r.cast<String, dynamic>());
  }

  @override
  Future<Uint8List> descargarDocumentoCaso(String token, String archivoId) async {
    final r = await _funcion('caso', {'token': token, 'archivo': archivoId});
    final url = r is Map ? r['url'] as String? : null;
    if (url == null) throw const ErrorDatos('El documento ya no está disponible.');
    final res = await http.get(Uri.parse(url));
    if (res.statusCode != 200) throw const ErrorDatos('No se pudo descargar el documento.');
    return res.bodyBytes;
  }

  @override
  String nuevoId() => _uuid.v4();

  void dispose() {
    _sub.cancel();
    _sesion.dispose();
  }
}
