import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

import '../../core/config.dart';
import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../data/caso_publico.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';
import 'notificar_dialog.dart';

/// Dirección pública de la página de consulta del cliente.
String direccionCaso(String token) => Uri.parse(web.document.baseURI).resolve('caso/$token').toString();

/// Crear, compartir o anular el enlace de consulta de un expediente.
Future<void> gestionarEnlace(BuildContext context, Expediente e) =>
    showDialog<void>(context: context, builder: (_) => _Enlace(e));

class _Enlace extends ConsumerStatefulWidget {
  const _Enlace(this.e);

  final Expediente e;

  @override
  ConsumerState<_Enlace> createState() => _EnlaceState();
}

class _EnlaceState extends ConsumerState<_Enlace> {
  /// Días de validez del enlace nuevo; null, sin vencimiento.
  int? _dias = 180;
  bool _ocupado = false;

  String get _id => widget.e.id;

  Future<void> _crear({EnlaceCliente? anterior}) async {
    if (anterior != null &&
        !await confirmar(context, 'Generar un enlace nuevo',
            'La dirección actual dejará de funcionar. Tendrás que enviar la nueva al cliente.',
            accion: 'Generar')) {
      return;
    }
    setState(() => _ocupado = true);
    final hoy = soloDia(DateTime.now());
    if (!mounted) return;
    await intentar(
      context,
      () => ref.read(repoProvider).crearEnlace(_id,
          // Vence al terminar el último día.
          expira: _dias == null ? null : DateTime(hoy.year, hoy.month, hoy.day + _dias! + 1)),
    );
    ref.invalidate(enlacesProvider(_id));
    if (mounted) setState(() => _ocupado = false);
  }

  Future<void> _anular(EnlaceCliente enlace) async {
    if (!await confirmar(context, 'Anular enlace',
        'El cliente dejará de poder consultar el expediente con esta dirección.',
        accion: 'Anular')) {
      return;
    }
    if (!mounted) return;
    await intentar(context, () => ref.read(repoProvider).revocarEnlace(enlace), hecho: 'Enlace anulado');
    ref.invalidate(enlacesProvider(_id));
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final cliente = ref.watch(clientesPorIdProvider)[widget.e.clienteId];
    final enlaces = ref.watch(enlacesProvider(_id));
    final vigente = enlaces.value?.where((l) => l.vigente()).firstOrNull;

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 620, maxHeight: MediaQuery.sizeOf(context).height * .9),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 12, 12),
            child: Row(children: [
              Expanded(child: Text('Enlace para el cliente', style: Theme.of(context).textTheme.titleLarge)),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, size: 20),
                tooltip: 'Cerrar',
              ),
            ]),
          ),
          const Divider(),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(
                  'Una página de solo lectura donde el cliente ve el estado del asunto, las próximas audiencias y '
                  'citas, las novedades que marques como visibles y los documentos que compartas. No necesita '
                  'usuario ni contraseña: quien tenga la dirección puede verla.',
                  style: TextStyle(color: t.tenue),
                ),
                const SizedBox(height: 16),
                _Contenido(widget.e),
                const SizedBox(height: 20),
                if (enlaces.isLoading && !enlaces.hasValue)
                  const Center(child: CircularProgressIndicator(strokeWidth: 2))
                else if (vigente != null)
                  _Vigente(
                    vigente,
                    onAnular: () => _anular(vigente),
                    onNuevo: () => _crear(anterior: vigente),
                    onCorreo: cliente?.email == null
                        ? null
                        : () => notificarCliente(
                              context,
                              widget.e,
                              cliente!,
                              asunto: 'Consulta en línea de su asunto ${widget.e.referencia}',
                              mensaje: 'Puede consultar en todo momento el estado de su asunto '
                                  '«${widget.e.titulo}», las próximas fechas y los documentos que le '
                                  'compartamos en esta dirección:\n\n${direccionCaso(vigente.token)}\n\n'
                                  'Le rogamos que no la reenvíe: cualquiera que la tenga puede verla.'
                                  '${vigente.expira == null ? '' : '\nEstará disponible hasta el '
                                      '${fechaLarga(vigente.expira!.subtract(const Duration(days: 1)))}.'}',
                            ),
                  )
                else
                  Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    DropdownButtonFormField<int?>(
                      initialValue: _dias,
                      decoration: const InputDecoration(labelText: 'Validez'),
                      items: const [
                        DropdownMenuItem(value: 30, child: Text('30 días')),
                        DropdownMenuItem(value: 90, child: Text('3 meses')),
                        DropdownMenuItem(value: 180, child: Text('6 meses')),
                        DropdownMenuItem(value: 365, child: Text('1 año')),
                        DropdownMenuItem(value: null, child: Text('Hasta que lo anule')),
                      ],
                      onChanged: (v) => setState(() => _dias = v),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _ocupado ? null : _crear,
                      icon: const Icon(Icons.link, size: 18),
                      label: const Text('Crear enlace'),
                    ),
                  ]),
                if (Config.modoDemo) ...[
                  const SizedBox(height: 14),
                  Text(
                    'En la demostración los datos viven en este navegador: el enlace solo se abre desde aquí.',
                    style: TextStyle(color: t.aviso, fontSize: 12),
                  ),
                ],
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Resumen de lo que verá el cliente.
class _Contenido extends ConsumerWidget {
  const _Contenido(this.e);

