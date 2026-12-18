import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';

Future<void> abrirBuscador(BuildContext context) => showDialog<void>(
      context: context,
      barrierColor: Colors.black26,
      builder: (_) => const _Buscador(),
    );

class _Resultado {
  const _Resultado(this.titulo, this.detalle, this.icono, this.ruta);
  final String titulo;
  final String detalle;
  final IconData icono;
  final String ruta;
}

/// Quita tildes y pasa a minúsculas para comparar.
String normalizar(String s) {
  const de = 'áàäâéèëêíìïîóòöôúùüûñç';
  const a = 'aaaaeeeeiiiioooouuuunc';
  final b = StringBuffer();
  for (final ch in s.toLowerCase().split('')) {
    final i = de.indexOf(ch);
    b.write(i < 0 ? ch : a[i]);
  }
  return b.toString();
}

class _Buscador extends ConsumerStatefulWidget {
  const _Buscador();

  @override
  ConsumerState<_Buscador> createState() => _BuscadorState();
}

class _BuscadorState extends ConsumerState<_Buscador> {
  String _q = '';
  int _sel = 0;

  List<_Resultado> _buscar() {
    final q = normalizar(_q.trim());
    if (q.isEmpty) return const [];
    bool coincide(Iterable<String?> campos) =>
        campos.any((c) => c != null && normalizar(c).contains(q));

    final clientes = ref.read(clientesPorIdProvider);
    final expedientes = ref.read(expedientesPorIdProvider);
    return [
      for (final e in expedientes.values)
        if (coincide([e.referencia, e.titulo, e.autos, e.contraparte, clientes[e.clienteId]?.nombre]))
          _Resultado('${e.referencia} · ${e.titulo}', clientes[e.clienteId]?.nombre ?? '',
              Icons.folder_outlined, '/expedientes/${e.id}'),
      for (final c in clientes.values)
        if (coincide([c.nombre, c.documento, c.email, c.telefono]))
          _Resultado(c.nombre, c.documento ?? c.email ?? '', Icons.person_outline,
              '/clientes/${c.id}'),
      for (final p in ref.read(plazosProvider).value ?? const <Plazo>[])
        if (!p.completado && coincide([p.titulo, p.lugar]))
          _Resultado(p.titulo, '${fecha(p.fecha)} · ${expedientes[p.expedienteId]?.referencia ?? ''}',
              Icons.event_outlined,
              p.expedienteId == null ? '/calendario' : '/expedientes/${p.expedienteId}'),
    ].take(12).toList();
  }

  void _abrir(_Resultado r) {
    Navigator.pop(context);
    context.go(r.ruta);
  }

  @override
  Widget build(BuildContext context) {
    // Asegura que los datos estén cargados aunque no se haya visitado la sección.
    ref.watch(clientesProvider);
    ref.watch(expedientesProvider);
    ref.watch(plazosProvider);

    final t = Tonos.of(context);
    final resultados = _buscar();
    final sel = resultados.isEmpty ? 0 : _sel.clamp(0, resultados.length - 1);

    return Align(
      alignment: const Alignment(0, -.6),
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        elevation: 8,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600, maxHeight: 480),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                      setState(() => _sel = (sel + 1).clamp(0, resultados.length - 1)),
                  const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                      setState(() => _sel = (sel - 1).clamp(0, resultados.length - 1)),
                },
                child: TextField(
                  autofocus: true,
                  onChanged: (v) => setState(() {
                    _q = v;
                    _sel = 0;
                  }),
                  onSubmitted: (_) {
                    if (resultados.isNotEmpty) _abrir(resultados[sel]);
                  },
                  style: const TextStyle(fontSize: 16),
                  decoration: InputDecoration(
                    hintText: 'Referencia, autos, cliente, DNI, contraparte…',
                    prefixIcon: const Icon(Icons.search),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.all(18),
                  ),
                ),
              ),
              const Divider(),
              if (_q.trim().isNotEmpty && resultados.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('Sin resultados para «$_q»', style: TextStyle(color: t.tenue)),
                ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: resultados.length,
                  itemBuilder: (_, i) {
                    final r = resultados[i];
                    return ListTile(
                      selected: i == sel,
                      selectedTileColor: t.papel,
                      leading: Icon(r.icono, size: 20),
                      title: Text(r.titulo, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(r.detalle, maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () => _abrir(r),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
