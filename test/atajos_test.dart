import 'package:bufete/features/escritos/editor/atajos.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

KeyEvent tecla(LogicalKeyboardKey k) =>
    KeyDownEvent(physicalKey: PhysicalKeyboardKey.keyA, logicalKey: k, timeStamp: Duration.zero);

Orden? orden(
  LogicalKeyboardKey k, {
  bool ctrl = false,
  bool alt = false,
  bool mayus = false,
  IdiomaAtajos en = IdiomaAtajos.espanol,
}) => ordenDe(en, combinacion(tecla(k), ctrl: ctrl, alt: alt, mayus: mayus));

void main() {
  test('cada idioma tiene sus teclas, como en Word', () {
    Orden? es(LogicalKeyboardKey k) => orden(k, ctrl: true);
    Orden? en(LogicalKeyboardKey k) => orden(k, ctrl: true, en: IdiomaAtajos.ingles);
    expect(es(LogicalKeyboardKey.keyN), Orden.negrita);
    expect(es(LogicalKeyboardKey.keyK), Orden.cursiva);
    expect(es(LogicalKeyboardKey.keyS), Orden.subrayado);
    expect(es(LogicalKeyboardKey.keyG), Orden.guardar);
    expect(es(LogicalKeyboardKey.keyB), Orden.buscar);
    expect(es(LogicalKeyboardKey.keyE), Orden.seleccionarTodo);
    expect(en(LogicalKeyboardKey.keyB), Orden.negrita);
    expect(en(LogicalKeyboardKey.keyS), Orden.guardar);
    expect(en(LogicalKeyboardKey.keyE), Orden.centrar);
    expect(en(LogicalKeyboardKey.keyN), isNull);
    for (final i in IdiomaAtajos.values) {
      expect(orden(LogicalKeyboardKey.keyZ, ctrl: true, en: i), Orden.deshacer);
      expect(orden(LogicalKeyboardKey.keyY, ctrl: true, en: i), Orden.rehacer);
    }
  });

  test('ninguna combinación sirve para dos órdenes', () {
    for (final i in IdiomaAtajos.values) {
      final vistas = <String>{};
      for (final o in Orden.values) {
        // Pega el formato o el texto, según lo último que se copió.
        if (o == Orden.pegarTexto) continue;
        for (final c in i.de(o)) {
          expect(vistas.add(c), isTrue, reason: '$c en ${i.nombre}');
        }
      }
    }
  });

  test('los signos valen con cualquier teclado', () {
    // Mayús+punto es `>` en inglés; en español, Mayús+`<`.
    expect(orden(LogicalKeyboardKey.greater, ctrl: true, mayus: true), Orden.aumentarLetra);
    expect(orden(LogicalKeyboardKey.less, ctrl: true), Orden.disminuirLetra);
    expect(orden(LogicalKeyboardKey.less, ctrl: true, mayus: true), Orden.disminuirLetra);
    expect(orden(LogicalKeyboardKey.asterisk, ctrl: true, mayus: true), Orden.superindice);
    expect(orden(LogicalKeyboardKey.add, ctrl: true, mayus: true), Orden.superindice);
    expect(orden(LogicalKeyboardKey.underscore, ctrl: true, mayus: true), Orden.subindice);
    expect(orden(LogicalKeyboardKey.minus, ctrl: true, mayus: true), Orden.subindice);
    // El zoom del navegador no se toca.
    expect(orden(LogicalKeyboardKey.add, ctrl: true), isNull);
    expect(orden(LogicalKeyboardKey.minus, ctrl: true), isNull);
  });

  test('escribir y los signos de AltGr no son atajos', () {
    expect(orden(LogicalKeyboardKey.keyN), isNull);
    expect(orden(LogicalKeyboardKey.keyN, mayus: true), isNull);
    // AltGr llega como Ctrl+Alt: con Q es la arroba y con E el euro.
    for (final k in [
      LogicalKeyboardKey.at,
      LogicalKeyboardKey.bracketLeft,
      LogicalKeyboardKey.keyE,
      LogicalKeyboardKey.keyQ,
    ]) {
      for (final i in IdiomaAtajos.values) {
        expect(orden(k, ctrl: true, alt: true, en: i), isNull);
      }
    }
  });

  test('en una pestaña se enseña el atajo que el navegador deja usar', () {
    expect(atajoVisible(IdiomaAtajos.espanol, Orden.negrita, ventanaPropia: false), 'Ctrl+Alt+N');
    expect(atajoVisible(IdiomaAtajos.espanol, Orden.negrita, ventanaPropia: true), 'Ctrl+N');
    expect(atajoVisible(IdiomaAtajos.ingles, Orden.negrita, ventanaPropia: false), 'Ctrl+B');
  });
}
