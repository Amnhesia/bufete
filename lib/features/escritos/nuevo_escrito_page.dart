import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/descarga.dart';
import '../../core/plantillas.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/campo_fecha.dart';
import '../../widgets/comunes.dart';
import 'contexto.dart';
import 'pdf_escrito.dart' deferred as pdf;

class NuevoEscritoPage extends ConsumerWidget {
  const NuevoEscritoPage({super.key, this.plantillaId, this.expedienteId, this.escritoId});

  final String? plantillaId;
  final String? expedienteId;
  final String? escritoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plantillas = ref.watch(plantillasProvider);
    final escritos = ref.watch(escritosProvider(null));
    if (!plantillas.hasValue || (escritoId != null && !escritos.hasValue)) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    final escrito = escritoId == null
        ? null
        : escritos.value!.where((e) => e.id == escritoId).firstOrNull;
    return _Redactor(
      key: ValueKey('$plantillaId$expedienteId$escritoId'),
      plantillas: plantillas.value!,
      plantillaId: escrito?.plantillaId ?? plantillaId,
      expedienteId: escrito?.expedienteId ?? expedienteId,
      escrito: escrito,
    );
  }
}

class _Redactor extends ConsumerStatefulWidget {
  const _Redactor({
    super.key,
    required this.plantillas,
    this.plantillaId,
    this.expedienteId,
    this.escrito,
  });

  final List<Plantilla> plantillas;
  final String? plantillaId;
  final String? expedienteId;
  final Escrito? escrito;

  @override
  ConsumerState<_Redactor> createState() => _RedactorState();
}

