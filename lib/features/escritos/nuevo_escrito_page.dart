import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' as material_antiguo;
import 'package:flutter_quill/flutter_quill.dart' as q;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/consulta.dart';
import '../../core/datos_plantilla.dart';
import '../../core/descarga.dart';
import '../../core/documento.dart';
import '../../core/docx.dart';
import '../../core/membrete_docx.dart';
import '../../core/plantillas.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/campo_documento.dart';
import '../../widgets/campo_fecha.dart';
import '../../widgets/comunes.dart';
import '../shell/buscador.dart';
import 'contexto.dart';
import 'editor/atajos.dart';
import 'editor/cinta.dart';
import 'editor/controlador.dart';
import 'editor/estilos.dart';
import 'editor/hoja.dart';
import 'editor/margenes.dart';
import 'editor/regla.dart';
import 'membretes.dart';
import 'pdf_escrito.dart' deferred as pdf;

typedef Resumen = ({int palabras, int faltan, bool hay});

/// Interlineado de los escritos cuando el párrafo no indica otro.
const _interlineado = 1.5;

const _claveRegla = 'bufete.editor.regla';

class NuevoEscritoPage extends ConsumerWidget {
  const NuevoEscritoPage({super.key, this.plantillaId, this.expedienteId, this.escritoId});

  final String? plantillaId;
  final String? expedienteId;
  final String? escritoId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plantillas = ref.watch(plantillasProvider);
    final escritos = ref.watch(escritosProvider(null));
    final ajustes = ref.watch(ajustesProvider);
    final membretes = ref.watch(membretesProvider);
    // Los datos automáticos salen de expedientes, clientes, usuarios y la
    // agenda: se espera a tenerlos para no dejar huecos al entrar por un enlace
    // directo.
    final listos = [plantillas, ajustes, membretes, ref.watch(expedientesProvider),
        ref.watch(clientesProvider), ref.watch(usuariosProvider), ref.watch(plazosProvider)].every((a) => a.hasValue);
    if (!listos || (escritoId != null && !escritos.hasValue)) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    final escrito = escritoId == null ? null : escritos.value!.where((e) => e.id == escritoId).firstOrNull;
    // El editor usa la copia de Material del SDK y sus propios textos; se
    // registran aquí para no cargarlos con el resto de la aplicación.
    return Localizations.override(
      context: context,
      delegates: const [
        // ignore: deprecated_member_use
        material_antiguo.GlobalMaterialLocalizations.delegate,
        q.FlutterQuillLocalizations.delegate,
      ],
      child: _Redactor(
        key: ValueKey('$plantillaId$expedienteId$escritoId'),
        plantillas: plantillas.value!,
        plantillaId: escrito?.plantillaId ?? plantillaId,
        expedienteId: escrito?.expedienteId ?? expedienteId,
        escrito: escrito,
        ajustes: ajustes.value!,
      ),
    );
  }
}

class _Redactor extends ConsumerStatefulWidget {
  const _Redactor({
    super.key,
    required this.plantillas,
    required this.ajustes,
    this.plantillaId,
    this.expedienteId,
    this.escrito,
  });

  final List<Plantilla> plantillas;
  final Ajustes ajustes;
  final String? plantillaId;
  final String? expedienteId;
  final Escrito? escrito;

  @override
  ConsumerState<_Redactor> createState() => _RedactorState();
}

class _RedactorState extends ConsumerState<_Redactor> {
  late Plantilla? _plantilla = widget.plantillas.where((p) => p.id == widget.plantillaId).firstOrNull;
  late String? _expedienteId = widget.expedienteId;
  late String? _membreteId = widget.escrito != null ? widget.escrito!.membreteId : widget.ajustes.membreteId;

  /// Márgenes propios del escrito; null, los del membrete o los de defecto.
  late Margenes? _margenes = widget.escrito?.margenes;
  late bool _regla = ref.read(prefsProvider).getBool(_claveRegla) ?? true;
  final _guia = ValueNotifier<GuiaMargen?>(null);

  /// Desplazamiento horizontal de la hoja: la regla de arriba la acompaña.
  final _ejeX = ScrollController();
  final _despX = ValueNotifier<double>(0);
  final _valores = <String, TextEditingController>{};
  final _focos = <String, FocusNode>{};
  final _llaves = <String, GlobalKey>{};
  final _focoEditor = FocusNode();
  late final _doc = ControladorEscrito()..alCargar = _escuchar;
  late var _atajos = IdiomaAtajos.desde(ref.read(prefsProvider).getString(IdiomaAtajos.clave));

  /// Rodea la página: dice si el teclado es suyo o de un diálogo.
  final _focoPagina = FocusNode(debugLabel: 'Escrito', canRequestFocus: false, skipTraversal: true);

  /// Sangrías de lo seleccionado, para la regla. Hasta que se entra en la hoja
  /// no hay párrafo elegido.
  final _sangrias = ValueNotifier<MedidasParrafo?>(null);
  StreamSubscription<q.DocChange>? _cambios;
  final _desplazamiento = ScrollController();

  /// Lo que muestran la barra de estado y los botones; se recalcula al escribir
  /// sin reconstruir el formulario ni la hoja.
  final _resumen = ValueNotifier<Resumen>((palabras: 0, faltan: 0, hay: false));
  Timer? _recalculo;

  /// Una vez retocado el documento, los datos ya no lo regeneran.
  late bool _aMano = widget.escrito != null;
  bool _aplicando = false;

  /// Datos con los que se generó el documento: si no han cambiado y se deshace
  /// todo lo hecho a mano, vuelve a seguir a los datos.
  Map<String, String>? _datosDelDocumento;
  late String? _escritoId = widget.escrito?.id;
  bool _ocupado = false;
  double _zoom = 1;

  String get _fuente => widget.ajustes.fuente;
  double get _tamano => widget.ajustes.tamano;
  FormatoDocx get _formato => FormatoDocx(fuente: _fuente, tamano: _tamano, interlineado: _interlineado);

