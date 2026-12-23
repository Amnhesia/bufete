// Los parámetros de los métodos que se sustituyen están marcados así.
// ignore_for_file: experimental_member_use
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';

import '../../../core/documento.dart';
import 'historial.dart';

const tamanosFuente = <double>[8, 9, 10, 10.5, 11, 12, 13, 14, 16, 18, 20, 22, 24, 28, 36];

/// Un párrafo del documento: de [desde] hasta su salto de línea, en [salto].
typedef ParrafoDoc = ({int desde, int salto, String texto, Map<String, dynamic> atributos});

/// Sangrías de los párrafos seleccionados, en puntos, para la regla.
typedef MedidasParrafo = ({
  double izquierda,
  double derecha,
  double primera,

  /// Con viñeta o número: no hay sangría de primera línea.
  bool lista,

  /// No todos los párrafos miden lo mismo; se dan las del primero.
  bool distintas,
  int parrafos,

  /// Hay texto seleccionado, no solo el cursor.
  bool seleccion,
});

/// Editor de escritos: las órdenes de Word sobre el documento. Cada una se
/// deshace de una vez y F4 repite la última.
class ControladorEscrito extends QuillController {
  factory ControladorEscrito([List<dynamic>? ops]) {
    // Las sangrías de la regla son atributos de párrafo como la alineación:
    // hay que darlos de alta para que agrupen las líneas en bloques.
    for (final claves in [Attribute.blockKeys, Attribute.blockKeysExceptHeader]) {
      claves.addAll(const [claveIzquierda, claveDerecha, clavePrimera]);
    }
    final h = Historial();
    return ControladorEscrito._(h, ops == null ? DocumentoEscrito(h) : DocumentoEscrito.desdeJson(ops, h));
  }

  ControladorEscrito._(this.historial, Document documento)
    : super(document: documento, selection: const TextSelection.collapsed(offset: 0)) {
    historial
      ..seleccion = (() => selection)
      ..restaurar = (s) {
        updateSelection(s, ChangeSource.local);
      };
  }

  final Historial historial;
  VoidCallback? _ultima;

  /// Se ha puesto otro documento, también al deshacer.
  VoidCallback? alCargar;

  @override
  set document(Document doc) {
    super.document = doc;
    alCargar?.call();
  }

  /// Sustituye el documento entero. Los pasos anteriores del texto dejan de
  /// valer, salvo con [deshacer]: entonces se podrá volver al que había.
  void cargar(List<dynamic> ops, {({VoidCallback deshecho, VoidCallback rehecho})? deshacer}) {
    final nuevo = DocumentoEscrito.desdeJson(ops, historial);
    final antes = document;
    final cursor = selection;
    if (deshacer == null) {
      historial.olvidarTexto();
      _ultima = null;
    } else {
      historial.recordar(
        () {
          document = antes;
          updateSelection(cursor, ChangeSource.local);
          deshacer.deshecho();
        },
        () {
          document = nuevo;
          deshacer.rehecho();
        },
        deTexto: true,
      );
    }
    document = nuevo;
  }

  /// En la web el editor pide el foco con cada cambio. Aquí no debe quitárselo
  /// a la casilla que se está rellenando.
  void sinRobarFoco(VoidCallback cambio) {
    ignoreFocusOnTextChange = true;
    try {
      cambio();
    } finally {
      ignoreFocusOnTextChange = false;
    }
  }

  /// Un cambio que no está en el documento, como los márgenes, se deshace en
  /// el orden en que se hizo.
  void recordar(VoidCallback deshacer, VoidCallback rehacer) {
    historial.recordar(deshacer, rehacer);
    notifyListeners();
  }

  @override
  void undo() {
    if (document.undo().changed) notifyListeners();
  }

  @override
  void redo() {
    if (document.redo().changed) notifyListeners();
  }

  // ---- Escribir ----------------------------------------------------------

  Tecleo? _tecleo(int index, int len, Object? data) {
    if (data is! String || data.contains('\n') || (data.length > 1 && len == 0)) return null;
    return (clase: data.isEmpty ? ClaseTecleo.borrar : ClaseTecleo.escribir, desde: index, largo: len, texto: data);
  }

