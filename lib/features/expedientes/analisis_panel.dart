import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analisis/agenda.dart';
import '../../core/analisis/analisis.dart';
import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/novedades.dart';
import '../../data/providers.dart';
import '../../data/repositorio.dart';
import '../../widgets/campo_fecha.dart';
import '../../widgets/comunes.dart';
import '../calendario/plazo_tile.dart';
import 'cej_panel.dart';

/// Hace un cambio en el expediente, pone la agenda al día y dice qué pasó.
Future<bool> cambiarConAgenda(
  BuildContext context,
  String expedienteId,
  Future<void> Function(Repositorio repo) cambio, {
  String? hecho,
}) async {
  // A través del contenedor: lo que lanzó la acción puede haber desaparecido.
  final c = ProviderScope.containerOf(context, listen: false);
  final repo = c.read(repoProvider);
  var n = const Novedades();
  final ok = await intentar(context, () async {
    n = await conAgenda(repo, expedienteId, () => cambio(repo), autorId: c.read(usuarioProvider)?.id);
  });
  if (!ok) return false;
  refrescarCej(c, expedienteId);
  if (!context.mounted) return true;
  if (n.error != null) {
    aviso(context, 'Se guardó, pero la agenda no se pudo cambiar: ${n.error}', error: true);
  } else {
    final texto = [?hecho, ?resumenAgenda(n.agenda)].join('. ');
    if (texto.isNotEmpty) aviso(context, texto);
  }
  return true;
}

/// Los plazos de un expediente.
List<Plazo> _agendaDe(WidgetRef ref, String id) => [
  for (final p in ref.watch(plazosProvider).value ?? const <Plazo>[])
    if (p.expedienteId == id) p,
];

/// Deberes por hacer y, aparte, los que la agenda ya da por hechos.
({List<Deber> porHacer, List<(Deber, Plazo)> atendidos}) _repartir(Analisis a, List<Plazo> agenda) {
  final porHacer = <Deber>[], atendidos = <(Deber, Plazo)>[];
  for (final d in a.pendientes) {
    final ya = enAgenda(d, agenda);
    if (ya != null && ya.plazo.completado) {
      atendidos.add((d, ya.plazo));
    } else {
      porHacer.add(d);
    }
  }
  return (porHacer: porHacer, atendidos: atendidos);
}

/// Qué dicen los actuados, en qué punto está el proceso y qué toca hacer.
class PanelAnalisis extends ConsumerWidget {
  const PanelAnalisis(this.e, {super.key});

  final Expediente e;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    ref.watch(lecturaArchivosProvider(e.id));
    final a = ref.watch(analisisProvider(e.id));
    if (a == null || !e.activo) return const SizedBox.shrink();
    final agenda = _agendaDe(ref, e.id);
    final ultimo = a.ultimo;

    if (ultimo == null) {
      return Seccion(
        titulo: 'Qué toca hacer',
        child: Text(
          'Con los actuados del expediente aquí verás en qué etapa está, qué toca hacer y hasta cuándo. '
          'Actualízalo desde el CEJ o anota lo que se notifique.',
          style: TextStyle(color: t.tenue),
        ),
      );
    }

    final (:porHacer, :atendidos) = _repartir(a, agenda);
    final obligados = porHacer.where((d) => !d.opcional).toList();
    final opcionales = porHacer.where((d) => d.opcional).toList();
    final sobran = sobrantes(a, agenda);

