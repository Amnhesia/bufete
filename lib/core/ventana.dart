/// La ventana en la que corre la aplicación. En una pestaña el navegador se
/// reserva algunas teclas (Ctrl+N, Ctrl+T); instalada como aplicación, no.
library;

export 'ventana/memoria.dart' if (dart.library.js_interop) 'ventana/navegador.dart';