  @override
  void replaceText(
    int index,
    int len,
    Object? data,
    TextSelection? textSelection, {
    bool ignoreFocus = false,
    bool shouldNotifyListeners = true,
  }) {
    if (data == '\n') return historial.agrupar(() => _intro(index, len));
    if (data == '' && len == 1 && _retrocesoAlPrincipio(index)) return;
    final conFormato = data is String ? _loCopiado(data) : null;
    historial.agrupar(
      () => super.replaceText(
        index,
        len,
        conFormato ?? data,
        textSelection,
        ignoreFocus: ignoreFocus,
        shouldNotifyListeners: shouldNotifyListeners,
      ),
      tecleo: _tecleo(index, len, data),
    );
  }

  @override
  void replaceTextWithEmbeds(
    int index,
    int len,
    String insertedText,
    TextSelection? textSelection, {
    bool ignoreFocus = false,
    bool shouldNotifyListeners = true,
  }) => historial.agrupar(
    () => super.replaceTextWithEmbeds(
      index,
      len,
      insertedText,
      textSelection,
      ignoreFocus: ignoreFocus,
      shouldNotifyListeners: shouldNotifyListeners,
    ),
  );

  @override
  void formatText(int index, int len, Attribute<dynamic>? attribute, {bool shouldNotifyListeners = true}) =>
      historial.agrupar(() => super.formatText(index, len, attribute, shouldNotifyListeners: shouldNotifyListeners));

  @override
  void formatTextStyle(int index, int len, Style style) =>
      historial.agrupar(() => super.formatTextStyle(index, len, style));

  /// El párrafo nuevo sigue con el formato del anterior, incluida la sangría de
  /// primera línea. En un punto de lista vacío, sale de la lista.
  void _intro(int index, int len) {
    if (len > 0) super.replaceText(index, len, '', TextSelection.collapsed(offset: index));
    final p = _parrafoDe(index);
    final lista = p.atributos['list'] != null;
    if (lista && p.texto.isEmpty) {
      final nivel = (p.atributos['indent'] as num?)?.toInt() ?? 0;
      _formatear([p], (_) => nivel > 0 ? {'indent': nivel == 1 ? null : nivel - 1} : {'list': null});
      return;
    }
    final primera = !lista && p.texto.startsWith('\t') && index > p.desde;
    final letra = _soloLetra(document.collectStyle(index, 0));
    final d = Delta()
      ..retain(index)
      ..insert('\n', p.atributos.isEmpty ? null : p.atributos);
    if (primera) d.insert('\t');
    _componer(d, TextSelection.collapsed(offset: index + (primera ? 2 : 1)));
    forceToggledStyle(letra);
  }

  Style _soloLetra(Style s) => Style.attr({
    for (final a in s.values)
      if (a.isInline && a.key != Attribute.link.key) a.key: a,
  });

  /// Retroceso con el cursor al principio de un párrafo: antes de unirlo al
  /// anterior quita la viñeta o la sangría.
  bool _retrocesoAlPrincipio(int index) {
    final s = selection;
    if (!s.isCollapsed || s.baseOffset != index + 1) return false;
    final texto = document.toPlainText();
    if (index >= texto.length || texto[index] != '\n') return false;
    final p = _parrafoDe(index + 1);
    if (p.atributos['list'] != null) {
      historial.agrupar(() => _formatear([p], (_) => {'list': null, 'indent': null}));
      return true;
    }
    if (_medidas(p).izquierda > 0) {
      historial.agrupar(() => _sangrar([p], -1));
      return true;
    }
    return false;
  }

  // ---- Párrafos ----------------------------------------------------------

  /// Los párrafos que toca [sel], o los de la selección actual.
  List<ParrafoDoc> parrafosEn([TextSelection? sel]) {
    final s = sel ?? selection;
    final texto = document.toPlainText();
    if (texto.isEmpty) return const [];
    final ultimo = texto.length - 1;
    final inicio = math.max(0, math.min(s.start, ultimo));
    var fin = math.max(inicio, math.min(s.end, ultimo));
    // Una selección que acaba al principio de un párrafo no lo incluye.
    if (fin > inicio && texto[fin - 1] == '\n') fin--;
    final r = <ParrafoDoc>[];
    var desde = inicio == 0 ? 0 : texto.lastIndexOf('\n', inicio - 1) + 1;
    while (true) {
      var salto = texto.indexOf('\n', desde);
      if (salto < 0) salto = ultimo;
      final linea = document.queryChild(desde).node;
      r.add((
        desde: desde,
        salto: salto,
        texto: texto.substring(desde, salto),
        atributos: linea is Line ? {for (final a in linea.style.values) a.key: a.value} : const {},
      ));
      if (salto >= fin || salto >= ultimo) return r;
      desde = salto + 1;
    }
  }

