import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/archivos.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';
import '../../widgets/visor.dart';
import 'archivos_tab.dart';

/// Los archivos de un actuado, para abrirlos desde el historial, o cómo va el
/// que ofrece el CEJ si aún no está.
class ArchivosActuado extends ConsumerWidget {
  const ArchivosActuado(this.acto, {super.key});

  final Actuacion acto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final suyos = ref.watch(archivosPorActuadoProvider(acto.expedienteId))?[acto.id] ?? const <Archivo>[];
    // Mientras se cargan no se da ninguno por borrado.
    final cargados = ref.watch(archivosProvider(acto.expedienteId)).hasValue;
    if (suyos.isEmpty && (acto.documento == null || !cargados)) return const SizedBox.shrink();

    final nota = TextStyle(fontSize: 12.5, color: t.tenue);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final a in suyos)
            Tooltip(
              message: a.nombre,
              child: OutlinedButton.icon(
                onPressed: () =>
                    verDocumento(context, nombre: a.nombre, cargar: () => ref.read(repoProvider).descargarArchivo(a)),
                icon: Icon(iconoArchivo(a.nombre), size: 18),
                label: Text('Ver archivo · ${extensionDe(a.nombre).toUpperCase()}, ${tamanoLegible(a.tamano)}'),
              ),
            ),
          if (suyos.isEmpty)
            ...switch (acto.documento!) {
              ArchivoEnCej.pendiente => [Text('Tiene un archivo en el CEJ, aún sin traer.', style: nota)],
              ArchivoEnCej.fallido => [
                Text(
                  'No se pudo traer su archivo del CEJ. Se pedirá otra vez al actualizar.',
                  style: nota.copyWith(color: t.aviso),
                ),
              ],
              ArchivoEnCej.traido => [
                Text('Se borró el archivo que vino del CEJ.', style: nota),
                TextButton(
                  onPressed: () async {
                    await intentar(
                      context,
                      () => ref.read(repoProvider).marcarArchivoCej(acto.id, ArchivoEnCej.pendiente),
                      hecho: 'Se traerá la próxima vez que actualices del CEJ',
                    );
                    ref.invalidate(actuacionesProvider(acto.expedienteId));
                  },
                  child: const Text('Volver a traerlo'),
                ),
              ],
            },
        ],
      ),
    );
  }
}