class _RedactorState extends ConsumerState<_Redactor> {
  late Plantilla? _plantilla =
      widget.plantillas.where((p) => p.id == widget.plantillaId).firstOrNull;
  late String? _expedienteId = widget.expedienteId;
  final _valores = <String, TextEditingController>{};
  late final _final = TextEditingController(text: widget.escrito?.contenido);
  late bool _retocando = widget.escrito != null;
  late String? _escritoId = widget.escrito?.id;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    widget.escrito?.datos.forEach((k, v) => _control(k).text = v);
    _aplicarAutomaticos(soloVacios: widget.escrito != null);
  }

  @override
  void dispose() {
    for (final c in _valores.values) {
      c.dispose();
    }
    _final.dispose();
    super.dispose();
  }

  TextEditingController _control(String clave) =>
      _valores.putIfAbsent(clave, () => TextEditingController()..addListener(_refrescar));

  void _refrescar() {
    if (mounted) setState(() {});
  }

  /// Copia los datos del expediente en los campos automáticos.
  void _aplicarAutomaticos({bool soloVacios = false}) {
    final e = ref.read(expedientesPorIdProvider)[_expedienteId];
    final auto = valoresAutomaticos(
      expediente: e,
      cliente: ref.read(clientesPorIdProvider)[e?.clienteId],
      abogado: ref.read(usuariosPorIdProvider)[e?.responsableId] ?? ref.read(usuarioProvider),
      ajustes: ref.read(ajustesProvider).value,
    );
    for (final c in camposDe(_plantilla?.cuerpo ?? '')) {
      final ctl = _control(c.clave);
      if (soloVacios && ctl.text.isNotEmpty) continue;
      if (c.automatico || c.clave == 'fecha_escrito') ctl.text = auto[c.clave] ?? '';
    }
  }

  Map<String, String> get _datos => {
        for (final c in camposDe(_plantilla?.cuerpo ?? '')) c.clave: _control(c.clave).text,
      };

  String get _texto => _retocando ? _final.text : rellenar(_plantilla?.cuerpo ?? '', _datos);

  String get _titulo {
    final ref_ = ref.read(expedientesPorIdProvider)[_expedienteId]?.referencia;
    final base = _plantilla?.nombre ?? widget.escrito?.titulo ?? 'Escrito';
    return ref_ == null || base.contains(ref_) ? base : '$base — $ref_';
  }

  Future<void> _guardar() async {
    final pend = pendientes(_texto).toSet();
    if (pend.isNotEmpty &&
        !await confirmar(context, 'Faltan datos',
            'Quedan ${pend.length} datos sin rellenar (${pend.take(4).join(', ')}${pend.length > 4 ? '…' : ''}). '
            '¿Guardar igualmente?',
            accion: 'Guardar')) {
      return;
    }
    if (!mounted) return;
    setState(() => _ocupado = true);
    final repo = ref.read(repoProvider);
    final ok = await intentar(context, () async {
      final e = await repo.guardarEscrito(Escrito(
        id: _escritoId ?? repo.nuevoId(),
        titulo: _titulo,
        contenido: _texto,
        creado: widget.escrito?.creado ?? DateTime.now(),
        expedienteId: _expedienteId,
        plantillaId: _plantilla?.id,
        datos: _datos,
        autorId: ref.read(usuarioProvider)?.id,
      ));
      _escritoId = e.id;
    }, hecho: _expedienteId == null ? 'Escrito guardado' : 'Escrito guardado en el expediente');
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (ok) ref.invalidate(escritosProvider);
  }

  Future<void> _pdf() async {
    setState(() => _ocupado = true);
    await intentar(context, () async {
      await pdf.loadLibrary();
      final bytes = await pdf.generarPdf(_texto, titulo: _titulo);
      final nombre = _titulo.replaceAll(RegExp(r'[^\p{L}\p{N}\- ]+', unicode: true), '').trim();
      descargar('$nombre.pdf', bytes, 'application/pdf');
    });
    if (mounted) setState(() => _ocupado = false);
  }

  Future<void> _copiar() async {
    await Clipboard.setData(ClipboardData(text: _texto));
    if (mounted) aviso(context, 'Texto copiado');
  }

  void _alternarRetoque(bool v) {
    if (v) _final.text = rellenar(_plantilla?.cuerpo ?? '', _datos);
    setState(() => _retocando = v);
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final expedientes = (ref.watch(expedientesProvider).value ?? const <Expediente>[])
        .where((e) => e.activo || e.id == _expedienteId)
        .toList();
    final campos = camposDe(_plantilla?.cuerpo ?? '');
    final manuales = campos.where((c) => !c.automatico).toList();
    final automaticos = campos.where((c) => c.automatico).toList();
    final faltan = pendientes(_texto).toSet().length;
    final ancho = MediaQuery.sizeOf(context).width >= 1150;

    final formulario = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Seccion(
        titulo: 'Documento',
        child: Column(children: [
          DropdownButtonFormField<String>(
            initialValue: _plantilla?.id,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Plantilla'),
            items: [
              for (final p in widget.plantillas)
                DropdownMenuItem(value: p.id, child: Text(p.nombre, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: _retocando && widget.escrito != null
                ? null
                : (id) => setState(() {
                      _plantilla = widget.plantillas.firstWhere((p) => p.id == id);
                      _aplicarAutomaticos(soloVacios: true);
                    }),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String?>(
            initialValue: _expedienteId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Expediente'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Sin expediente')),
              for (final e in expedientes)
                DropdownMenuItem(
                    value: e.id, child: Text('${e.referencia} · ${e.titulo}', overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (id) => setState(() {
              _expedienteId = id;
              _aplicarAutomaticos();
            }),
          ),
        ]),
      ),
      if (_plantilla != null && !_retocando) ...[
        const SizedBox(height: 20),
        Seccion(
          titulo: 'Datos a completar',
          child: manuales.isEmpty
              ? Text('Esta plantilla se rellena entera desde el expediente.',
                  style: TextStyle(color: t.tenue))
              : Column(children: [
                  for (final c in manuales) ...[
                    _CampoDato(campo: c, controller: _control(c.clave)),
                    const SizedBox(height: 14),
                  ],
                ]),
        ),
        if (automaticos.isNotEmpty) ...[
          const SizedBox(height: 20),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              title: Text('Datos del expediente (${automaticos.length})',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('Se rellenan solos; puedes corregirlos aquí',
                  style: TextStyle(fontSize: 12.5, color: t.tenue)),
              shape: const Border(),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                for (final c in automaticos) ...[
                  _CampoDato(campo: c, controller: _control(c.clave)),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ],
      ],
    ]);

    final vista = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: Text(
            faltan == 0 ? 'Listo para descargar' : 'Faltan $faltan datos (marcados en el texto)',
            style: TextStyle(color: faltan == 0 ? t.ok : t.aviso, fontWeight: FontWeight.w600),
          ),
        ),
        if (_plantilla != null || widget.escrito != null)
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text('Retocar a mano', style: TextStyle(color: t.tenue, fontSize: 13)),
            Switch(value: _retocando, onChanged: _alternarRetoque),
          ]),
      ]),
      const SizedBox(height: 10),
      _Papel(
        child: _plantilla == null && widget.escrito == null
            ? Vacio('Elige una plantilla para empezar.', icono: Icons.description_outlined)
            : _retocando
                ? TextField(
                    controller: _final,
                    maxLines: null,
                    style: _Papel.estilo,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                    ),
                  )
                : _TextoMarcado(_texto),
      ),
    ]);

    return Pagina(ancho: 1440, children: [
      TextButton.icon(
        style: TextButton.styleFrom(
            alignment: Alignment.centerLeft, padding: EdgeInsets.zero, foregroundColor: t.tenue),
        onPressed: () => _expedienteId != null && widget.expedienteId != null
            ? context.go('/expedientes/$_expedienteId')
            : context.go('/escritos'),
        icon: const Icon(Icons.arrow_back, size: 16),
        label: Text(widget.expedienteId != null ? 'Volver al expediente' : 'Escritos'),
      ),
      Cabecera(widget.escrito?.titulo ?? 'Redactar escrito', acciones: [
        OutlinedButton.icon(
          onPressed: _plantilla == null && widget.escrito == null ? null : _copiar,
          icon: const Icon(Icons.copy, size: 18),
          label: const Text('Copiar'),
        ),
        OutlinedButton.icon(
          onPressed: _ocupado || (_plantilla == null && widget.escrito == null) ? null : _pdf,
          icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
          label: const Text('Descargar PDF'),
        ),
        FilledButton.icon(
          onPressed: _ocupado || (_plantilla == null && widget.escrito == null) ? null : _guardar,
          icon: const Icon(Icons.save_outlined, size: 18),
          label: const Text('Guardar'),
        ),
      ]),
      if (ancho)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 420, child: formulario),
          const SizedBox(width: 24),
          Expanded(child: vista),
        ])
      else ...[formulario, const SizedBox(height: 24), vista],
    ]);
  }
}