  @override
  void initState() {
    super.initState();
    _doc
      ..addListener(_medirSeleccion)
      ..addListener(_seguirAlCursor);
    _focoEditor.addListener(_medirSeleccion);
    FocusManager.instance.addLateKeyEventHandler(_teclaFueraDeLaHoja);
    widget.escrito?.datos.forEach((k, v) => _control(k).text = v);
    _aplicarAutomaticos(soloVacios: widget.escrito != null);
    final e = widget.escrito;
    if (e != null) {
      _cargar(e.delta ?? aDelta(desdeMarcado(e.contenido.split('\n').map((l) => '<<$l').join('\n'))));
    } else {
      _regenerar();
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeLateKeyEventHandler(_teclaFueraDeLaHoja);
    unawaited(_cambios?.cancel());
    for (final c in _valores.values) {
      c.dispose();
    }
    for (final f in _focos.values) {
      f.dispose();
    }
    _recalculo?.cancel();
    _resumen.dispose();
    _desplazamiento.dispose();
    _ejeX.dispose();
    _despX.dispose();
    _guia.dispose();
    _doc.dispose();
    _focoEditor.dispose();
    _focoPagina.dispose();
    _sangrias.dispose();
    super.dispose();
  }

  TextEditingController _control(String clave) =>
      _valores.putIfAbsent(clave, () => TextEditingController()..addListener(() => _datoCambiado(clave)));

  FocusNode _foco(String clave) => _focos.putIfAbsent(clave, FocusNode.new);

  void _cargar(List<dynamic> ops, {({VoidCallback deshecho, VoidCallback rehecho})? deshacer}) {
    _aplicando = true;
    _doc.sinRobarFoco(() => _doc.cargar(ops.isEmpty ? [{'insert': '\n'}] : ops, deshacer: deshacer));
    _aplicando = false;
    _recalcular();
  }

  /// Cada documento avisa de sus cambios; al deshacer puede volver otro.
  void _escuchar() {
    unawaited(_cambios?.cancel());
    _cambios = _doc.document.changes.listen((_) {
      _recalcularLuego();
      if (_aplicando) return;
      final intacto = _doc.historial.textoIntacto && mapEquals(_datosDelDocumento, _datos);
      if (_aMano == intacto && widget.escrito == null) setState(() => _aMano = !intacto);
    });
    _recalcularLuego();
  }

  void _recalcularLuego() {
    _recalculo?.cancel();
    _recalculo = Timer(const Duration(milliseconds: 150), _recalcular);
  }

  // El editor va dentro del desplazamiento de la página y por sí solo no lo
  // mueve: al ir con el teclado, deshacer o buscar hay que traer el cursor.

  final _llaveEditor = GlobalKey<q.EditorState>();
  TextSelection _seleccionVista = const TextSelection.collapsed(offset: 0);
  int _largoVisto = 1;
  bool _ratonEnLaHoja = false;

  void _seguirAlCursor() {
    final s = _doc.selection;
    final largo = _doc.document.length;
    if (s == _seleccionVista && largo == _largoVisto) return;
    _seleccionVista = s;
    _largoVisto = largo;
    final todo = s.start == 0 && s.end >= largo - 1 && largo > 1;
    if (!_ratonEnLaHoja && _focoEditor.hasFocus && !todo) _traerCursor();
  }

  /// El clic se atiende un poco después de soltar.
  void _soltarRaton() => Timer(const Duration(milliseconds: 100), () => _ratonEnLaHoja = false);

  void _traerCursor() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final editor = _llaveEditor.currentState;
        if (!mounted || editor == null) return;
        final hoja = editor.renderEditor;
        final ultimo = _doc.document.length - 1;
        final cursor = hoja.getLocalRectForCaret(TextPosition(offset: math.min(_doc.selection.extentOffset, ultimo)));
        // En la primera línea se enseña también el membrete.
        final arriba = cursor.top < 4 ? 180.0 : 24.0;
        hoja.showOnScreen(
            rect: Rect.fromLTRB(cursor.left - 8, cursor.top - arriba, cursor.right + 8, cursor.bottom + 40));
      });

  void _medirSeleccion() {
    if (_sangrias.value == null && !_focoEditor.hasFocus) return;
    _sangrias.value = _doc.medidas;
  }

  void _recalcular() {
    if (!mounted) return;
    final texto = _texto;
    final claves = {for (final c in _campos) c.clave};
    _resumen.value = (
      palabras: RegExp(r'\S+').allMatches(texto).length,
      faltan: pendientes(texto).where(claves.contains).toSet().length,
      hay: texto.trim().isNotEmpty,
    );
  }

  Widget _segunResumen(Widget Function(Resumen r) builder) =>
      ValueListenableBuilder<Resumen>(valueListenable: _resumen, builder: (_, r, _) => builder(r));

  void _datoCambiado(String clave) {
    if (_aplicando || !mounted) return;
    if (!_aMano) _regenerar();
    setState(() {});
  }

  List<CampoPlantilla> get _campos => camposDe(_plantilla?.cuerpo ?? '');

  Map<String, String> get _datos => {for (final c in _campos) c.clave: _control(c.clave).text};

  /// Con [deshacer] se podrá volver al documento que había.
  void _regenerar({({VoidCallback deshecho, VoidCallback rehecho})? deshacer}) {
    _datosDelDocumento = _datos;
    final cuerpo = _plantilla?.cuerpo;
    _cargar(cuerpo == null ? const [] : aDelta(desdeMarcado(rellenar(cuerpo, _datos))), deshacer: deshacer);
  }

  /// Rellena en el documento retocado los `[clave]` que aún queden.
  void _aplicarPendientes() {
    final cambios = <(TextRange, String)>[];
    for (final c in _campos) {
      final valor = _control(c.clave).text.trim();
      if (valor.isEmpty) continue;
      final texto = formatearValor(valor, c.tipo);
      cambios.addAll([for (final r in _doc.buscarTodo('[${c.clave}]', mayusculas: true)) (r, texto)]);
    }
    cambios.sort((a, b) => a.$1.start.compareTo(b.$1.start));
    _doc.sinRobarFoco(() => _doc.sustituir(cambios, sinFondo: true));
    aviso(context, cambios.isEmpty ? 'No quedaban datos por aplicar' : 'Datos aplicados (${cambios.length})');
  }

  /// Cada membrete trae los márgenes para los que está hecho.
  void _cambiarMembrete(String? id) {
    if (id == _membreteId) return;
    final antes = (_membreteId, _margenes);
    void poner(String? id, Margenes? m) {
      if (!mounted) return;
      setState(() {
        _membreteId = id;
        _margenes = m;
      });
    }

    poner(id, null);
    _doc.recordar(() => poner(antes.$1, antes.$2), () => poner(id, null));
  }

  /// Los márgenes se deshacen con Ctrl+Z como lo demás.
  void _ponerMargenes(Margenes? m) {
    final antes = _margenes;
    if (m == antes) return;
    void poner(Margenes? v) {
      if (mounted) setState(() => _margenes = v);
    }

    poner(m);
    _doc.recordar(() => poner(antes), () => poner(m));
    _volverALaHoja();
  }

  /// Tras usar la regla o un diálogo se sigue escribiendo donde se estaba. En
  /// el móvil no: abriría el teclado.
  void _volverALaHoja() {
    final tactil = defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS;
    if (!tactil && _sangrias.value != null) _focoEditor.requestFocus();
  }

  Future<void> _volverAPlantilla() async {
    if (!await confirmar(context, 'Volver a la plantilla',
        'Se descartarán los cambios hechos a mano en el documento y se rellenará de nuevo con los datos. '
            'Si te arrepientes, puedes deshacerlo.',
        accion: 'Regenerar')) {
      return;
    }
    if (!mounted) return;
    void aMano(bool v) {
      if (mounted) setState(() => _aMano = v);
    }

    aMano(false);
    _regenerar(deshacer: (deshecho: () => aMano(true), rehecho: () => aMano(false)));
  }

  /// Copia los datos del expediente en los campos automáticos.
  void _aplicarAutomaticos({bool soloVacios = false}) {
    final e = ref.read(expedientesPorIdProvider)[_expedienteId];
    final auto = valoresAutomaticos(
      expediente: e,
      cliente: ref.read(clientesPorIdProvider)[e?.clienteId],
      abogado: ref.read(usuariosPorIdProvider)[e?.responsableId] ?? ref.read(usuarioProvider),
      ajustes: widget.ajustes,
      plazos: ref.read(plazosProvider).value ?? const [],
    );
    _aplicando = true;
    for (final c in _campos) {
      final ctl = _control(c.clave);
      if (soloVacios && ctl.text.isNotEmpty) continue;
      if (c.automatico || c.clave == 'fecha_escrito') ctl.text = auto[c.clave] ?? '';
    }
    _aplicando = false;
  }

  /// Consulta de un `:dni` o `:ruc`: completa los campos hermanos.
  void _identidadEncontrada(CampoPlantilla campo, Identidad r) {
    final base = campo.base;
    final destino = <String, String>{
      if (r.tipo == TipoDocumento.ruc) ...{
        '${base}_razon_social': r.nombre,
        '${base}_razón_social': r.nombre,
        '${base}_nombre': r.nombre,
        if (r.domicilio != null) '${base}_domicilio': r.domicilio!,
      } else
        '${base}_nombre': r.nombre,
    };
    _aplicando = true;
    destino.forEach((k, v) {
      if (_campos.any((c) => c.clave == k)) _control(k).text = v;
    });
    _aplicando = false;
    if (!_aMano) _regenerar();
    setState(() {});
  }

  /// Al pulsar un dato pendiente en el documento, se va a su casilla.
  void _seleccionCambiada() {
    final sel = _doc.selection;
    if (!sel.isCollapsed || _aplicando) return;
    final texto = _doc.document.toPlainText();
    final inicio = texto.lastIndexOf('[', sel.baseOffset);
    if (inicio < 0) return;
    final fin = texto.indexOf(']', inicio);
    if (fin < sel.baseOffset - 1 || fin < 0 || texto.substring(inicio, fin).contains('\n')) return;
    final clave = texto.substring(inicio + 1, fin);
    final llave = _llaves[clave];
    if (llave?.currentContext == null) return;
    unawaited(Scrollable.ensureVisible(llave!.currentContext!, duration: const Duration(milliseconds: 250), alignment: .3));
    _foco(clave).requestFocus();
  }

  List<Parrafo> get _parrafos => desdeDelta(_doc.document.toDelta().toJson());

  String get _texto => _doc.document.toPlainText().trimRight();

  Set<String> get _faltan {
    final claves = {for (final c in _campos) c.clave};
    return pendientes(_texto).where(claves.contains).toSet();
  }

  String get _titulo {
    final r = ref.read(expedientesPorIdProvider)[_expedienteId]?.referencia;
    final base = _plantilla?.nombre ?? widget.escrito?.titulo ?? 'Escrito';
    return r == null || base.contains(r) ? base : '$base — $r';
  }

  String get _nombreArchivo => _titulo.replaceAll(RegExp(r'[^\p{L}\p{N}\- ]+', unicode: true), '').trim();

  Future<bool> _seguirConPendientes(String accion) async {
    final pend = _faltan;
    if (pend.isEmpty) return true;
    return confirmar(
      context,
      'Faltan datos',
      'Quedan ${pend.length} datos sin completar (${pend.take(4).join(', ')}${pend.length > 4 ? '…' : ''}). '
          '¿$accion igualmente?',
      accion: accion,
    );
  }

  Future<void> _guardar() async {
    if (!await _seguirConPendientes('Guardar') || !mounted) return;
    setState(() => _ocupado = true);
    final repo = ref.read(repoProvider);
    final ok = await intentar(context, () async {
      final e = await repo.guardarEscrito(Escrito(
        id: _escritoId ?? repo.nuevoId(),
        titulo: _titulo,
        contenido: _texto,
        delta: _doc.document.toDelta().toJson(),
        membreteId: _membreteId,
        margenes: _margenes,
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

  (HojaDocx, Margenes?, HojaDocx)? _ajustada;

  /// La hoja del membrete con los márgenes del escrito. Se recuerda la última:
  /// con imágenes ancladas hay que volver a leer el Word.
  HojaDocx _conMargenes(HojaDocx base) {
    if (_ajustada case (final b, final m, final hecha)? when identical(b, base) && m == _margenes) return hecha;
    final hecha = base.conMargenes(_margenes);
    _ajustada = (base, _margenes, hecha);
    return hecha;
  }

  /// Opciones del menú «Márgenes» de la cinta.
  Map<String, VoidCallback> _menuMargenes(HojaDocx base, HojaDocx hoja) {
    void poner(Margenes? m) => _ponerMargenes(m);
    String marca(bool activa) => activa ? '✓ ' : '   ';
    final actuales = hoja.margenes;
    bool igual(Margenes m) => Borde.values.every((b) => (m.de(b) - actuales.de(b)).abs() < .5);
    final fijos = {for (final e in margenesPredefinidos.entries) e.key: ajustarMargenes(base, e.value)};
    final sinCambios = _margenes == null || igual(base.margenes);
    return {
      if (_membreteId != null) '${marca(sinCambios)}Los del membrete': () => poner(null),
      for (final MapEntry(key: nombre, value: m) in fijos.entries)
        '${marca(igual(m) && (_membreteId == null || !sinCambios))}$nombre: sup. ${numeroCm(m.superior)}, inf. ${numeroCm(m.inferior)}, '
                'izq. ${numeroCm(m.izquierdo)}, der. ${numeroCm(m.derecho)} cm':
            () => poner(_membreteId == null && nombre == 'Normal' ? null : m),
      '   Personalizados…': () => _margenesExactos(base, hoja),
    };
  }

  Future<void> _margenesExactos(HojaDocx base, HojaDocx hoja) async {
    final m = await pedirMargenes(context, base, hoja.margenes);
    if (!mounted) return;
    m == null ? _volverALaHoja() : _ponerMargenes(m);
  }

  Future<void> _sangriasExactas(HojaDocx hoja) async {
    final m = hoja.margenes;
    final r = await pedirSangrias(context, _doc.medidas, hoja.ancho - m.izquierdo - m.derecho);
    if (!mounted) return;
    if (r != null) _doc.ponerSangrias(izquierda: r.izquierda, derecha: r.derecha, primera: r.primera);
    _volverALaHoja();
  }

  Future<Uint8List?> _bytesMembrete() async =>
      _membreteId == null ? null : ref.read(archivoMembreteProvider(_membreteId!).future);

  Future<void> _word() async {
    if (!await _seguirConPendientes('Descargar') || !mounted) return;
    setState(() => _ocupado = true);
    await intentar(context, () async {
      final bytes = generarDocx(
        _parrafos,
        membrete: await _bytesMembrete(),
        formato: _formato,
        margenes: _margenes,
      );
      descargar('$_nombreArchivo.docx', bytes,
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document');
    });
    if (mounted) setState(() => _ocupado = false);
  }

  Future<void> _pdf() async {
    if (!await _seguirConPendientes('Descargar') || !mounted) return;
    setState(() => _ocupado = true);
    await intentar(context, () async {
      await pdf.loadLibrary();
      final hoja = _conMargenes(await ref.read(hojaMembreteProvider(_membreteId).future));
      final bytes = await pdf.generarPdf(_parrafos, titulo: _titulo, hoja: hoja, formato: _formato);
      descargar('$_nombreArchivo.pdf', bytes, 'application/pdf');
    });
    if (mounted) setState(() => _ocupado = false);
  }

  Future<void> _copiar() async {
    await Clipboard.setData(ClipboardData(text: _texto));
    if (mounted) aviso(context, 'Texto copiado');
  }

  void _insertarFecha() {
    final ciudad = widget.ajustes.ciudad;
    final hoy = formatearValor(DateTime.now().toIso8601String().substring(0, 10), TipoCampo.fecha);
    _doc.insertarTexto(ciudad.isEmpty ? hoy : '$ciudad, $hoy');
  }

  void _insertarFirma() {
    final e = ref.read(expedientesPorIdProvider)[_expedienteId];
    final abogado = ref.read(usuariosPorIdProvider)[e?.responsableId] ?? ref.read(usuarioProvider);
    _doc.insertarParrafos(desdeMarcado([
      '',
      '',
      '',
      '^^…………………………………………',
      '^^**${abogado?.nombre ?? 'Abogado'}**',
      '^^Abogado${abogado?.colegiado == null ? '' : ' — ${abogado!.colegiado}'}',
      '',
    ].join('\n')));
  }

  Future<void> _buscar({bool reemplazar = false}) async {
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black12,
      builder: (_) => _BuscarReemplazar(_doc, reemplazar: reemplazar, onHallado: () {
        setState(() {});
        _traerCursor();
      }),
    );
    _focoEditor.requestFocus();
  }

  Future<void> _verAtajos() async {
    await verAtajos(context, idioma: _atajos, onIdioma: (i) {
      setState(() => _atajos = i);
      unawaited(ref.read(prefsProvider).setString(IdiomaAtajos.clave, i.name));
    });
    if (mounted) _volverALaHoja();
  }

  // ---- Teclado -----------------------------------------------------------

  /// Teclas con el cursor en la hoja.
  KeyEventResult? _teclaEnLaHoja(KeyEvent e, q.Node? _) {
    if (e is KeyUpEvent) return null;
    final pulsada = combinacionPulsada(e);
    switch (pulsada) {
      case 'Ctrl+C' || 'Ctrl+X':
        _doc.apuntarCopia();
        return null;
      case 'Ctrl+V':
        _doc.apuntarPegado();
        return null;
      // El navegador pega el texto solo.
      case 'Ctrl+Mayús+V' when !_doc.pegaFormato:
        return KeyEventResult.skipRemainingHandlers;
    }
    final orden = ordenDe(_atajos, pulsada);
    if (orden == null) return esDeLaBiblioteca(pulsada) ? KeyEventResult.skipRemainingHandlers : null;
    if (e is! KeyRepeatEvent || orden.repite) {
      _ejecutar(orden);
      if (pulsada == 'Ctrl+S' && orden == Orden.subrayado) _avisarDeGuardar();
    }
    return KeyEventResult.handled;
  }

  /// Teclas que nadie ha atendido con el cursor fuera de la hoja: tras pulsar
  /// un botón, Ctrl+Z tiene que seguir deshaciendo en el documento. En una
  /// casilla solo valen las de guardar y descargar; el resto son suyas.
  KeyEventResult _teclaFueraDeLaHoja(KeyEvent e) {
    if (e is KeyUpEvent || !mounted || _focoEditor.hasFocus) return KeyEventResult.ignored;
    final foco = FocusManager.instance.primaryFocus;
    final mia = foco == null || _focoPagina.hasFocus || _focoPagina.ancestors.contains(foco);
    if (!mia) return KeyEventResult.ignored;
    final pulsada = combinacionPulsada(e);
    if (pulsada == null) return KeyEventResult.ignored;
    final orden = pulsada == 'Ctrl+S' ? Orden.guardar : ordenDe(_atajos, pulsada);
    if (orden == null) return KeyEventResult.ignored;
    if (!orden.delDocumento) {
      final enCasilla = foco?.context?.findAncestorWidgetOfExactType<EditableText>() != null;
      // Tabulador, flechas y espacio mueven el foco por la página.
      if (enCasilla || !pulsada.startsWith('Ctrl+') || orden == Orden.limpiarLetra) return KeyEventResult.ignored;
      _focoEditor.requestFocus();
    }
    if (e is! KeyRepeatEvent || orden.repite) _ejecutar(orden);
    return KeyEventResult.handled;
  }

  bool _avisado = false;

  /// En Word en español Ctrl+S subraya, pero en la web muchos guardan con él.
  void _avisarDeGuardar() {
    if (_avisado) return;
    _avisado = true;
    aviso(context, 'Ctrl+S subraya, como en Word en español. Para guardar: Ctrl+G');
  }

  void _ejecutar(Orden orden) {
    switch (orden) {
      case Orden.negrita:
        _doc.alternar(q.Attribute.bold);
      case Orden.cursiva:
        _doc.alternar(q.Attribute.italic);
      case Orden.subrayado:
        _doc.alternar(q.Attribute.underline);
      case Orden.superindice:
        _doc.alternar(q.Attribute.superscript);
      case Orden.subindice:
        _doc.alternar(q.Attribute.subscript);
      case Orden.aumentarLetra:
        _doc.escalarLetra(1, _tamano);
      case Orden.disminuirLetra:
        _doc.escalarLetra(-1, _tamano);
      case Orden.rotarMayusculas:
        _doc.rotarMayusculas();
      case Orden.todoMayusculas:
        _doc.cambiarTexto((s) => s.toUpperCase());
      case Orden.limpiarLetra:
        _doc.limpiarLetra();
      case Orden.copiarFormato:
        _doc.copiarFormato();
      case Orden.pegarFormato || Orden.pegarTexto:
        _doc.pegarFormato();
      case Orden.izquierda:
        _doc.alinear('left');
      case Orden.centrar:
        _doc.alinear('center');
      case Orden.derecha:
        _doc.alinear('right');
      case Orden.justificar:
        _doc.alinear('justify');
      case Orden.tabulador:
        _doc.tabulador();
      case Orden.tabuladorAtras:
        _doc.tabulador(atras: true);
      case Orden.sangrar:
        _doc.sangrar(1);
      case Orden.quitarSangria:
        _doc.sangrar(-1);
      case Orden.vinetas:
        _doc.alternarLista('bullet');
      case Orden.sencillo:
        _doc.interlinear(1);
      case Orden.unoYMedio:
        _doc.interlinear(1.5);
      case Orden.doble:
        _doc.interlinear(2);
      case Orden.subirParrafo:
        _doc.moverParrafo(-1);
      case Orden.bajarParrafo:
        _doc.moverParrafo(1);
      case Orden.restablecerParrafo:
        _doc.restablecerParrafo();
      case Orden.deshacer:
        _doc.undo();
      case Orden.rehacer:
        _doc.redo();
      case Orden.repetir:
        _doc.repetir();
      case Orden.seleccionarTodo:
        _doc.seleccionarTodo();
      case Orden.buscar:
        unawaited(_buscar());
      case Orden.reemplazar:
        unawaited(_buscar(reemplazar: true));
      case Orden.parrafoAnterior:
        _doc.irAParrafo(-1);
      case Orden.parrafoSiguiente:
        _doc.irAParrafo(1);
      case Orden.extenderAnterior:
        _doc.irAParrafo(-1, extender: true);
      case Orden.extenderSiguiente:
        _doc.irAParrafo(1, extender: true);
      case Orden.guardar:
        if (!_ocupado && _resumen.value.hay) unawaited(_guardar());
      case Orden.imprimir:
        if (!_ocupado && _resumen.value.hay) unawaited(_pdf());
      case Orden.fecha:
        _insertarFecha();
      case Orden.buscador:
        abrirBuscador(context);
      case Orden.ayuda:
        unawaited(_verAtajos());
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final ancho = MediaQuery.sizeOf(context).width;
    final escritorio = ancho >= 1150;
    final acciones = [
      _segunResumen((r) => OutlinedButton.icon(
            onPressed: r.hay ? _copiar : null,
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Copiar'),
          )),
      _segunResumen((r) => OutlinedButton.icon(
            onPressed: _ocupado || !r.hay ? null : _word,
            icon: const Icon(Icons.description_outlined, size: 18),
            label: const Text('Word'),
          )),
      _segunResumen((r) => OutlinedButton.icon(
            onPressed: _ocupado || !r.hay ? null : _pdf,
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('PDF'),
          )),
      _segunResumen((r) => FilledButton.icon(
            onPressed: _ocupado || !r.hay ? null : _guardar,
            icon: const Icon(Icons.save_outlined, size: 18),
            label: const Text('Guardar'),
          )),
    ];

    final volver = TextButton.icon(
      style: TextButton.styleFrom(alignment: Alignment.centerLeft, padding: EdgeInsets.zero, foregroundColor: t.tenue),
      onPressed: () => _expedienteId != null && widget.expedienteId != null
          ? context.go('/expedientes/$_expedienteId')
          : context.go('/escritos'),
      icon: const Icon(Icons.arrow_back, size: 16),
      label: Text(widget.expedienteId != null ? 'Volver al expediente' : 'Escritos'),
    );

    final formulario = _formulario(t);
    final editor = _editor(t, escritorio: escritorio);

    if (!escritorio) {
      return Focus(
        focusNode: _focoPagina,
        child: Pagina(ancho: 1000, children: [
          volver,
          Cabecera(widget.escrito?.titulo ?? 'Redactar escrito', acciones: acciones),
          formulario,
          const SizedBox(height: 24),
          editor,
        ]),
      );
    }
    return Focus(
      focusNode: _focoPagina,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 20, 32, 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          volver,
          Cabecera(widget.escrito?.titulo ?? 'Redactar escrito', acciones: acciones),
          Expanded(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 400,
                child: SingleChildScrollView(padding: const EdgeInsets.only(right: 4, bottom: 24), child: formulario),
              ),
              const SizedBox(width: 20),
              Expanded(child: editor),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _formulario(Tonos t) {
    final expedientes = (ref.watch(expedientesProvider).value ?? const <Expediente>[])
        .where((e) => e.activo || e.id == _expedienteId)
        .toList();
    final membretes = ref.watch(membretesProvider).value ?? const <Membrete>[];
    final campos = _campos;
    final manuales = campos.where((c) => !c.automatico && c.clave != 'fecha_escrito').toList();
    final automaticos = campos.where((c) => c.automatico || c.clave == 'fecha_escrito').toList();

    // Datos agrupados por interviniente: vendedor_dni, vendedor_nombre…
    final grupos = <String?, List<CampoPlantilla>>{};
    for (final c in manuales) {
      final g = c.grupo;
      final clave = g != null && manuales.where((x) => x.grupo == g).length > 1 ? g : null;
      grupos.putIfAbsent(clave, () => []).add(c);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Seccion(
        titulo: 'Documento',
        child: Column(children: [
          DropdownButtonFormField<String>(
            initialValue: _plantilla?.id,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Modelo'),
            items: [
              for (final p in widget.plantillas)
                DropdownMenuItem(value: p.id, child: Text(p.nombre, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: _aMano && widget.escrito != null
                ? null
                : (id) async {
                    if (_aMano &&
                        !await confirmar(context, 'Cambiar de modelo',
                            'El documento tiene cambios hechos a mano que se perderán.',
                            accion: 'Cambiar')) {
                      return;
                    }
                    setState(() {
                      _plantilla = widget.plantillas.firstWhere((p) => p.id == id);
                      _aMano = false;
                      _aplicarAutomaticos(soloVacios: true);
                    });
                    _regenerar();
                  },
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String?>(
            initialValue: _expedienteId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Expediente'),
            items: [
              const DropdownMenuItem(value: null, child: Text('Sin expediente')),
              for (final e in expedientes)
                DropdownMenuItem(value: e.id, child: Text('${e.referencia} · ${e.titulo}', overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (id) {
              setState(() {
                _expedienteId = id;
                _aplicarAutomaticos();
              });
              if (_aMano) {
                aviso(context, 'Datos del expediente cargados. Usa «Aplicar datos» para llevarlos al documento.');
              } else {
                _regenerar();
              }
            },
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String?>(
                key: ValueKey(membretes.length),
                initialValue: membretes.any((m) => m.id == _membreteId) ? _membreteId : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Membrete / marca de agua'),
                items: [
                  const DropdownMenuItem(value: null, child: Text('Hoja en blanco (A4)')),
                  for (final m in membretes)
                    DropdownMenuItem(value: m.id, child: Text(m.nombre, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: _cambiarMembrete,
              ),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: 'Subir Word con membrete',
              onPressed: () async {
                final m = await subirMembrete(context, ref);
                if (m != null && mounted) _cambiarMembrete(m.id);
              },
              icon: const Icon(Icons.upload_file, size: 20),
            ),
          ]),
        ]),
      ),
      if (_aMano && _plantilla != null) ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: t.aviso.withValues(alpha: .08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: t.aviso.withValues(alpha: .3)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Documento retocado a mano', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text('Los datos que cambies ya no se escriben solos en el texto. Puedes llevar al documento los '
                'que aún estén pendientes o volver a generarlo desde el modelo.',
                style: TextStyle(fontSize: 13, color: t.tenue)),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.tonal(onPressed: _aplicarPendientes, child: const Text('Aplicar datos pendientes')),
              TextButton(onPressed: _volverAPlantilla, child: const Text('Volver a la plantilla')),
            ]),
          ]),
        ),
      ],
      if (_plantilla != null) ...[
        const SizedBox(height: 20),
        Seccion(
          titulo: 'Datos a completar',
          child: manuales.isEmpty
              ? Text('Este modelo se completa entero desde el expediente.', style: TextStyle(color: t.tenue))
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final c in grupos[null] ?? const <CampoPlantilla>[]) ...[
                    _dato(c),
                    const SizedBox(height: 14),
                  ],
                  for (final g in grupos.keys.nonNulls) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 6, bottom: 10),
                      child: Text(CampoPlantilla.nombreGrupo(g).toUpperCase(),
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: t.tenue, letterSpacing: .6)),
                    ),
                    for (final c in grupos[g]!) ...[
                      _dato(c, corta: true),
                      const SizedBox(height: 14),
                    ],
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
              subtitle: Text('Se completan solos; puedes corregirlos aquí', style: TextStyle(fontSize: 12.5, color: t.tenue)),
              shape: const Border(),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                for (final c in automaticos) ...[
                  _dato(c),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ],
      ],
    ]);
  }

  Widget _dato(CampoPlantilla c, {bool corta = false}) => KeyedSubtree(
        key: _llaves.putIfAbsent(c.clave, GlobalKey.new),
        child: _CampoDato(
          campo: c,
          etiqueta: corta ? c.etiquetaCorta : c.etiqueta,
          ejemplo: c.automatico ? null : ejemploDe(c.clave),
          controller: _control(c.clave),
          foco: _foco(c.clave),
          onIdentidad: (r) => _identidadEncontrada(c, r),
        ),
      );

  Widget _editor(Tonos t, {required bool escritorio}) {
    final hojaAsync = ref.watch(hojaMembreteProvider(_membreteId));
    final base = hojaAsync.value ?? HojaDocx.vacia;
    final hoja = _conMargenes(base);

    final cinta = Cinta(
      controller: _doc,
      foco: _focoEditor,
      fuente: _fuente,
      tamano: _tamano,
      interlineado: _interlineado,
      onBuscar: _buscar,
      onFecha: _insertarFecha,
      onFirma: _insertarFirma,
      margenes: _menuMargenes(base, hoja),
      regla: _regla,
      onRegla: () {
        setState(() => _regla = !_regla);
        unawaited(ref.read(prefsProvider).setBool(_claveRegla, _regla));
      },
      onSangrias: () => _sangriasExactas(hoja),
      atajos: _atajos,
      onAtajos: _verAtajos,
    );

    Widget regla(double escala, {bool vertical = false, MedidasParrafo? parrafo}) => Regla(
          hoja: hoja,
          escala: escala,
          vertical: vertical,
          guia: _guia,
          limites: (b) => base.limites(b, actuales: hoja.margenes),
          onCambio: (b, puntos) => _ponerMargenes(hoja.margenes.con(b, puntos)),
          onExacto: () => _margenesExactos(base, hoja),
          parrafo: parrafo,
          onSangria: (cual, puntos) {
            _doc.ponerSangrias(
              izquierda: cual == Tirador.izquierda ? puntos : null,
              derecha: cual == Tirador.derecha ? puntos : null,
              primera: cual == Tirador.primera ? puntos : null,
            );
            _volverALaHoja();
          },
          onSangriasExactas: () => _sangriasExactas(hoja),
        );

    final papel = LayoutBuilder(builder: (context, c) {
      final ajuste = ((c.maxWidth - 48) / (hoja.ancho * pxPorPt)).clamp(.3, 1.0);
      final escala = pxPorPt * ajuste * _zoom;
      final quill = q.QuillEditor(
        controller: _doc,
        focusNode: _focoEditor,
        scrollController: _desplazamiento,
        config: q.QuillEditorConfig(
          editorKey: _llaveEditor,
          scrollable: false,
          expands: false,
          padding: EdgeInsets.zero,
          onTapOutsideEnabled: false,
          placeholder: _plantilla == null && widget.escrito == null
              ? 'Elige un modelo a la izquierda o empieza a escribir…'
              : null,
          customStyles: estilosDocumento(fuente: _fuente, tamano: _tamano, interlineado: _interlineado, escala: escala),
          customStyleBuilder: (a) => estiloDeAtributo(a, escala),
          // ignore: experimental_member_use
          customLeadingBlockBuilder: (linea, c) => vinetaLista(linea, c, escala),
          textSpanBuilder: (_, nodo, desde, texto, estilo, gesto) =>
              textoConTabuladores(nodo, desde, texto, estilo, gesto, escala),
          // ignore: experimental_member_use
          onKeyPressed: _teclaEnLaHoja,
          onTapUp: (_, _) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _seleccionCambiada());
            return false;
          },
        ),
      );
      final contenido = Center(
        child: Stack(children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 24),
            child: Hoja(
              hoja: hoja,
              escala: escala,
              guia: _guia,
              child: Listener(
                onPointerDown: (_) => _ratonEnLaHoja = true,
                onPointerUp: (_) => _soltarRaton(),
                onPointerCancel: (_) => _soltarRaton(),
                child: quill,
              ),
            ),
          ),
          if (_regla)
            Positioned(left: 1, top: 24, bottom: 24, width: Regla.grosor, child: regla(escala, vertical: true)),
        ]),
      );
      final ancho = (hoja.ancho * escala + 48).clamp(c.maxWidth, double.infinity);
      final aLoAncho = NotificationListener<ScrollMetricsNotification>(
        // Al cambiar el zoom la posición se corrige sin avisar al controlador.
        onNotification: (n) {
          if (n.metrics.axis == Axis.horizontal) _despX.value = n.metrics.pixels;
          return false;
        },
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) {
            if (n.metrics.axis == Axis.horizontal) _despX.value = n.metrics.pixels;
            return false;
          },
          child: SingleChildScrollView(
            controller: _ejeX,
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: ancho, child: contenido),
          ),
        ),
      );
      final lienzo = Container(
        color: t.papel,
        child: escritorio ? SingleChildScrollView(child: aLoAncho) : aLoAncho,
      );
      if (!_regla) return lienzo;
      return Stack(children: [
        Padding(padding: const EdgeInsets.only(top: Regla.grosor + 1), child: lienzo),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: Regla.grosor + 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: t.papel,
              border: Border(bottom: BorderSide(color: t.linea)),
            ),
            child: ClipRect(
              clipper: const _SoloALosLados(),
              child: ValueListenableBuilder(
                valueListenable: _despX,
                builder: (_, x, child) => Stack(clipBehavior: Clip.none, children: [
                  Positioned(
                    left: (ancho - hoja.ancho * escala) / 2 - x,
                    top: 0,
                    width: hoja.ancho * escala,
                    height: Regla.grosor,
                    child: child!,
                  ),
                ]),
                child: ValueListenableBuilder(
                  valueListenable: _sangrias,
                  builder: (_, p, _) => regla(escala, parrafo: p),
                ),
              ),
            ),
          ),
        ),
      ]);
    });

    final estado = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: t.linea),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
        color: Theme.of(context).colorScheme.surface,
      ),
      child: Row(children: [
        Expanded(
          child: _segunResumen((r) => Row(children: [
                Icon(r.faltan == 0 ? Icons.check_circle_outline : Icons.error_outline,
                    size: 16, color: r.faltan == 0 ? t.ok : t.aviso),
                const SizedBox(width: 6),
                Flexible(
                  child: Tooltip(
                    message: 'Pulsa un dato resaltado en la hoja para ir a su campo',
                    child: Text(
                      switch (r.faltan) {
                        0 => 'Sin datos pendientes',
                        1 => 'Falta 1 dato',
                        _ => 'Faltan ${r.faltan} datos',
                      },
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12.5, color: r.faltan == 0 ? t.ok : t.aviso, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text('${r.palabras} ${r.palabras == 1 ? 'palabra' : 'palabras'}',
                    style: TextStyle(fontSize: 12.5, color: t.tenue)),
              ])),
        ),
        if (hojaAsync.isLoading) ...[
          const SizedBox(width: 12),
          const SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.5)),
        ],
        IconButton(
          tooltip: 'Alejar',
          visualDensity: VisualDensity.compact,
          iconSize: 18,
          onPressed: _zoom <= .5 ? null : () => setState(() => _zoom = (_zoom - .1).clamp(.5, 2)),
          icon: const Icon(Icons.remove),
        ),
        SizedBox(
          width: 120,
          child: Slider(
            value: _zoom,
            min: .5,
            max: 2,
            divisions: 15,
            label: '${(_zoom * 100).round()} %',
            onChanged: (v) => setState(() => _zoom = v),
          ),
        ),
        IconButton(
          tooltip: 'Acercar',
          visualDensity: VisualDensity.compact,
          iconSize: 18,
          onPressed: _zoom >= 2 ? null : () => setState(() => _zoom = (_zoom + .1).clamp(.5, 2)),
          icon: const Icon(Icons.add),
        ),
        SizedBox(
          width: 44,
          child: Text('${(_zoom * 100).round()} %', textAlign: TextAlign.right, style: TextStyle(fontSize: 12.5, color: t.tenue)),
        ),
      ]),
    );

    final marco = BoxDecoration(border: Border.symmetric(vertical: BorderSide(color: t.linea)));
    if (escritorio) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        cinta,
        const SizedBox(height: 8),
        Expanded(child: DecoratedBox(decoration: marco, child: papel)),
        estado,
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: cinta),
      const SizedBox(height: 8),
      DecoratedBox(decoration: marco, child: papel),
      estado,
    ]);
  }
}

