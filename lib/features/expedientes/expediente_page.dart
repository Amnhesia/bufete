import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cej.dart';
import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';
import '../calendario/plazo_form.dart';
import '../calendario/plazo_tile.dart';
import '../cej/actualizar_cej.dart';
import '../horas/horas_form.dart';
import 'analisis_panel.dart';
import 'archivos_actuado.dart';
import 'archivos_tab.dart';
import 'cej_panel.dart';
import 'enlace_cliente.dart';
import 'estado.dart';
import 'expediente_form.dart';
import 'notificar_dialog.dart';

/// Pestañas de la ficha, en orden; el nombre sirve en `?ver=`.
const pestanasExpediente = ['resumen', 'plazos', 'actuaciones', 'archivos', 'escritos', 'horas'];

class ExpedientePage extends ConsumerWidget {
  const ExpedientePage({super.key, required this.id, this.ver});

  final String id;

  /// Pestaña con la que se abre.
  final String? ver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(expedientesProvider);
    final e = ref.watch(expedientesPorIdProvider)[id];
    if (e == null) {
      return estado.isLoading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : Pagina(children: [
              Vacio('Este expediente no existe o se ha eliminado.',
                  accion: OutlinedButton(
                      onPressed: () => context.go('/expedientes'),
                      child: const Text('Volver a expedientes'))),
            ]);
    }
    return _Ficha(e, inicial: pestanasExpediente.indexOf(ver ?? '').clamp(0, pestanasExpediente.length - 1));
  }
}

class _Ficha extends ConsumerWidget {
  const _Ficha(this.e, {this.inicial = 0});

  final Expediente e;
  final int inicial;

  Future<void> _eliminar(BuildContext context, WidgetRef ref) async {
    final ok = await confirmar(context, 'Eliminar expediente',
        'Se borrará ${e.referencia} junto con sus plazos, actuaciones, horas, escritos y archivos. '
        'Si solo quieres cerrarlo, mejor archívalo.');
    if (!ok || !context.mounted) return;
    if (await intentar(context, () => ref.read(repoProvider).eliminarExpediente(e.id))) {
      ref.invalidate(expedientesProvider);
      ref.invalidate(plazosProvider);
      if (context.mounted) context.go('/expedientes');
    }
  }

