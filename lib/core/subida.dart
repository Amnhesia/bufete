import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

typedef ArchivoElegido = ({String nombre, Uint8List bytes});

/// Abre el selector de archivos del navegador. Devuelve null si se cancela.
Future<ArchivoElegido?> elegirArchivo({String aceptar = ''}) async =>
    (await elegirArchivos(aceptar: aceptar, varios: false))?.firstOrNull;

/// Como [elegirArchivo], pero permite marcar varios a la vez.
Future<List<ArchivoElegido>?> elegirArchivos({String aceptar = '', bool varios = true}) {
  final hecho = Completer<List<ArchivoElegido>?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = aceptar
    ..multiple = varios
    ..style.display = 'none';
  web.document.body?.append(input);

  void terminar(List<ArchivoElegido>? r) {
    if (!hecho.isCompleted) hecho.complete(r);
    input.remove();
  }

  input.onchange = ((web.Event _) async {
    final lista = input.files;
    if (lista == null || lista.length == 0) return terminar(null);
    final elegidos = <ArchivoElegido>[];
    try {
      for (var i = 0; i < lista.length; i++) {
        final f = lista.item(i)!;
        final buf = await f.arrayBuffer().toDart;
        elegidos.add((nombre: f.name, bytes: buf.toDart.asUint8List()));
      }
      terminar(elegidos);
    } catch (_) {
      terminar(null);
    }
  }).toJS;
  input.oncancel = ((web.Event _) => terminar(null)).toJS;
  input.click();
  return hecho.future;
}
