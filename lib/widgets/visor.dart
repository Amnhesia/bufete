import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../core/archivos.dart';
import '../core/descarga.dart';
import '../core/importar_docx.dart';
import '../core/tema.dart';
import '../core/word_antiguo.dart';

/// Muestra un documento sin descargarlo: PDF con el visor del navegador,
/// imágenes con zoom, texto de los Word y de los .txt.
Future<void> verDocumento(
  BuildContext context, {
  required String nombre,
  required Future<Uint8List> Function() cargar,
}) =>
    showDialog<void>(
      context: context,
      builder: (_) => _Visor(nombre: nombre, cargar: cargar),
    );

class _Visor extends StatefulWidget {
  const _Visor({required this.nombre, required this.cargar});

  final String nombre;
  final Future<Uint8List> Function() cargar;

  @override
  State<_Visor> createState() => _VisorState();
}

class _VisorState extends State<_Visor> {
  late final Future<Uint8List> _bytes = widget.cargar();
  String? _url;

  String get _tipo => tipoMime(widget.nombre) ?? 'application/octet-stream';

  /// Dirección local (blob) del documento, creada una sola vez.
  String _urlDe(Uint8List bytes) =>
      _url ??= web.URL.createObjectURL(web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: _tipo)));

  @override
  void dispose() {
    final url = _url;
    // Se da margen por si se abrió en otra pestaña.
    if (url != null) Future<void>.delayed(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final tam = MediaQuery.sizeOf(context);
    final vista = vistaDe(widget.nombre);
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: tam.width > 1140 ? 1100 : tam.width - 32,
        height: tam.height * .92,
        child: FutureBuilder<Uint8List>(
          future: _bytes,
          builder: (context, snap) {
            final bytes = snap.data;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 8, 10),
                child: Row(children: [
                  Expanded(
                    child: Text(widget.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium),
                  ),
                  if (bytes != null && (vista == Vista.pdf || vista == Vista.imagen))
                    TextButton.icon(
                      onPressed: () => web.window.open(_urlDe(bytes), '_blank'),
                      icon: const Icon(Icons.open_in_new, size: 18),
                      label: const Text('Otra pestaña'),
                    ),
                  if (bytes != null)
                    TextButton.icon(
                      onPressed: () => descargar(widget.nombre, bytes, _tipo),
                      icon: const Icon(Icons.download_outlined, size: 18),
                      label: const Text('Descargar'),
                    ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ]),
              ),
              const Divider(),
              Expanded(
                child: switch (snap) {
                  AsyncSnapshot(hasError: true, :final error) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text('No se pudo abrir el archivo.\n$error',
                            textAlign: TextAlign.center, style: TextStyle(color: t.alerta)),
                      ),
                    ),
                  AsyncSnapshot(hasData: false) =>
                    const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                  _ => _contenido(context, bytes!, vista),
                },
              ),
            ]);
          },
        ),
      ),
    );
  }

  Widget _contenido(BuildContext context, Uint8List bytes, Vista vista) {
    final t = Tonos.of(context);
    switch (vista) {
      case Vista.pdf:
        // Chrome para Android y otros navegadores móviles no muestran PDF
        // dentro de la página: se ofrece abrirlo con el visor del teléfono.
        if (!web.window.navigator.pdfViewerEnabled) {
          return _sinVista(context, bytes, 'Este navegador no muestra PDF dentro de la página.', abrir: true);
        }
        final url = _urlDe(bytes);
        return HtmlElementView.fromTagName(
          tagName: 'iframe',
          onElementCreated: (e) {
            final marco = e as web.HTMLIFrameElement;
            marco
              ..src = url
              ..title = widget.nombre
              ..style.border = 'none'
              ..style.width = '100%'
              ..style.height = '100%';
          },
        );
      case Vista.imagen:
        return ColoredBox(
          color: t.papel,
          child: InteractiveViewer(
            maxScale: 6,
            child: Center(child: Image.memory(bytes, fit: BoxFit.contain)),
          ),
        );
      case Vista.word || Vista.texto:
        String texto;
        try {
          texto = vista == Vista.word ? textoWord(bytes) : utf8.decode(bytes, allowMalformed: true);
        } on ErrorImportacion catch (e) {
          return _sinVista(context, bytes, e.mensaje);
        }
        return ColoredBox(
          color: t.papel,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 760),
                padding: const EdgeInsets.fromLTRB(48, 40, 48, 48),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: t.linea),
                  borderRadius: BorderRadius.circular(2),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (vista == Vista.word)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Text('Vista del texto. Descárgalo para verlo con su formato original.',
                          style: TextStyle(color: t.tenue, fontSize: 12)),
                    ),
                  SelectableText(texto.isEmpty ? '(Sin texto)' : texto,
                      style: const TextStyle(color: Colors.black87, height: 1.55, fontSize: 14)),
                ]),
              ),
            ),
          ),
        );
      case Vista.ninguna:
        return _sinVista(context, bytes, 'Este tipo de archivo no tiene vista previa en el navegador.');
    }
  }

  Widget _sinVista(BuildContext context, Uint8List bytes, String motivo, {bool abrir = false}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.insert_drive_file_outlined, size: 40, color: Tonos.of(context).tenue),
          const SizedBox(height: 12),
          Text(motivo, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
            if (abrir)
              FilledButton.icon(
                onPressed: () => web.window.open(_urlDe(bytes), '_blank'),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('Abrir'),
              ),
            (abrir ? OutlinedButton.icon : FilledButton.icon)(
              onPressed: () => descargar(widget.nombre, bytes, _tipo),
              icon: const Icon(Icons.download_outlined, size: 18),
              label: Text('Descargar (${tamanoLegible(bytes.length)})'),
            ),
          ]),
        ]),
      ),
    );
  }
}
