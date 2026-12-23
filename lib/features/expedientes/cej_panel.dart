import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cej.dart';
import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/novedades.dart';
import '../../data/providers.dart';
import '../../data/seguimiento_cej.dart';
import '../../widgets/comunes.dart';
import '../calendario/plazo_form.dart';
import '../cej/actualizar_cej.dart';

// Se refresca a través del contenedor: la fila que lanzó la acción puede
// haber desaparecido (pasa de «por revisar» a «al día»).
void refrescarCej(ProviderContainer c, String expedienteId) {
  c.invalidate(expedientesProvider);
  c.invalidate(archivosProvider);
  c.invalidate(actuacionesProvider(expedienteId));
  c.invalidate(actividadProvider);
  c.invalidate(plazosProvider);
}

/// Abre el diálogo para pegar el detalle copiado del CEJ.
Future<void> pegarMovimientosCej(BuildContext context, Expediente e) =>
    showDialog<void>(context: context, builder: (_) => _PegarCej(e));

/// Anota una revisión sin movimientos nuevos.
Future<void> anotarRevisionCej(BuildContext context, WidgetRef ref, Expediente e) async {
  final contenedor = ProviderScope.containerOf(context, listen: false);
  final ok = await intentar(
    context,
    () => ref.read(repoProvider).registrarRevisionCej(e, autorId: ref.read(usuarioProvider)?.id),
    hecho: 'Revisión anotada: ${e.referencia}',
  );
  if (ok) refrescarCej(contenedor, e.id);
}

/// Recuadro del CEJ en el historial de un expediente judicial.
class PanelCej extends ConsumerWidget {
  const PanelCej(this.e, this.numero, {super.key});

  final Expediente e;
  final NumeroCej numero;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final cada = ref.watch(ajustesProvider).value?.cejDias ?? 7;
    final pendiente = tocaRevisarCej(e, cada);
    final revision = e.cejRevisado == null
        ? 'Aún no se ha revisado en el CEJ.'
        : 'Última revisión: ${revisionCej(e)} (${fechaCorta(e.cejRevisado!.toLocal())}).';
    final faltan = (ref.watch(actuacionesProvider(e.id)).value ?? const <Actuacion>[]).where((a) => a.faltaArchivo).length;

    return Seccion(
      titulo: 'Consulta de expedientes judiciales (CEJ)',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Icon(pendiente ? Icons.schedule : Icons.check_circle_outline, size: 18, color: pendiente ? t.aviso : t.ok),
          Text(revision, style: TextStyle(color: pendiente ? t.aviso : null)),
          if (e.cejEstado != null) Etiqueta(e.cejEstado!, color: t.tenue),
        ]),
        if (faltan > 0) ...[
          const SizedBox(height: 8),
          Text(
            faltan == 1
                ? 'Falta traer el archivo de 1 actuado. Pulsa «Actualizar».'
                : 'Falta traer los archivos de $faltan actuados. Pulsa «Actualizar».',
            style: TextStyle(color: t.aviso),
          ),
        ],
        const SizedBox(height: 14),
        Wrap(spacing: 18, runSpacing: 10, children: [
          for (final (etiqueta, valor) in [
            ('Distrito judicial', '${numero.distritoNombre} (${numero.distrito})'),
            ('Órgano', '${numero.organoNombre} (${numero.organo})'),
            ('Especialidad', '${numero.especialidadNombre} (${numero.especialidad})'),
            ('Año', numero.anio),
            ('N° de expediente', numero.numero),
          ])
            _Copiable(etiqueta, valor),
        ]),
        const SizedBox(height: 16),
        Wrap(spacing: 10, runSpacing: 10, children: [
          FilledButton.icon(
            onPressed: () => actualizarDesdeCej(context, ref, [e]),
            icon: const Icon(Icons.sync, size: 18),
            label: const Text('Actualizar'),
          ),
          OutlinedButton.icon(
            onPressed: () => abrirEnCej(context, ref, e),
            icon: const Icon(Icons.open_in_new, size: 18),
            label: const Text('Abrir el CEJ'),
          ),
          OutlinedButton.icon(
            onPressed: () => pegarMovimientosCej(context, e),
            icon: const Icon(Icons.content_paste, size: 18),
            label: const Text('Pegar movimientos'),
          ),
          OutlinedButton(
            onPressed: () => anotarRevisionCej(context, ref, e),
            child: const Text('Revisado, sin novedades'),
          ),
        ]),
        const SizedBox(height: 10),
        Text(
          '«Actualizar» y «Abrir el CEJ» abren el CEJ al costado con los datos puestos: escribes el código de la '
          'imagen y lo nuevo (estado, especialista, escritos y resoluciones) queda en el expediente, con el archivo de '
          'cada actuado que el CEJ deje descargar. «Actualizar» cierra esa ventana al terminar; «Abrir el CEJ» la deja '
          'abierta para mirarla. '
          'También puedes copiar el detalle del CEJ (Ctrl+A) y pegarlo. Lo repetido se ignora.',
          style: TextStyle(color: t.tenue, fontSize: 12),
        ),
      ]),
    );
  }
}

