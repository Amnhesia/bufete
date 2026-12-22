import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';
import '../calendario/plazo_tile.dart';
import '../expedientes/cej_panel.dart' show diasSinRevisarCej, tocaRevisarCej;

final _soloMiosProvider = NotifierProvider<_SoloMios, bool>(_SoloMios.new);

class _SoloMios extends Notifier<bool> {
  @override
  bool build() => false;
  void set(bool v) => state = v;
}

class InicioPage extends ConsumerWidget {
  const InicioPage({super.key});

  String _saludo(DateTime ahora) => switch (ahora.hour) {
        < 6 => 'Buenas noches',
        < 14 => 'Buenos días',
        < 21 => 'Buenas tardes',
        _ => 'Buenas noches',
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usuario = ref.watch(usuarioProvider)!;
    final ahora = DateTime.now();
    final ancho = MediaQuery.sizeOf(context).width >= 1180;

    final columnaPlazos = const _ProximosPlazos();
    final columnaActividad = const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [_RevisionCej(), _Actividad(), SizedBox(height: 20), _Correos()],
    );

    return Pagina(children: [
      Cabecera(
        '${_saludo(ahora)}, ${usuario.nombre.split(' ').first}',
        subtitulo: fechaLarga(ahora).replaceRange(0, 1, fechaLarga(ahora)[0].toUpperCase()),
      ),
      const _Indicadores(),
      const SizedBox(height: 20),
      if (ancho)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: columnaPlazos),
            const SizedBox(width: 20),
            Expanded(flex: 2, child: columnaActividad),
          ],
        )
      else ...[
        columnaPlazos,
        const SizedBox(height: 20),
        columnaActividad,
      ],
    ]);
  }
}

class _Indicadores extends ConsumerWidget {
  const _Indicadores();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final yo = ref.watch(usuarioProvider)!.id;
    final expedientes = ref.watch(expedientesProvider).value ?? const [];
    final plazos = ref.watch(plazosProvider).value ?? const [];
    final horas = ref.watch(horasProvider).value ?? const [];
    final hoy = soloDia(DateTime.now());
    final finSemana = hoy.add(Duration(days: 8 - hoy.weekday));

    final activos = expedientes.where((e) => e.activo).length;
    final semana = plazos
        .where((p) => !p.completado && !p.fecha.isBefore(hoy) && p.fecha.isBefore(finSemana))
        .length;
    final vencidos = plazos.where((p) => p.vencido()).length;
    final minutosMes = horas
        .where((h) => h.usuarioId == yo && h.fecha.year == hoy.year && h.fecha.month == hoy.month)
        .fold<int>(0, (s, h) => s + h.minutos);

    final tarjetas = [
      _Indicador('Expedientes activos', '$activos', onTap: () => context.go('/expedientes')),
      _Indicador('Plazos esta semana', '$semana', onTap: () => context.go('/calendario')),
      _Indicador('Vencidos sin cerrar', '$vencidos',
          color: vencidos > 0 ? t.alerta : null, onTap: () => context.go('/calendario')),
      _Indicador('Tus horas este mes', duracion(minutosMes), onTap: () => context.go('/horas')),
    ];

    return LayoutBuilder(builder: (context, c) {
      final n = c.maxWidth > 820 ? 4 : 2;
      final w = (c.maxWidth - (n - 1) * 14) / n;
      return Wrap(
        spacing: 14,
        runSpacing: 14,
        children: [for (final x in tarjetas) SizedBox(width: w, child: x)],
      );
    });
  }
}

class _Indicador extends StatelessWidget {
  const _Indicador(this.rotulo, this.valor, {this.color, this.onTap});

