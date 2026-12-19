import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Abre el selector de archivos del navegador. Devuelve null si se cancela.
Future<({String nombre, Uint8List bytes})?> elegirArchivo({String aceptar = ''}) {
  final hecho = Completer<({String nombre, Uint8List bytes})?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = aceptar
    ..style.display = 'none';
  web.document.body?.append(input);

  void terminar(({String nombre, Uint8List bytes})? r) {
    if (!hecho.isCompleted) hecho.complete(r);
    input.remove();
  }

  input.onchange = ((web.Event _) {
    final f = input.files?.item(0);
    if (f == null) return terminar(null);
    f.arrayBuffer().toDart.then(
          (buf) => terminar((nombre: f.name, bytes: buf.toDart.asUint8List())),
          onError: (Object _) => terminar(null),
        );
  }).toJS;
  input.oncancel = ((web.Event _) => terminar(null)).toJS;
  input.click();
  return hecho.future;
}