/// Recorta lo que se sale por los lados, pero deja ver debajo la medida que
/// acompaña al margen mientras se arrastra.
class _SoloALosLados extends CustomClipper<Rect> {
  const _SoloALosLados();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, 0, size.width, size.height + 60);

  @override
  bool shouldReclip(_SoloALosLados oldClipper) => false;
}

class _CampoDato extends StatelessWidget {
  const _CampoDato({
    required this.campo,
    required this.etiqueta,
    required this.controller,
    required this.foco,
    required this.onIdentidad,
    this.ejemplo,
  });

  final CampoPlantilla campo;
  final String etiqueta;

  /// Cómo suele escribirse el dato, como pista mientras está vacío.
  final String? ejemplo;
  final TextEditingController controller;
  final FocusNode foco;
  final ValueChanged<Identidad> onIdentidad;

  @override
  Widget build(BuildContext context) {
    final pista = ejemplo == null ? null : 'Ej.: $ejemplo';
    switch (campo.tipo) {
      case TipoCampo.fecha:
        return Focus(
          focusNode: foco,
          child: CampoFecha(
            etiqueta: etiqueta,
            valor: DateTime.tryParse(controller.text),
            onCambio: (d) => controller.text = d.toIso8601String().substring(0, 10),
          ),
        );
      case TipoCampo.parrafo:
        return TextField(
          controller: controller,
          focusNode: foco,
          minLines: 3,
          maxLines: 10,
          decoration: InputDecoration(labelText: etiqueta, alignLabelWithHint: true, hintText: pista, hintMaxLines: 2),
        );
      case TipoCampo.numero:
      case TipoCampo.moneda:
      case TipoCampo.letras:
        return TextField(
          controller: controller,
          focusNode: foco,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'))],
          decoration: InputDecoration(
            labelText: etiqueta,
            hintText: pista,
            prefixText: campo.tipo == TipoCampo.numero ? null : 'S/ ',
            helperText: campo.tipo == TipoCampo.letras ? 'Se escribe en letras en el documento' : null,
          ),
        );
      case TipoCampo.dni:
      case TipoCampo.ruc:
        return CampoDocumento(
          controller: controller,
          foco: foco,
          tipo: campo.tipo == TipoCampo.ruc ? TipoDocumento.ruc : TipoDocumento.dni,
          etiqueta: etiqueta,
          onEncontrado: onIdentidad,
        );
      case TipoCampo.texto:
        return TextField(
          controller: controller,
          focusNode: foco,
          decoration: InputDecoration(labelText: etiqueta, hintText: pista),
        );
    }
  }
}

