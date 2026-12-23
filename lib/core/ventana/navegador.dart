import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Invitación a instalar que guarda la página (`index.html`): Chrome la da una
/// sola vez, antes de que arranque la aplicación.
@JS('bufeteInstalar')
external _Invitacion? _invitacion;

extension type _Invitacion._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> prompt();
  external JSPromise<_Eleccion> get userChoice;
}

extension type _Eleccion._(JSObject _) implements JSObject {
  external String get outcome;
}

bool get enVentanaPropia =>
    web.window.matchMedia('(display-mode: standalone)').matches ||
    web.window.matchMedia('(display-mode: window-controls-overlay)').matches;

bool get sePuedeInstalar => _invitacion != null;

/// Abre la pregunta del navegador. Falso si no se instaló.
Future<bool> instalarAplicacion() async {
  final i = _invitacion;
  if (i == null) return false;
  _invitacion = null;
  await i.prompt().toDart;
  return (await i.userChoice.toDart).outcome == 'accepted';
}
