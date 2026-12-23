import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/quill_delta.dart';
// El historial del documento se puede sustituir, pero la biblioteca no exporta
// la clase de la que hay que partir.
// ignore: implementation_imports
import 'package:flutter_quill/src/document/history.dart';
// ignore: implementation_imports
import 'package:flutter_quill/src/document/structs/history_changed.dart';

/// Documento que comparte el historial con los que lo sustituyan: volver a la
/// plantilla también se puede deshacer.
class DocumentoEscrito extends Document {
  DocumentoEscrito(this.history);
  DocumentoEscrito.desdeJson(super.data, this.history) : super.fromJson();

  @override
  // ignore: overridden_fields
  final Historial history;
}

/// Lo que se teclea seguido se deshace por palabras, no letra a letra.
enum ClaseTecleo { escribir, borrar }

/// Una pulsación: qué hace y en qué trozo del documento.
typedef Tecleo = ({ClaseTecleo clase, int desde, int largo, String texto});

sealed class _Paso {}

class _PasoTexto extends _Paso {
  _PasoTexto(this.delta, this.antes) : despues = antes;

  /// Lo que hay que aplicar para deshacer o rehacer, según en qué pila esté.
  Delta delta;
  final TextSelection antes;
  TextSelection despues;
}

/// Cambio que no va en el texto: márgenes, volver a la plantilla…
class _PasoEstado extends _Paso {
  _PasoEstado(this.deshacer, this.rehacer, {required this.deTexto});

  final VoidCallback deshacer;
  final VoidCallback rehacer;

  /// Deja de valer cuando se vuelve a generar el documento.
  final bool deTexto;
}

/// Deshacer y rehacer al estilo de Word.
///
/// El de la biblioteca corta lo escrito cada 400 milisegundos, no conoce los
/// márgenes y al deshacer manda el cursor al final. Este agrupa por palabras,
/// junta en un paso lo que se hizo con una sola orden y devuelve la selección.
class Historial extends History {
  Historial() : super(maxStack: 500);

  final _deshacer = <_Paso>[];
  final _rehacer = <_Paso>[];

  /// Para volver a poner el cursor donde estaba.
  TextSelection Function() seleccion = () => const TextSelection.collapsed(offset: 0);
  void Function(TextSelection) restaurar = (_) {};

  int _dentro = 0;
  _PasoTexto? _abierto;
  Tecleo? _ultimoTecleo;
  DateTime _cuando = DateTime(0);

  @override
  bool get hasUndo => _deshacer.isNotEmpty;

  @override
  bool get hasRedo => _rehacer.isNotEmpty;

  /// Nada que deshacer en el texto: está como se generó.
  bool get textoIntacto => !_deshacer.any((p) => p is _PasoTexto || (p is _PasoEstado && p.deTexto));

  /// Todo lo que [cambio] haga en el documento se deshace de una vez. Con
  /// [tecleo] puede sumarse a lo que se venía escribiendo.
  T agrupar<T>(T Function() cambio, {Tecleo? tecleo}) {
    if (_dentro > 0) return cambio();
    final sigue = tecleo != null && _continua(tecleo);
    if (!sigue) _abierto = null;
    _dentro++;
    try {
      return cambio();
    } finally {
      _dentro--;
      _abierto?.despues = seleccion();
      _ultimoTecleo = _abierto == null || tecleo == null ? null : (sigue ? _unir(_ultimoTecleo!, tecleo) : tecleo);
      _cuando = DateTime.now();
    }
  }

  static final _blanco = RegExp(r'\s');

  bool _continua(Tecleo t) {
    final u = _ultimoTecleo;
    if (u == null || _abierto == null || _deshacer.lastOrNull != _abierto || u.clase != t.clase) return false;
    if (DateTime.now().difference(_cuando) > const Duration(seconds: 2)) return false;
    if (t.clase == ClaseTecleo.borrar) return t.desde + t.largo == u.desde || t.desde == u.desde;
    // En el móvil el teclado vuelve a escribir la palabra entera cada vez.
    final fin = u.desde + u.texto.length;
    final corrige = t.largo > 0 && t.desde >= u.desde && t.desde + t.largo == fin;
    if (!corrige && (t.largo > 0 || t.desde != fin)) return false;
    // Una palabra nueva empieza otro paso.
    return corrige || !(u.texto.endsWith(' ') && t.texto.isNotEmpty && !_blanco.hasMatch(t.texto[0]));
  }

