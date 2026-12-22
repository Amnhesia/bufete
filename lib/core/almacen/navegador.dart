import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

class AlmacenLocal {
  static const _base = 'bufete-demo';
  static const _tabla = 'archivos';

  Future<web.IDBDatabase>? _abierta;

  Future<web.IDBDatabase> _abrir() => _abierta ??= () {
        final hecho = Completer<web.IDBDatabase>();
        final peticion = web.window.indexedDB.open(_base, 1);
        peticion.onupgradeneeded = ((web.Event _) {
          final db = peticion.result as web.IDBDatabase;
          if (!db.objectStoreNames.contains(_tabla)) db.createObjectStore(_tabla);
        }).toJS;
        peticion.onsuccess = ((web.Event _) => hecho.complete(peticion.result as web.IDBDatabase)).toJS;
        peticion.onerror = ((web.Event _) => hecho.completeError(
            StateError('El navegador no permite guardar archivos (${peticion.error?.message})'))).toJS;
        return hecho.future;
      }();

  /// Ejecuta una operación y espera a que la transacción termine.
  Future<JSAny?> _operar(String modo, web.IDBRequest Function(web.IDBObjectStore t) op) async {
    final db = await _abrir();
    final tx = db.transaction(_tabla.toJS, modo);
    final peticion = op(tx.objectStore(_tabla));
    final hecho = Completer<JSAny?>();
    tx.oncomplete = ((web.Event _) => hecho.complete(peticion.result)).toJS;
    tx.onerror = ((web.Event _) =>
        hecho.completeError(StateError('No se pudo acceder al archivo (${tx.error?.message})'))).toJS;
    tx.onabort = ((web.Event _) => hecho.isCompleted
        ? null
        : hecho.completeError(StateError('Operación cancelada: puede que no quede espacio en el navegador'))).toJS;
    return hecho.future;
  }

  Future<void> guardar(String clave, Uint8List bytes) =>
      _operar('readwrite', (t) => t.put(bytes.toJS, clave.toJS));

  Future<Uint8List?> leer(String clave) async {
    final r = await _operar('readonly', (t) => t.get(clave.toJS));
    if (r == null || r.isUndefinedOrNull) return null;
    return (r as JSUint8Array).toDart;
  }

  Future<void> borrar(String clave) => _operar('readwrite', (t) => t.delete(clave.toJS));

  Future<void> vaciar() => _operar('readwrite', (t) => t.clear());
}
