import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/importar_docx.dart';
import '../../core/plantillas.dart';
import '../../core/subida.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';
import '../shell/buscador.dart' show normalizar;
import 'membretes.dart';
import 'plantilla_page.dart' show BorradorPlantilla;

class EscritosPage extends ConsumerStatefulWidget {
  const EscritosPage({super.key});

  @override
  ConsumerState<EscritosPage> createState() => _EscritosPageState();
}

class _EscritosPageState extends ConsumerState<EscritosPage> {
  String? _categoria;
  String _buscar = '';

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final usuario = ref.watch(usuarioProvider)!;
    final expedientes = ref.watch(expedientesPorIdProvider);

    return Pagina(children: [
      Cabecera(
        'Escritos',
        subtitulo: 'Escritos, minutas, cartas notariales y solicitudes: elige un modelo, completa los datos '
            'y edítalo como en Word antes de descargarlo.',
        acciones: [
          if (usuario.puedeEditarPlantillas)
            OutlinedButton.icon(
              onPressed: () => importarDesdeWord(context),
              icon: const Icon(Icons.upload_file, size: 18),
              label: const Text('Importar desde Word'),
            ),
          if (usuario.puedeEditarPlantillas)
            OutlinedButton.icon(
              onPressed: () => context.go('/escritos/plantillas/nueva'),
              icon: const Icon(Icons.post_add, size: 18),
              label: const Text('Nueva plantilla'),
            ),
          FilledButton.icon(
            onPressed: () => context.go('/escritos/nuevo'),
            icon: const Icon(Icons.edit_document, size: 18),
            label: const Text('Redactar escrito'),
          ),
        ],
      ),
      Asincrono(ref.watch(plantillasProvider), builder: (List<Plantilla> plantillas) {
        final categorias = {for (final p in plantillas) p.categoria}.toList()..sort();
        final q = normalizar(_buscar);
        final visibles = plantillas
            .where((p) => _categoria == null || p.categoria == _categoria)
            .where((p) => q.isEmpty || normalizar('${p.nombre} ${p.descripcion ?? ''}').contains(q))
            .toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: 420,
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search, size: 20),
                hintText: 'Buscar modelo: apersonamiento, compraventa, alimentos…',
                isDense: true,
              ),
              onChanged: (v) => setState(() => _buscar = v),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(
              label: const Text('Todas'),
              selected: _categoria == null,
              onSelected: (_) => setState(() => _categoria = null),
            ),
            for (final c in categorias)
              ChoiceChip(
                label: Text(c),
                selected: _categoria == c,
                onSelected: (_) => setState(() => _categoria = c),
              ),
          ]),
          const SizedBox(height: 16),
          if (visibles.isEmpty)
            const Card(child: Vacio('No hay plantillas.', icono: Icons.description_outlined))
          else
            LayoutBuilder(builder: (context, c) {
              final n = (c.maxWidth / 340).floor().clamp(1, 4);
              final w = (c.maxWidth - (n - 1) * 14) / n;
              return Wrap(spacing: 14, runSpacing: 14, children: [
                for (final p in visibles)
                  SizedBox(width: w, child: _TarjetaPlantilla(p, editable: usuario.puedeEditarPlantillas)),
              ]);
            }),
        ]);
      }),
      const SizedBox(height: 28),
      const GestorMembretes(),
      const SizedBox(height: 20),
      Seccion(
        titulo: 'Redactados recientemente',
        relleno: false,
        child: Asincrono(ref.watch(escritosProvider(null)), builder: (List<Escrito> lista) {
          if (lista.isEmpty) {
            return const Vacio('Los escritos que guardes aparecerán aquí.');
          }
          return Column(children: [
            for (final (i, e) in lista.take(15).indexed) ...[
              if (i > 0) const Divider(),
              ListTile(
                leading: Icon(Icons.description_outlined, color: t.tenue),
                title: Text(e.titulo),
                subtitle: Text([expedientes[e.expedienteId]?.referencia, fecha(e.creado)]
                    .nonNulls
                    .join(' · ')),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go('/escritos/nuevo?escrito=${e.id}'),
              ),
            ],
          ]);
        }),
      ),
    ]);
  }
}

class _TarjetaPlantilla extends StatelessWidget {
  const _TarjetaPlantilla(this.p, {required this.editable});

  final Plantilla p;
  final bool editable;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final campos = camposDe(p.cuerpo);
    final manuales = campos.where((c) => !c.automatico).length;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/escritos/nuevo?plantilla=${p.id}'),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(p.categoria.toUpperCase(),
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: t.tenue, letterSpacing: .6)),
              const Spacer(),
              if (editable)
                IconButton(
                  tooltip: 'Editar plantilla',
                  visualDensity: VisualDensity.compact,
                  iconSize: 18,
                  onPressed: () => context.go('/escritos/plantillas/${p.id}'),
                  icon: const Icon(Icons.edit_outlined),
                ),
            ]),
            const SizedBox(height: 6),
            Text(p.nombre, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 17)),
            const SizedBox(height: 6),
            Text(p.descripcion ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: t.tenue, fontSize: 13.5)),
            const SizedBox(height: 14),
            Text(
              manuales == 0
                  ? 'Se rellena sola desde el expediente'
                  : [
                      '$manuales ${manuales == 1 ? 'dato' : 'datos'} por completar',
                      if (campos.length > manuales)
                        '${campos.length - manuales} ${campos.length - manuales == 1 ? 'automático' : 'automáticos'}',
                    ].join(' · '),
              style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.primary),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Convierte un Word del estudio en una plantilla nueva (sin guardarla aún).
Future<void> importarDesdeWord(BuildContext context) async {
  final a = await elegirArchivo(aceptar: '.docx,.doc,application/vnd.openxmlformats-officedocument.wordprocessingml.document');
  if (a == null || !context.mounted) return;
  final nombre = a.nombre.toLowerCase();
  if (nombre.endsWith('.doc')) {
    aviso(context, 'Es un Word antiguo (.doc). Ábrelo en Word y usa «Guardar como» → Documento de Word (.docx).',
        error: true);
    return;
  }
  if (!nombre.endsWith('.docx')) {
    aviso(context, 'Elige un documento de Word (.docx).', error: true);
    return;
  }
  try {
    final modelo = importarModelo(a.bytes);
    context.go('/escritos/plantillas/nueva', extra: BorradorPlantilla(archivo: a.nombre, modelo: modelo));
  } on ErrorImportacion catch (e) {
    aviso(context, e.mensaje, error: true);
  }
}
