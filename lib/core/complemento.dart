/// El complemento de Chrome y Edge que abre el CEJ en una miniventana y trae
/// el detalle del expediente. Sus archivos van dentro de la aplicación y el
/// ZIP se arma al descargarlo, con la dirección en la que está publicada.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Versión incluida. La misma que `version` en el manifiesto.
const versionComplemento = '1.6.0';

/// La más antigua con la que todo funciona: con una anterior se pide actualizar.
const versionMinima = '1.5.0';

/// La primera que abre el CEJ en blanco para agregar un expediente.
const versionAgregar = '1.6.0';

const carpetaComplemento = 'assets/complemento';
const archivosComplemento = [
  'manifest.json',
  'fondo.js',
  'puente.js',
  'cej.js',
  'icono-16.png',
  'icono-48.png',
  'icono-128.png',
];

/// Páginas en las que actúa: `https://estudio.pe/app/` → `https://estudio.pe/app/*`.
String patronAplicacion(Uri base) {
  final carpeta = base.path.endsWith('/') ? base.path : base.path.substring(0, base.path.lastIndexOf('/') + 1);
  return '${base.origin}${carpeta.isEmpty ? '/' : carpeta}*';
}

/// ZIP con una carpeta lista para cargar en el navegador.
Future<Uint8List> armarComplemento(Uri base, Future<Uint8List> Function(String ruta) leer) async {
  final zip = Archive();
  for (final nombre in archivosComplemento) {
    var bytes = await leer('$carpetaComplemento/$nombre');
    if (nombre == 'manifest.json') {
      bytes = utf8.encode(utf8.decode(bytes).replaceAll('__APLICACION__', patronAplicacion(base)));
    }
    zip.addFile(ArchiveFile('bufete-cej/$nombre', bytes.length, bytes));
  }
  return Uint8List.fromList(ZipEncoder().encode(zip));
}

/// Si a la versión [instalada] le falta algo que la aplicación necesita; o algo
/// que hace falta para lo que se va a hacer, si trae [minima].
bool complementoAnticuado(String instalada, [String minima = versionMinima]) => _anterior(instalada, minima);

/// Si el complemento instalado puede abrir la página de extensiones.
bool abreExtensiones(String? instalada) => instalada != null && !_anterior(instalada, '1.2.1');

/// Si la versión [una] es anterior a [otra].
bool _anterior(String una, String otra) {
  List<int> numeros(String v) => [for (final p in v.split('.')) int.tryParse(p) ?? 0];
  final a = numeros(una), b = numeros(otra);
  for (var i = 0; i < b.length; i++) {
    final x = i < a.length ? a[i] : 0;
    if (x != b[i]) return x < b[i];
  }
  return false;
}
