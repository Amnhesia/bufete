import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:bufete/core/documento.dart';
import 'package:bufete/core/docx.dart';
import 'package:bufete/core/membrete_docx.dart';
import 'package:bufete/core/tema.dart';
import 'package:bufete/data/modelos.dart';
import 'package:bufete/features/escritos/editor/margenes.dart';
import 'package:bufete/features/escritos/editor/regla.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final institucional = File('assets/membretes/institucional.docx').readAsBytesSync();
  final parrafos = desdeMarcado('SEÑOR JUEZ:\nCumplo con lo ordenado.');
  const m = Margenes.cm(superior: 4, inferior: 2, izquierdo: 3.5, derecho: 1.5);

  String documento(List<int> docx) => utf8.decode(ZipDecoder().decodeBytes(docx).find('word/document.xml')!.content);
  Map<String, String> pgMar(String xml) => {
    for (final a in RegExp(r'w:(\w+)="([^"]*)"').allMatches(RegExp(r'<w:pgMar[^>]*>').allMatches(xml).single[0]!))
      a[1]!: a[2]!,
  };

  test('el Word sin membrete lleva los márgenes del escrito', () {
    expect(pgMar(documento(generarDocx(parrafos))), containsPair('left', '1700'));
    final x = pgMar(documento(generarDocx(parrafos, margenes: m)));
    expect(x, {
      'top': '2268',
      'right': '850',
      'bottom': '1134',
      'left': '1984',
      'header': '708',
      'footer': '708',
      'gutter': '0', //
    });
  });

  test('con membrete cambian los bordes y no la cabecera', () {
    final antes = pgMar(documento(generarDocx(parrafos, membrete: institucional)));
    final doc = documento(generarDocx(parrafos, membrete: institucional, margenes: m));
    final ahora = pgMar(doc);
    expect([ahora['top'], ahora['right'], ahora['bottom'], ahora['left']], ['2268', '850', '1134', '1984']);
    expect(ahora['header'], antes['header']);
    expect(doc, contains('w:headerReference'));

    // Y al volver a leerlo son esos.
    final leido = leerMembrete(generarDocx(parrafos, membrete: institucional, margenes: m)).margenes;
    for (final b in Borde.values) {
      expect(leido.de(b), closeTo(m.de(b), .1));
    }
  });

  test('un membrete sin márgenes propios también los recibe, en su sitio', () {
    final zip = ZipDecoder().decodeBytes(institucional);
    final original = utf8.decode(zip.find('word/document.xml')!.content);
    for (final sinMargen in [
      original.replaceFirst(RegExp(r'<w:pgMar[^>]*/>'), ''),
      original.replaceFirst(RegExp(r'<w:pgMar[^>]*/>'), '').replaceFirst(RegExp(r'<w:pgSz[^>]*/>'), ''),
    ]) {
      final otro = Archive();
      for (final f in zip) {
        otro.add(
          f.name == 'word/document.xml' ? ArchiveFile.string(f.name, sinMargen) : ArchiveFile.bytes(f.name, f.content),
        );
      }
      final doc = documento(generarDocx(parrafos, membrete: ZipEncoder().encodeBytes(otro), margenes: m));
      expect(pgMar(doc)['left'], '1984');
      expect(doc.indexOf('<w:pgMar'), greaterThan(doc.lastIndexOf('Reference')));
    }
  });

  test('se guardan con el escrito', () {
    final e = Escrito(id: '1', titulo: 't', contenido: 'c', creado: DateTime(2026), margenes: m);
    final vuelta = Escrito.fromMap({...e.toMap(), 'creado': DateTime(2026).toIso8601String()});
    expect(vuelta.margenes!.toMap(), m.toMap());
    expect(Escrito.fromMap({...e.toMap(), 'creado': '2026-01-01', 'margenes': null}).margenes, isNull);
    expect(Margenes.desde({'superior': 3}), isNull);
  });

  test('no se puede tapar la cabecera ni quedarse sin hoja', () {
    final hoja = leerMembrete(institucional);
    final estrecho = ajustarMargenes(hoja, margenesPredefinidos['Estrecho']!);
    expect(estrecho.superior, greaterThan(hoja.margenes.cabecera + 10));
    expect(estrecho.superior, lessThanOrEqualTo(hoja.margenes.superior));
    expect(estrecho.izquierdo, closeTo(36, .1));

    final enorme = ajustarMargenes(HojaDocx.vacia, const Margenes(izquierdo: 2000, derecho: 2000));
    expect(HojaDocx.vacia.conMargenes(enorme).anchoUtil, greaterThan(100));
    expect(HojaDocx.vacia.limites(Borde.izquierdo).$1, closeTo(14.2, .1));
  });

  test('centímetros', () {
    expect(enCm(const Margenes().izquierdo), '3 cm');
    expect(enCm(const Margenes().superior), '2,5 cm');
    expect(numeroCm(leerCm('1,27')!), '1,27');
    expect(numeroCm(alMilimetro(leerCm('2,33')!)), '2,3');
    expect(leerCm('x'), isNull);
  });

  testWidgets('se arrastran los márgenes en la regla', (tester) async {
    var margenes = const Margenes();
    final guia = ValueNotifier<GuiaMargen?>(null);
    final cambios = <String>[];
    Widget regla(bool vertical) => MaterialApp(
      theme: tema(Brightness.light),
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: vertical ? 20 : 595.3,
          height: vertical ? 841.9 : 20,
          child: StatefulBuilder(
            builder: (_, poner) {
              final hoja = HojaDocx.vacia.conMargenes(margenes);
              return Regla(
                hoja: hoja,
                escala: 1,
                vertical: vertical,
                guia: guia,
                limites: (b) => HojaDocx.vacia.limites(b, actuales: hoja.margenes),
                onCambio: (b, v) => poner(() {
                  cambios.add('${b.name} ${enCm(v)}');
                  margenes = hoja.margenes.con(b, v);
                }),
              );
            },
          ),
        ),
      ),
    );

    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(regla(false));
    final g = await tester.startGesture(const Offset(85, 10));
    await g.moveBy(const Offset(28.35, 0));
    await tester.pump();
    expect(guia.value?.borde, Borde.izquierdo);
    expect(find.text('4 cm'), findsOneWidget);
    expect(cambios, isEmpty, reason: 'se aplica al soltar');
    await g.up();
    await tester.pump();
    expect(guia.value, isNull);
    expect(cambios, ['izquierdo 4 cm']);

    // El derecho crece hacia la izquierda y tiene tope.
    await tester.dragFrom(const Offset(595.3 - 70.9, 10), const Offset(-28.35, 0));
    await tester.pump();
    expect(cambios.last, 'derecho 3,5 cm');
    await tester.dragFrom(const Offset(595.3 - 3.5 * 28.35, 10), const Offset(400, 0));
    await tester.pump();
    expect(cambios.last, 'derecho 0,5 cm');

    await tester.pumpWidget(regla(true));
    await tester.dragFrom(const Offset(10, 70.9), const Offset(0, 28.35));
    await tester.pump();
    expect(cambios.last, 'superior 3,5 cm');
    await tester.dragFrom(const Offset(10, 841.9 - 70.9), const Offset(0, 28.35));
    await tester.pump();
    expect(cambios.last, 'inferior 1,5 cm');
  });

  testWidgets('las medidas exactas se comprueban', (tester) async {
    Margenes? resultado;
    await tester.pumpWidget(
      MaterialApp(
        theme: tema(Brightness.light),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => resultado = await pedirMargenes(context, HojaDocx.vacia, const Margenes()),
            child: const Text('abrir'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    final superior = find.widgetWithText(TextFormField, 'Superior');
    await tester.enterText(superior, '40');
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();
    expect(find.text('No deja sitio para el texto'), findsOneWidget);
    await tester.enterText(superior, '0,1');
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();
    expect(find.text('Mínimo 0,5 cm'), findsOneWidget);
    await tester.enterText(superior, '3,75');
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();
    expect(enCm(resultado!.superior), '3,75 cm');
    expect(resultado!.izquierdo, 85, reason: 'lo que no se toca no cambia');
  });
}