  final String rotulo;
  final String valor;
  final Color? color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(rotulo, style: TextStyle(color: t.tenue, fontSize: 13)),
              const SizedBox(height: 10),
              Text(valor,
                  style: TextStyle(
                    fontFamily: 'SourceSerif',
                    fontWeight: FontWeight.w600,
                    fontSize: 30,
                    height: 1,
                    color: color,
                  )),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProximosPlazos extends ConsumerWidget {
  const _ProximosPlazos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yo = ref.watch(usuarioProvider)!.id;
    final soloMios = ref.watch(_soloMiosProvider);
    final limite = soloDia(DateTime.now()).add(const Duration(days: 15));

    return Seccion(
      titulo: 'Próximos 14 días',
      relleno: false,
      accion: FilterChip(
        label: const Text('Solo míos'),
        selected: soloMios,
        onSelected: ref.read(_soloMiosProvider.notifier).set,
      ),
      child: Asincrono(ref.watch(plazosProvider), builder: (List<Plazo> plazos) {
        final lista = plazos
            .where((p) => !p.completado && p.fecha.isBefore(limite))
            .where((p) => !soloMios || p.responsableId == yo)
            .toList();
        if (lista.isEmpty) {
          return const Vacio('Nada pendiente en las próximas dos semanas.',
              icono: Icons.event_available_outlined);
        }
        return Column(children: [
          for (final (i, p) in lista.indexed) ...[
            if (i > 0) const Divider(indent: 12, endIndent: 12),
            PlazoTile(p),
          ],
        ]);
      }),
    );
  }
}

class _Actividad extends ConsumerWidget {
  const _Actividad();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final expedientes = ref.watch(expedientesPorIdProvider);
    final usuarios = ref.watch(usuariosPorIdProvider);

    return Seccion(
      titulo: 'Actividad reciente',
      relleno: false,
      child: Asincrono(ref.watch(actividadProvider), builder: (List<Actuacion> lista) {
        if (lista.isEmpty) return const Vacio('Todavía no hay actuaciones registradas.');
        return Column(children: [
          for (final a in lista.take(6))
            ListTile(
              onTap: () => context.go('/expedientes/${a.expedienteId}'),
              title: Text(a.texto, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                [
                  expedientes[a.expedienteId]?.referencia,
                  usuarios[a.autorId]?.nombre.split(' ').first,
                  relativo(a.fecha),
                ].nonNulls.join(' · '),
                style: TextStyle(color: t.tenue),
              ),
            ),
        ]);
      }),
    );
  }
}

class _Correos extends ConsumerWidget {
  const _Correos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    return Seccion(
      titulo: 'Últimos avisos enviados',
      relleno: false,
      child: Asincrono(ref.watch(notificacionesProvider(null)), builder: (List<Notificacion> lista) {
        if (lista.isEmpty) {
          return const Vacio('Los recordatorios por correo aparecerán aquí.',
              icono: Icons.mark_email_read_outlined);
        }
        return Column(children: [
          for (final n in lista.take(5))
            ListTile(
              leading: Icon(Icons.mail_outline, size: 18, color: t.tenue),
              title: Text(n.asunto, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('${n.destinatario} · ${relativo(n.enviada)}',
                  style: TextStyle(color: t.tenue)),
            ),
        ]);
      }),
    );
  }
}

/// Expedientes judiciales que llevan tiempo sin revisar en el CEJ.
class _RevisionCej extends ConsumerWidget {
  const _RevisionCej();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final cada = ref.watch(ajustesProvider).value?.cejDias ?? 7;
    final yo = ref.watch(usuarioProvider);
    final soloMios = ref.watch(_soloMiosProvider);
    final pendientes = (ref.watch(expedientesProvider).value ?? const <Expediente>[])
        .where((e) => tocaRevisarCej(e, cada) && (!soloMios || e.responsableId == yo?.id))
        .toList()
      // Primero los nunca revisados, luego los más antiguos.
      ..sort((a, b) => (diasSinRevisarCej(b) ?? 1 << 30).compareTo(diasSinRevisarCej(a) ?? 1 << 30));
    if (pendientes.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Seccion(
        titulo: 'Revisar en el CEJ (${pendientes.length})',
        relleno: false,
        child: Column(children: [
          for (final e in pendientes.take(6))
            ListTile(
              leading: Icon(Icons.gavel_outlined, size: 18, color: t.aviso),
              title: Text(e.titulo, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                [
                  e.autos ?? e.referencia,
                  switch (diasSinRevisarCej(e)) {
                    null => 'nunca revisado',
                    final d => 'hace $d días',
                  },
                ].join(' · '),
                style: TextStyle(color: t.tenue),
              ),
              onTap: () => context.go('/expedientes/${e.id}?ver=actuaciones'),
            ),
          if (pendientes.length > 6)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text('y ${pendientes.length - 6} más', style: TextStyle(color: t.tenue, fontSize: 13)),
            ),
        ]),
      ),
    );
  }
}