    return Seccion(
      titulo: 'Qué toca hacer',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Situacion(e, a),
          const SizedBox(height: 14),
          _Ultimo(ultimo),
          for (final x in a.avisos) _Aviso(x),
          const SizedBox(height: 18),
          if (obligados.isEmpty)
            Row(
              children: [
                Icon(Icons.check_circle_outline, size: 18, color: t.ok),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    a.faltaPosicion
                        ? 'Di a quién defiendes para saber qué plazos son tuyos.'
                        : 'No se ve ningún plazo pendiente de tu parte.',
                  ),
                ),
              ],
            ),
          for (final (i, d) in obligados.indexed) ...[
            if (i > 0) const Divider(height: 28),
            _FilaDeber(e, d, enAgenda(d, agenda)),
          ],
          if (opcionales.isNotEmpty) ...[
            _Rotulo('También puedes'),
            for (final (i, d) in opcionales.indexed) ...[
              if (i > 0) const Divider(height: 28),
              _FilaDeber(e, d, enAgenda(d, agenda)),
            ],
          ],
          if (a.contraparte.isNotEmpty) ...[
            _Rotulo('Plazos de la otra parte'),
            for (final d in a.contraparte)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '${d.titulo}: ${d.vence == null ? 'la sumilla no da el plazo' : '${d.estado == EstadoDeber.porVerificar || d.estado == EstadoDeber.vencido ? 'venció' : 'vence'} el ${fecha(d.vence!)}'
                            '${d.porConfirmar ? ', contado desde la resolución' : ''}'}.',
                ),
              ),
          ],
          _Rotulo('Qué viene después'),
          Text(a.espera),
          if (sobran.isNotEmpty) ...[
            _Rotulo('Ya no hacen falta en la agenda'),
            for (final s in sobran) _FilaSobrante(s),
          ],
          if (atendidos.isNotEmpty) ...[_Rotulo('Atendido'), for (final (d, p) in atendidos) _FilaAtendida(d, p)],
          const SizedBox(height: 16),
          Text(
            'Sale de leer las sumillas con los plazos de cada proceso. La sumilla no siempre lo dice todo: '
            'antes de fiarte de una fecha, mira la resolución y la cédula.',
            style: TextStyle(fontSize: 12.5, color: t.tenue),
          ),
        ],
      ),
    );
  }
}

/// Lo mismo en corto, para la portada del expediente.
class ResumenAnalisis extends ConsumerWidget {
  const ResumenAnalisis(this.e, {super.key, required this.onVer});

  final Expediente e;
  final VoidCallback onVer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(analisisProvider(e.id));
    final ultimo = a?.ultimo;
    if (a == null || ultimo == null || !e.activo) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Seccion(
        titulo: 'Qué toca hacer',
        accion: TextButton(onPressed: onVer, child: const Text('Ver detalle')),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [_Situacion(e, a), const SizedBox(height: 14), _Ultimo(ultimo), PasosBreves(e.id)],
        ),
      ),
    );
  }
}

/// Los próximos pasos en una línea cada uno.
class PasosBreves extends ConsumerWidget {
  const PasosBreves(this.expedienteId, {super.key, this.limite = 4});

  final String expedienteId;
  final int limite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(analisisProvider(expedienteId));
    if (a == null) return const SizedBox.shrink();
    final t = Tonos.of(context);
    final agenda = _agendaDe(ref, expedienteId);
    final pasos = _repartir(a, agenda).porHacer.where((d) => !d.opcional).toList();
    if (pasos.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(
          a.faltaPosicion ? 'Falta saber a quién defiendes.' : 'Nada pendiente de tu parte. ${a.espera}',
          style: TextStyle(color: t.tenue),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final d in pasos.take(limite))
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Dia(d),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d.titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(_cuando(d), style: TextStyle(fontSize: 13, color: _color(context, d))),
                    ],
                  ),
                ),
                if (enAgenda(d, agenda) != null)
                  Tooltip(
                    message: 'En la agenda',
                    child: Icon(Icons.event_available_outlined, size: 18, color: t.ok),
                  ),
              ],
            ),
          ),
        if (pasos.length > limite)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('…y ${pasos.length - limite} más.', style: TextStyle(color: t.tenue)),
          ),
      ],
    );
  }
}

/// Etapa, vía y de qué lado está el cliente.
class _Situacion extends StatelessWidget {
  const _Situacion(this.e, this.a);