  ParrafoDoc _parrafoDe(int posicion) => parrafosEn(TextSelection.collapsed(offset: posicion)).first;

  static double _num(Object? v) => v is num ? v.toDouble() : 0;

  ({double izquierda, double derecha, double primera}) _medidas(ParrafoDoc p) {
    final a = p.atributos;
    final lista = a['list'] != null;
    return (
      izquierda: math.max(0, _num(a['indent']) * pasoSangria + _num(a[claveIzquierda])),
      derecha: _num(a[claveDerecha]),
      primera: lista || !p.texto.startsWith('\t') ? 0 : (a[clavePrimera] is num ? _num(a[clavePrimera]) : pasoSangria),
    );
  }

  /// Lo que enseña la regla.
  MedidasParrafo get medidas {
    final ps = parrafosEn();
    if (ps.isEmpty) {
      return (izquierda: 0, derecha: 0, primera: 0, lista: false, distintas: false, parrafos: 0, seleccion: false);
    }
    final m = _medidas(ps.first);
    return (
      izquierda: m.izquierda,
      derecha: m.derecha,
      primera: m.primera,
      lista: ps.every((p) => p.atributos['list'] != null),
      distintas: ps.skip(1).any((p) => _medidas(p) != m),
      parrafos: ps.length,
      seleccion: !selection.isCollapsed,
    );
  }

  void _componer(Delta d, [TextSelection? sel]) {
    final antes = selection;
    var hecho = false;
    for (final parte in porAtributos(d)) {
      parte.trim();
      if (parte.isEmpty) continue;
      document.compose(parte, ChangeSource.local);
      hecho = true;
    }
    if (!hecho) return;
    updateSelection(
      sel ??
          antes.copyWith(
            baseOffset: d.transformPosition(antes.baseOffset),
            extentOffset: d.transformPosition(antes.extentOffset),
          ),
      ChangeSource.local,
    );
  }

  /// Cambia atributos de párrafo; null los quita. Con [primera], también el
  /// tabulador que hace de sangría de primera línea.
  void _formatear(List<ParrafoDoc> ps, Map<String, dynamic> Function(ParrafoDoc) cambio, {double? primera}) {
    final d = Delta();
    var en = 0;
    for (final p in ps) {
      final nuevos = {...cambio(p)};
      final queda = {...p.atributos, ...nuevos}..removeWhere((_, v) => v == null);
      final lista = queda['list'] != null;
      // Al entrar en una lista se pierde la sangría de primera línea.
      final linea = lista ? (p.atributos['list'] == null ? 0.0 : null) : primera;
      if (linea != null) {
        final hay = p.texto.startsWith('\t');
        nuevos[clavePrimera] = linea > 0 ? medidaDelta(linea) : null;
        if (hay != linea > 0) {
          d.retain(p.desde - en);
          en = p.desde;
          if (hay) {
            d.delete(1);
            en++;
          } else {
            d.insert('\t');
          }
        }
      }
      // Sin alineación el editor no deja el espacio de después del párrafo.
      if (!lista && queda.isNotEmpty && queda['align'] == null) nuevos['align'] = 'left';
      nuevos.removeWhere((k, v) => p.atributos[k] == v);
      if (nuevos.isEmpty) continue;
      d
        ..retain(p.salto - en)
        ..retain(1, nuevos);
      en = p.salto + 1;
    }
    _componer(d);
  }

  void _hacer(VoidCallback orden, {VoidCallback? repetir}) {
    historial.agrupar(orden);
    _ultima = repetir ?? orden;
  }

  /// F4: la última orden, sobre lo que haya seleccionado ahora.
  void repetir() {
    if (_ultima case final u?) historial.agrupar(u);
  }

