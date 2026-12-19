import 'dart:io';

import 'package:archive/archive.dart';
import 'package:bufete/core/documento.dart';
import 'package:bufete/core/docx.dart';
import 'package:bufete/core/membrete_docx.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final institucional = File('assets/membretes/institucional.docx').readAsBytesSync();
  final completa = File('assets/membretes/hoja-completa.docx').readAsBytesSync();

  test('lee cabecera, pie y marca de agua de texto', () {
    final h = leerMembrete(institucional);
    expect(h.ancho, closeTo(595.3, .5));
    expect(h.margenes.superior, closeTo(85, 1));
    expect(h.margenes.izquierdo, closeTo(85, 1));
    expect(h.cabecera.single.piezas.single, isA<ImagenHoja>());
    expect(h.cabecera.single.alineacion, Alineacion.centro);
    final pie = h.pie.single;
    expect(pie.arriba, isNotNull);
    expect((pie.piezas.first as TextoHoja).texto, contains('Cercado de Lima'));
    expect(h.marca?.texto, 'CONFIDENCIAL');
    expect(h.marca?.rotacion, -45);
  });

  test('lee la imagen de fondo anclada a la página', () {
    final h = leerMembrete(completa);
    final f = h.flotantes.single;
    expect(f.x, 0);
    expect(f.y, 0);
    expect(f.imagen.ancho, closeTo(595.3, 1));
    expect(f.detras, isTrue);
    expect(h.cabecera.map((p) => p.piezas.whereType<TextoHoja>().map((t) => t.texto).join()),
        contains('QUISPE & HUAMÁN ABOGADOS'));
  });

  test('el Word generado conserva el membrete y lleva el texto', () {
    final parrafos = desdeMarcado('>>**SUMILLA:** Me apersono\n\nSEÑOR JUEZ:\n- uno\n- dos');
    final bytes = generarDocx(parrafos, membrete: institucional);
    final zip = ZipDecoder().decodeBytes(bytes);
    final doc = String.fromCharCodes(zip.find('word/document.xml')!.content);
    expect(doc, contains('Me apersono'));
    expect(doc, contains('w:headerReference'));
    expect(doc, contains('<w:jc w:val="right"/>'));
    expect(zip.find('word/header1.xml'), isNotNull);
    // Para revisarlos a mano en Word o LibreOffice.
    Directory('build/pruebas').createSync(recursive: true);
    File('build/pruebas/con_membrete.docx').writeAsBytesSync(bytes);
    File('build/pruebas/sin_membrete.docx').writeAsBytesSync(generarDocx(parrafos));
  });

  test('rechaza lo que no es un Word', () {
    expect(() => leerMembrete(File('pubspec.yaml').readAsBytesSync()), throwsA(isA<ErrorMembrete>()));
  });
}