  Future<void> _archivar(BuildContext context, WidgetRef ref) async {
    final nuevo = e.activo ? EstadoExpediente.archivado : EstadoExpediente.abierto;
    await intentar(context, () => ref.read(repoProvider).guardarExpediente(e.copyWith(estado: nuevo)),
        hecho: e.activo ? 'Expediente archivado' : 'Expediente reabierto');
    ref.invalidate(expedientesProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final cliente = ref.watch(clientesPorIdProvider)[e.clienteId];
    final usuario = ref.watch(usuarioProvider)!;

    return DefaultTabController(
      length: pestanasExpediente.length,
      initialIndex: inicial,
      child: Pagina(children: [
        TextButton.icon(
          style: TextButton.styleFrom(
              alignment: Alignment.centerLeft, padding: EdgeInsets.zero, foregroundColor: t.tenue),
          onPressed: () => context.go('/expedientes'),
          icon: const Icon(Icons.arrow_back, size: 16),
          label: const Text('Expedientes'),
        ),
        const SizedBox(height: 4),
        Row(children: [
          Text(e.referencia,
              style: TextStyle(color: t.tenue, fontWeight: FontWeight.w600, letterSpacing: .3)),
          const SizedBox(width: 10),
          EtiquetaEstado(e.estado),
        ]),
        Cabecera(
          e.titulo,
          subtitulo: [cliente?.nombre, e.organo].nonNulls.join(' — '),
          acciones: [
            if (e.activo && NumeroCej.leer(e.autos) != null)
              OutlinedButton.icon(
                onPressed: () => actualizarDesdeCej(context, ref, [e]),
                icon: const Icon(Icons.sync, size: 18),
                label: const Text('Actualizar del CEJ'),
              ),
            OutlinedButton.icon(
              onPressed: () => editarExpediente(context, ref, expediente: e),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Editar'),
            ),
            OutlinedButton.icon(
              onPressed: () => context.go('/escritos/nuevo?expediente=${e.id}'),
              icon: const Icon(Icons.edit_document, size: 18),
              label: const Text('Redactar escrito'),
            ),
            if (cliente?.email != null)
              OutlinedButton.icon(
                onPressed: () => notificarCliente(context, e, cliente!),
                icon: const Icon(Icons.mail_outline, size: 18),
                label: const Text('Escribir al cliente'),
              ),
            MenuAnchor(
              builder: (_, c, _) => IconButton.outlined(
                tooltip: 'Más',
                onPressed: () => c.isOpen ? c.close() : c.open(),
                icon: const Icon(Icons.more_horiz),
              ),
              menuChildren: [
                MenuItemButton(
                  leadingIcon: const Icon(Icons.link, size: 18),
                  onPressed: () => gestionarEnlace(context, e),
                  child: const Text('Enlace para el cliente'),
                ),
                MenuItemButton(
                  leadingIcon: Icon(e.activo ? Icons.archive_outlined : Icons.unarchive_outlined, size: 18),
                  onPressed: () => _archivar(context, ref),
                  child: Text(e.activo ? 'Archivar' : 'Reabrir'),
                ),
                if (usuario.esAdmin)
                  MenuItemButton(
                    leadingIcon: Icon(Icons.delete_outline, size: 18, color: t.alerta),
                    onPressed: () => _eliminar(context, ref),
                    child: Text('Eliminar', style: TextStyle(color: t.alerta)),
                  ),
              ],
            ),
          ],
        ),
        const TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(text: 'Resumen'),
            Tab(text: 'Plazos'),
            Tab(text: 'Actuaciones'),
            Tab(text: 'Archivos'),
            Tab(text: 'Escritos'),
            Tab(text: 'Horas'),
          ],
        ),
        const SizedBox(height: 20),
        Builder(builder: (context) {
          final tabs = DefaultTabController.of(context);
          return ListenableBuilder(
            listenable: tabs,
            builder: (_, _) => switch (tabs.index) {
              0 => _Resumen(e, verActuaciones: () => tabs.animateTo(2)),
              1 => _Plazos(e),
              2 => _Actuaciones(e),
              3 => ArchivosExpediente(e),
              4 => _Escritos(e),
              _ => _Horas(e),
            },
          );
        }),
      ]),
    );
  }
}

class _Resumen extends ConsumerWidget {
  const _Resumen(this.e, {required this.verActuaciones});

  final Expediente e;
  final VoidCallback verActuaciones;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final cliente = ref.watch(clientesPorIdProvider)[e.clienteId];
    final resp = ref.watch(usuariosPorIdProvider)[e.responsableId];
    final horas = (ref.watch(horasProvider).value ?? const <RegistroHoras>[])
        .where((h) => h.expedienteId == e.id);
    final minutos = horas.fold<int>(0, (s, h) => s + h.minutos);
    final pendientes = (ref.watch(plazosProvider).value ?? const <Plazo>[])
        .where((p) => p.expedienteId == e.id && !p.completado)
        .toList();
    final ancho = MediaQuery.sizeOf(context).width >= 1100;

    final datos = Seccion(
      titulo: 'Datos del procedimiento',
      child: Rejilla(children: [
        Dato('N° de expediente', e.autos),
        Dato('Juzgado o entidad', e.organo),
        Dato('Especialista', e.especialista),
        Dato('Proceso', e.procedimiento),
        Dato('Parte contraria', e.contraparte),
        Dato('Materia', e.materia),
        Dato('Responsable', resp?.nombre),
        Dato('Apertura', fecha(e.apertura)),
        Dato('Honorarios pactados', e.honorarios == null ? null : moneda(e.honorarios!)),
        if (e.notas != null) Dato('Notas', e.notas),
      ]),
    );

