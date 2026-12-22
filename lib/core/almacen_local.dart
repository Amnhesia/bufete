/// Almacén de archivos del modo demostración. En el navegador usa IndexedDB
/// (el almacenamiento local de texto no admite más de unos pocos MB); en las
/// pruebas, memoria.
library;

export 'almacen/memoria.dart' if (dart.library.js_interop) 'almacen/navegador.dart';