class _CampoDato extends StatelessWidget {
  const _CampoDato({required this.campo, required this.controller});

  final CampoPlantilla campo;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    switch (campo.tipo) {
      case TipoCampo.fecha:
        return CampoFecha(
          etiqueta: campo.etiqueta,
          valor: DateTime.tryParse(controller.text),
          onCambio: (d) => controller.text = d.toIso8601String().substring(0, 10),
        );
      case TipoCampo.parrafo:
        return TextField(
          controller: controller,
          minLines: 3,
          maxLines: 10,
          decoration: InputDecoration(labelText: campo.etiqueta, alignLabelWithHint: true),
        );
      case TipoCampo.numero:
      case TipoCampo.moneda:
        return TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'))],
          decoration: InputDecoration(
            labelText: campo.etiqueta,
            suffixText: campo.tipo == TipoCampo.moneda ? '€' : null,
          ),
        );
      case TipoCampo.texto:
        return TextField(controller: controller, decoration: InputDecoration(labelText: campo.etiqueta));
    }
  }
}

class _Papel extends StatelessWidget {
  const _Papel({required this.child});

  final Widget child;

  static const estilo = TextStyle(
    fontFamily: 'SourceSerif',
    fontWeight: FontWeight.w400,
    fontSize: 15,
    height: 1.7,
    color: Color(0xFF1E1E1E),
  );

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 600),
      padding: const EdgeInsets.fromLTRB(64, 56, 56, 56),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Tonos.of(context).linea),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 18, offset: Offset(0, 6))],
      ),
      child: DefaultTextStyle(style: estilo, child: child),
    );
  }
}

/// Texto del escrito con los datos pendientes resaltados.
class _TextoMarcado extends StatelessWidget {
  const _TextoMarcado(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final aviso = Tonos.of(context).aviso;
    final trozos = [
      for (final (pendiente, s) in trocear(texto))
        TextSpan(
          text: s,
          style: pendiente
              ? TextStyle(
                  backgroundColor: aviso.withValues(alpha: .15),
                  color: aviso,
                  fontFamily: 'PublicSans',
                  fontSize: 13,
                )
              : null,
        ),
    ];
    return SelectableText.rich(TextSpan(children: trozos), style: _Papel.estilo);
  }
}