  final Expediente e;
  final Analisis a;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final p = a.posicion;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Etiqueta(a.etapa.etiqueta, color: Theme.of(context).colorScheme.primary),
            Text(
              '${a.via.via.etiqueta}${a.via.segura ? '' : ' (deducido: compruébalo)'}',
              style: TextStyle(fontSize: 13, color: t.tenue),
            ),
            if (p != null && a.posicionDeducida == null) SelectorPosicion(e, a),
          ],
        ),
        if (p == null || a.posicionDeducida != null) ...[const SizedBox(height: 12), PreguntaPosicion(e, a)],
      ],
    );
  }
}

Future<void> _guardarPosicion(BuildContext context, Expediente e, Analisis a, Posicion p) => cambiarConAgenda(
  context,
  e.id,
  (repo) => repo.guardarExpediente(e.copyWith(posicion: p)),
  hecho: 'Defiendes ${conPreposicion('a', nombreParte(a.via.via, p))}',
);

/// «Defiendes a: Demandado», para cambiarlo.
class SelectorPosicion extends StatelessWidget {
  const SelectorPosicion(this.e, this.a, {super.key});

  final Expediente e;
  final Analisis a;

  @override
  Widget build(BuildContext context) => MenuAnchor(
    builder: (_, c, _) => TextButton(
      style: TextButton.styleFrom(
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
      onPressed: () => c.isOpen ? c.close() : c.open(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Defiendes a: ${nombrePosicion(a.via.via, a.posicion!)}', style: const TextStyle(fontSize: 13)),
          const Icon(Icons.arrow_drop_down, size: 18),
        ],
      ),
    ),
    menuChildren: [
      for (final p in Posicion.values)
        MenuItemButton(
          leadingIcon: Icon(p == a.posicion ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 18),
          onPressed: p == a.posicion ? null : () => _guardarPosicion(context, e, a, p),
          child: Text(nombrePosicion(a.via.via, p)),
        ),
    ],
  );
}

/// Sin saber el lado del cliente no se puede decir qué plazos son suyos.
class PreguntaPosicion extends StatelessWidget {
  const PreguntaPosicion(this.e, this.a, {super.key});

  final Expediente e;
  final Analisis a;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final deducida = a.posicionDeducida;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: t.aviso.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: t.aviso.withValues(alpha: .35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('¿A quién defiendes en este expediente?', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(
            deducida == null || a.posicion == null
                ? 'De eso depende qué plazos son tuyos y cuáles de la otra parte.'
                : 'Parece que ${conPreposicion('a', nombreParte(a.via.via, a.posicion!))}. $deducida Confírmalo para no contar los plazos al revés.',
            style: TextStyle(fontSize: 13, color: t.tenue),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final p in Posicion.values)
                p == a.posicion
                    ? FilledButton.tonal(
                        onPressed: () => _guardarPosicion(context, e, a, p),
                        child: Text(nombrePosicion(a.via.via, p)),
                      )
                    : OutlinedButton(
                        onPressed: () => _guardarPosicion(context, e, a, p),
                        child: Text(nombrePosicion(a.via.via, p)),
                      ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Ultimo extends StatelessWidget {
  const _Ultimo(this.l);

  final LecturaActo l;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final res = l.acto.resolucion;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          [
            'Último actuado',
            if (res != null) 'Res. $res',
            '${fecha(l.acto.fecha)} (${relativo(l.acto.fecha)})',
          ].join(' · '),
          style: TextStyle(fontSize: 12.5, color: t.tenue),
        ),
        const SizedBox(height: 3),
        Text(
          l.titular,
          style: TextStyle(
            fontFamily: 'SourceSerif',
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: l.reconocido ? null : t.aviso,
          ),
        ),
        const SizedBox(height: 3),
        Text(l.explicacion),
      ],
    );
  }
}

class _Rotulo extends StatelessWidget {
  const _Rotulo(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 8),
    child: Text(
      texto,
      style: TextStyle(fontWeight: FontWeight.w600, color: Tonos.of(context).tenue),
    ),
  );
}

class _Aviso extends StatelessWidget {
  const _Aviso(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 17, color: t.aviso),
          const SizedBox(width: 8),
          Expanded(child: Text(texto, style: const TextStyle(fontSize: 13.5))),
        ],
      ),
    );
  }
}

