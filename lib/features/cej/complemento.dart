import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cej.dart';
import '../../core/complemento.dart';
import '../../core/descarga.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/puente_cej.dart';
import '../../widgets/comunes.dart';
import '../expedientes/cej_panel.dart';

/// Versión del complemento instalada en este navegador; null si no está. Se
/// entera sola cuando se instala con la aplicación abierta.
final complementoCejProvider = NotifierProvider<ComplementoCej, String?>(ComplementoCej.new);

class ComplementoCej extends Notifier<String?> {
  @override
  String? build() {
    final escucha = PuenteCej.instancia.mensajes.listen((m) {
      if (m['tipo'] == 'hola') state = m['version'] as String?;
    });
    ref.onDispose(escucha.cancel);
    return PuenteCej.instancia.version;
  }
}

Future<void> descargarComplemento(BuildContext context) => intentar(context, () async {
  final zip = await armarComplemento(Uri.base.resolve(_base), (ruta) async {
    final datos = await rootBundle.load(ruta);
    return datos.buffer.asUint8List(datos.offsetInBytes, datos.lengthInBytes);
  });
  descargar('bufete-cej.zip', zip, 'application/zip');
});

/// Carpeta en la que está publicada la aplicación.
String get _base => PuenteCej.carpetaBase;

/// Explica cómo instalar el complemento. Devuelve true cuando ya está puesto.
/// Con [expediente] ofrece también seguir sin él. [minima] es la versión que
/// necesita lo que se iba a hacer.
Future<bool> instalarComplemento(BuildContext context, {Expediente? expediente, String minima = versionMinima}) async =>
    await showDialog<bool>(context: context, builder: (_) => _Instalar(expediente, minima)) ?? false;

class _Instalar extends ConsumerWidget {
  const _Instalar(this.expediente, this.minima);

  final Expediente? expediente;
  final String minima;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final version = ref.watch(complementoCejProvider);
    final anticuado = version != null && complementoAnticuado(version, minima);
    final listo = version != null && !anticuado;
    final telefono = MediaQuery.sizeOf(context).width < 700;
    final e = expediente;

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 620, maxHeight: MediaQuery.sizeOf(context).height * .9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      anticuado ? 'Actualizar el complemento' : 'Instalar el complemento',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context, false),
                    icon: const Icon(Icons.close, size: 20),
                    tooltip: 'Cerrar',
                  ),
                ],
              ),
            ),
            const Divider(),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      anticuado && minima == versionAgregar
                          ? 'Agregar expedientes desde el CEJ necesita la versión $versionAgregar del complemento, y en este '
                                'navegador está la $version. Lo que ya usas sigue funcionando igual con las dos.'
                          : 'Una página web no puede escribir en otra ni leerla, así que para poner los datos en el CEJ hace '
                                'falta un complemento del navegador. Se instala una sola vez en cada navegador. Abre el CEJ al '
                                'costado con los datos puestos y, cuando escribes el captcha, pasa los movimientos al '
                                'expediente.',
                    ),
                    const SizedBox(height: 16),
                    if (telefono)
                      Text(
                        'Funciona en Chrome, Edge, Brave u Opera de computadora. En el teléfono, '
                        'copia el detalle del CEJ y usa «Pegar movimientos».',
                        style: TextStyle(color: t.aviso),
                      )
                    else ...[
                      Paso(1, 'Descarga el complemento y descomprime el ZIP en una carpeta que no vayas a borrar.'),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(30, 0, 0, 12),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton.icon(
                            onPressed: () => descargarComplemento(context),
                            icon: const Icon(Icons.download, size: 18),
                            label: const Text('Descargar complemento'),
                          ),
                        ),
                      ),
                      const Paso(
                        2,
                        'Abre la página de extensiones y activa «Modo de desarrollador», arriba a la derecha.',
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(30, 0, 0, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FilledButton.icon(
                              onPressed: () {
                                if (abreExtensiones(version)) {
                                  PuenteCej.instancia.enviar({'tipo': 'extensiones'});
                                } else if (!abrirGuiaExtensiones()) {
                                  aviso(context, 'Dirección copiada: pégala en una pestaña nueva');
                                }
                              },
                              icon: const Icon(Icons.open_in_new, size: 18),
                              label: const Text('Ir a las extensiones'),
                            ),
                            if (!abreExtensiones(version)) ...[
                              const SizedBox(height: 8),
                              Text(
                                'El navegador no deja que una web entre sola ahí: el botón copia la dirección y abre '
                                'una pestaña con las teclas que hay que pulsar. Con el complemento ya instalado, '
                                'las próximas veces entra directo.',
                                style: TextStyle(color: t.tenue, fontSize: 13),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Paso(
                        3,
                        anticuado
                            ? 'Quita el complemento anterior, pulsa «Cargar descomprimida» y elige la carpeta «bufete-cej» nueva.'
                            : 'Pulsa «Cargar descomprimida» y elige la carpeta «bufete-cej».',
                      ),
                      const Paso(4, 'Vuelve aquí: se detecta solo.'),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          if (listo)
                            Icon(Icons.check_circle, size: 18, color: t.ok)
                          else
                            const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              listo
                                  ? 'Complemento instalado (versión $version).'
                                  : anticuado
                                  ? 'Está instalada la versión $version; la actual es la $versionComplemento.'
                                  : 'Esperando al complemento…',
                              style: TextStyle(color: listo ? t.ok : t.tenue, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (e != null)
                    TextButton(
                      onPressed: () {
                        final raiz = Navigator.of(context);
                        final fuera = raiz.context;
                        raiz.pop(false);
                        abrirCejAlCostado(urlCej);
                        pegarMovimientosCej(fuera, e);
                      },
                      child: const Text('Seguir sin él: abrir y pegar'),
                    ),
                  if (!telefono)
                    FilledButton(
                      onPressed: listo ? () => Navigator.pop(context, true) : null,
                      child: Text(e == null ? 'Listo' : 'Continuar'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un paso numerado.
class Paso extends StatelessWidget {
  const Paso(this.n, this.texto, {super.key});

  final int n;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: t.linea),
            ),
            child: Text('$n', style: TextStyle(fontSize: 11, color: t.tenue)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(texto)),
        ],
      ),
    );
  }
}
