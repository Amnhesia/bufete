import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Descarga un fichero generado en el navegador.
void descargar(String nombre, Uint8List bytes, String tipo) {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: tipo));
  final url = web.URL.createObjectURL(blob);
  web.HTMLAnchorElement()
    ..href = url
    ..download = nombre
    ..click();
  web.URL.revokeObjectURL(url);
}

void descargarTexto(String nombre, String texto, String tipo) =>
    descargar(nombre, utf8.encode(texto), '$tipo;charset=utf-8');