  void alinear(String valor) => _hacer(() => _formatear(parrafosEn(), (_) => {'align': valor}));

  void interlinear(double factor) => _hacer(() => _formatear(parrafosEn(), (_) => {'line-height': factor}));

  /// Pone o quita la viñeta (`bullet`) o la numeración (`ordered`).
  void alternarLista(String tipo) {
    final poner = !parrafosEn().every((p) => p.atributos['list'] == tipo);
    _hacer(() => _formatear(parrafosEn(), (_) => {'list': poner ? tipo : null}));
  }

  /// Coloca las sangrías de los párrafos seleccionados, en puntos.
  void ponerSangrias({double? izquierda, double? derecha, double? primera}) => _hacer(
    () => _formatear(
      parrafosEn(),
      (p) => {
        if (izquierda != null) ..._aLaIzquierda(p, izquierda),
        if (derecha != null) claveDerecha: derecha > 0 ? medidaDelta(derecha) : null,
      },
      primera: primera,
    ),
  );

  /// En las listas se conserva el nivel, que decide la numeración.
  Map<String, dynamic> _aLaIzquierda(ParrafoDoc p, double puntos) {
    final lista = p.atributos['list'] != null;
    final suelta = puntos - (lista ? _num(p.atributos['indent']) * pasoSangria : 0);
    return {claveIzquierda: suelta.abs() < .01 ? null : medidaDelta(suelta), if (!lista) 'indent': null};
  }

  static const _nivelMaximo = 8;

  void _sangrar(List<ParrafoDoc> ps, int sentido) => _formatear(ps, (p) {
    final nivel = _num(p.atributos['indent']).toInt();
    if (p.atributos['list'] != null && (sentido > 0 || nivel > 0)) {
      final n = math.min(nivel + sentido, _nivelMaximo);
      return {'indent': n == 0 ? null : n};
    }
    final pasos = _medidas(p).izquierda / pasoSangria;
    final n = sentido > 0 ? (pasos + .001).floor() + 1 : (pasos - .001).ceil() - 1;
    return _aLaIzquierda(p, n.clamp(0, _nivelMaximo) * pasoSangria);
  });

  /// Aumenta o disminuye la sangría un paso.
  void sangrar(int sentido) => _hacer(() => _sangrar(parrafosEn(), sentido));

  @override
  void indentSelection(bool isIncrease) => sangrar(isIncrease ? 1 : -1);

  /// Tabulador como en Word: al principio del párrafo, sangría de primera
  /// línea y después izquierda; con párrafos seleccionados, los mueve.
  void tabulador({bool atras = false}) {
    final ps = parrafosEn();
    if (ps.isEmpty) return;
    final p = ps.first;
    final s = selection;
    final lista = p.atributos['list'] != null;
    if (atras) {
      if (!lista && _medidas(p).primera > 0 && _medidas(p).izquierda == 0) return ponerSangrias(primera: 0);
      return sangrar(-1);
    }
    if (!s.isCollapsed) {
      if (ps.length > 1 || (s.start <= p.desde && s.end >= p.salto && p.texto.isNotEmpty)) return sangrar(1);
    } else if (lista ? s.start == p.desde : p.texto.startsWith('\t') && s.start <= p.desde + 1) {
      return sangrar(1);
    }
    replaceText(s.start, s.end - s.start, '\t', TextSelection.collapsed(offset: s.start + 1));
  }

  /// Deja el párrafo sin sangrías, lista, alineación ni interlineado propios.
  void restablecerParrafo() => _hacer(
    () => _formatear(parrafosEn(), (p) => {for (final k in p.atributos.keys) k: null, 'align': 'left'}, primera: 0),
  );

