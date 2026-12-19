import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/descarga.dart';
import '../../core/membrete_docx.dart';
import '../../core/subida.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';
import 'editor/hoja.dart';

/// El .docx de cada membrete, descargado una sola vez.
final archivoMembreteProvider = FutureProvider.family<Uint8List, String>((ref, id) async {
  final lista = await ref.watch(membretesProvider.future);
  final m = lista.firstWhere((m) => m.id == id, orElse: () => throw const ErrorMembrete('El membrete ya no existe.'));
  return ref.read(repoProvider).descargarMembrete(m);
});

/// Hoja (márgenes, cabecera, pie, marca de agua) de un membrete; sin id, A4 en blanco.
final hojaMembreteProvider = FutureProvider.family<HojaDocx, String?>((ref, id) async {
  if (id == null) return HojaDocx.vacia;
  return leerMembrete(await ref.watch(archivoMembreteProvider(id).future));
});

/// Sube un Word con membrete tras comprobar que se puede leer.
/// Pide un .docx, lo valida y lo guarda como membrete. Devuelve el nuevo, o
/// null si se cancela o falla.
Future<Membrete?> subirMembrete(BuildContext context, WidgetRef ref) async {
  final archivo = await elegirArchivo(
      aceptar: '.docx,application/vnd.openxmlformats-officedocument.wordprocessingml.document');
  if (archivo == null || !context.mounted) return null;
  if (!archivo.nombre.toLowerCase().endsWith('.docx')) {
    aviso(context, 'Sube un documento de Word (.docx). Si lo tienes en .doc, guárdalo antes como .docx.');
    return null;
  }
  final HojaDocx hoja;
  try {
    hoja = leerMembrete(archivo.bytes);
  } on ErrorMembrete catch (e) {
    aviso(context, e.mensaje);
    return null;
  }
  final nombre = await showDialog<String>(
    context: context,
    builder: (_) => _NombreMembrete(
      inicial: archivo.nombre.replaceFirst(RegExp(r'\.docx$', caseSensitive: false), ''),
      hoja: hoja,
    ),
  );
  if (nombre == null || !context.mounted) return null;
  Membrete? nuevo;
  await intentar(context, () async {
    nuevo = await ref.read(repoProvider).subirMembrete(nombre: nombre, docx: archivo.bytes, descripcion: _resumen(hoja));
    ref.invalidate(membretesProvider);
  }, hecho: 'Membrete «$nombre» guardado');
  return nuevo;
}

String _resumen(HojaDocx h) => [
      if (h.cabecera.isNotEmpty || h.flotantes.isNotEmpty) 'membrete',
      if (h.pie.isNotEmpty) 'pie de página',
      if (h.marca != null) 'marca de agua «${h.marca!.texto}»',
      if (h.flotantes.any((f) => f.imagen.opacidad < 1 || f.imagen.alto > h.alto * .5)) 'fondo',
    ].join(', ');

class _NombreMembrete extends StatefulWidget {
  const _NombreMembrete({required this.inicial, required this.hoja});

  final String inicial;
  final HojaDocx hoja;

  @override
  State<_NombreMembrete> createState() => _NombreMembreteState();
}

class _NombreMembreteState extends State<_NombreMembrete> {
  late final _nombre = TextEditingController(text: widget.inicial);

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final h = widget.hoja;
    final vacio = h.cabecera.isEmpty && h.pie.isEmpty && h.flotantes.isEmpty && h.marca == null;
    return AlertDialog(
      title: const Text('Nuevo membrete'),
      content: SizedBox(
        width: 460,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          MiniaturaHoja(h, ancho: 150),
          const SizedBox(width: 18),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: _nombre,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Nombre del modelo'),
                onSubmitted: (v) => v.trim().isEmpty ? null : Navigator.pop(context, v.trim()),
              ),
              const SizedBox(height: 12),
              Text(
                vacio
                    ? 'No se ha encontrado cabecera, pie ni marca de agua en este documento. '
                        'Se usarán igualmente sus márgenes.'
                    : 'Se ha detectado: ${_resumen(h)}. Márgenes: '
                        '${(h.margenes.superior / 28.35).toStringAsFixed(1)} cm arriba, '
                        '${(h.margenes.izquierdo / 28.35).toStringAsFixed(1)} cm a la izquierda.',
                style: TextStyle(color: t.tenue, fontSize: 13),
              ),
              if (h.omitidos > 0) ...[
                const SizedBox(height: 8),
                Text(
                  'Hay ${h.omitidos} elemento(s) que la vista previa no dibuja (formas o imágenes EMF); '
                  'el Word descargado los conserva.',
                  style: TextStyle(color: t.aviso, fontSize: 12.5),
                ),
              ],
            ]),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: () => _nombre.text.trim().isEmpty ? null : Navigator.pop(context, _nombre.text.trim()),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

/// Hoja en miniatura con renglones simulados.
class MiniaturaHoja extends StatelessWidget {
  const MiniaturaHoja(this.hoja, {super.key, this.ancho = 140});

