import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app.dart';
import '../../core/config.dart';
import '../../core/tema.dart';
import '../../data/providers.dart';
import '../../data/seguimiento_cej.dart';
import '../../widgets/comunes.dart';
import '../calendario/plazo_form.dart';
import '../cej/actualizar_cej.dart';
import '../clientes/cliente_form.dart';
import '../expedientes/expediente_form.dart';
import 'buscador.dart';

class _Destino {
  const _Destino(this.ruta, this.titulo, this.icono, {this.soloAdmin = false});
  final String ruta;
  final String titulo;
  final IconData icono;
  final bool soloAdmin;
}

const _destinos = [
  _Destino('/', 'Inicio', Icons.space_dashboard_outlined),
  _Destino('/expedientes', 'Expedientes', Icons.folder_outlined),
  _Destino('/calendario', 'Agenda y plazos', Icons.event_outlined),
  _Destino('/cej', 'Seguimiento CEJ', Icons.gavel_outlined),
  _Destino('/clientes', 'Clientes', Icons.people_outline),
  _Destino('/escritos', 'Escritos', Icons.description_outlined),
  _Destino('/horas', 'Horas', Icons.schedule_outlined),
  _Destino('/usuarios', 'Usuarios', Icons.admin_panel_settings_outlined, soloAdmin: true),
  _Destino('/ajustes', 'Ajustes', Icons.tune),
];

class Shell extends ConsumerWidget {
  const Shell({super.key, required this.ubicacion, required this.child});

  final String ubicacion;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ancho = MediaQuery.sizeOf(context).width >= 1000;
    final atajos = {
      const SingleActivator(LogicalKeyboardKey.keyK, control: true): () => abrirBuscador(context),
      const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () => abrirBuscador(context),
    };

