import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cej.dart';
import '../../core/complemento.dart';
import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../data/puente_cej.dart';
import '../../data/seguimiento_cej.dart';
import '../../widgets/comunes.dart';
import '../expedientes/cej_panel.dart';
import '../expedientes/expediente_form.dart';
import '../shell/buscador.dart' show normalizar;
import 'actualizar_cej.dart';
import 'complemento.dart';
import 'identidad_cej.dart';

/// Todos los expedientes judiciales en curso y cuándo se miraron en el CEJ.
class CejPage extends ConsumerStatefulWidget {
  const CejPage({super.key});

  @override
  ConsumerState<CejPage> createState() => _CejPageState();
}

class _CejPageState extends ConsumerState<CejPage> {
  String _q = '';
  bool _soloMios = false;

  @override
  Widget build(BuildContext context) {
    final cada = ref.watch(ajustesProvider).value?.cejDias ?? 7;
    final yo = ref.watch(usuarioProvider)?.id;
    final clientes = ref.watch(clientesPorIdProvider);

    return Pagina(
      children: [
        Cabecera(
          'Seguimiento del CEJ',
          subtitulo: 'Consulta de Expedientes Judiciales del Poder Judicial',
          acciones: [
            Tooltip(
              message: 'Para buscar cualquier otro expediente. Los de la lista se abren con sus datos puestos.',
              child: OutlinedButton.icon(
                onPressed: () => abrirCejAlCostado(urlCej),
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('CEJ sin datos'),
              ),
            ),
          ],
        ),
        _ComoRevisar(cada),
        const SizedBox(height: 16),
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
                  hintText: 'Filtrar por número, asunto, cliente…',
                  prefixIcon: Icon(Icons.filter_list, size: 18),
                ),
              ),
            ),
            FilterChip(
              label: const Text('Solo míos'),
              selected: _soloMios,
              onSelected: (v) => setState(() => _soloMios = v),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Asincrono(
          ref.watch(expedientesProvider),
          builder: (List<Expediente> todos) {
            final q = normalizar(_q.trim());
            bool pasa(Expediente e) {
              if (_soloMios && e.responsableId != yo) return false;
              if (q.isEmpty) return true;
              return [
                e.referencia,
                e.titulo,
                e.autos,
                e.organo,
                clientes[e.clienteId]?.nombre,
              ].any((c) => c != null && normalizar(c).contains(q));
            }

            final judiciales = repartirCej(todos, cada);
            if (judiciales.pendientes.isEmpty && judiciales.alDia.isEmpty && judiciales.sinNumero.isEmpty) {
              return const Card(
                child: Vacio(
                  'No hay expedientes judiciales en curso. Aparecen aquí al anotar en el expediente '
                  'su número del Poder Judicial (por ejemplo, 00123-2026-0-1801-JR-CI-05).',
                  icono: Icons.gavel_outlined,
                ),
              );
            }
            final s = repartirCej(todos.where(pasa), cada);
            if (s.pendientes.isEmpty && s.alDia.isEmpty && s.sinNumero.isEmpty) {
              return const Card(
                child: Vacio('Ningún expediente coincide con el filtro.', icono: Icons.filter_list_off),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (cada > 0) ...[
                  _Grupo(
                    titulo: 'Por revisar',
                    lista: s.pendientes,
                    cada: cada,
                    pendiente: true,
                    accion: s.pendientes.length < 2
                        ? null
                        : FilledButton.icon(
                            onPressed: () => actualizarDesdeCej(context, ref, s.pendientes),
                            icon: const Icon(Icons.sync, size: 18),
                            label: const Text('Actualizar pendientes'),
                          ),
                    vacio: 'Nada pendiente: todos se han revisado en los últimos $cada días.',
                  ),
                  if (s.alDia.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _Grupo(titulo: 'Al día', lista: s.alDia, cada: cada),
                  ],
                ] else if (s.alDia.isNotEmpty)
                  _Grupo(titulo: 'Expedientes judiciales', lista: s.alDia, cada: cada),
                if (s.sinNumero.isNotEmpty) ...[const SizedBox(height: 20), _SinNumero(s.sinNumero)],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ComoRevisar extends ConsumerWidget {
  const _ComoRevisar(this.cada);

  final int cada;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final admin = ref.watch(usuarioProvider)?.esAdmin ?? false;
    final version = ref.watch(complementoCejProvider);
    final instalado = version != null && !complementoAnticuado(version);
    final telefono = MediaQuery.sizeOf(context).width < 700;
    final contenido = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Paso(1, 'Pulsa «Actualizar» en un expediente, o «Actualizar pendientes» para verlos seguidos.'),
        const Paso(
          2,
          'El CEJ se abre al costado con el número puesto. Escribe el código de la imagen y pulsa «Consultar».',
        ),
        const Paso(
          3,
          'La ventana se cierra sola y lo nuevo queda en el expediente: estado, especialista, escritos, '
          'resoluciones y sus archivos.',
        ),
        Text(
          'El CEJ solo tiene lo del Poder Judicial: las disposiciones de la Fiscalía no aparecen ahí y se anotan a mano.',
          style: TextStyle(color: t.tenue, fontSize: 13),
        ),
        const SizedBox(height: 10),
        if (instalado)
          Row(
            children: [
              Icon(Icons.check_circle_outline, size: 18, color: t.ok),
              const SizedBox(width: 8),
              Expanded(child: Text('Complemento del navegador instalado (versión $version).')),
            ],
          )
        else
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: () => instalarComplemento(context),
                icon: const Icon(Icons.extension_outlined, size: 18),
                label: Text(version == null ? 'Instalar el complemento' : 'Actualizar el complemento'),
              ),
              Text(
                version == null
                    ? 'Hace falta una sola vez, en la computadora donde trabajas.'
                    : 'Tienes la versión $version. La $versionComplemento espera cuando el CEJ apaga «Consultar» y consulta sola en cuanto puede.',
                style: TextStyle(color: t.tenue, fontSize: 13),
              ),
            ],
          ),
        // En el teléfono no hay complemento que los ponga.
        if (!telefono) ...[const SizedBox(height: 10), const _MisDatos()],
        const SizedBox(height: 4),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              cada > 0
                  ? 'Un expediente pasa a «Por revisar» a los $cada días de su última revisión.'
                  : 'Los avisos de revisión están desactivados.',
              style: TextStyle(color: t.tenue, fontSize: 13),
            ),
            if (admin) TextButton(onPressed: () => context.go('/ajustes'), child: const Text('Cambiar en Ajustes')),
          ],
        ),
      ],
    );
    // En el teléfono, plegado: si no, ocupa toda la primera pantalla.
    if (telefono) {
      return Card(
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          title: const Text('¿Cómo se revisa?'),
          leading: const Icon(Icons.help_outline, size: 20),
          shape: const Border(),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          expandedAlignment: Alignment.topLeft,
          children: [contenido],
        ),
      );
    }
    return Card(
      child: Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 10), child: contenido),
    );
  }
}