  final HojaDocx hoja;
  final double ancho;

  @override
  Widget build(BuildContext context) {
    final escala = ancho / hoja.ancho;
    return SizedBox(
      width: ancho,
      height: hoja.alto * escala,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topLeft,
          maxHeight: double.infinity,
          child: Hoja(
            hoja: hoja,
            escala: escala,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < 14; i++)
                Container(
                  height: 3.5,
                  margin: EdgeInsets.only(bottom: 5, right: i % 4 == 3 ? ancho * .25 : 0),
                  color: const Color(0xFFE3E5E8),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Listado de membretes con subida, borrado y elección del predeterminado.
class GestorMembretes extends ConsumerWidget {
  const GestorMembretes({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final yo = ref.watch(usuarioProvider)!;
    final ajustes = ref.watch(ajustesProvider).value ?? const Ajustes();
    return Seccion(
      titulo: 'Membretes y marcas de agua',
      accion: yo.puedeEditarPlantillas
          ? TextButton.icon(
              onPressed: () => subirMembrete(context, ref),
              icon: const Icon(Icons.upload_file, size: 18),
              label: const Text('Subir Word con membrete'),
            )
          : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          'Sube un Word en blanco que ya tenga tu membrete, pie de página o marca de agua. '
          'Al redactar, eliges el modelo y el escrito se descarga en Word y PDF sobre esa hoja.',
          style: TextStyle(color: t.tenue, fontSize: 13.5),
        ),
        const SizedBox(height: 16),
        Asincrono(ref.watch(membretesProvider), builder: (List<Membrete> lista) {
          if (lista.isEmpty) {
            return Text('Todavía no hay membretes.', style: TextStyle(color: t.tenue));
          }
          return Wrap(spacing: 18, runSpacing: 18, children: [
            for (final m in lista)
              _TarjetaMembrete(
                m,
                predeterminado: ajustes.membreteId == m.id,
                editable: yo.puedeEditarPlantillas,
              ),
          ]);
        }),
      ]),
    );
  }
}

class _TarjetaMembrete extends ConsumerWidget {
  const _TarjetaMembrete(this.m, {required this.predeterminado, required this.editable});

  final Membrete m;
  final bool predeterminado;
  final bool editable;

  Future<void> _predeterminar(WidgetRef ref, BuildContext context) async {
    final a = await ref.read(ajustesProvider.future);
    if (!context.mounted) return;
    await intentar(
      context,
      () => ref.read(repoProvider).guardarAjustes(
            predeterminado ? a.copyWith(quitarMembrete: true) : a.copyWith(membreteId: m.id),
          ),
      hecho: predeterminado ? 'Sin membrete por defecto' : '«${m.nombre}» se usará por defecto',
    );
    ref.invalidate(ajustesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final hoja = ref.watch(hojaMembreteProvider(m.id));
    return SizedBox(
      width: 190,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          hoja.when(
            data: (h) => MiniaturaHoja(h, ancho: 190),
            loading: () => const SizedBox(width: 190, height: 269),
            error: (e, _) => Container(
              width: 190,
              height: 269,
              alignment: Alignment.center,
              color: t.papel,
              child: Text('$e', textAlign: TextAlign.center, style: TextStyle(color: t.alerta, fontSize: 12)),
            ),
          ),
          if (predeterminado)
            Positioned(top: 8, left: 8, child: Etiqueta('Por defecto', color: Theme.of(context).colorScheme.primary)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: Text(m.nombre,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          PopupMenuButton<String>(
            tooltip: 'Opciones',
            iconSize: 18,
            onSelected: (v) async {
              switch (v) {
                case 'defecto':
                  await _predeterminar(ref, context);
                case 'bajar':
                  final bytes = await ref.read(archivoMembreteProvider(m.id).future);
                  descargar('${m.nombre}.docx', bytes,
                      'application/vnd.openxmlformats-officedocument.wordprocessingml.document');
                case 'borrar':
                  if (!await confirmar(context, 'Eliminar membrete',
                      'Los escritos ya guardados con «${m.nombre}» se descargarán sin membrete.',
                      accion: 'Eliminar')) {
                    return;
                  }
                  if (!context.mounted) return;
                  await intentar(context, () => ref.read(repoProvider).eliminarMembrete(m), hecho: 'Membrete eliminado');
                  ref.invalidate(membretesProvider);
              }
            },
            itemBuilder: (_) => [
              if (editable)
                PopupMenuItem(value: 'defecto', child: Text(predeterminado ? 'Quitar como predeterminado' : 'Usar por defecto')),
              const PopupMenuItem(value: 'bajar', child: Text('Descargar el Word original')),
              if (editable) const PopupMenuItem(value: 'borrar', child: Text('Eliminar')),
            ],
          ),
        ]),
        if (m.descripcion != null)
          Text(m.descripcion!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: t.tenue, fontSize: 12.5)),
      ]),
    );
  }
}