    return CallbackShortcuts(
      bindings: atajos,
      child: Focus(
        autofocus: true,
        child: Scaffold(
          drawer: ancho ? null : Drawer(width: 260, child: _Lateral(ubicacion: ubicacion)),
          body: Row(
            children: [
              if (ancho) SizedBox(width: 236, child: _Lateral(ubicacion: ubicacion)),
              Expanded(
                child: Column(
                  children: [
                    if (Config.modoDemo) const _BandaDemo(),
                    _BarraSuperior(conMenu: !ancho),
                    const Divider(),
                    Expanded(child: child),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Lateral extends ConsumerWidget {
  const _Lateral({required this.ubicacion});

  final String ubicacion;

  bool _activo(String ruta) => ruta == '/' ? ubicacion == '/' : ubicacion.startsWith(ruta);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final usuario = ref.watch(usuarioProvider);
    final despacho = ref.watch(ajustesProvider.select((a) => a.value?.despacho)) ?? '';
    final plazosHoy = ref.watch(plazosProvider.select((p) =>
        p.value?.where((x) => !x.completado && x.vencido()).length ?? 0));
    final cada = ref.watch(ajustesProvider.select((a) => a.value?.cejDias ?? 7));
    final porRevisar = ref.watch(expedientesProvider.select((x) =>
        x.value?.where((e) => tocaRevisarCej(e, cada)).length ?? 0));

    return Material(
      color: t.barra,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 26, 16, 26),
              child: Row(children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    border: Border.all(color: const Color(0xFFB98A8F), width: 1.2),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text('§',
                      style: TextStyle(
                          fontFamily: 'SourceSerif', fontSize: 18, color: Color(0xFFE6C9CC))),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(despacho,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontFamily: 'SourceSerif',
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                          height: 1.25,
                          color: Colors.white)),
                ),
              ]),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                children: [
                  for (final d in _destinos)
                    if (!d.soloAdmin || (usuario?.esAdmin ?? false))
                      _ItemLateral(
                        destino: d,
                        activo: _activo(d.ruta),
                        contador: switch (d.ruta) {
                          '/calendario' => plazosHoy,
                          '/cej' => porRevisar,
                          _ => 0,
                        },
                        // Lo vencido, en rojo; lo que solo toca revisar, en ámbar.
                        colorContador: d.ruta == '/cej' ? const Color(0xFFA86400) : const Color(0xFFB3261E),
                      ),
                ],
              ),
            ),
            if (usuario != null)
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Avatar(usuario.nombre, radio: 16),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(usuario.nombre,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontSize: 13)),
                        Text(usuario.rol.etiqueta, style: TextStyle(color: t.barraTexto, fontSize: 12)),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar sesión',
                    color: t.barraTexto,
                    iconSize: 19,
                    onPressed: () => ref.read(repoProvider).cerrarSesion(),
                    icon: const Icon(Icons.logout),
                  ),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}

class _ItemLateral extends StatelessWidget {
  const _ItemLateral({
    required this.destino,
    required this.activo,
    required this.contador,
    required this.colorContador,
  });

  final _Destino destino;
  final bool activo;
  final int contador;
  final Color colorContador;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final color = activo ? Colors.white : t.barraTexto;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: activo ? Colors.white.withValues(alpha: .08) : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () {
            Scaffold.maybeOf(context)?.closeDrawer();
            context.go(destino.ruta);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                    color: activo ? const Color(0xFFC98990) : Colors.transparent, width: 2),
              ),
            ),
            child: Row(children: [
              Icon(destino.icono, size: 19, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(destino.titulo,
                    style: TextStyle(
                        color: color, fontWeight: activo ? FontWeight.w600 : FontWeight.w400)),
              ),
              if (contador > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: colorContador, borderRadius: BorderRadius.circular(8)),
                  child: Text('$contador',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _BarraSuperior extends ConsumerWidget {
  const _BarraSuperior({required this.conMenu});

  final bool conMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final oscuro = ref.watch(modoOscuroProvider) == ThemeMode.dark;
    final estrecho = MediaQuery.sizeOf(context).width < 600;

    return Container(
      height: 60,
      color: Theme.of(context).colorScheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: [
        if (conMenu)
          IconButton(
            tooltip: 'Menú',
            onPressed: () => Scaffold.of(context).openDrawer(),
            icon: const Icon(Icons.menu),
          ),
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: InkWell(
                onTap: () => abrirBuscador(context),
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  height: 38,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: t.papel,
                    border: Border.all(color: t.linea),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(children: [
                    Icon(Icons.search, size: 18, color: t.tenue),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(estrecho ? 'Buscar' : 'Buscar expediente, cliente o plazo',
                          overflow: TextOverflow.ellipsis, style: TextStyle(color: t.tenue)),
                    ),
                    if (!estrecho)
                      Text('Ctrl K', style: TextStyle(color: t.tenue, fontSize: 12)),
                  ]),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: oscuro ? 'Tema claro' : 'Tema oscuro',
          onPressed: () => ref.read(modoOscuroProvider.notifier).alternar(),
          icon: Icon(oscuro ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
        ),
        const SizedBox(width: 4),
        MenuAnchor(
          alignmentOffset: const Offset(0, 6),
          builder: (context, c, _) => estrecho
              ? IconButton.filled(
                  tooltip: 'Nuevo', onPressed: () => c.isOpen ? c.close() : c.open(),
                  icon: const Icon(Icons.add))
              : FilledButton.icon(
                  onPressed: () => c.isOpen ? c.close() : c.open(),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Nuevo'),
                ),
          menuChildren: [
            MenuItemButton(
              leadingIcon: const Icon(Icons.folder_outlined, size: 18),
              onPressed: () => editarExpediente(context, ref),
              child: const Text('Expediente'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.gavel_outlined, size: 18),
              onPressed: () => agregarDesdeCej(context, ref),
              child: const Text('Expediente desde el CEJ'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.event_outlined, size: 18),
              onPressed: () => editarPlazo(context, ref),
              child: const Text('Plazo o cita'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.person_add_alt, size: 18),
              onPressed: () => editarCliente(context, ref),
              child: const Text('Cliente'),
            ),
            MenuItemButton(
              leadingIcon: const Icon(Icons.edit_document, size: 18),
              onPressed: () => context.go('/escritos/nuevo'),
              child: const Text('Escrito desde plantilla'),
            ),
          ],
        ),
      ]),
    );
  }
}

class _BandaDemo extends StatelessWidget {
  const _BandaDemo();

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    return Container(
      width: double.infinity,
      color: t.aviso.withValues(alpha: .12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Text(
        'Modo demostración: los datos se guardan en este navegador y los correos no se envían.',
        style: TextStyle(fontSize: 12.5, color: t.aviso),
        textAlign: TextAlign.center,
      ),
    );
  }
}

