import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';
import '../shell/buscador.dart';
import 'cliente_form.dart';

class ClientesPage extends ConsumerStatefulWidget {
  const ClientesPage({super.key});

  @override
  ConsumerState<ClientesPage> createState() => _ClientesPageState();
}

class _ClientesPageState extends ConsumerState<ClientesPage> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final expedientes = ref.watch(expedientesProvider).value ?? const <Expediente>[];
    final activos = <String, int>{};
    for (final e in expedientes.where((e) => e.activo)) {
      activos[e.clienteId] = (activos[e.clienteId] ?? 0) + 1;
    }

    return Pagina(children: [
      Cabecera('Clientes', acciones: [
        FilledButton.icon(
          onPressed: () => editarCliente(context, ref),
          icon: const Icon(Icons.person_add_alt, size: 18),
          label: const Text('Nuevo cliente'),
        ),
      ]),
      Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: 340,
          child: TextField(
            onChanged: (v) => setState(() => _q = v),
            decoration: const InputDecoration(
                hintText: 'Nombre, documento, correo o teléfono',
                prefixIcon: Icon(Icons.filter_list, size: 18)),
          ),
        ),
      ),
      const SizedBox(height: 16),
      Card(
        clipBehavior: Clip.antiAlias,
        child: Asincrono(ref.watch(clientesProvider), builder: (List<Cliente> todos) {
          final q = normalizar(_q.trim());
          final lista = todos
              .where((c) => q.isEmpty ||
                  [c.nombre, c.documento, c.email, c.telefono]
                      .any((v) => v != null && normalizar(v).contains(q)))
              .toList();
          if (lista.isEmpty) {
            return Vacio(todos.isEmpty ? 'Todavía no hay clientes.' : 'Sin coincidencias.',
                icono: Icons.people_outline);
          }
          return Column(children: [
            for (final (i, c) in lista.indexed) ...[
              if (i > 0) const Divider(),
              ListTile(
                leading: Avatar(c.nombre, radio: 17),
                title: Text(c.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text([c.identificacion, c.email, c.telefono].nonNulls.join(' · '),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Text(
                  switch (activos[c.id] ?? 0) {
                    0 => 'Sin asuntos activos',
                    1 => '1 asunto activo',
                    final n => '$n asuntos activos',
                  },
                  style: TextStyle(color: t.tenue, fontSize: 12.5),
                ),
                onTap: () => context.go('/clientes/${c.id}'),
              ),
            ],
          ]);
        }),
      ),
    ]);
  }
}