  final Expediente e;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final hoy = soloDia(DateTime.now());
    final fechas = (ref.watch(plazosProvider).value ?? const <Plazo>[])
        .where((p) => p.expedienteId == e.id && !p.completado && !p.fecha.isBefore(hoy) && plazoParaCliente(p))
        .length;
    final novedades =
        (ref.watch(actuacionesProvider(e.id)).value ?? const <Actuacion>[]).where((a) => a.visibleCliente).length;
    final documentos =
        (ref.watch(archivosProvider(e.id)).value ?? const <Archivo>[]).where((a) => a.compartido).length;

    String n(int v, String uno, String varios) => '$v ${v == 1 ? uno : varios}';
    final filas = [
      (Icons.event_outlined, n(fechas, 'fecha próxima', 'fechas próximas'),
          'Audiencias, reuniones y plazos marcados con «avisar al cliente».'),
      (Icons.history, n(novedades, 'novedad', 'novedades'), 'Actuaciones con el ojo activado en el historial.'),
      (Icons.folder_shared_outlined, n(documentos, 'documento', 'documentos'),
          'Archivos marcados como «Compartir con el cliente».'),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(border: Border.all(color: t.linea), borderRadius: BorderRadius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(children: [
          for (final (icono, titulo, detalle) in filas)
            ListTile(
              dense: true,
              leading: Icon(icono, size: 20, color: t.tenue),
              title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(detalle),
            ),
        ]),
      ),
    );
  }
}

class _Vigente extends StatelessWidget {
  const _Vigente(this.enlace, {required this.onAnular, required this.onNuevo, this.onCorreo});

  final EnlaceCliente enlace;
  final VoidCallback onAnular;
  final VoidCallback onNuevo;
  final VoidCallback? onCorreo;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final url = direccionCaso(enlace.token);
    final expira = enlace.expira;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      InputDecorator(
        decoration: const InputDecoration(labelText: 'Dirección'),
        child: SelectableText(url, maxLines: 2, style: const TextStyle(fontSize: 13)),
      ),
      const SizedBox(height: 8),
      Text(
        [
          'Creado el ${fechaCorta(enlace.creado.toLocal())}',
          expira == null
              ? 'sin vencimiento'
              : 'válido hasta el ${fechaCorta(expira.toLocal().subtract(const Duration(days: 1)))}',
          enlace.accesos == 0
              ? 'aún no se ha abierto'
              : '${enlace.accesos == 1 ? 'abierto 1 vez' : 'abierto ${enlace.accesos} veces'}'
                  '${enlace.ultimoAcceso == null ? '' : ', la última ${relativo(enlace.ultimoAcceso!.toLocal())}'}',
        ].join(' · '),
        style: TextStyle(color: t.tenue, fontSize: 12),
      ),
      const SizedBox(height: 14),
      Wrap(spacing: 10, runSpacing: 10, children: [
        FilledButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: url));
            if (context.mounted) aviso(context, 'Dirección copiada');
          },
          icon: const Icon(Icons.copy, size: 18),
          label: const Text('Copiar'),
        ),
        if (onCorreo != null)
          FilledButton.tonalIcon(
            onPressed: onCorreo,
            icon: const Icon(Icons.mail_outline, size: 18),
            label: const Text('Enviar por correo'),
          ),
        OutlinedButton.icon(
          onPressed: () => web.window.open(url, '_blank'),
          icon: const Icon(Icons.open_in_new, size: 18),
          label: const Text('Ver como el cliente'),
        ),
      ]),
      const SizedBox(height: 10),
      Wrap(spacing: 4, children: [
        TextButton(onPressed: onNuevo, child: const Text('Generar otra dirección')),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: t.alerta),
          onPressed: onAnular,
          child: const Text('Anular enlace'),
        ),
      ]),
    ]);
  }
}