    final lateral = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Seccion(
          titulo: 'Cliente',
          accion: cliente == null
              ? null
              : TextButton(onPressed: () => context.go('/clientes/${cliente.id}'), child: const Text('Ver ficha')),
          child: cliente == null
              ? const Text('—')
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(cliente.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  for (final v in [cliente.documento, cliente.email, cliente.telefono, cliente.domicilio])
                    if (v != null) Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: SelectableText(v, style: TextStyle(color: t.tenue)),
                    ),
                ]),
        ),
        const SizedBox(height: 20),
        _EnlaceResumen(e),
        const SizedBox(height: 20),
        Seccion(
          titulo: 'Tiempo dedicado',
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(duracion(minutos),
                style: const TextStyle(fontFamily: 'SourceSerif', fontSize: 26, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(
              e.honorarios != null && minutos > 0
                  ? 'Equivale a ${moneda(e.honorarios! / (minutos / 60))}/h sobre los honorarios pactados'
                  : '${horas.length} registros',
              style: TextStyle(color: t.tenue, fontSize: 13),
            ),
          ]),
        ),
      ],
    );

    final proximos = Seccion(
      titulo: 'Pendiente',
      relleno: false,
      accion: TextButton.icon(
        onPressed: () => editarPlazo(context, ref, expedienteId: e.id),
        icon: const Icon(Icons.add, size: 16),
        label: const Text('Plazo'),
      ),
      child: pendientes.isEmpty
          ? const Vacio('No hay plazos pendientes.', icono: Icons.event_available_outlined)
          : Column(children: [
              for (final (i, p) in pendientes.take(5).indexed) ...[
                if (i > 0) const Divider(indent: 12, endIndent: 12),
                PlazoTile(p, mostrarExpediente: false),
              ],
            ]),
    );

    final analisis = ResumenAnalisis(e, onVer: verActuaciones);
    if (!ancho) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        analisis, proximos, const SizedBox(height: 20), datos, const SizedBox(height: 20), lateral,
      ]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        flex: 3,
        child: Column(children: [analisis, proximos, const SizedBox(height: 20), datos]),
      ),
      const SizedBox(width: 20),
      Expanded(flex: 2, child: lateral),
    ]);
  }
}

class _Plazos extends ConsumerWidget {
  const _Plazos(this.e);

  final Expediente e;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Asincrono(ref.watch(plazosProvider), builder: (List<Plazo> todos) {
      final lista = todos.where((p) => p.expedienteId == e.id).toList();
      final pendientes = lista.where((p) => !p.completado).toList();
      final hechos = lista.where((p) => p.completado).toList().reversed.toList();
      Widget bloque(String titulo, List<Plazo> ps, {Widget? accion}) => Seccion(
            titulo: titulo,
            relleno: false,
            accion: accion,
            child: ps.isEmpty
                ? const Vacio('Nada por aquí.', icono: Icons.event_available_outlined)
                : Column(children: [
                    for (final (i, p) in ps.indexed) ...[
                      if (i > 0) const Divider(indent: 12, endIndent: 12),
                      PlazoTile(p, mostrarExpediente: false),
                    ],
                  ]),
          );
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        bloque('Pendientes', pendientes,
            accion: FilledButton.tonalIcon(
              onPressed: () => editarPlazo(context, ref, expedienteId: e.id),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Añadir plazo'),
            )),
        if (hechos.isNotEmpty) ...[const SizedBox(height: 20), bloque('Cumplidos', hechos)],
      ]);
    });
  }
}

class _Actuaciones extends ConsumerStatefulWidget {
  const _Actuaciones(this.e);

  final Expediente e;

  @override
  ConsumerState<_Actuaciones> createState() => _ActuacionesState();
}

class _ActuacionesState extends ConsumerState<_Actuaciones> {
  final _texto = TextEditingController();
  bool _guardando = false;
  bool _visible = false;