  /// Cambia los párrafos seleccionados por el de encima o el de debajo.
  void moverParrafo(int sentido) => _hacer(() {
    final ps = parrafosEn();
    if (ps.isEmpty) return;
    final (desde, hasta) = (ps.first.desde, ps.last.salto + 1);
    final total = document.length;
    if (sentido < 0 ? desde == 0 : hasta >= total) return;
    final vecino = _parrafoDe(sentido < 0 ? desde - 1 : hasta);
    final largo = vecino.salto + 1 - vecino.desde;
    // Dos trozos seguidos, [a, b) y [b, c): el segundo pasa delante.
    final a = math.min(desde, vecino.desde);
    final b = math.max(desde, vecino.desde);
    final c = math.max(hasta, vecino.salto + 1);
    final alFinal = c == total;
    final d = Delta()..retain(a);
    document.toDelta().slice(b, alFinal ? c - 1 : c).toList().forEach(d.push);
    if (alFinal) {
      // El último salto del documento no se mueve: cambia de atributos.
      final uno = _parrafoDe(b - 1).atributos;
      final otro = _parrafoDe(c - 1).atributos;
      d
        ..insert('\n', otro.isEmpty ? null : otro)
        ..retain(b - 1 - a)
        ..delete(c - b)
        ..retain(1, {for (final k in otro.keys) k: null, ...uno});
    } else {
      d
        ..retain(b - a)
        ..delete(c - b);
    }
    final s = selection;
    final salto = sentido * largo;
    _componer(d, s.copyWith(baseOffset: s.baseOffset + salto, extentOffset: s.extentOffset + salto));
  });

  // ---- Letra -------------------------------------------------------------

  static final _letra = RegExp(r'[\p{L}\p{N}_]', unicode: true);

  /// La palabra en la que está el cursor, si está dentro.
  TextRange? _palabra({bool alBorde = false}) {
    final texto = document.toPlainText();
    final i = selection.start;
    bool es(int n) => n >= 0 && n < texto.length && _letra.hasMatch(texto[n]);
    if (alBorde ? !es(i - 1) && !es(i) : !es(i - 1) || !es(i)) return null;
    var (a, b) = (i, i);
    while (es(a - 1)) {
      a--;
    }
    while (es(b)) {
      b++;
    }
    return TextRange(start: a, end: b);
  }

  /// Con el cursor dentro de una palabra se aplica a la palabra entera.
  void _ponerLetra(Attribute<dynamic> a) {
    final palabra = selection.isCollapsed ? _palabra() : null;
    if (palabra == null) {
      formatSelection(a);
    } else {
      formatText(palabra.start, palabra.end - palabra.start, a);
    }
  }

  void poner(Attribute<dynamic> a) => _hacer(() => _ponerLetra(a));

  void alternar(Attribute<dynamic> a) {
    final activo = getSelectionStyle().attributes[a.key]?.value == a.value;
    poner(activo ? Attribute.clone(a, null) : a);
  }

  /// Sube o baja el tamaño un escalón de la lista. Cada trozo parte del suyo;
  /// [defecto] es el de la letra sin tamaño propio.
  void escalarLetra(int sentido, double defecto) => _hacer(() {
    String otro(Object? actual) {
      final v = double.tryParse('${actual ?? ''}') ?? defecto;
      final n = sentido > 0
          ? tamanosFuente.firstWhere((t) => t > v, orElse: () => v)
          : tamanosFuente.lastWhere((t) => t < v, orElse: () => v);
      return n == n.roundToDouble() ? '${n.toInt()}' : '$n';
    }

    final s = selection;
    final r = s.isCollapsed ? _palabra() : TextRange(start: s.start, end: s.end);
    if (r == null) {
      formatSelection(SizeAttribute(otro(getSelectionStyle().attributes['size']?.value)));
      return;
    }
    final d = Delta()..retain(r.start);
    for (final op in document.toDelta().slice(r.start, r.end).toList()) {
      final dato = op.data;
      if (dato is! String) {
        d.retain(op.length!);
        continue;
      }
      for (final (i, linea) in dato.split('\n').indexed) {
        if (i > 0) d.retain(1);
        if (linea.isNotEmpty) d.retain(linea.length, {'size': otro(op.attributes?['size'])});
      }
    }
    _componer(d);
  });

  static final _deLetra = <Attribute<dynamic>>[
    Attribute.bold, Attribute.italic, Attribute.underline, Attribute.strikeThrough, Attribute.font, //
    Attribute.size, Attribute.color, Attribute.background, Attribute.script,
  ];

  void limpiarLetra() => _hacer(() {
    for (final a in _deLetra) {
      _ponerLetra(Attribute.clone(a, null));
    }
  });

