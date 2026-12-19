import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';
import 'plazo_form.dart';

Color colorTipo(BuildContext context, TipoPlazo tipo) {
  final t = Tonos.of(context);
  return switch (tipo) {
    TipoPlazo.vencimiento => Theme.of(context).colorScheme.primary,
    TipoPlazo.audiencia => const Color(0xFF2F5D8A),
    TipoPlazo.reunion => t.ok,
    TipoPlazo.tarea => t.tenue,
  };
}

/// Color según lo cerca que está el plazo.
Color colorUrgencia(BuildContext context, Plazo p) {
  final t = Tonos.of(context);
  if (p.completado) return t.tenue;
  if (p.vencido()) return t.alerta;
  final dias = soloDia(p.fecha).difference(soloDia(DateTime.now())).inDays;
  if (dias <= 2) return t.aviso;
  return Theme.of(context).colorScheme.onSurface;
}

class PlazoTile extends ConsumerWidget {
  const PlazoTile(this.plazo, {super.key, this.mostrarExpediente = true});

  final Plazo plazo;
  final bool mostrarExpediente;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final exp = ref.watch(expedientesPorIdProvider)[plazo.expedienteId];
    final resp = ref.watch(usuariosPorIdProvider)[plazo.responsableId];
    final urgencia = colorUrgencia(context, plazo);

    final detalle = [
      if (!plazo.todoElDia) hora(plazo.fecha),
      if (mostrarExpediente && exp != null) exp.referencia,
      ?plazo.lugar,
      if (resp != null) resp.nombre.split(' ').first,
    ].join(' · ');

    return InkWell(
      onTap: () => editarPlazo(context, ref, plazo: plazo),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 46,
              child: Column(children: [
                Text('${plazo.fecha.day}',
                    style: TextStyle(
                        fontFamily: 'SourceSerif',
                        fontWeight: FontWeight.w600,
                        fontSize: 20,
                        height: 1,
                        color: urgencia)),
                Text(mesCorto(plazo.fecha).toUpperCase(),
                    style: TextStyle(fontSize: 11, color: t.tenue, letterSpacing: .5)),
              ]),
            ),
            Container(
              width: 3,
              height: 34,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: colorTipo(context, plazo.tipo),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    plazo.titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      decoration: plazo.completado ? TextDecoration.lineThrough : null,
                      color: plazo.completado ? t.tenue : null,
                    ),
                  ),
                  if (detalle.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(detalle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: t.tenue)),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (!plazo.completado)
              Text(relativo(plazo.fecha),
                  style: TextStyle(fontSize: 12.5, color: urgencia, fontWeight: FontWeight.w600)),
            _MenuPlazo(plazo),
          ],
        ),
      ),
    );
  }
}

class _MenuPlazo extends ConsumerWidget {
  const _MenuPlazo(this.plazo);

  final Plazo plazo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.read(repoProvider);
    return MenuAnchor(
      builder: (_, c, _) => IconButton(
        tooltip: 'Opciones',
        iconSize: 18,
        onPressed: () => c.isOpen ? c.close() : c.open(),
        icon: const Icon(Icons.more_vert),
      ),
      menuChildren: [
        MenuItemButton(
          leadingIcon: Icon(plazo.completado ? Icons.undo : Icons.check, size: 18),
          onPressed: () async {
            await intentar(context, () => repo.guardarPlazo(plazo.copyWith(completado: !plazo.completado)));
            ref.invalidate(plazosProvider);
          },
          child: Text(plazo.completado ? 'Marcar pendiente' : 'Marcar como hecho'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.edit_outlined, size: 18),
          onPressed: () => editarPlazo(context, ref, plazo: plazo),
          child: const Text('Editar'),
        ),
        if (plazo.expedienteId != null)
          MenuItemButton(
            leadingIcon: const Icon(Icons.folder_open_outlined, size: 18),
            onPressed: () => context.go('/expedientes/${plazo.expedienteId}'),
            child: const Text('Abrir expediente'),
          ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.delete_outline, size: 18),
          onPressed: () async {
            if (!await confirmar(context, 'Eliminar plazo', '«${plazo.titulo}» se borrará de la agenda.')) {
              return;
            }
            if (!context.mounted) return;
            await intentar(context, () => repo.eliminarPlazo(plazo.id));
            ref.invalidate(plazosProvider);
          },
          child: const Text('Eliminar'),
        ),
      ],
    );
  }
}