class _BuscarReemplazar extends StatefulWidget {
  const _BuscarReemplazar(this.doc, {required this.onHallado, this.reemplazar = false});

  final ControladorEscrito doc;

  /// Para enseñar en la hoja lo encontrado.
  final VoidCallback onHallado;

  /// Se abrió para reemplazar.
  final bool reemplazar;

  @override
  State<_BuscarReemplazar> createState() => _BuscarReemplazarState();
}

class _BuscarReemplazarState extends State<_BuscarReemplazar> {
  late final _buscar = TextEditingController(text: _elegido);
  final _poner = TextEditingController();
  bool _mayusculas = false;
  String? _info;

  /// Se busca lo que esté seleccionado, si es un trozo de una línea.
  String get _elegido {
    final s = widget.doc.selection;
    final t = widget.doc.document.toPlainText().substring(s.start, s.end);
    return t.length > 80 || t.contains('\n') ? '' : t;
  }

  @override
  void dispose() {
    _buscar.dispose();
    _poner.dispose();
    super.dispose();
  }

  List<TextRange> get _hallados => widget.doc.buscarTodo(_buscar.text, mayusculas: _mayusculas);

  /// Elige la siguiente a partir del final de la selección; al terminar,
  /// vuelve al principio.
  void _siguiente() {
    final todos = _hallados;
    if (todos.isEmpty) {
      setState(() => _info = _buscar.text.isEmpty ? null : 'No se encontró «${_buscar.text}»');
      return;
    }
    final desde = widget.doc.selection.end;
    final n = todos.indexWhere((r) => r.start >= desde);
    final i = n < 0 ? 0 : n;
    widget.doc.sinRobarFoco(() => widget.doc.updateSelection(
        TextSelection(baseOffset: todos[i].start, extentOffset: todos[i].end), q.ChangeSource.local));
    widget.onHallado();
    setState(() => _info = '${i + 1} de ${todos.length}');
  }