  /// Aplica [f] al texto seleccionado, o a la palabra del cursor, sin tocar el
  /// formato ni los párrafos.
  void cambiarTexto(String Function(String) f) => _hacer(() {
    final s = selection;
    final r = s.isCollapsed ? _palabra(alBorde: true) : TextRange(start: s.start, end: s.end);
    if (r == null) return;
    final d = Delta()..retain(r.start);
    // Las frases pueden ir partidas en trozos con distinto formato.
    final original = document.toPlainText().substring(r.start, r.end);
    final nuevo = f(original);
    final mismo = nuevo.length == original.length;
    var i = 0;
    for (final op in document.toDelta().slice(r.start, r.end).toList()) {
      final dato = op.data;
      final largo = op.length!;
      if (dato is String) {
        final lineas = (mismo ? nuevo.substring(i, i + largo) : f(dato)).split('\n');
        final antes = dato.split('\n');
        for (var n = 0; n < antes.length; n++) {
          if (n > 0) d.retain(1);
          if (antes[n] == lineas[n]) {
            d.retain(antes[n].length);
          } else {
            d
              ..insert(lineas[n], op.attributes)
              ..delete(antes[n].length);
          }
        }
      } else {
        d.retain(largo);
      }
      i += largo;
    }
    final cambio = nuevo.length - original.length;
    _componer(
      d,
      s.isCollapsed
          ? s
          : TextSelection(baseOffset: s.start, extentOffset: math.max(s.start, s.end + (mismo ? 0 : cambio))),
    );
  });

  /// Mayús+F3: minúsculas, Cada Palabra y MAYÚSCULAS, por turnos.
  void rotarMayusculas() {
    final s = selection;
    final r = s.isCollapsed ? _palabra(alBorde: true) : TextRange(start: s.start, end: s.end);
    if (r == null) return;
    final t = document.toPlainText().substring(r.start, r.end);
    if (t == t.toUpperCase() && t != t.toLowerCase()) {
      cambiarTexto((s) => s.toLowerCase());
    } else if (t == t.toLowerCase()) {
      cambiarTexto(cadaPalabra);
    } else {
      cambiarTexto((s) => s.toUpperCase());
    }
  }

  // ---- Copiar y pegar ----------------------------------------------------

  String _copiado = '';
  Delta _copiadoConFormato = Delta();
  DateTime? _pegando;

  /// Se va a copiar o cortar lo seleccionado. El navegador solo se lleva el
  /// texto: el formato se guarda aquí.
  void apuntarCopia() {
    final s = selection;
    if (s.isCollapsed) return;
    _copiado = document.toPlainText().substring(s.start, s.end);
    _copiadoConFormato = document.toDelta().slice(s.start, s.end);
    _pincelEsLoUltimo = false;
  }

  /// Se ha pulsado Ctrl+V: el texto que llegue ahora es el del portapapeles.
  void apuntarPegado() => _pegando = DateTime.now();

  /// Lo copiado, con su formato, si es lo que se está pegando.
  Delta? _loCopiado(String texto) {
    final cuando = _pegando;
    if (cuando == null || texto.isEmpty) return null;
    _pegando = null;
    final reciente = DateTime.now().difference(cuando) < const Duration(seconds: 2);
    return reciente && texto.replaceAll('\r\n', '\n') == _copiado ? _copiadoConFormato : null;
  }

  @override
  bool clipboardSelection(bool copy) {
    apuntarCopia();
    return super.clipboardSelection(copy);
  }

  bool _pincelEsLoUltimo = false;

  /// Ctrl+Mayús+V pega el formato si es lo último que se copió; si no, el
  /// texto sin formato, como en el Word de ahora.
  bool get pegaFormato => hayFormatoCopiado && _pincelEsLoUltimo;

  Style? _pincel;
  Map<String, dynamic>? _pincelParrafo;

  bool get hayFormatoCopiado => _pincel != null;

  void copiarFormato() {
    final s = selection;
    _pincel = _soloLetra(document.collectStyle(s.start, s.isCollapsed ? 0 : 1).mergeAll(toggledStyle));
    _pincelParrafo = _parrafoDe(s.start).atributos;
    _pincelEsLoUltimo = true;
  }

