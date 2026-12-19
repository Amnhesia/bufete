import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/plantillas.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';
import 'contexto.dart';

class PlantillaPage extends ConsumerWidget {
  const PlantillaPage({super.key, required this.id});

  /// `nueva` para crear una.
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (id == 'nueva') return const _Editor(null);
    return Asincrono(ref.watch(plantillasProvider), builder: (List<Plantilla> lista) {
      final p = lista.where((p) => p.id == id).firstOrNull;
      return p == null
          ? const Pagina(children: [Vacio('La plantilla no existe.')])
          : _Editor(p, key: ValueKey(p.id));
    });
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor(this.plantilla, {super.key});

  final Plantilla? plantilla;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.plantilla?.nombre);
  late final _categoria = TextEditingController(text: widget.plantilla?.categoria ?? 'General');
  late final _descripcion = TextEditingController(text: widget.plantilla?.descripcion);
  late final _cuerpo = TextEditingController(text: widget.plantilla?.cuerpo)
    ..addListener(() => setState(() {}));
  bool _guardando = false;

  @override
  void dispose() {
    for (final c in [_nombre, _categoria, _descripcion, _cuerpo]) {
      c.dispose();
    }
    super.dispose();
  }

  void _insertar(String marcador) {
    final sel = _cuerpo.selection;
    final texto = _cuerpo.text;
    final inicio = sel.isValid ? sel.start : texto.length;
    final fin = sel.isValid ? sel.end : texto.length;
    _cuerpo.value = TextEditingValue(
      text: texto.replaceRange(inicio, fin, marcador),
      selection: TextSelection.collapsed(offset: inicio + marcador.length),
    );
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _guardando = true);
    final repo = ref.read(repoProvider);
    final ok = await intentar(
      context,
      () => repo.guardarPlantilla(Plantilla(
        id: widget.plantilla?.id ?? repo.nuevoId(),
        nombre: _nombre.text.trim(),
        categoria: _categoria.text.trim().isEmpty ? 'General' : _categoria.text.trim(),
        descripcion: _descripcion.text.trim(),
        cuerpo: _cuerpo.text,
      )),
      hecho: 'Plantilla guardada',
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok) {
      ref.invalidate(plantillasProvider);
      context.go('/escritos');
    }
  }

  Future<void> _eliminar() async {
    final p = widget.plantilla!;
    if (!await confirmar(context, 'Eliminar plantilla',
        '«${p.nombre}» dejará de estar disponible. Los escritos ya generados no se tocan.')) {
      return;
    }
    if (!mounted) return;
    if (await intentar(context, () => ref.read(repoProvider).eliminarPlantilla(p.id))) {
      ref.invalidate(plantillasProvider);
      if (mounted) context.go('/escritos');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final campos = camposDe(_cuerpo.text);
    final ancho = MediaQuery.sizeOf(context).width >= 1100;

    final editor = Seccion(
      titulo: 'Texto',
      child: TextFormField(
        controller: _cuerpo,
        minLines: 24,
        maxLines: null,
        style: const TextStyle(fontFamily: 'SourceSerif', fontWeight: FontWeight.w400, fontSize: 15, height: 1.6),
        decoration: const InputDecoration(
          hintText: 'Escribe el modelo. Usa {{nombre_del_dato}} donde vaya un dato variable.',
        ),
        validator: obligatorio,
      ),
    );

    final ayuda = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Seccion(
        titulo: 'Datos detectados (${campos.length})',
        child: campos.isEmpty
            ? Text('Aún no hay marcadores.', style: TextStyle(color: t.tenue))
            : Wrap(spacing: 6, runSpacing: 6, children: [
                for (final c in campos)
                  Etiqueta(
                    c.tipo == TipoCampo.texto ? c.clave : '${c.clave} · ${c.tipo.name}',
                    color: c.automatico ? t.ok : Theme.of(context).colorScheme.primary,
                  ),
              ]),
      ),
      const SizedBox(height: 20),
      Seccion(
        titulo: 'Insertar dato automático',
        relleno: false,
        child: Column(children: [
          for (final e in camposAutomaticos.entries)
            ListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              title: Text(e.value),
              subtitle: Text('{{${e.key}}}', style: TextStyle(color: t.tenue, fontSize: 12)),
              trailing: const Icon(Icons.add, size: 16),
              onTap: () => _insertar('{{${e.key}}}'),
            ),
        ]),
      ),
      const SizedBox(height: 20),
      Seccion(
        titulo: 'Cómo funciona',
        child: DefaultTextStyle.merge(
          style: TextStyle(fontSize: 13, color: t.tenue, height: 1.55),
          child: const Text(
            'Cada {{dato}} se convierte en un campo del formulario al redactar. '
            'Los datos con punto se rellenan solos desde el expediente.\n\n'
            'Tipo tras dos puntos:\n'
            '{{fecha_audiencia:fecha}} → 12 de marzo de 2027\n'
            '{{monto:moneda}} → 3,250.00\n'
            '{{monto_letras:letras}} → TRES MIL DOSCIENTOS CINCUENTA Y 00/100 SOLES\n'
            '{{vendedor_dni:dni}} → consulta RENIEC y rellena {{vendedor_nombre}}\n'
            '{{empresa_ruc:ruc}} → consulta SUNAT y rellena {{empresa_razon_social}} y {{empresa_domicilio}}\n'
            '{{dias:numero}}, {{hechos:parrafo}}\n\n'
            'Formato al inicio de línea:\n'
            '>> derecha (sumilla)   ^^ centrado   << izquierda   - viñeta\n'
            'Dentro del texto: **negrita** y ++subrayado++.',
          ),
        ),
      ),
    ]);

    return Pagina(ancho: 1400, children: [
      TextButton.icon(
        style: TextButton.styleFrom(
            alignment: Alignment.centerLeft, padding: EdgeInsets.zero, foregroundColor: t.tenue),
        onPressed: () => context.go('/escritos'),
        icon: const Icon(Icons.arrow_back, size: 16),
        label: const Text('Escritos'),
      ),
      Cabecera(widget.plantilla == null ? 'Nueva plantilla' : 'Editar plantilla', acciones: [
        if (widget.plantilla != null)
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: t.alerta),
            onPressed: _eliminar,
            child: const Text('Eliminar'),
          ),
        FilledButton(onPressed: _guardando ? null : _guardar, child: const Text('Guardar plantilla')),
      ]),
      Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Rejilla(columnas: 3, children: [
            TextFormField(
                controller: _nombre,
                decoration: const InputDecoration(labelText: 'Nombre'),
                validator: obligatorio),
            TextFormField(controller: _categoria, decoration: const InputDecoration(labelText: 'Categoría')),
            TextFormField(controller: _descripcion, decoration: const InputDecoration(labelText: 'Para qué sirve')),
          ]),
          const SizedBox(height: 20),
          if (ancho)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 5, child: editor),
              const SizedBox(width: 20),
              SizedBox(width: 340, child: ayuda),
            ])
          else ...[editor, const SizedBox(height: 20), ayuda],
        ]),
      ),
    ]);
  }
}