  Tecleo _unir(Tecleo u, Tecleo t) => t.clase == ClaseTecleo.borrar
      ? t
      : (clase: t.clase, desde: u.desde, largo: 0, texto: u.texto.substring(0, t.desde - u.desde) + t.texto);

  @override
  void handleDocChange(DocChange docChange) {
    if (ignoreChange) return;
    final cambio = docChange.change;
    if (cambio.isEmpty) return;
    var inversa = cambio.invert(docChange.before);
    if (_dentro == 0) _abierto = _ultimoTecleo = null;
    final paso = _abierto;
    if (paso != null && _deshacer.lastOrNull == paso) {
      inversa = inversa.compose(paso.delta);
      _rehacer.clear();
      if (inversa.isEmpty) {
        _deshacer.removeLast();
        _abierto = null;
      } else {
        paso.delta = inversa;
      }
      return;
    }
    if (inversa.isEmpty) return;
    final nuevo = _PasoTexto(inversa, seleccion());
    if (_dentro > 0) _abierto = nuevo;
    _apuntar(nuevo);
  }

  /// Apunta un cambio que no pasa por el documento.
  void recordar(VoidCallback deshacer, VoidCallback rehacer, {bool deTexto = false}) {
    _abierto = _ultimoTecleo = null;
    _apuntar(_PasoEstado(deshacer, rehacer, deTexto: deTexto));
  }

  void _apuntar(_Paso p) {
    _rehacer.clear();
    _deshacer.add(p);
    if (_deshacer.length > maxStack) _deshacer.removeAt(0);
  }

  /// El documento se ha vuelto a generar: los pasos del texto ya no encajan.
  void olvidarTexto() {
    for (final pila in [_deshacer, _rehacer]) {
      pila.removeWhere((p) => p is _PasoTexto || (p is _PasoEstado && p.deTexto));
    }
    _abierto = _ultimoTecleo = null;
  }

  @override
  void clear() {
    _deshacer.clear();
    _rehacer.clear();
    _abierto = _ultimoTecleo = null;
  }

  @override
  HistoryChanged undo(Document doc) => _mover(doc, _deshacer, _rehacer, deshaciendo: true);

  @override
  HistoryChanged redo(Document doc) => _mover(doc, _rehacer, _deshacer, deshaciendo: false);

  HistoryChanged _mover(Document doc, List<_Paso> de, List<_Paso> a, {required bool deshaciendo}) {
    if (de.isEmpty) return const HistoryChanged(false, 0);
    _abierto = _ultimoTecleo = null;
    final paso = de.removeLast();
    switch (paso) {
      case _PasoEstado():
        (deshaciendo ? paso.deshacer : paso.rehacer)();
      case _PasoTexto():
        final inversa = paso.delta.invert(doc.toDelta());
        ignoreChange = true;
        try {
          for (final d in porAtributos(paso.delta)) {
            doc.compose(d, ChangeSource.local);
          }
        } finally {
          ignoreChange = false;
        }
        paso.delta = inversa;
        restaurar(deshaciendo ? paso.antes : paso.despues);
    }
    a.add(paso);
    return const HistoryChanged(true, 0);
  }
}

/// Quitar de golpe varios atributos de párrafo deja en la biblioteca un bloque
/// sin formato: se quitan de uno en uno.
List<Delta> porAtributos(Delta delta) {
  final primero = Delta();
  final resto = <Delta>[];
  var posicion = 0;
  for (final op in delta.toList()) {
    final nulos = [
      if (op.isRetain)
        for (final e in (op.attributes ?? const <String, dynamic>{}).entries)
          if (e.value == null && Attribute.blockKeysExceptHeader.contains(e.key)) e.key,
    ];
    if (nulos.length < 2) {
      primero.push(op);
    } else {
      final quedan = {...op.attributes!}..removeWhere((k, _) => nulos.skip(1).contains(k));
      primero.push(Operation.retain(op.length, quedan));
      for (final k in nulos.skip(1)) {
        resto.add(
          Delta()
            ..retain(posicion)
            ..retain(op.length!, {k: null}),
        );
      }
    }
    if (!op.isDelete) posicion += op.length!;
  }
  return [primero, ...resto];
}