class _Copiable extends StatelessWidget {
  const _Copiable(this.etiqueta, this.valor);

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    // Se copia el código o el número, que es lo que pide el formulario.
    final copia = RegExp(r'\(([^)]+)\)$').firstMatch(valor)?.group(1) ?? valor;
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () async {
        await Clipboard.setData(ClipboardData(text: copia));
        if (context.mounted) aviso(context, '$etiqueta copiado: $copia');
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(etiqueta, style: TextStyle(color: t.tenue, fontSize: 12)),
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(valor, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(width: 4),
            Icon(Icons.copy, size: 13, color: t.tenue),
          ]),
        ]),
      ),
    );
  }
}

class _PegarCej extends ConsumerStatefulWidget {
  const _PegarCej(this.e);

  final Expediente e;

  @override
  ConsumerState<_PegarCej> createState() => _PegarCejState();
}

class _PegarCejState extends ConsumerState<_PegarCej> {
  final _texto = TextEditingController();
  LecturaCej _lectura = const LecturaCej();
  bool _guardando = false;
  // El especialista cambia a menudo; el órgano casi nunca, y el nombre que
  // escribió el estudio suele ser más legible que el del CEJ.
  bool _actualizarEspecialista = true;
  bool _actualizarOrgano = false;

  @override
  void initState() {
    super.initState();
    _texto.addListener(() => setState(() => _lectura = leerTextoCej(_texto.text)));
  }

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  Future<void> _pegar() async {
    final datos = await Clipboard.getData(Clipboard.kTextPlain);
    if (datos?.text != null) _texto.text = datos!.text!;
  }

  /// El número pegado no es el de este expediente.
  bool get _otroExpediente {
    final pegado = NumeroCej.leer(_lectura.expediente);
    return pegado != null && '$pegado' != '${NumeroCej.leer(widget.e.autos)}';
  }