/// Los datos que el CEJ pide a quien consulta, guardados o por guardar.
class _MisDatos extends ConsumerWidget {
  const _MisDatos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final datos = ref.watch(identidadCejProvider);
    if (datos != null) {
      return Row(
        children: [
          Icon(Icons.badge_outlined, size: 18, color: t.ok),
          const SizedBox(width: 8),
          Flexible(child: Text('Tus datos para el CEJ están guardados: ${datos.resumen}.')),
          const SizedBox(width: 4),
          TextButton(onPressed: () => editarIdentidadCej(context), child: const Text('Cambiar')),
        ],
      );
    }
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        OutlinedButton.icon(
          onPressed: () => editarIdentidadCej(context),
          icon: const Icon(Icons.badge_outlined, size: 18),
          label: const Text('Guardar mis datos para el CEJ'),
        ),
        Text(
          'El CEJ pide tu documento antes de consultar: guárdalo una vez y se pone solo.',
          style: TextStyle(color: t.tenue, fontSize: 13),
        ),
      ],
    );
  }
}

class _Grupo extends StatelessWidget {
  const _Grupo({
    required this.titulo,
    required this.lista,
    required this.cada,
    this.pendiente = false,
    this.vacio,
    this.accion,
  });

  final String titulo;
  final List<Expediente> lista;
  final int cada;
  final bool pendiente;
  final String? vacio;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    return Seccion(
      titulo: '$titulo (${lista.length})',
      relleno: false,
      accion: accion,
      child: lista.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline, size: 18, color: t.ok),
                  const SizedBox(width: 10),
                  Expanded(child: Text(vacio ?? '')),
                ],
              ),
            )
          : Column(
              children: [
                for (final (i, e) in lista.indexed) ...[
                  if (i > 0) const Divider(),
                  _FilaCej(e, cada: cada, pendiente: pendiente, key: ValueKey(e.id)),
                ],
              ],
            ),
    );
  }
}

class _FilaCej extends ConsumerWidget {
  const _FilaCej(this.e, {required this.cada, required this.pendiente, super.key});

