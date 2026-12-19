import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Descarga un fichero generado en el navegador.
void descargar(String nombre, Uint8List bytes, String tipo) {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: tipo));
  final url = web.URL.createObjectURL(blob);
  final enlace = web.HTMLAnchorElement()
    ..href = url
    ..download = nombre
    ..style.display = 'none';
  web.document.body!.append(enlace);
  enlace.click();
  enlace.remove();
  // Si se revoca en el acto, algunos navegadores pierden el nombre del archivo.
  Future<void>.delayed(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
}

void descargarTexto(String nombre, String texto, String tipo) =>
    descargar(nombre, utf8.encode(texto), '$tipo;charset=utf-8');