  /// Un proceso largo trae cientos de actuados: se enseñan por tandas.
  static const _tanda = 40;
  int _cuantos = _tanda;
  bool _soloConArchivo = false;

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _anadir() async {
    final texto = _texto.text.trim();
    if (texto.isEmpty) return;
    setState(() => _guardando = true);
    final autor = ref.read(usuarioProvider)?.id;
    final ok = await cambiarConAgenda(context, widget.e.id, (repo) => repo.guardarActuacion(Actuacion(
          id: repo.nuevoId(),
          expedienteId: widget.e.id,
          fecha: DateTime.now(),
          texto: texto,
          autorId: autor,
          visibleCliente: _visible,
        )));
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok) {
      _texto.clear();
      setState(() => _visible = false);
    }
  }

  Future<void> _alternarVisible(Actuacion a) async {
    await intentar(context, () => ref.read(repoProvider).guardarActuacion(a.copyWith(visibleCliente: !a.visibleCliente)));
    ref.invalidate(actuacionesProvider(widget.e.id));
  }

  @override
  Widget build(BuildContext context) {
    final numero = NumeroCej.leer(widget.e.autos);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.e.activo) ...[PanelAnalisis(widget.e), const SizedBox(height: 20)],
      if (numero != null) ...[PanelCej(widget.e, numero), const SizedBox(height: 20)],
      _historial(context),
    ]);
  }

  Widget _historial(BuildContext context) {
    final t = Tonos.of(context);
    final usuarios = ref.watch(usuariosPorIdProvider);
    return Seccion(
      titulo: 'Historial del asunto',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: TextField(
              controller: _texto,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(
                  hintText: 'Anota una actuación: llamada, notificación recibida, escrito presentado…'),
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            tooltip: _visible ? 'La verá el cliente en su enlace' : 'Solo para el estudio',
            isSelected: _visible,
            onPressed: () => setState(() => _visible = !_visible),
            icon: const Icon(Icons.visibility_off_outlined),
            selectedIcon: const Icon(Icons.visibility_outlined),
          ),
          const SizedBox(width: 4),
          FilledButton(onPressed: _guardando ? null : _anadir, child: const Text('Anotar')),
        ]),
        const SizedBox(height: 18),
        Asincrono(ref.watch(actuacionesProvider(widget.e.id)), builder: (List<Actuacion> todas) {
          if (todas.isEmpty) return const Vacio('Sin actuaciones todavía.');
          final archivos = ref.watch(archivosPorActuadoProvider(widget.e.id));
          final conArchivo = [for (final a in todas) if (archivos?.containsKey(a.id) ?? false) a];
          final filtrado = _soloConArchivo && conArchivo.isNotEmpty;
          final lista = filtrado ? conArchivo : todas;
          // Si no se vio ninguno, puede ser que no se reconozca el botón del CEJ.
          final seVieron = todas.any((a) => a.faltaArchivo || a.documento == ArchivoEnCej.traido);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (archivos != null)
              ResumenArchivos(
                actos: todas,
                conArchivo: conArchivo.length,
                filtrado: filtrado,
                alFiltrar: (v) => setState(() => _soloConArchivo = v),
              ),
            for (final (i, a) in lista.take(_cuantos).indexed)
              IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SizedBox(
                    width: 20,
                    child: Column(children: [
                      Container(
                        margin: const EdgeInsets.only(top: 5),
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == 0 ? Theme.of(context).colorScheme.primary : t.linea,
                        ),
                      ),
                      if (i < lista.length - 1)
                        Expanded(child: Container(width: 1, color: t.linea)),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        SelectableText(a.texto),
                        const SizedBox(height: 3),
                        Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          Text(
                            [fechaCorta(a.fecha), usuarios[a.autorId]?.nombre].nonNulls.join(' · '),
                            style: TextStyle(fontSize: 12, color: t.tenue),
                          ),
                          if (a.delCej) Etiqueta('CEJ', color: t.tenue),
                          if (a.delCej &&
                              !a.faltaArchivo &&
                              a.documento != ArchivoEnCej.traido &&
                              !conArchivo.contains(a)) ...[
                            if (a.documento == ArchivoEnCej.ninguno && seVieron)
                              Text('Sin archivo en el CEJ', style: TextStyle(fontSize: 12, color: t.tenue)),
                            AdjuntarActuado(a),
                          ],
                          if (a.visibleCliente) Etiqueta('Lo ve el cliente', color: t.ok),
                        ]),
                        LineaLectura(widget.e, a),
                        ArchivosActuado(a),
                      ]),
                    ),
                  ),
                  IconButton(
                    tooltip: a.visibleCliente ? 'Ocultar al cliente' : 'Mostrar al cliente',
                    iconSize: 16,
                    color: a.visibleCliente ? t.ok : t.tenue,
                    onPressed: () => _alternarVisible(a),
                    icon: Icon(a.visibleCliente ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                  ),
                  IconButton(
                    tooltip: 'Borrar',
                    iconSize: 16,
                    color: t.tenue,
                    onPressed: () async {
                      if (!await confirmar(context, 'Borrar actuación', a.texto)) return;
                      if (!context.mounted) return;
                      await intentar(context, () => ref.read(repoProvider).eliminarActuacion(a.id));
                      ref.invalidate(actuacionesProvider(widget.e.id));
                      // Su archivo, si tenía, queda suelto en el expediente.
                      ref.invalidate(archivosProvider);
                      ref.invalidate(actividadProvider);
                    },
                    icon: const Icon(Icons.close),
                  ),
                ]),
              ),
            if (lista.length > _cuantos)
              TextButton(
                onPressed: () => setState(() => _cuantos += _tanda),
                child: Text('Ver anteriores (quedan ${lista.length - _cuantos})'),
              ),
          ]);
        }),
      ]),
    );
  }
}

