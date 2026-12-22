import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../../core/archivos.dart';
import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../data/caso_publico.dart';
import '../../data/providers.dart';
import '../../data/repositorio.dart';
import '../../widgets/visor.dart';
import '../expedientes/archivos_tab.dart' show iconoArchivo;

final _casoProvider = FutureProvider.autoDispose.family<CasoPublico, String>(
    (ref, token) => ref.watch(repoProvider).consultarCaso(token));

/// Página pública, de solo lectura, que el estudio comparte con su cliente.
class CasoPage extends ConsumerStatefulWidget {
  const CasoPage({super.key, required this.token});

  final String token;

  @override
  ConsumerState<CasoPage> createState() => _CasoPageState();
}

class _CasoPageState extends ConsumerState<CasoPage> {
  final _metas = <web.HTMLMetaElement>[];

  @override
  void initState() {
    super.initState();
    // Que no se indexe y que la dirección (con su clave) no viaje como
    // «referer» a otros sitios.
    for (final (nombre, valor) in [('robots', 'noindex, nofollow'), ('referrer', 'no-referrer')]) {
      final m = web.HTMLMetaElement()
        ..name = nombre
        ..content = valor;
      web.document.head?.append(m);
      _metas.add(m);
    }
  }

  @override
  void dispose() {
    for (final m in _metas) {
      m.remove();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final caso = ref.watch(_casoProvider(widget.token));
    return Scaffold(
      backgroundColor: t.papel,
      body: SafeArea(
        child: switch (caso) {
          AsyncData(:final value) => _Caso(value, token: widget.token),
          AsyncError(:final error) => _Error(error is ErrorDatos ? error.mensaje : 'No se pudo cargar la consulta.'),
          _ => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
        },
      ),
    );
  }
}

class _Error extends StatelessWidget {
  const _Error(this.mensaje);

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.link_off, size: 40, color: t.tenue),
            const SizedBox(height: 16),
            Text(mensaje, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text('Si necesitas consultar tu asunto, comunícate con el estudio.',
                textAlign: TextAlign.center, style: TextStyle(color: t.tenue)),
          ]),
        ),
      ),
    );
  }
}

class _Caso extends ConsumerWidget {
  const _Caso(this.c, {required this.token});

