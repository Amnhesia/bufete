import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/archivos.dart';
import '../../core/subida.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';
import '../../widgets/visor.dart';
import 'archivos_tab.dart';

/// Abre un archivo en el visor.
class BotonVerArchivo extends ConsumerWidget {
  const BotonVerArchivo(this.archivo, {super.key});

  final Archivo archivo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = archivo;
    return Tooltip(
      message: a.nombre,
      child: OutlinedButton.icon(
        onPressed: () =>
            verDocumento(context, nombre: a.nombre, cargar: () => ref.read(repoProvider).descargarArchivo(a)),
        icon: Icon(iconoArchivo(a.nombre), size: 18),
        label: Text('Ver archivo · ${extensionDe(a.nombre).toUpperCase()}, ${tamanoLegible(a.tamano)}'),
      ),
    );
  }
}

/// Encima del historial: el filtro de los actuados con archivo o, si no hay
/// ninguno, por qué.
class ResumenArchivos extends StatelessWidget {
  const ResumenArchivos({
    required this.actos,
    required this.conArchivo,
    required this.filtrado,
    required this.alFiltrar,
    super.key,
  });

  final List<Actuacion> actos;

  /// Cuántos actuados tienen aquí su archivo.
  final int conArchivo;
  final bool filtrado;
  final ValueChanged<bool> alFiltrar;

  @override
  Widget build(BuildContext context) {
    final delCej = actos.where((a) => a.delCej);
    if (conArchivo == 0 && delCej.isEmpty) return const SizedBox.shrink();
    final Widget contenido;
    if (conArchivo > 0) {
      contenido = Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ChoiceChip(label: Text('Todo (${actos.length})'), selected: !filtrado, onSelected: (_) => alFiltrar(false)),
          ChoiceChip(label: Text('Con archivo ($conArchivo)'), selected: filtrado, onSelected: (_) => alFiltrar(true)),
        ],
      );
    } else {
      final porTraer = delCej
          .where((a) => a.documento == ArchivoEnCej.pendiente || a.documento == ArchivoEnCej.fallido)
          .length;
      contenido = Text(
        porTraer > 0
            ? 'Archivos en el CEJ por traer: $porTraer. Pulsa «Actualizar» para traerlos a su actuado.'
            : delCej.any((a) => a.documento == ArchivoEnCej.ninguno)
            ? 'No se encontraron archivos para descargar en el CEJ. Si tú ves «Descargar», pulsa «Actualizar» y '
                  'muéstrale el botón al complemento, o adjunta tú el archivo en su actuado.'
            : 'Aún no se han traído archivos del CEJ. Pulsa «Actualizar» y cada uno quedará en su actuado.',
        style: TextStyle(fontSize: 13, color: Tonos.of(context).tenue),
      );
    }
    return Padding(padding: const EdgeInsets.only(bottom: 16), child: contenido);
  }
}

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
    final callado = !cargados || acto.documento == null || acto.documento == ArchivoEnCej.ninguno;
    if (suyos.isEmpty && callado) return const SizedBox.shrink();

    final nota = TextStyle(fontSize: 12.5, color: t.tenue);
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final a in suyos) BotonVerArchivo(a),
          if (suyos.isEmpty)
            ...switch (acto.documento!) {
              ArchivoEnCej.ninguno => const [],
              ArchivoEnCej.pendiente => [
                Text('Tiene un archivo en el CEJ, aún sin traer.', style: nota),
                AdjuntarActuado(acto),
              ],
              ArchivoEnCej.fallido => [
                Text(
                  'No se pudo traer su archivo del CEJ. Se pedirá otra vez al actualizar.',
                  style: nota.copyWith(color: t.aviso),
                ),
                AdjuntarActuado(acto),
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

/// Pone en el actuado un archivo que la persona bajó por su cuenta.
class AdjuntarActuado extends ConsumerWidget {
  const AdjuntarActuado(this.acto, {super.key});

  final Actuacion acto;

  @override
  Widget build(BuildContext context, WidgetRef ref) => TextButton.icon(
    onPressed: () async {
      final elegido = await elegirArchivo(aceptar: extensionesAceptadas);
      if (elegido == null || !context.mounted) return;
      final repo = ref.read(repoProvider);
      await intentar(context, () async {
        await repo.subirArchivo(
          expedienteId: acto.expedienteId,
          nombre: elegido.nombre,
          bytes: elegido.bytes,
          categoria: acto.texto.startsWith('CEJ · ESCRITO') ? CategoriaArchivo.escrito : CategoriaArchivo.resolucion,
          fecha: acto.fecha,
          actuacionId: acto.id,
        );
        await repo.marcarArchivoCej(acto.id, ArchivoEnCej.traido);
      }, hecho: 'Archivo guardado en su actuado');
      ref
        ..invalidate(archivosProvider(acto.expedienteId))
        ..invalidate(archivosProvider(null))
        ..invalidate(actuacionesProvider(acto.expedienteId));
    },
    icon: const Icon(Icons.attach_file, size: 16),
    label: const Text('Adjuntar'),
  );
}
