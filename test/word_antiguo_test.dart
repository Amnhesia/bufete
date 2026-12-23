import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bufete/core/importar_docx.dart';
import 'package:bufete/core/word_antiguo.dart';
import 'package:flutter_test/flutter_test.dart';

/// El mismo auto guardado como .doc (Word 97-2003) y como .rtf.
Uint8List _muestra(String ext) => File('test/datos/muestra.$ext').readAsBytesSync();

String _rtf(String cuerpo) => textoWord(latin1.encode('{\\rtf1\\ansi $cuerpo}'));

void main() {
  for (final ext in ['doc', 'rtf']) {
    test('.$ext: párrafos, tabla, tildes, comillas y enlaces', () {
      final lineas = textoWord(_muestra(ext)).split('\n').where((l) => l.trim().isNotEmpty).toList();
      expect(lineas.first, '1° JUZGADO CIVIL - Sede Central');
      expect(lineas[1].split('\t'), ['EXPEDIENTE', ':', '00123-2026-0-1801-JR-CI-01']);
      expect(lineas[3].split('\t'), ['JUEZ', ':', 'ROJAS PEÑA, ANA']);
      expect(
        lineas,
        containsAllInOrder([
          'AUTO ADMISORIO',
          'Resolución Nro. UNO',
          'Lima, quince de diciembre',
          'del año dos mil veintiséis.-',
          'AUTOS Y VISTOS; y CONSIDERANDO: “Que la solicitud cumple los artículos 284° y 285° del Código Procesal '
              'Civil” – según la norma…',
        ]),
      );
      expect(lineas.last, 'SE RESUELVE: ADMITIR la solicitud. Costo: € 0 / S/ 0.00');
      expect(lineas.join(), isNot(contains('HYPERLINK')));
    });
  }

  test('manda el contenido, no la extensión', () {
    // Un RTF que el juzgado guardó con la extensión .doc.
    expect(textoWord(latin1.encode(r'{\rtf1 Hola\par}')), 'Hola');
    expect(() => textoWord(latin1.encode('%PDF-1.7')), throwsA(isA<ErrorImportacion>()));
  });

  test('uno protegido con contraseña lo dice', () {
    final doc = _muestra('doc');
    // El segundo byte de las opciones de la cabecera de Word (EC A5 C1 00).
    final i = [
      for (var i = 0; i < doc.length - 3; i += 512)
        if (doc[i] == 0xEC && doc[i + 1] == 0xA5) i,
    ].single;
    doc[i + 11] |= 1;
    expect(
      () => textoWord(doc),
      throwsA(isA<ErrorImportacion>().having((e) => e.mensaje, 'mensaje', contains('contraseña'))),
    );
  });

  test('RTF: letras escapadas, órdenes desconocidas y partes sin texto', () {
    expect(_rtf(r"Resoluci\'f3n N\'b0 5"), 'Resolución N° 5');
    expect(_rtf(r'\u209?andez \uc0\u8211 fin'), 'Ñandez –fin');
    expect(_rtf(r"{\uc2\u243\'c3\'b3}x"), 'óx');
    expect(_rtf(r'\{a\\b\}'), r'{a\b}');
    expect(_rtf(r'{\fonttbl{\f0 Arial;}}{\*\nuevo dato}{\header Pie}\pard\qj Texto{\b  fuerte}\par'), 'Texto fuerte');
    expect(_rtf(r'a\cell b\cell\row c\par'), 'a\tb\nc');
    expect(_rtf(r'a\par\par\par\par\par\par b'), 'a\n\n\nb');
  });

  test('un archivo cortado o dañado da un aviso y no se queda colgado', () {
    final doc = _muestra('doc');
    for (final n in [4, 100, 511, 600, 3000, 7000, doc.length ~/ 2]) {
      expect(() => textoWord(Uint8List.sublistView(doc, 0, n)), throwsA(isA<ErrorImportacion>()), reason: '$n');
    }
    // Cada palabra de cuatro bytes, estropeada: vale leer algo o avisar.
    for (var i = 4; i < doc.length; i += 4) {
      final roto = Uint8List.fromList(doc)..fillRange(i, i + 4, 0xF3);
      try {
        textoWord(roto);
      } on ErrorImportacion catch (_) {}
    }
    final rtf = _muestra('rtf');
    for (var n = 5; n < rtf.length; n += 37) {
      textoWord(Uint8List.sublistView(rtf, 0, n));
    }
  });
}