  final Expediente e;
  final int cada;
  final bool pendiente;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final cliente = ref.watch(clientesPorIdProvider)[e.clienteId]?.nombre;
    final responsable = ref.watch(usuariosPorIdProvider)[e.responsableId]?.nombre;
    final proxima = proximaRevisionCej(e, cada);
    final detalle = [?e.cejEstado, if (!pendiente && proxima != null) 'próxima: ${fechaCorta(proxima)}'].join(' · ');

    void abrir() => context.go('/expedientes/${e.id}?ver=actuaciones');
    final titulo = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: e.referencia,
            style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]),
          ),
          TextSpan(text: '  ${e.titulo}'),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
    final deCliente = cliente == null
        ? null
        : Text(
            cliente,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, color: t.tenue),
          );
    final revision = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          e.cejRevisado == null ? 'Nunca revisado' : 'Revisado ${revisionCej(e)}',
          style: TextStyle(color: pendiente ? t.aviso : null, fontWeight: pendiente ? FontWeight.w600 : null),
        ),
        if (detalle.isNotEmpty) Text(detalle, style: TextStyle(fontSize: 12, color: t.tenue)),
      ],
    );
    final acciones = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton.icon(
          onPressed: () => actualizarDesdeCej(context, ref, [e]),
          icon: const Icon(Icons.sync, size: 17),
          label: const Text('Actualizar'),
        ),
        IconButton(
          tooltip: 'Pegar movimientos copiados del CEJ',
          onPressed: () => pegarMovimientosCej(context, e),
          icon: const Icon(Icons.content_paste, size: 18),
        ),
        IconButton(
          tooltip: 'Revisado, sin novedades',
          onPressed: () => anotarRevisionCej(context, ref, e),
          icon: const Icon(Icons.task_alt, size: 19),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth >= 900) {
          // El número va entero: es lo que se copia para buscar en el CEJ.
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            child: Row(
              children: [
                Expanded(
                  flex: 50,
                  child: InkWell(
                    onTap: abrir,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        titulo,
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            _Numero(e.autos!),
                            if (deCliente != null) ...[
                              Text('  ·  ', style: TextStyle(color: t.tenue)),
                              Expanded(child: deCliente),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(flex: 22, child: revision),
                const SizedBox(width: 12),
                Expanded(
                  flex: 14,
                  child: Text(_corto(responsable) ?? '—', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                acciones,
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                onTap: abrir,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [titulo, ?deCliente]),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 20,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _Numero(e.autos!),
                  revision,
                  if (responsable != null) Text(_corto(responsable)!, style: TextStyle(color: t.tenue, fontSize: 13)),
                ],
              ),
              Align(alignment: Alignment.centerRight, child: acciones),
            ],
          ),
        );
      },
    );
  }
}

/// Nombre y primer apellido: «Rosa Quispe».
String? _corto(String? nombre) => nombre?.split(' ').where((p) => p.isNotEmpty).take(2).join(' ');

/// El número completo, que se copia al pulsarlo.
class _Numero extends StatelessWidget {
  const _Numero(this.autos);

  final String autos;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    return Tooltip(
      message: 'Copiar el número',
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: () async {
          await Clipboard.setData(ClipboardData(text: autos));
          if (context.mounted) aviso(context, 'Número copiado: $autos');
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Entero, nunca recortado (cabe hasta en un teléfono).
              Text(
                autos,
                maxLines: 1,
                softWrap: false,
                style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()]),
              ),
              const SizedBox(width: 6),
              Icon(Icons.copy, size: 14, color: t.tenue),
            ],
          ),
        ),
      ),
    );
  }
}

/// Expedientes ante un juzgado o sala sin un número que el CEJ reconozca.
class _SinNumero extends ConsumerWidget {
  const _SinNumero(this.lista);

  final List<Expediente> lista;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    return Seccion(
      titulo: 'Sin número del CEJ (${lista.length})',
      relleno: false,
      child: Column(
        children: [
          for (final (i, e) in lista.indexed) ...[
            if (i > 0) const Divider(),
            ListTile(
              leading: Icon(Icons.report_outlined, size: 20, color: t.aviso),
              title: Text('${e.referencia} · ${e.titulo}', maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                e.autos == null
                    ? 'Ante ${e.organo}, pero sin número de expediente judicial.'
                    : '«${e.autos}» no tiene el formato del CEJ (00123-2026-0-1801-JR-CI-05).',
                style: TextStyle(color: t.tenue),
              ),
              trailing: TextButton(
                onPressed: () => editarExpediente(context, ref, expediente: e),
                child: const Text('Completar'),
              ),
              onTap: () => context.go('/expedientes/${e.id}'),
            ),
          ],
        ],
      ),
    );
  }
}