  Future<void> _registrar(Set<String> registradas) async {
    setState(() => _guardando = true);
    final l = _lectura;
    final repo = ref.read(repoProvider);
    final autor = ref.read(usuarioProvider)?.id;
    var nuevos = 0;
    var novedades = const Novedades();
    final ok = await intentar(context, () async {
      novedades = await conAgenda(repo, widget.e.id, autorId: autor, () async {
        final lista = await repo.registrarRevisionCej(
              widget.e,
              movimientos: l.movimientos,
              estado: l.situacion,
              especialista: _actualizarEspecialista ? distintoDelCej(l.especialista, widget.e.especialista) : null,
              organo: _actualizarOrgano ? distintoDelCej(l.organo, widget.e.organo) : null,
              autorId: autor,
            );
        nuevos = lista.length;
      });
    });
    if (!mounted) return;
    setState(() => _guardando = false);
    if (!ok) return;
    refrescarCej(ProviderScope.containerOf(context, listen: false), widget.e.id);
    Navigator.pop(context);
    final hecho = switch (nuevos) {
      0 => 'Sin movimientos nuevos. Revisión anotada.',
      1 => '1 movimiento nuevo en el historial',
      _ => '$nuevos movimientos nuevos en el historial',
    };
    aviso(context, [hecho, ?resumenAgenda(novedades.agenda), ?novedades.error].join('. '), error: novedades.error != null);
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final l = _lectura;
    final registradas = {
      for (final a in ref.watch(actuacionesProvider(widget.e.id)).value ?? const <Actuacion>[]) ?a.clave,
    };
    final nuevos = l.movimientos.where((m) => !m.registradoEn(registradas)).length;
    final especialista = distintoDelCej(l.especialista, widget.e.especialista);
    final organo = distintoDelCej(l.organo, widget.e.organo);
    final bloqueado = _texto.text.trim().isNotEmpty && (l.vacia || _otroExpediente);

    return DialogoFormulario(
      titulo: 'Pegar movimientos del CEJ',
      ancho: 820,
      guardando: _guardando,
      textoGuardar: nuevos == 0 ? 'Anotar revisión' : 'Registrar $nuevos ${nuevos == 1 ? 'movimiento' : 'movimientos'}',
      onGuardar: () => bloqueado
          ? aviso(context, 'El texto pegado no sirve para este expediente.', error: true)
          : _registrar(registradas),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Text('Expediente ${widget.e.autos}',
                style: TextStyle(color: t.tenue, fontWeight: FontWeight.w600)),
          ),
          TextButton.icon(
            onPressed: _pegar,
            icon: const Icon(Icons.content_paste, size: 16),
            label: const Text('Pegar del portapapeles'),
          ),
        ]),
        const SizedBox(height: 6),
        TextField(
          controller: _texto,
          minLines: 6,
          maxLines: 10,
          style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          decoration: const InputDecoration(
            hintText: 'Pega aquí el detalle del expediente copiado del CEJ '
                '(«Fecha de Resolución», «Acto», «Sumilla»…).',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 14),
        if (_texto.text.trim().isEmpty)
          const SizedBox.shrink()
        else if (_otroExpediente)
          Text('El texto pegado es del expediente ${l.expediente}, no de este.', style: TextStyle(color: t.alerta))
        else if (l.vacia)
          Text(
            'No se reconocen movimientos. Copia la página de detalle del expediente completa, '
            'con las etiquetas «Fecha de Resolución», «Acto» y «Sumilla».',
            style: TextStyle(color: t.alerta),
          )
        else ...[
          Text(
            [
              '${l.movimientos.length} ${l.movimientos.length == 1 ? 'movimiento' : 'movimientos'}',
              '$nuevos ${nuevos == 1 ? 'nuevo' : 'nuevos'}',
              if (l.situacion != null) 'estado: ${l.situacion}',
            ].join(' · '),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          for (final m in l.movimientos.take(30))
            FilaMovimientoCej(m, nuevo: !m.registradoEn(registradas), expedienteId: widget.e.id),
          if (l.movimientos.length > 30)
            Text('…y ${l.movimientos.length - 30} más.', style: TextStyle(color: t.tenue)),
          if (especialista != null || organo != null) ...[
            const SizedBox(height: 10),
            const Text('El CEJ trae datos distintos de los del expediente:'),
          ],
          if (especialista != null)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: _actualizarEspecialista,
              onChanged: (v) => setState(() => _actualizarEspecialista = v!),
              title: Text('Especialista: $especialista'),
              subtitle: Text('Ahora: ${widget.e.especialista ?? '—'}'),
            ),
          if (organo != null)
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: _actualizarOrgano,
              onChanged: (v) => setState(() => _actualizarOrgano = v!),
              title: Text('Órgano: $organo'),
              subtitle: Text('Ahora: ${widget.e.organo ?? '—'}'),
            ),
        ],
      ]),
    );
  }
}

/// Un movimiento del CEJ, con el cálculo del plazo a mano si es una resolución.
class FilaMovimientoCej extends ConsumerWidget {
  const FilaMovimientoCej(this.m, {required this.nuevo, required this.expedienteId, super.key});

  final MovimientoCej m;
  final bool nuevo;
  final String expedienteId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 86,
          child: Text(fechaCorta(m.fecha), style: TextStyle(color: t.tenue, fontSize: 13)),
        ),
        Expanded(
          child: Text(m.texto,
              style: TextStyle(fontSize: 13, color: nuevo ? null : t.tenue),
              maxLines: 3,
              overflow: TextOverflow.ellipsis),
        ),
        const SizedBox(width: 8),
        if (!nuevo)
          Text('ya registrado', style: TextStyle(color: t.tenue, fontSize: 12))
        else if (m.resolucion != null)
          TextButton(
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            // Si no consta la fecha de notificación, se propone la del proveído.
            onPressed: () => editarPlazo(context, ref, expedienteId: expedienteId, notificacion: m.proveido ?? m.fecha),
            child: const Text('Calcular plazo'),
          )
        else
          Etiqueta('nuevo', color: t.ok),
      ]),
    );
  }
}