  /// Aplica el formato copiado. El de párrafo, solo si se seleccionan párrafos
  /// enteros.
  void pegarFormato() {
    final pincel = _pincel;
    final parrafo = _pincelParrafo;
    if (pincel == null || parrafo == null) return;
    _hacer(() {
      for (final a in _deLetra) {
        _ponerLetra(pincel.attributes[a.key] ?? Attribute.clone(a, null));
      }
      final ps = parrafosEn();
      final s = selection;
      if (s.isCollapsed || s.start > ps.first.desde || s.end < ps.last.salto) return;
      _formatear(ps, (p) => {for (final k in p.atributos.keys) k: null, ...parrafo});
    });
  }

  // ---- Buscar, sustituir e insertar --------------------------------------

  /// Cambia varios trozos de una vez conservando el formato de cada uno. Los
  /// trozos van en orden y sin pisarse.
  void sustituir(List<(TextRange, String)> cambios, {bool sinFondo = false}) {
    if (cambios.isEmpty) return;
    historial.agrupar(() {
      final d = Delta();
      var en = 0;
      for (final (r, texto) in cambios) {
        final letra = {
          for (final a in _soloLetra(document.collectStyle(r.start, r.end - r.start)).values)
            if (!sinFondo || a.key != Attribute.background.key) a.key: a.value,
        };
        d.retain(r.start - en);
        final lineas = texto.split('\n');
        final parrafo = lineas.length > 1 ? _parrafoDe(r.start).atributos : const <String, dynamic>{};
        for (var i = 0; i < lineas.length; i++) {
          if (i > 0) d.insert('\n', parrafo.isEmpty ? null : parrafo);
          if (lineas[i].isNotEmpty) d.insert(lineas[i], letra.isEmpty ? null : letra);
        }
        d.delete(r.end - r.start);
        en = r.end;
      }
      _componer(d);
    });
  }

  List<TextRange> buscarTodo(String que, {bool mayusculas = false}) => que.isEmpty
      ? const []
      : [
          for (final m in RegExp(
            RegExp.escape(que),
            caseSensitive: mayusculas,
            unicode: true,
          ).allMatches(document.toPlainText()))
            TextRange(start: m.start, end: m.end),
        ];

  /// Escribe [texto] en el sitio de la selección.
  void insertarTexto(String texto) => _hacer(() {
    final s = selection;
    replaceText(s.start, s.end - s.start, texto, TextSelection.collapsed(offset: s.start + texto.length));
  });

  void insertarParrafos(List<Parrafo> parrafos) => _hacer(() {
    final s = selection;
    final d = Document.fromJson(aDelta(parrafos)).toDelta();
    replaceText(s.start, s.end - s.start, d, TextSelection.collapsed(offset: s.start + d.caracteres));
  });

  // ---- Moverse -----------------------------------------------------------

  void seleccionarTodo() =>
      updateSelection(TextSelection(baseOffset: 0, extentOffset: document.length - 1), ChangeSource.local);

  /// Ctrl+flecha arriba o abajo: al principio de este párrafo, del anterior o
  /// del siguiente.
  void irAParrafo(int sentido, {bool extender = false}) {
    final s = selection;
    final p = _parrafoDe(s.extentOffset);
    final int destino;
    if (sentido > 0) {
      destino = math.min(p.salto + 1, document.length - 1);
    } else {
      destino = s.extentOffset > p.desde || p.desde == 0 ? p.desde : _parrafoDe(p.desde - 1).desde;
    }
    updateSelection(
      extender
          ? TextSelection(baseOffset: s.baseOffset, extentOffset: destino)
          : TextSelection.collapsed(offset: destino),
      ChangeSource.local,
    );
  }
}

extension on Delta {
  /// `length` cuenta operaciones, no caracteres.
  int get caracteres => toList().fold(0, (n, op) => n + (op.length ?? 0));
}

String tipoOracion(String s) {
  final l = s.toLowerCase();
  return l.replaceAllMapped(RegExp(r'(^|[.!?¿¡]\s+|\n)(\p{L})', unicode: true), (m) => '${m[1]}${m[2]!.toUpperCase()}');
}

String cadaPalabra(String s) => s.toLowerCase().replaceAllMapped(
  RegExp(r'(^|[\s(«"])(\p{L})', unicode: true),
  (m) => '${m[1]}${m[2]!.toUpperCase()}',
);