bool _pasado(Deber d) => d.estado == EstadoDeber.vencido || d.estado == EstadoDeber.porVerificar;

Color _color(BuildContext context, Deber d) {
  final t = Tonos.of(context);
  if (d.estado == EstadoDeber.vencido) return t.alerta;
  if (d.estado == EstadoDeber.porVerificar) return t.aviso;
  final v = d.vence;
  if (v == null) return t.tenue;
  return soloDia(v).difference(soloDia(DateTime.now())).inDays <= 2 ? t.aviso : t.tenue;
}

/// «Vence el 16 nov 2026 (en 5 días)».
String _cuando(Deber d) {
  final v = d.vence;
  if (v == null) {
    return d.plazo == null ? 'La sumilla no da el plazo: míralo en la resolución' : 'Plazo: ${d.plazo}';
  }
  final dia = '${fecha(v)}${d.conHora ? ', ${hora(v)}' : ''} (${relativo(v)})';
  if (d.estado == EstadoDeber.vencido) return 'Venció el $dia';
  if (d.estado == EstadoDeber.porVerificar) return 'Falta saber cuándo se notificó';
  if (d.audiencia) return 'Es el $dia';
  return switch (d.fuente) {
    FuentePlazo.propuesta => 'Conviene hacerlo para el $dia',
    _ => d.porConfirmar ? 'Vence, como pronto, el $dia' : 'Vence el $dia',
  };
}

/// El día, como en la agenda.
class _Dia extends StatelessWidget {
  const _Dia(this.d);

  final Deber d;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final v = d.estado == EstadoDeber.porVerificar ? null : d.vence;
    final urgente = _color(context, d);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 42,
          child: v == null
              ? Icon(
                  d.estado == EstadoDeber.porVerificar ? Icons.help_outline : Icons.event_outlined,
                  size: 22,
                  color: urgente,
                )
              : Column(
                  children: [
                    Text(
                      '${v.day}',
                      style: TextStyle(
                        fontFamily: 'SourceSerif',
                        fontWeight: FontWeight.w600,
                        fontSize: 20,
                        height: 1,
                        color: urgente == t.tenue ? null : urgente,
                      ),
                    ),
                    Text(mesCorto(v).toUpperCase(), style: TextStyle(fontSize: 11, color: t.tenue, letterSpacing: .5)),
                  ],
                ),
        ),
        Container(
          width: 3,
          height: 34,
          margin: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(color: colorTipo(context, d.tipo), borderRadius: BorderRadius.circular(2)),
        ),
      ],
    );
  }
}

class _FilaDeber extends ConsumerWidget {
  const _FilaDeber(this.e, this.d, this.ya);

  final Expediente e;
  final Deber d;
  final EnAgenda? ya;

  Plazo _plazo(WidgetRef ref, {String? id, Deber? de}) => plazoDe(
    de ?? d,
    id: id ?? ref.read(repoProvider).nuevoId(),
    expedienteId: e.id,
    calendario: ref.read(calendarioProcesalProvider),
    hoy: DateTime.now(),
    responsableId: e.responsableId ?? ref.read(usuarioProvider)?.id,
    avisoDias: ref.read(ajustesProvider).value?.avisoDias ?? 3,
  );

  Future<void> _guardar(BuildContext context, WidgetRef ref, Plazo p, String hecho) async {
    if (await intentar(context, () => ref.read(repoProvider).guardarPlazo(p), hecho: hecho)) {
      ref.invalidate(plazosProvider);
    }
  }

