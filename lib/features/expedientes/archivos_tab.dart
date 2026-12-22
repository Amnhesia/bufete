import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/archivos.dart';
import '../../core/descarga.dart';
import '../../core/formato.dart';
import '../../core/subida.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/campo_fecha.dart';
import '../../widgets/comunes.dart';
import '../../widgets/visor.dart';
import '../calendario/plazo_form.dart';

IconData iconoArchivo(String nombre) => switch (extensionDe(nombre)) {
      'pdf' => Icons.picture_as_pdf_outlined,
      'jpg' || 'jpeg' || 'png' || 'webp' || 'gif' => Icons.image_outlined,
      'xls' || 'xlsx' || 'ods' => Icons.table_chart_outlined,
      'txt' => Icons.notes,
      _ => Icons.description_outlined,
    };

void _refrescar(WidgetRef ref, String expedienteId) {
  ref.invalidate(archivosProvider(expedienteId));
  ref.invalidate(archivosProvider(null));
}

/// Elige uno o varios archivos y los sube al expediente tras confirmar su
/// clasificación.
Future<void> subirArchivos(BuildContext context, WidgetRef ref, String expedienteId) async {
  final elegidos = await elegirArchivos(aceptar: extensionesAceptadas);
  if (elegidos == null || elegidos.isEmpty || !context.mounted) return;
  final validos = <ArchivoElegido>[];
  final rechazados = <String>[];
  for (final a in elegidos) {
    final motivo = validarArchivo(a.nombre, a.bytes.length);
    motivo == null ? validos.add(a) : rechazados.add(motivo);
  }
  if (validos.isEmpty) {
    aviso(context, rechazados.join('\n'), error: true);
    return;
  }
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _Subida(expedienteId, validos, rechazados),
  );
}

class _Pendiente {
  _Pendiente(this.nombre, this.bytes) : categoria = CategoriaArchivo.segun(nombre);

  final String nombre;
  final Uint8List bytes;
  CategoriaArchivo categoria;
  DateTime? fecha;
  String? error;
  bool hecho = false;
}

class _Subida extends ConsumerStatefulWidget {
  const _Subida(this.expedienteId, this.archivos, this.rechazados);

  final String expedienteId;
  final List<ArchivoElegido> archivos;
  final List<String> rechazados;

  @override
  ConsumerState<_Subida> createState() => _SubidaState();
}

class _SubidaState extends ConsumerState<_Subida> {
  late final _lista = [for (final a in widget.archivos) _Pendiente(nombreLimpio(a.nombre), a.bytes)];
  int? _subiendo;

  Future<void> _subir() async {
    final repo = ref.read(repoProvider);
    for (final (i, p) in _lista.indexed) {
      if (p.hecho) continue;
      setState(() {
        _subiendo = i;
        p.error = null;
      });
      try {
        await repo.subirArchivo(
          expedienteId: widget.expedienteId,
          nombre: p.nombre,
          bytes: p.bytes,
          categoria: p.categoria,
          fecha: p.fecha,
        );
        p.hecho = true;
      } catch (e) {
        p.error = '$e';
      }
    }
    if (!mounted) return;
    _refrescar(ref, widget.expedienteId);
    final fallidos = _lista.where((p) => !p.hecho).length;
    setState(() => _subiendo = null);
    if (fallidos == 0) {
      Navigator.pop(context);
      aviso(context, _lista.length == 1 ? 'Archivo guardado' : '${_lista.length} archivos guardados');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final ocupado = _subiendo != null;
    final pendientes = _lista.where((p) => !p.hecho).length;
    return DialogoFormulario(
      titulo: _lista.length == 1 ? 'Subir archivo' : 'Subir ${_lista.length} archivos',
      ancho: 720,
      guardando: ocupado,
      textoGuardar: _lista.any((p) => p.error != null) ? 'Reintentar' : 'Subir',
      onGuardar: _subir,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final r in widget.rechazados)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(r, style: TextStyle(color: t.aviso, fontSize: 13)),
          ),
        for (final (i, p) in _lista.indexed) ...[
          if (i > 0) const Divider(height: 24),
          Row(children: [
            Icon(iconoArchivo(p.nombre), color: t.tenue, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(p.nombre, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            Text(tamanoLegible(p.bytes.length), style: TextStyle(color: t.tenue, fontSize: 13)),
            const SizedBox(width: 10),
            SizedBox.square(
              dimension: 20,
              child: p.hecho
                  ? Icon(Icons.check_circle, color: t.ok, size: 20)
                  : _subiendo == i
                      ? const CircularProgressIndicator(strokeWidth: 2)
                      : p.error != null
                          ? Icon(Icons.error_outline, color: t.alerta, size: 20)
                          : null,
            ),
          ]),
          const SizedBox(height: 10),
          Rejilla(children: [
            DropdownButtonFormField<CategoriaArchivo>(
              initialValue: p.categoria,
              decoration: const InputDecoration(labelText: 'Tipo de documento', isDense: true),
              items: [
                for (final c in CategoriaArchivo.values) DropdownMenuItem(value: c, child: Text(c.etiqueta)),
              ],
              onChanged: ocupado || p.hecho ? null : (v) => setState(() => p.categoria = v!),
            ),
            CampoFecha(
              etiqueta: 'Fecha del documento (opcional)',
              valor: p.fecha,
              onCambio: (d) => setState(() => p.fecha = d),
            ),
          ]),
          if (p.error != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(p.error!, style: TextStyle(color: t.alerta, fontSize: 13)),
            ),
        ],
        if (pendientes > 0 && _lista.length > 1 && ocupado)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text('Subiendo ${_subiendo! + 1} de ${_lista.length}…', style: TextStyle(color: t.tenue)),
          ),
      ]),
    );
  }
}