class _Escritos extends ConsumerWidget {
  const _Escritos(this.e);

  final Expediente e;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    return Seccion(
      titulo: 'Escritos generados',
      relleno: false,
      accion: FilledButton.tonalIcon(
        onPressed: () => context.go('/escritos/nuevo?expediente=${e.id}'),
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Nuevo escrito'),
      ),
      child: Asincrono(ref.watch(escritosProvider(e.id)), builder: (List<Escrito> lista) {
        if (lista.isEmpty) {
          return const Vacio('Aún no se ha redactado ningún escrito para este asunto.',
              icono: Icons.description_outlined);
        }
        return Column(children: [
          for (final (i, x) in lista.indexed) ...[
            if (i > 0) const Divider(),
            ListTile(
              leading: Icon(Icons.description_outlined, color: t.tenue),
              title: Text(x.titulo),
              subtitle: Text(fecha(x.creado)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('/escritos/nuevo?escrito=${x.id}'),
            ),
          ],
        ]);
      }),
    );
  }
}

class _Horas extends ConsumerWidget {
  const _Horas(this.e);

  final Expediente e;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final usuarios = ref.watch(usuariosPorIdProvider);
    return Seccion(
      titulo: 'Registro de horas',
      relleno: false,
      accion: FilledButton.tonalIcon(
        onPressed: () => registrarHoras(context, expedienteId: e.id),
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Registrar'),
      ),
      child: Asincrono(ref.watch(horasProvider), builder: (List<RegistroHoras> todas) {
        final lista = todas.where((h) => h.expedienteId == e.id).toList();
        if (lista.isEmpty) return const Vacio('No hay tiempo registrado.', icono: Icons.timer_outlined);
        final total = lista.fold<int>(0, (s, h) => s + h.minutos);
        return Column(children: [
          for (final h in lista) ...[
            ListTile(
              title: Text(h.concepto),
              subtitle: Text([fechaCorta(h.fecha), usuarios[h.usuarioId]?.nombre, if (!h.facturable) 'No facturable']
                  .nonNulls
                  .join(' · ')),
              trailing: Text(duracion(h.minutos), style: const TextStyle(fontWeight: FontWeight.w600)),
              onTap: () => registrarHoras(context, registro: h, expedienteId: e.id),
            ),
            const Divider(),
          ],
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Text('Total', style: TextStyle(color: t.tenue)),
              const Spacer(),
              Text(duracion(total), style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
        ]);
      }),
    );
  }
}

class _EnlaceResumen extends ConsumerWidget {
  const _EnlaceResumen(this.e);

  final Expediente e;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final vigente = ref.watch(enlacesProvider(e.id)).value?.where((l) => l.vigente()).firstOrNull;
    return Seccion(
      titulo: 'Enlace para el cliente',
      accion: TextButton(
        onPressed: () => gestionarEnlace(context, e),
        child: Text(vigente == null ? 'Crear' : 'Gestionar'),
      ),
      child: Text(
        vigente == null
            ? 'Sin enlace. Crea uno para que el cliente consulte el estado del asunto sin llamar.'
            : vigente.accesos == 0
                ? 'Activo. El cliente aún no lo ha abierto.'
                : 'Activo. Abierto ${vigente.accesos == 1 ? '1 vez' : '${vigente.accesos} veces'}'
                    '${vigente.ultimoAcceso == null ? '' : ', la última ${relativo(vigente.ultimoAcceso!.toLocal())}'}.',
        style: TextStyle(color: vigente == null ? t.tenue : null),
      ),
    );
  }
}