  /// Lo da por hecho en la agenda; si no estaba, queda anotado como cumplido
  /// para que no se vuelva a proponer.
  Future<void> _cerrar(BuildContext context, WidgetRef ref, {bool descartar = false}) {
    final propio = ya?.plazo;
    final p = propio ?? _plazo(ref, de: d.con(estado: EstadoDeber.pendiente));
    return _guardar(
      context,
      ref,
      p.copyWith(
        completado: true,
        descripcion: descartar ? ['Descartado: no corresponde.', ?p.descripcion].join('\n') : null,
      ),
      descartar ? 'Descartado' : 'Anotado como hecho',
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final plantilla = d.plantilla == null
        ? null
        : (ref.watch(plantillasProvider).value ?? const <Plantilla>[])
              .where((p) => p.nombre == d.plantilla)
              .firstOrNull;
    final acto = (ref.watch(actuacionesProvider(e.id)).value ?? const <Actuacion>[])
        .where((a) => a.id == d.acto.id)
        .firstOrNull;
    final compacto = MediaQuery.sizeOf(context).width < 560;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Dia(d),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(d.titulo, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
              const SizedBox(height: 2),
              Text(
                _cuando(d),
                style: TextStyle(color: _color(context, d), fontWeight: _pasado(d) ? FontWeight.w600 : null),
              ),
              const SizedBox(height: 4),
              Text(
                [
                  d.motivo,
                  if (d.plazo != null || d.base != null) '${[?d.plazo, ?d.base].join(', ')}.',
                  if (d.lugar != null) 'Lugar: ${d.lugar}.',
                ].join(' '),
                style: TextStyle(fontSize: 13, color: t.tenue),
              ),
              if (d.cierre != null) _Nota(d.cierre!, color: _color(context, d)),
              if (d.porConfirmar && d.estado == EstadoDeber.pendiente)
                _Nota(
                  'Contado desde la fecha de la resolución. El plazo corre desde la notificación: confírmala para tener la fecha exacta.',
                  color: t.aviso,
                ),
              // Falta saber a quién se defiende. Si no lo dice la sumilla, ya lo
              // avisan las notas.
              if (d.propio == null && d.para != null)
                _Nota(
                  'Le toca ${conPreposicion('a', nombreParte(ref.watch(analisisProvider(e.id))?.via.via ?? Via.otra, d.para == Destino.actora ? Posicion.actora : Posicion.demandada))}.',
                  color: t.aviso,
                ),
              for (final n in d.notas) _Nota(n),
              if (ya != null)
                _EstadoAgenda(
                  ya!,
                  d,
                  onCorregir: () =>
                      _guardar(context, ref, _plazo(ref, id: ya!.plazo.id), 'Fecha corregida en la agenda'),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (acto != null && (d.porConfirmar || d.estado == EstadoDeber.porVerificar))
                    FilledButton.tonal(
                      onPressed: () => confirmarNotificacion(context, e, acto, clave: d.clave),
                      child: const Text('Confirmar notificación'),
                    ),
                  if (ya == null && !_pasado(d))
                    OutlinedButton.icon(
                      onPressed: () => _guardar(context, ref, _plazo(ref), 'Marcado en la agenda'),
                      icon: const Icon(Icons.event_outlined, size: 17),
                      label: const Text('Marcar en la agenda'),
                    ),
                  if (plantilla != null)
                    TextButton.icon(
                      onPressed: () => context.go('/escritos/nuevo?expediente=${e.id}&plantilla=${plantilla.id}'),
                      icon: const Icon(Icons.edit_document, size: 17),
                      label: Text(
                        compacto ? 'Redactar' : 'Redactar: ${plantilla.nombre}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  if (!d.audiencia)
                    TextButton(onPressed: () => _cerrar(context, ref), child: const Text('Ya está hecho')),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: t.tenue),
                    onPressed: () => _cerrar(context, ref, descartar: true),
                    child: const Text('No corresponde'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Nota extends StatelessWidget {
  const _Nota(this.texto, {this.color});

  final String texto;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text(texto, style: TextStyle(fontSize: 13, color: color ?? Tonos.of(context).tenue)),
  );
}

/// Si ya está en la agenda, y con qué fecha.
class _EstadoAgenda extends StatelessWidget {
  const _EstadoAgenda(this.ya, this.d, {required this.onCorregir});

  final EnAgenda ya;
  final Deber d;
  final VoidCallback onCorregir;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final p = ya.plazo;
    // Lo que se marcó para confirmar la notificación no es la fecha del plazo.
    final tarde = d.estado == EstadoDeber.pendiente && ya.desfase(d) > 0 && d.fuente != FuentePlazo.propuesta;
    final color = tarde ? t.alerta : t.ok;
    final texto = ya.propio
        ? 'En la agenda, el ${fecha(p.fecha)}.'
        : 'En la agenda hay «${p.titulo}», el ${fecha(p.fecha)}.';
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(tarde ? Icons.error_outline : Icons.event_available_outlined, size: 17, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              tarde ? '$texto Es más tarde de lo que da esta lectura.' : texto,
              style: TextStyle(fontSize: 13, color: color),
            ),
          ),
          if (tarde && ya.propio) TextButton(onPressed: onCorregir, child: const Text('Corregir')),
        ],
      ),
    );
  }
}

class _FilaSobrante extends ConsumerWidget {
  const _FilaSobrante(this.s);

