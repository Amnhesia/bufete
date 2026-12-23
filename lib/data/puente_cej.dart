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
