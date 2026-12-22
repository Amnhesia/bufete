import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/datos_plantilla.dart';
import '../../core/importar_docx.dart';
import '../../core/plantillas.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';
import 'panel_datos.dart';

/// Plantilla nueva a partir de un Word del estudio.
class BorradorPlantilla {
  const BorradorPlantilla({required this.archivo, required this.modelo});

  /// Nombre del archivo de origen.
  final String archivo;
  final ModeloImportado modelo;

  String get nombre {
    final sinExtension = archivo.replaceFirst(RegExp(r'\.docx$', caseSensitive: false), '');
    final limpio = sinExtension.replaceAll(RegExp(r'[_]+'), ' ').trim();
    return limpio.isEmpty ? 'Modelo importado' : limpio;
  }
}

class PlantillaPage extends ConsumerWidget {
  const PlantillaPage({super.key, required this.id, this.borrador});

  /// `nueva` para crear una.
  final String id;
  final BorradorPlantilla? borrador;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (id == 'nueva') return _Editor(null, borrador: borrador, key: ObjectKey(borrador));
    return Asincrono(ref.watch(plantillasProvider), builder: (List<Plantilla> lista) {
      final p = lista.where((p) => p.id == id).firstOrNull;
      return p == null
          ? const Pagina(children: [Vacio('La plantilla no existe.')])
          : _Editor(p, key: ValueKey(p.id));
    });
  }
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor(this.plantilla, {super.key, this.borrador});

  final Plantilla? plantilla;
  final BorradorPlantilla? borrador;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.plantilla?.nombre ?? widget.borrador?.nombre);
  late final _categoria = TextEditingController(
      text: widget.plantilla?.categoria ?? (widget.borrador == null ? 'General' : 'Modelos del estudio'));
  late final _descripcion = TextEditingController(text: widget.plantilla?.descripcion);
  late final _cuerpo = TextEditingController(text: widget.plantilla?.cuerpo ?? widget.borrador?.modelo.cuerpo)
    ..addListener(() => setState(() {}));
  bool _guardando = false;
  late bool _verAvisos = widget.borrador != null;

  String get _seleccion {
    final sel = _cuerpo.selection;
    if (!sel.isValid || sel.isCollapsed) return '';
    return sel.textInside(_cuerpo.text);
  }

  /// Sustituye el texto seleccionado (y, si se pide, sus repeticiones) por un dato.
  Future<void> _convertirEnDato() async {
    final sel = _cuerpo.selection;
    final elegido = _seleccion;
    final texto = elegido.trim();
    if (texto.isEmpty || texto.contains('\n') || texto.contains('{{')) {
      aviso(context, 'Selecciona en el texto una sola palabra o frase, sin saltos de línea ni otros datos.', error: true);
      return;
    }
    final r = await showDialog<({String marcador, bool todas})>(
      context: context,
      builder: (_) => _DialogoDato(texto, repeticiones: _apariciones(texto)),
    );
    if (r == null || !mounted) return;
    final original = _cuerpo.text;
    // Se conservan los espacios que hubiera alrededor de la selección.
    final antes = elegido.substring(0, elegido.indexOf(texto));
    final despues = elegido.substring(antes.length + texto.length);
    final nuevo = r.todas
        ? original.replaceAll(_palabraExacta(texto), r.marcador)
        : original.replaceRange(sel.start, sel.end, '$antes${r.marcador}$despues');
    _cuerpo.value = TextEditingValue(
      text: nuevo,
      selection: TextSelection.collapsed(offset: r.todas ? sel.start : sel.start + antes.length + r.marcador.length),
    );
  }

  RegExp _palabraExacta(String texto) =>
      RegExp('(?<![\\p{L}\\p{N}])${RegExp.escape(texto)}(?![\\p{L}\\p{N}])', unicode: true);

  int _apariciones(String texto) => _palabraExacta(texto).allMatches(_cuerpo.text).length;

  @override
  void dispose() {
    for (final c in [_nombre, _categoria, _descripcion, _cuerpo]) {
      c.dispose();
    }
    super.dispose();
  }

  void _insertar(String marcador, {bool lineaPropia = false}) {
    final sel = _cuerpo.selection;
    final texto = _cuerpo.text;
    final inicio = sel.isValid ? sel.start : texto.length;
    final fin = sel.isValid ? sel.end : texto.length;
    if (lineaPropia) {
      if (inicio > 0 && texto[inicio - 1] != '\n') marcador = '\n$marcador';
      if (fin < texto.length && texto[fin] != '\n') marcador = '$marcador\n';
    }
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
      accion: TextButton.icon(
        onPressed: _seleccion.trim().isEmpty ? null : _convertirEnDato,
        icon: const Icon(Icons.data_object, size: 18),
        label: const Text('Convertir selección en dato'),
      ),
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
      PanelDatos(onInsertar: _insertar),
      const SizedBox(height: 20),
      Seccion(
        titulo: 'Cómo funciona',
        child: DefaultTextStyle.merge(
          style: TextStyle(fontSize: 13, color: t.tenue, height: 1.55),
          child: const Text(
            'Cada {{dato}} se convierte en un campo del formulario al redactar. '
            'Los datos con punto se rellenan solos desde el expediente.\n\n'
            'Tipo tras dos puntos:\n'
            '{{fecha_de_audiencia:fecha}} → 12 de marzo de 2027\n'
            '{{monto:moneda}} → 3,250.00\n'
            '{{monto:letras}} → TRES MIL DOSCIENTOS CINCUENTA Y 00/100 SOLES\n'
            '{{vendedor_dni:dni}} → consulta RENIEC y rellena {{vendedor_nombre}}\n'
            '{{empresa_ruc:ruc}} → consulta SUNAT y rellena {{empresa_razon_social}} y {{empresa_domicilio}}\n'
            '{{plazo_en_días:numero}}, {{hechos:parrafo}}\n\n'
            'Un mismo dato puede ir con varios tipos: {{monto:moneda}} y {{monto:letras}} '
            'se rellenan con una sola casilla.\n\n'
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
      Cabecera(
          widget.plantilla != null
              ? 'Editar plantilla'
              : widget.borrador != null
                  ? 'Plantilla desde Word'
                  : 'Nueva plantilla',
          acciones: [
        if (widget.plantilla != null)
          OutlinedButton(
            style: OutlinedButton.styleFrom(foregroundColor: t.alerta),
            onPressed: _eliminar,
            child: const Text('Eliminar'),
          ),
        FilledButton(onPressed: _guardando ? null : _guardar, child: const Text('Guardar plantilla')),
      ]),
      if (widget.borrador case final b? when _verAvisos) ...[
        _AvisoImportacion(b, onCerrar: () => setState(() => _verAvisos = false)),
        const SizedBox(height: 20),
      ],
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

class _AvisoImportacion extends StatelessWidget {
  const _AvisoImportacion(this.b, {required this.onCerrar});

  final BorradorPlantilla b;
  final VoidCallback onCerrar;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final m = b.modelo;
    final color = Theme.of(context).colorScheme.primary;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: .06),
        border: Border.all(color: color.withValues(alpha: .25)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.description_outlined, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Importado de «${b.archivo}»', style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(
                m.convertidos == 0
                    ? 'No había datos marcados en el Word. Selecciona en el texto cada nombre, DNI, fecha o '
                        'importe que cambie de un caso a otro y pulsa «Convertir selección en dato».'
                    : 'Se convirtieron en datos ${m.convertidos == 1 ? '1 marcador' : '${m.convertidos} marcadores'} '
                        '(${m.campos.length} ${m.campos.length == 1 ? 'dato distinto' : 'datos distintos'}). '
                        'Revisa sus nombres y convierte lo que falte seleccionándolo en el texto.',
              ),
              for (final a in m.avisos)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('• $a', style: TextStyle(color: t.tenue, fontSize: 13)),
                ),
            ]),
          ),
          IconButton(onPressed: onCerrar, tooltip: 'Ocultar', icon: const Icon(Icons.close, size: 18)),
        ]),
      ),
    );
  }
}