  final Sobrante s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${s.plazo.titulo} · ${fecha(s.plazo.fecha)}'),
                Text(s.motivo, style: TextStyle(fontSize: 13, color: t.tenue)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () async {
              final ok = await intentar(
                context,
                () => ref.read(repoProvider).guardarPlazo(s.plazo.copyWith(completado: true)),
                hecho: 'Cerrado en la agenda',
              );
              if (ok) ref.invalidate(plazosProvider);
            },
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }
}

class _FilaAtendida extends ConsumerWidget {
  const _FilaAtendida(this.d, this.p);

  final Deber d;
  final Plazo p;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    return Row(
      children: [
        Icon(Icons.check, size: 16, color: t.ok),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            d.titulo == p.titulo ? d.titulo : '${d.titulo} («${p.titulo}»)',
            style: TextStyle(color: t.tenue),
          ),
        ),
        TextButton(
          onPressed: () async {
            if (await intentar(context, () => ref.read(repoProvider).guardarPlazo(p.copyWith(completado: false)))) {
              ref.invalidate(plazosProvider);
            }
          },
          child: const Text('Reabrir'),
        ),
      ],
    );
  }
}

/// Lo que se entendió de un actuado, debajo de su texto en el historial.
class LineaLectura extends ConsumerWidget {
  const LineaLectura(this.e, this.actuacion, {super.key});

  final Expediente e;
  final Actuacion actuacion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(analisisProvider(e.id))?.lectura(actuacion.id);
    if (l == null || l.acto.origen == OrigenActo.nota) return const SizedBox.shrink();
    final t = Tonos.of(context);
    final suyos = [
      for (final d in l.deberes)
        if (d.propio != false && d.estado != EstadoDeber.superado && !(d.opcional && d.estado == EstadoDeber.vencido))
          d,
    ];
    // Lo que se anotó a mano ya lo sabe quien lo escribió: solo interesa lo
    // que obliga a hacer.
    if (!actuacion.delCej && suyos.isEmpty && l.acto.notificado == null) return const SizedBox.shrink();
    final n = actuacion.notificado;

    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 2),
      padding: const EdgeInsets.only(left: 10),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(width: 2, color: l.reconocido ? t.linea : t.aviso)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${l.titular}. ',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                TextSpan(text: l.explicacion),
              ],
            ),
            style: TextStyle(fontSize: 13, color: l.reconocido ? t.tenue : t.aviso),
          ),
          if (l.acto.delArchivo)
            Tooltip(
              message: actuacion.extracto!,
              constraints: const BoxConstraints(maxWidth: 520),
              child: Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'Dice su archivo: '),
                    TextSpan(
                      text: '«${actuacion.extracto}»',
                      style: const TextStyle(fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: t.tenue),
              ),
            ),
          for (final d in suyos)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(switch (d.estado) {
                EstadoDeber.cumplido || EstadoDeber.quizaCumplido => '✓ ${d.titulo}. ${d.cierre ?? ''}',
                _ => '→ ${d.titulo}: ${_cuando(d).replaceFirstMapped(RegExp('^.'), (m) => m[0]!.toLowerCase())}',
              }, style: TextStyle(fontSize: 13, color: d.estado == EstadoDeber.cumplido ? t.ok : _color(context, d))),
            ),
          if (l.acto.origen == OrigenActo.organo &&
              (n != null || l.deberes.any((d) => d.porConfirmar && d.estado.abierto)))
            TextButton(
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                textStyle: const TextStyle(fontSize: 13),
              ),
              onPressed: () => confirmarNotificacion(context, e, actuacion),
              child: Text(
                n == null
                    ? '¿Cuándo se notificó?'
                    : 'Notificado el ${fecha(n)}${actuacion.casilla ? ', por casilla' : ''}',
              ),
            ),
        ],
      ),
    );
  }
}