/// Pestaña «Archivos» de la ficha del expediente.
class ArchivosExpediente extends ConsumerStatefulWidget {
  const ArchivosExpediente(this.expediente, {super.key});

  final Expediente expediente;

  @override
  ConsumerState<ArchivosExpediente> createState() => _ArchivosExpedienteState();
}

class _ArchivosExpedienteState extends ConsumerState<ArchivosExpediente> {
  CategoriaArchivo? _filtro;

  String get _id => widget.expediente.id;

  Future<void> _ver(Archivo a) =>
      verDocumento(context, nombre: a.nombre, cargar: () => ref.read(repoProvider).descargarArchivo(a));

  Future<void> _descargar(Archivo a) async {
    await intentar(context, () async {
      descargar(a.nombre, await ref.read(repoProvider).descargarArchivo(a), a.tipo);
    });
  }

  Future<void> _compartir(Archivo a) async {
    await intentar(context, () => ref.read(repoProvider).guardarArchivo(a.copyWith(compartido: !a.compartido)),
        hecho: a.compartido ? 'El cliente ya no verá «${a.nombre}»' : 'El cliente podrá ver «${a.nombre}» en su enlace');
    _refrescar(ref, _id);
  }

  Future<void> _eliminar(Archivo a) async {
    if (!await confirmar(context, 'Eliminar archivo', '«${a.nombre}» se borrará del expediente.')) return;
    if (!mounted) return;
    await intentar(context, () => ref.read(repoProvider).eliminarArchivo(a), hecho: 'Archivo eliminado');
    _refrescar(ref, _id);
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final usuarios = ref.watch(usuariosPorIdProvider);
    final subir = FilledButton.tonalIcon(
      onPressed: () => subirArchivos(context, ref, _id),
      icon: const Icon(Icons.upload_file, size: 18),
      label: const Text('Subir archivos'),
    );
    return Seccion(
      titulo: 'Documentos del expediente',
      relleno: false,
      accion: subir,
      child: Asincrono(ref.watch(archivosProvider(_id)), builder: (List<Archivo> todos) {
        if (todos.isEmpty) {
          return const Vacio(
            'Guarda aquí resoluciones, cédulas, escritos presentados y anexos.\n'
            'PDF, Word, Excel o imágenes, hasta 25 MB cada uno.',
            icono: Icons.folder_open_outlined,
          );
        }
        final categorias = {for (final a in todos) a.categoria}.toList()..sort((a, b) => a.index - b.index);
        final filtro = categorias.contains(_filtro) ? _filtro : null;
        final lista = todos.where((a) => filtro == null || a.categoria == filtro).toList();
        final total = todos.fold<int>(0, (s, a) => s + a.tamano);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (categorias.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                ChoiceChip(
                  label: Text('Todos (${todos.length})'),
                  selected: filtro == null,
                  onSelected: (_) => setState(() => _filtro = null),
                ),
                for (final c in categorias)
                  ChoiceChip(
                    label: Text('${c.etiqueta} (${todos.where((a) => a.categoria == c).length})'),
                    selected: filtro == c,
                    onSelected: (_) => setState(() => _filtro = c),
                  ),
              ]),
            ),
          for (final (i, a) in lista.indexed) ...[
            if (i > 0) const Divider(indent: 16, endIndent: 16),
            ListTile(
              leading: Icon(iconoArchivo(a.nombre), color: t.tenue),
              title: Text(a.nombre, overflow: TextOverflow.ellipsis),
              subtitle: Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Text([
                  a.categoria.etiqueta,
                  if (a.fecha != null) fechaCorta(a.fecha!),
                  tamanoLegible(a.tamano),
                  'subido ${fechaCorta(a.creado)}${usuarios[a.subidoPor] == null ? '' : ' por ${usuarios[a.subidoPor]!.nombre.split(' ').first}'}',
                ].join(' · ')),
                if (a.compartido) Etiqueta('Lo ve el cliente', color: t.ok),
              ]),
              onTap: () => _ver(a),
              trailing: MenuAnchor(
                builder: (_, c, _) => IconButton(
                  tooltip: 'Opciones',
                  onPressed: () => c.isOpen ? c.close() : c.open(),
                  icon: const Icon(Icons.more_vert),
                ),
                menuChildren: [
                  MenuItemButton(
                    leadingIcon: const Icon(Icons.visibility_outlined, size: 18),
                    onPressed: () => _ver(a),
                    child: const Text('Ver'),
                  ),
                  MenuItemButton(
                    leadingIcon: const Icon(Icons.download_outlined, size: 18),
                    onPressed: () => _descargar(a),
                    child: const Text('Descargar'),
                  ),
                  MenuItemButton(
                    leadingIcon: const Icon(Icons.edit_outlined, size: 18),
                    onPressed: () => showDialog<void>(context: context, builder: (_) => _EditarArchivo(a)),
                    child: const Text('Editar datos'),
                  ),
                  MenuItemButton(
                    leadingIcon: Icon(a.compartido ? Icons.person_off_outlined : Icons.person_outline, size: 18),
                    onPressed: () => _compartir(a),
                    child: Text(a.compartido ? 'Dejar de compartir con el cliente' : 'Compartir con el cliente'),
                  ),
                  if (a.categoria == CategoriaArchivo.cedula || a.categoria == CategoriaArchivo.resolucion)
                    MenuItemButton(
                      leadingIcon: const Icon(Icons.event_outlined, size: 18),
                      onPressed: () => editarPlazo(context, ref,
                          expedienteId: _id, notificacion: a.fecha ?? a.creado),
                      child: const Text('Calcular plazo desde esta notificación'),
                    ),
                  MenuItemButton(
                    leadingIcon: Icon(Icons.delete_outline, size: 18, color: t.alerta),
                    onPressed: () => _eliminar(a),
                    child: Text('Eliminar', style: TextStyle(color: t.alerta)),
                  ),
                ],
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Text(
              '${todos.length} ${todos.length == 1 ? 'archivo' : 'archivos'} · ${tamanoLegible(total)}',
              style: TextStyle(color: t.tenue, fontSize: 12),
            ),
          ),
        ]);
      }),
    );
  }
}

