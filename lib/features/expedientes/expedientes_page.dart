import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';
import '../cej/actualizar_cej.dart';
import '../shell/buscador.dart';
import 'estado.dart';
import 'expediente_form.dart';

class ExpedientesPage extends ConsumerStatefulWidget {
  const ExpedientesPage({super.key});

  @override
  ConsumerState<ExpedientesPage> createState() => _ExpedientesPageState();
}

class _ExpedientesPageState extends ConsumerState<ExpedientesPage> {
  String _q = '';
  String? _materia;
  bool _soloMios = false;
  bool _archivados = false;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final yo = ref.watch(usuarioProvider)!.id;
    final clientes = ref.watch(clientesPorIdProvider);
    final usuarios = ref.watch(usuariosPorIdProvider);
    final plazos = ref.watch(plazosProvider).value ?? const <Plazo>[];

    final proximo = <String, Plazo>{};
    for (final p in plazos) {
      if (p.completado || p.expedienteId == null) continue;
      final actual = proximo[p.expedienteId!];
      if (actual == null || p.fecha.isBefore(actual.fecha)) proximo[p.expedienteId!] = p;
    }

    return Pagina(children: [
      Cabecera('Expedientes', acciones: [
        OutlinedButton.icon(
          onPressed: () => agregarDesdeCej(context, ref),
          icon: const Icon(Icons.gavel_outlined, size: 18),
          label: const Text('Agregar desde el CEJ'),
        ),
        FilledButton.icon(
          onPressed: () => editarExpediente(context, ref),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Nuevo expediente'),
        ),
      ]),
      Wrap(
        spacing: 10,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 300,
            child: TextField(
              onChanged: (v) => setState(() => _q = v),
              decoration: const InputDecoration(
                hintText: 'Filtrar por referencia, asunto, cliente…',
                prefixIcon: Icon(Icons.filter_list, size: 18),
              ),
            ),
          ),
          SizedBox(
            width: 220,
            child: DropdownButtonFormField<String?>(
              initialValue: _materia,
              decoration: const InputDecoration(hintText: 'Todas las materias'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Todas las materias')),
                for (final m in materias) DropdownMenuItem(value: m, child: Text(m)),
              ],
              onChanged: (v) => setState(() => _materia = v),
            ),
          ),
          FilterChip(
            label: const Text('Solo míos'),
            selected: _soloMios,
            onSelected: (v) => setState(() => _soloMios = v),
          ),
          FilterChip(
            label: const Text('Incluir archivados'),
            selected: _archivados,
            onSelected: (v) => setState(() => _archivados = v),
          ),
        ],
      ),
      const SizedBox(height: 16),
      Card(
        clipBehavior: Clip.antiAlias,
        child: Asincrono(ref.watch(expedientesProvider), builder: (List<Expediente> todos) {
          final q = normalizar(_q.trim());
          final lista = todos.where((e) {
            if (!_archivados && !e.activo) return false;
            if (_materia != null && e.materia != _materia) return false;
            if (_soloMios && e.responsableId != yo) return false;
            if (q.isEmpty) return true;
            return [e.referencia, e.titulo, e.autos, e.contraparte, clientes[e.clienteId]?.nombre]
                .any((c) => c != null && normalizar(c).contains(q));
          }).toList();

          if (lista.isEmpty) {
            return Vacio(
              todos.isEmpty ? 'Aún no hay expedientes.' : 'Ningún expediente coincide con el filtro.',
              icono: Icons.folder_off_outlined,
              accion: todos.isEmpty
                  ? OutlinedButton(
                      onPressed: () => editarExpediente(context, ref),
                      child: const Text('Abrir el primero'))
                  : null,
            );
          }

          return LayoutBuilder(builder: (context, c) {
            final tabla = c.maxWidth >= 860;
            return Column(children: [
              if (tabla)
                _Fila(
                  cabecera: true,
                  celdas: const [
                    Text('REF.'), Text('ASUNTO'), Text('MATERIA'), Text('RESPONSABLE'),
                    Text('PRÓXIMO PLAZO'), Text('ESTADO'),
                  ],
                ),
              for (final (i, e) in lista.indexed) ...[
                if (i > 0 || tabla) const Divider(),
                InkWell(
                  onTap: () => context.go('/expedientes/${e.id}'),
                  child: tabla
                      ? _Fila(celdas: [
                          Text(e.referencia,
                              style: const TextStyle(
                                  fontFeatures: [FontFeature.tabularFigures()],
                                  fontWeight: FontWeight.w600)),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e.titulo, maxLines: 1, overflow: TextOverflow.ellipsis),
                              Text(clientes[e.clienteId]?.nombre ?? '',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12.5, color: t.tenue)),
                            ],
                          ),
                          Text(e.materia, maxLines: 1, overflow: TextOverflow.ellipsis),
                          Text(usuarios[e.responsableId]?.nombre ?? '—',
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          _Proximo(proximo[e.id]),
                          Align(alignment: Alignment.centerLeft, child: EtiquetaEstado(e.estado)),
                        ])
                      : ListTile(
                          title: Text('${e.referencia} · ${e.titulo}',
                              maxLines: 2, overflow: TextOverflow.ellipsis),
                          subtitle: Text(
                              [clientes[e.clienteId]?.nombre, e.materia].nonNulls.join(' · ')),
                          trailing: EtiquetaEstado(e.estado),
                        ),
                ),
              ],
            ]);
          });
        }),
      ),
    ]);
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.celdas, this.cabecera = false});

  final List<Widget> celdas;
  final bool cabecera;
  static const _flex = [10, 34, 14, 15, 15, 12];

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final fila = Padding(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: cabecera ? 10 : 12),
      child: Row(children: [
        for (final (i, c) in celdas.indexed)
          Expanded(
            flex: _flex[i],
            child: Padding(padding: const EdgeInsets.only(right: 12), child: c),
          ),
      ]),
    );
    if (!cabecera) return fila;
    return DefaultTextStyle.merge(
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: t.tenue, letterSpacing: .6),
      child: Container(color: t.papel, child: fila),
    );
  }
}

class _Proximo extends StatelessWidget {
  const _Proximo(this.plazo);

  final Plazo? plazo;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final p = plazo;
    if (p == null) return Text('—', style: TextStyle(color: t.tenue));
    final color = p.vencido()
        ? t.alerta
        : soloDia(p.fecha).difference(soloDia(DateTime.now())).inDays <= 2
            ? t.aviso
            : null;
    return Tooltip(
      message: p.titulo,
      child: Text('${fechaCorta(p.fecha)} · ${relativo(p.fecha)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: color, fontWeight: color != null ? FontWeight.w600 : null)),
    );
  }
}