/// Pide el día en que se notificó un actuado y recalcula sus plazos.
Future<void> confirmarNotificacion(BuildContext context, Expediente e, Actuacion a, {String? clave}) =>
    showDialog<void>(context: context, builder: (_) => _Notificacion(e, a, clave));

class _Notificacion extends ConsumerStatefulWidget {
  const _Notificacion(this.e, this.a, this.clave);

  final Expediente e;
  final Actuacion a;
  final String? clave;

  @override
  ConsumerState<_Notificacion> createState() => _NotificacionState();
}

class _NotificacionState extends ConsumerState<_Notificacion> {
  late DateTime _dia = widget.a.notificado ?? widget.a.fecha;
  late bool _casilla = widget.a.notificado == null || widget.a.casilla;
  bool _guardando = false;

  Actuacion get _nueva => widget.a.conNotificacion(soloDia(_dia), casilla: _casilla);

  Future<void> _guardar(Actuacion a) async {
    setState(() => _guardando = true);
    final ok = await cambiarConAgenda(
      context,
      widget.e.id,
      (repo) => repo.guardarActuacion(a),
      hecho: 'Notificación guardada',
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final actos = ref.watch(actuacionesProvider(widget.e.id)).value ?? const <Actuacion>[];
    // Los plazos que saldrían con esta fecha.
    final lectura = analizar(
      widget.e,
      [for (final a in actos) a.id == widget.a.id ? _nueva : a],
      calendario: ref.watch(calendarioProcesalProvider),
      hoy: DateTime.now(),
    ).lectura(widget.a.id);
    final plazos = [
      for (final d in lectura?.deberes ?? const <Deber>[])
        if (d.vence != null &&
            !d.audiencia &&
            d.estado != EstadoDeber.superado &&
            (widget.clave == null || d.clave == widget.clave))
          d,
    ];
    final antes = soloDia(_dia).isBefore(soloDia(widget.a.fecha));

    return DialogoFormulario(
      titulo: '¿Cuándo se notificó?',
      ancho: 520,
      guardando: _guardando,
      onGuardar: () =>
          antes ? aviso(context, 'No se pudo notificar antes de la resolución.', error: true) : _guardar(_nueva),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.a.texto,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: t.tenue),
          ),
          const SizedBox(height: 16),
          CampoFecha(
            etiqueta: _casilla ? 'Día en que ingresó a la casilla' : 'Día en que se entregó la cédula',
            valor: _dia,
            onCambio: (d) => setState(() => _dia = d),
          ),
          const SizedBox(height: 4),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _casilla,
            onChanged: (v) => setState(() => _casilla = v!),
            title: const Text('Llegó por casilla electrónica'),
            subtitle: const Text('No surte efecto el mismo día en que ingresa; el cálculo ya lo considera.'),
          ),
          const SizedBox(height: 12),
          if (antes)
            Text(
              'La resolución es del ${fecha(widget.a.fecha)}: no se pudo notificar antes.',
              style: TextStyle(color: t.alerta),
            )
          else
            for (final d in plazos)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '${d.titulo}: '),
                      TextSpan(
                        text: _cuando(d).replaceFirstMapped(RegExp('^.'), (m) => m[0]!.toLowerCase()),
                        style: TextStyle(fontWeight: FontWeight.w600, color: _pasado(d) ? t.alerta : null),
                      ),
                    ],
                  ),
                ),
              ),
          if (widget.a.notificado != null) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _guardando ? null : () => _guardar(widget.a.conNotificacion(null)),
                child: const Text('Quitar la fecha'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