  final CasoPublico c;
  final String token;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final tema = Theme.of(context).textTheme;
    final datos = [
      ('Cliente', c.cliente),
      ('N° de expediente', c.autos),
      ('Juzgado o entidad', c.organo),
      ('Materia', c.materia),
      ('Proceso', c.proceso),
      ('Abogado responsable', c.abogado),
    ].where((d) => d.$2 != null && d.$2!.trim().isNotEmpty).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(c.despacho,
                style: const TextStyle(fontFamily: 'SourceSerif', fontSize: 22, fontWeight: FontWeight.w600)),
            Text('Consulta del asunto', style: TextStyle(color: t.tenue)),
            const SizedBox(height: 24),
            _Bloque(children: [
              Row(children: [
                Text(c.referencia, style: TextStyle(color: t.tenue, fontWeight: FontWeight.w600)),
                const SizedBox(width: 10),
                _Chip(c.estado),
              ]),
              const SizedBox(height: 6),
              Text(c.titulo, style: tema.headlineSmall),
              if (datos.isNotEmpty) ...[
                const SizedBox(height: 18),
                Wrap(spacing: 28, runSpacing: 14, children: [
                  for (final (etiqueta, valor) in datos)
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 180, maxWidth: 320),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(etiqueta, style: TextStyle(color: t.tenue, fontSize: 12)),
                        const SizedBox(height: 2),
                        SelectableText(valor!),
                      ]),
                    ),
                ]),
              ],
              if (c.abogadoEmail != null) ...[
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => web.window.open(
                        'mailto:${c.abogadoEmail}?subject=${Uri.encodeComponent('Consulta sobre ${c.referencia}')}',
                        '_self'),
                    icon: const Icon(Icons.mail_outline, size: 18),
                    label: Text('Escribir a ${c.abogado?.split(' ').first ?? 'tu abogado'}'),
                  ),
                ),
              ],
            ]),
            const SizedBox(height: 20),
            _Bloque(titulo: 'Próximas fechas', children: [
              if (c.proximas.isEmpty)
                Text('No hay audiencias ni citas programadas.', style: TextStyle(color: t.tenue))
              else
                for (final (i, f) in c.proximas.indexed) ...[
                  if (i > 0) const Divider(height: 20),
                  _Fecha(f),
                ],
            ]),
            const SizedBox(height: 20),
            _Bloque(titulo: 'Novedades', children: [
              if (c.novedades.isEmpty)
                Text('Aún no hay novedades publicadas.', style: TextStyle(color: t.tenue))
              else
                for (final (i, n) in c.novedades.indexed) ...[
                  if (i > 0) const SizedBox(height: 14),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                      width: 92,
                      child: Text(fechaCorta(n.fecha.toLocal()), style: TextStyle(color: t.tenue, fontSize: 13)),
                    ),
                    Expanded(child: SelectableText(n.texto)),
                  ]),
                ],
            ]),
            if (c.documentos.isNotEmpty) ...[
              const SizedBox(height: 20),
              _Bloque(titulo: 'Documentos', relleno: false, children: [
                for (final (i, d) in c.documentos.indexed) ...[
                  if (i > 0) const Divider(indent: 16, endIndent: 16),
                  ListTile(
                    leading: Icon(iconoArchivo(d.nombre), color: t.tenue),
                    title: Text(d.nombre, overflow: TextOverflow.ellipsis),
                    subtitle: Text([
                      d.categoria,
                      if (d.fecha != null) fechaCorta(d.fecha!),
                      tamanoLegible(d.tamano),
                    ].join(' · ')),
                    trailing: const Icon(Icons.visibility_outlined, size: 20),
                    onTap: () => verDocumento(
                      context,
                      nombre: d.nombre,
                      cargar: () => ref.read(repoProvider).descargarDocumentoCaso(token, d.id),
                    ),
                  ),
                ],
              ]),
            ],
            const SizedBox(height: 28),
            Text(
              [
                'Página de solo lectura. Información al ${fechaCorta(c.consultado.toLocal())}, '
                    'a las ${hora(c.consultado.toLocal())}.',
                if (c.expira != null)
                  'Disponible hasta el ${fechaLarga(c.expira!.toLocal().subtract(const Duration(days: 1)))}.',
                'No compartas esta dirección: cualquiera que la tenga puede ver esta página.',
              ].join(' '),
              textAlign: TextAlign.center,
              style: TextStyle(color: t.tenue, fontSize: 12),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Bloque extends StatelessWidget {
  const _Bloque({this.titulo, required this.children, this.relleno = true});

  final String? titulo;
  final List<Widget> children;
  final bool relleno;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border.all(color: t.linea),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 18, horizontal: relleno ? 22 : 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (titulo != null) ...[
            Padding(
              padding: EdgeInsets.symmetric(horizontal: relleno ? 0 : 16),
              child: Text(titulo!, style: Theme.of(context).textTheme.titleMedium),
            ),
            const SizedBox(height: 14),
          ],
          ...children,
        ]),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(4)),
      child: Text(texto, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

class _Fecha extends StatelessWidget {
  const _Fecha(this.f);

  final FechaCaso f;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final d = f.fecha.toLocal();
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        width: 56,
        child: Column(children: [
          Text('${d.day}', style: const TextStyle(fontFamily: 'SourceSerif', fontSize: 24, fontWeight: FontWeight.w600)),
          Text(mesCorto(d).toUpperCase(), style: TextStyle(color: t.tenue, fontSize: 11, letterSpacing: .6)),
        ]),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(f.titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 3),
          Text(
            [
              f.tipo,
              fechaLarga(d),
              if (!f.todoElDia) hora(d),
              ?f.lugar,
            ].join(' · '),
            style: TextStyle(color: t.tenue, fontSize: 13),
          ),
        ]),
      ),
    ]);
  }
}