  /// Cambia la que está seleccionada y pasa a la siguiente.
  void _reemplazar() {
    final s = widget.doc.selection;
    for (final r in _hallados) {
      if (r.start == s.start && r.end == s.end) {
        widget.doc.sinRobarFoco(() => widget.doc
          ..sustituir([(r, _poner.text)])
          ..updateSelection(TextSelection.collapsed(offset: r.start + _poner.text.length), q.ChangeSource.local));
        break;
      }
    }
    _siguiente();
  }

  void _reemplazarTodo() {
    if (_buscar.text.isEmpty) return;
    final todos = _hallados;
    widget.doc.sinRobarFoco(() => widget.doc.sustituir([for (final r in todos) (r, _poner.text)]));
    setState(() => _info = switch (todos.length) {
          0 => 'No se encontró «${_buscar.text}»',
          1 => 'Se reemplazó 1 coincidencia',
          final n => 'Se reemplazaron $n coincidencias',
        });
  }

  @override
  Widget build(BuildContext context) {
    final conTexto = widget.reemplazar && _buscar.text.isNotEmpty;
    return AlertDialog(
      // A un lado, para ver en la hoja lo que se va encontrando.
      alignment: MediaQuery.sizeOf(context).width >= 1000 ? Alignment.centerLeft : Alignment.bottomCenter,
      insetPadding: const EdgeInsets.all(24),
      title: const Text('Buscar y reemplazar'),
      content: SizedBox(
        width: 460,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: _buscar,
            autofocus: !conTexto,
            decoration: const InputDecoration(labelText: 'Buscar'),
            // Con Intro se sigue buscando sin salir de la casilla.
            onEditingComplete: _siguiente,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _poner,
            autofocus: conTexto,
            decoration: const InputDecoration(labelText: 'Reemplazar con'),
            onEditingComplete: _reemplazar,
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _mayusculas,
            onChanged: (v) => setState(() => _mayusculas = v ?? false),
            title: const Text('Coincidir mayúsculas y minúsculas'),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          if (_info != null) Text(_info!, style: TextStyle(color: Tonos.of(context).tenue)),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
        OutlinedButton(onPressed: _reemplazarTodo, child: const Text('Reemplazar todo')),
        OutlinedButton(onPressed: _reemplazar, child: const Text('Reemplazar')),
        FilledButton(onPressed: _siguiente, child: const Text('Buscar siguiente')),
      ],
    );
  }
}
