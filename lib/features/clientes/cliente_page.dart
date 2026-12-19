import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';
import '../expedientes/estado.dart';
import '../expedientes/expediente_form.dart';
import 'cliente_form.dart';

class ClientePage extends ConsumerWidget {
  const ClientePage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final c = ref.watch(clientesPorIdProvider)[id];
    if (c == null) {
      return ref.watch(clientesProvider).isLoading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : const Pagina(children: [Vacio('Este cliente no existe.')]);
    }
    final expedientes = (ref.watch(expedientesProvider).value ?? const <Expediente>[])
        .where((e) => e.clienteId == id)
        .toList();
    final ancho = MediaQuery.sizeOf(context).width >= 1000;

    final ficha = Seccion(
      titulo: 'Datos',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Dato('Documento', c.identificacion),
        if (c.representante != null) Dato('Representante legal', c.representante),
        if (c.ocupacion != null) Dato('Ocupación', c.ocupacion),
        if (c.estadoCivil != null) Dato('Estado civil', c.estadoCivil),
        Dato(c.tipoDocumento == TipoDocumento.ruc ? 'Domicilio fiscal' : 'Domicilio', c.domicilio),
        Dato('Correo', c.email),
        Dato('Teléfono', c.telefono),
        Dato('Avisos por correo', c.avisosCorreo ? 'Sí' : 'No'),
        if (c.notas != null) Dato('Notas', c.notas),
      ]),
    );

    final asuntos = Seccion(
      titulo: 'Asuntos',
      relleno: false,
      accion: TextButton.icon(
        onPressed: () => editarExpediente(context, ref, clienteId: id),
        icon: const Icon(Icons.add, size: 16),
        label: const Text('Nuevo'),
      ),
      child: expedientes.isEmpty
          ? const Vacio('Sin expedientes.', icono: Icons.folder_off_outlined)
          : Column(children: [
              for (final (i, e) in expedientes.indexed) ...[
                if (i > 0) const Divider(),
                ListTile(
                  title: Text('${e.referencia} · ${e.titulo}'),
                  subtitle: Text('${e.materia} · desde ${fecha(e.apertura)}',
                      style: TextStyle(color: t.tenue)),
                  trailing: EtiquetaEstado(e.estado),
                  onTap: () => context.go('/expedientes/${e.id}'),
                ),
              ],
            ]),
    );

    return Pagina(children: [
      TextButton.icon(
        style: TextButton.styleFrom(
            alignment: Alignment.centerLeft, padding: EdgeInsets.zero, foregroundColor: t.tenue),
        onPressed: () => context.go('/clientes'),
        icon: const Icon(Icons.arrow_back, size: 16),
        label: const Text('Clientes'),
      ),
      Cabecera(c.nombre, acciones: [
        OutlinedButton.icon(
          onPressed: () => editarCliente(context, ref, c),
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: const Text('Editar'),
        ),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: t.alerta),
          onPressed: () async {
            if (!await confirmar(context, 'Eliminar cliente', '¿Eliminar a ${c.nombre}?')) return;
            if (!context.mounted) return;
            if (await intentar(context, () => ref.read(repoProvider).eliminarCliente(c.id))) {
              ref.invalidate(clientesProvider);
              if (context.mounted) context.go('/clientes');
            }
          },
          icon: const Icon(Icons.delete_outline, size: 18),
          label: const Text('Eliminar'),
        ),
      ]),
      if (ancho)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 340, child: ficha),
          const SizedBox(width: 20),
          Expanded(child: asuntos),
        ])
      else ...[ficha, const SizedBox(height: 20), asuntos],
    ]);
  }
}