class _EditarArchivo extends ConsumerStatefulWidget {
  const _EditarArchivo(this.archivo);

  final Archivo archivo;

  @override
  ConsumerState<_EditarArchivo> createState() => _EditarArchivoState();
}

class _EditarArchivoState extends ConsumerState<_EditarArchivo> {
  late final Archivo a = widget.archivo;
  late final String _ext = extensionDe(a.nombre);
  late final _nombre = TextEditingController(
      text: _ext.isEmpty ? a.nombre : a.nombre.substring(0, a.nombre.length - _ext.length - 1));
  late final _notas = TextEditingController(text: a.notas);
  late CategoriaArchivo _categoria = a.categoria;
  late DateTime? _fecha = a.fecha;
  late bool _compartido = a.compartido;
  final _form = GlobalKey<FormState>();
  bool _guardando = false;

  @override
  void dispose() {
    _nombre.dispose();
    _notas.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _guardando = true);
    final nombre = nombreLimpio('${_nombre.text.trim()}${_ext.isEmpty ? '' : '.$_ext'}');
    final ok = await intentar(
      context,
      () => ref.read(repoProvider).guardarArchivo(a.copyWith(
            nombre: nombre,
            categoria: _categoria,
            fecha: _fecha,
            quitarFecha: _fecha == null,
            notas: _notas.text.trim(),
            compartido: _compartido,
          )),
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok) {
      _refrescar(ref, a.expedienteId);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DialogoFormulario(
      titulo: 'Datos del archivo',
      guardando: _guardando,
      onGuardar: _guardar,
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextFormField(
            controller: _nombre,
            decoration: InputDecoration(labelText: 'Nombre', suffixText: _ext.isEmpty ? null : '.$_ext'),
            validator: obligatorio,
          ),
          const SizedBox(height: 14),
          Rejilla(children: [
            DropdownButtonFormField<CategoriaArchivo>(
              initialValue: _categoria,
              decoration: const InputDecoration(labelText: 'Tipo de documento'),
              items: [
                for (final c in CategoriaArchivo.values) DropdownMenuItem(value: c, child: Text(c.etiqueta)),
              ],
              onChanged: (v) => setState(() => _categoria = v!),
            ),
            Row(children: [
              Expanded(
                child: CampoFecha(
                  etiqueta: 'Fecha del documento',
                  valor: _fecha,
                  onCambio: (d) => setState(() => _fecha = d),
                ),
              ),
              if (_fecha != null)
                IconButton(
                  tooltip: 'Quitar fecha',
                  onPressed: () => setState(() => _fecha = null),
                  icon: const Icon(Icons.close, size: 18),
                ),
            ]),
          ]),
          const SizedBox(height: 14),
          TextFormField(
            controller: _notas,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Notas internas'),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _compartido,
            onChanged: (v) => setState(() => _compartido = v),
            title: const Text('Compartir con el cliente'),
            subtitle: const Text('Lo podrá ver y descargar desde su enlace de consulta. Las notas no se muestran.'),
          ),
        ]),
      ),
    );
  }
}