class _DialogoDato extends StatefulWidget {
  const _DialogoDato(this.texto, {required this.repeticiones});

  final String texto;
  final int repeticiones;

  @override
  State<_DialogoDato> createState() => _DialogoDatoState();
}

class _DialogoDatoState extends State<_DialogoDato> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: _sugerido());
  late TipoCampo _tipo = _tipoSugerido();
  String? _automatico;
  late bool _todas = widget.repeticiones > 1;

  String _sugerido() {
    final t = widget.texto;
    if (RegExp(r'^\d{8}$').hasMatch(t)) return 'dni';
    if (RegExp(r'^(10|15|17|20)\d{9}$').hasMatch(t)) return 'ruc';
    // Las frases cortas suelen ser ya un buen nombre («Juzgado de Paz Letrado»).
    return t.length <= 30 && !RegExp(r'\d').hasMatch(t) ? nombreDeDato(t) ?? '' : '';
  }

  TipoCampo _tipoSugerido() {
    final t = widget.texto;
    if (RegExp(r'^\d{8}$').hasMatch(t)) return TipoCampo.dni;
    if (RegExp(r'^(10|15|17|20)\d{9}$').hasMatch(t)) return TipoCampo.ruc;
    if (RegExp(r'^\d{1,2}\s+de\s+\p{L}+\s+de(l)?\s+\d{4}$', unicode: true, caseSensitive: false).hasMatch(t) ||
        RegExp(r'^\d{1,2}/\d{1,2}/\d{4}$').hasMatch(t)) {
      return TipoCampo.fecha;
    }
    if (RegExp(r'^(S/\.?\s*)?\d{1,3}(,\d{3})*(\.\d{2})$').hasMatch(t)) return TipoCampo.moneda;
    if (t.length > 120) return TipoCampo.parrafo;
    return TipoCampo.texto;
  }

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  void _aceptar() {
    if (!_form.currentState!.validate()) return;
    final marcador = _automatico != null
        ? '{{$_automatico}}'
        : '{{${_nombre.text.trim()}${_tipo == TipoCampo.texto ? '' : ':${_tipo.name}'}}}';
    Navigator.pop(context, (marcador: marcador, todas: _todas));
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    return DialogoFormulario(
      titulo: 'Convertir en dato',
      textoGuardar: 'Convertir',
      onGuardar: _aceptar,
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('«${widget.texto.length > 140 ? '${widget.texto.substring(0, 140)}…' : widget.texto}»',
              style: TextStyle(color: t.tenue)),
          const SizedBox(height: 16),
          DropdownButtonFormField<String?>(
            initialValue: _automatico,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Origen del dato'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Lo escribe quien redacta')),
              for (final g in gruposAutomaticos)
                for (final d in g.datos)
                  DropdownMenuItem(
                    value: d.marcador,
                    child: Text('${g.titulo}: ${d.descripcion}', overflow: TextOverflow.ellipsis),
                  ),
            ],
            onChanged: (v) => setState(() => _automatico = v),
          ),
          if (_automatico == null) ...[
            const SizedBox(height: 14),
            Rejilla(children: [
              TextFormField(
                controller: _nombre,
                autofocus: true,
                // Un nombre del catálogo trae su tipo: «fecha_de_audiencia» es una fecha.
                onChanged: (n) {
                  final d = datoDelCatalogo(n.trim());
                  if (d != null && d.tipo != _tipo) setState(() => _tipo = d.tipo);
                },
                decoration: const InputDecoration(labelText: 'Nombre del dato', hintText: 'vendedor_nombre'),
                validator: (v) {
                  final n = v?.trim() ?? '';
                  if (n.isEmpty) return 'Obligatorio';
                  if (!RegExp(r'^[a-zñáéíóúü][a-zñáéíóúü0-9_]*$').hasMatch(n)) {
                    return 'Solo minúsculas, números y guion bajo${nombreDeDato(n) == null ? '' : ': ${nombreDeDato(n)}'}';
                  }
                  return null;
                },
              ),
              DropdownButtonFormField<TipoCampo>(
                key: ValueKey(_tipo),
                initialValue: _tipo,
                decoration: const InputDecoration(labelText: 'Tipo'),
                items: [
                  for (final (tipo, nombre) in const [
                    (TipoCampo.texto, 'Texto'),
                    (TipoCampo.parrafo, 'Párrafo largo'),
                    (TipoCampo.fecha, 'Fecha'),
                    (TipoCampo.numero, 'Número'),
                    (TipoCampo.moneda, 'Importe (S/)'),
                    (TipoCampo.letras, 'Importe en letras'),
                    (TipoCampo.dni, 'DNI (consulta RENIEC)'),
                    (TipoCampo.ruc, 'RUC (consulta SUNAT)'),
                  ])
                    DropdownMenuItem(value: tipo, child: Text(nombre)),
                ],
                onChanged: (v) => setState(() => _tipo = v!),
              ),
            ]),
          ],
          if (widget.repeticiones > 1)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _todas,
              onChanged: (v) => setState(() => _todas = v!),
              title: Text('Cambiar las ${widget.repeticiones} veces que aparece en el texto'),
            ),
        ]),
      ),
    );
  }
}
