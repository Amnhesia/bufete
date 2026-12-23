import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'actualizador_cej.dart';

const _canal = 'bufete-cej';

/// Habla con el complemento del navegador, que deja en la página el guion
/// `puente.js`. Solo se atienden mensajes de esta misma página.
class PuenteCej implements CanalCej {
  PuenteCej._() {
    web.window.addEventListener(
      'message',
      ((web.MessageEvent e) {
        if (e.origin != web.window.location.origin) return;
        final m = e.data.dartify();
        if (m is! Map || m['canal'] != _canal || m['de'] != 'complemento') return;
        _mensajes.add(m.cast<Object?, Object?>());
      }).toJS,
    );
  }

  static final instancia = PuenteCej._();

  final _mensajes = StreamController<Map<Object?, Object?>>.broadcast();

  @override
  Stream<Map<Object?, Object?>> get mensajes => _mensajes.stream;

  /// Carpeta en la que está publicada la aplicación (`/bufete/`).
  static String get carpetaBase => Uri.parse(web.document.baseURI).path;

  /// Versión instalada, o null si el navegador no tiene el complemento.
  String? get version {
    final v = web.document.documentElement?.getAttribute('data-bufete-cej');
    return v == null || v.isEmpty ? null : v;
  }

  @override
  void enviar(Map<String, Object?> mensaje) =>
      web.window.postMessage({...mensaje, 'canal': _canal, 'de': 'app'}.jsify(), web.window.location.origin.toJS);
}

/// Abre el CEJ en una ventana al costado derecho de esta, sin complemento.
void abrirCejAlCostado(String url) {
  final v = web.window;
  const ancho = 660;
  final alto = v.outerHeight.clamp(520, 780);
  final izquierda = (v.screenX + v.outerWidth - ancho - 12).clamp(0, 1 << 15);
  final ventana = v.open(
    url,
    'bufete-cej',
    'popup=yes,width=$ancho,height=$alto,left=$izquierda,top=${v.screenY + 40}',
  );
  // Con los emergentes bloqueados, en una pestaña normal.
  if (ventana == null) v.open(url, '_blank', 'noopener');
}

/// La dirección de la página de extensiones, según el navegador.
String get direccionExtensiones {
  final agente = web.window.navigator.userAgent;
  return agente.contains('Edg/')
      ? 'edge://extensions'
      : agente.contains('OPR/')
      ? 'opera://extensions'
      : 'chrome://extensions';
}

/// Los navegadores no dejan que una web abra la página de extensiones: se
/// copia su dirección y se abre una pestaña que dice qué teclas pulsar.
/// Devuelve false si el navegador bloqueó la pestaña.
bool abrirGuiaExtensiones() {
  // Antes de abrirla: sin el foco, el navegador no deja copiar.
  web.window.navigator.clipboard.writeText(direccionExtensiones);
  final pestana = web.window.open('', '_blank');
  if (pestana == null) return false;
  final tecla = web.window.navigator.userAgent.contains('Mac') ? '⌘' : 'Ctrl';
  pestana.document.title = 'Ir a las extensiones';
  pestana.document.body!.innerHTML =
      '''
<style>
  body { margin: 0; min-height: 90vh; display: grid; place-content: center; padding: 24px;
    background: #F5F3EE; color: #1E2530; font: 18px/1.5 system-ui, sans-serif; }
  h1 { font-size: 26px; margin: 0 0 4px; }
  p { margin: 0 0 20px; color: #5B6170; }
  ol { margin: 0; padding: 0; list-style: none; }
  li { margin: 14px 0; }
  kbd { display: inline-block; min-width: 22px; text-align: center; font: 600 17px system-ui, sans-serif; color: #fff;
    background: #7B2D35; border-radius: 6px; padding: 5px 12px; margin-right: 4px; }
</style>
<main>
  <h1>Pulsa estas teclas aquí mismo</h1>
  <p>La dirección ya está copiada: $direccionExtensiones</p>
  <ol>
    <li><kbd>$tecla</kbd> <kbd>L</kbd> para ir a la barra de direcciones</li>
    <li><kbd>$tecla</kbd> <kbd>V</kbd> para pegar</li>
    <li><kbd>Enter</kbd> para entrar</li>
  </ol>
</main>'''
          .toJS;
  return true;
}
