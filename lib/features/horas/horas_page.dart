import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/descarga.dart';
import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';
import 'horas_form.dart';

const _meses = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio', 'julio', 'agosto',
  'septiembre', 'octubre', 'noviembre', 'diciembre',
];

class HorasPage extends ConsumerStatefulWidget {
  const HorasPage({super.key});

  @override
  ConsumerState<HorasPage> createState() => _HorasPageState();
}

class _HorasPageState extends ConsumerState<HorasPage> {
  DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);
  late String? _usuario = ref.read(usuarioProvider)?.id;

  void _csv(List<RegistroHoras> lista) {
    final exp = ref.read(expedientesPorIdProvider);
    final usu = ref.read(usuariosPorIdProvider);
    String campo(Object? v) => '"${'${v ?? ''}'.replaceAll('"', '""')}"';
    final filas = [
      'Fecha;Expediente;Asunto;Usuario;Concepto;Minutos;Horas;Facturable',
      for (final h in lista)
        [
          fechaCorta(h.fecha),
          exp[h.expedienteId]?.referencia,
          exp[h.expedienteId]?.titulo,
          usu[h.usuarioId]?.nombre,
          h.concepto,
          h.minutos,
          (h.minutos / 60).toStringAsFixed(2).replaceAll('.', ','),
          h.facturable ? 'Sí' : 'No',
        ].map(campo).join(';'),
    ];
    // BOM para que Excel abra bien las tildes.
    descargarTexto('horas-${_mes.year}-${_mes.month.toString().padLeft(2, '0')}.csv',
        '\uFEFF${filas.join('\r\n')}', 'text/csv');
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final yo = ref.watch(usuarioProvider)!;
    final usuarios = ref.watch(usuariosProvider).value ?? const <Usuario>[];
    final expedientes = ref.watch(expedientesPorIdProvider);

    return Pagina(children: [
      Cabecera('Horas', subtitulo: 'Tiempo dedicado a cada asunto, para facturar o para saber dónde se va el día.',
          acciones: [
            FilledButton.icon(
              onPressed: () => registrarHoras(context),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Registrar tiempo'),
            ),
          ]),
      Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
        IconButton.outlined(
          tooltip: 'Mes anterior',
          onPressed: () => setState(() => _mes = DateTime(_mes.year, _mes.month - 1)),
          icon: const Icon(Icons.chevron_left),
        ),
        SizedBox(
          width: 150,
          child: Text('${_meses[_mes.month - 1]} ${_mes.year}',
              textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
        ),
        IconButton.outlined(
          tooltip: 'Mes siguiente',
          onPressed: () => setState(() => _mes = DateTime(_mes.year, _mes.month + 1)),
          icon: const Icon(Icons.chevron_right),
        ),
        const SizedBox(width: 8),
        if (yo.esAdmin)
          SizedBox(
            width: 240,
            child: DropdownButtonFormField<String?>(
              initialValue: _usuario,
              decoration: const InputDecoration(),
              items: [
                const DropdownMenuItem(value: null, child: Text('Todo el despacho')),
                for (final u in usuarios) DropdownMenuItem(value: u.id, child: Text(u.nombre)),
              ],
              onChanged: (v) => setState(() => _usuario = v),
            ),
          ),
      ]),
      const SizedBox(height: 18),
      Asincrono(ref.watch(horasProvider), builder: (List<RegistroHoras> todas) {
        final filtro = yo.esAdmin ? _usuario : yo.id;
        final lista = todas
            .where((h) => h.fecha.year == _mes.year && h.fecha.month == _mes.month)
            .where((h) => filtro == null || h.usuarioId == filtro)
            .toList();
        final total = lista.fold<int>(0, (s, h) => s + h.minutos);
        final facturable = lista.where((h) => h.facturable).fold<int>(0, (s, h) => s + h.minutos);
        final porExp = <String, int>{};
        for (final h in lista) {
          porExp[h.expedienteId] = (porExp[h.expedienteId] ?? 0) + h.minutos;
        }
        final ranking = porExp.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

        final resumen = Seccion(
          titulo: 'Resumen',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(duracion(total),
                style: const TextStyle(fontFamily: 'SourceSerif', fontSize: 30, fontWeight: FontWeight.w600)),
            Text('${duracion(facturable)} facturables', style: TextStyle(color: t.tenue)),
            const SizedBox(height: 18),
            for (final e in ranking) ...[
              Row(children: [
                Expanded(
                  child: Text(expedientes[e.key]?.referencia ?? '—',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                Text(duracion(e.value)),
              ]),
              const SizedBox(height: 4),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  value: total == 0 ? 0 : e.value / total,
                  minHeight: 4,
                  backgroundColor: t.linea,
                ),
              ),
              const SizedBox(height: 12),
            ],
          ]),
        );

        final detalle = Seccion(
          titulo: 'Registros (${lista.length})',
          relleno: false,
          accion: TextButton.icon(
            onPressed: lista.isEmpty ? null : () => _csv(lista),
            icon: const Icon(Icons.download, size: 16),
            label: const Text('CSV'),
          ),
          child: lista.isEmpty
              ? const Vacio('No hay tiempo registrado este mes.', icono: Icons.timer_outlined)
              : Column(children: [
                  for (final (i, h) in lista.indexed) ...[
                    if (i > 0) const Divider(),
                    ListTile(
                      title: Text(h.concepto),
                      subtitle: Text([
                        fechaCorta(h.fecha),
                        expedientes[h.expedienteId]?.referencia,
                        if (filtro == null) ref.read(usuariosPorIdProvider)[h.usuarioId]?.nombre,
                        if (!h.facturable) 'No facturable',
                      ].nonNulls.join(' · ')),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(duracion(h.minutos), style: const TextStyle(fontWeight: FontWeight.w600)),
                        MenuAnchor(
                          builder: (_, c, _) => IconButton(
                            iconSize: 18,
                            onPressed: () => c.isOpen ? c.close() : c.open(),
                            icon: const Icon(Icons.more_vert),
                          ),
                          menuChildren: [
                            MenuItemButton(
                              onPressed: () => registrarHoras(context, registro: h),
                              child: const Text('Editar'),
                            ),
                            MenuItemButton(
                              onPressed: () => context.go('/expedientes/${h.expedienteId}'),
                              child: const Text('Abrir expediente'),
                            ),
                            MenuItemButton(
                              onPressed: () async {
                                await intentar(context, () => ref.read(repoProvider).eliminarHoras(h.id));
                                ref.invalidate(horasProvider);
                              },
                              child: const Text('Eliminar'),
                            ),
                          ],
                        ),
                      ]),
                    ),
                  ],
                ]),
        );

        return MediaQuery.sizeOf(context).width >= 1000
            ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 3, child: detalle),
                const SizedBox(width: 20),
                Expanded(flex: 2, child: resumen),
              ])
            : Column(children: [resumen, const SizedBox(height: 20), detalle]);
      }),
    ]);
  }
}
