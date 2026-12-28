import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:bufete/core/texto_pdf.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Un PDF escrito a mano, con los [objetos] numerados desde el 1. El 1 es el
/// catálogo y apunta a las páginas del 2.
Uint8List _pdf(List<String> objetos, {String cola = '/Root 1 0 R', String antes = '', String despues = ''}) =>
    Uint8List.fromList(
      latin1.encode(
        '$antes%PDF-1.4\n${[for (final (i, o) in objetos.indexed) '${i + 1} 0 obj\n$o\nendobj\n'].join()}'
        'trailer\n<< $cola >>\n%%EOF\n$despues',
      ),
    );

String _flujo(String s, [String mas = '']) => '<< /Length ${s.length} $mas >>\nstream\n$s\nendstream';

/// Una página con ese contenido y esa fuente.
List<String> _una(String contenido, String fuente, {String mas = ''}) => [
  '<< /Type /Catalog /Pages 2 0 R >>',
  '<< /Type /Pages /Kids [3 0 R] /Count 1 /Resources << /Font << /F1 5 0 R >> >> >>',
  '<< /Type /Page /Parent 2 0 R /Contents 4 0 R >>',
  _flujo(contenido, mas),
  fuente,
];

const _helvetica = '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>';

void main() {
  test('un documento de varias páginas, en orden y con sus tildes', () async {
    final d = pw.Document()
      ..addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (_) => [
            pw.Text('RESOLUCIÓN NÚMERO CUATRO'),
            for (var i = 1; i <= 90; i++) pw.Text('Considerando $i.- Que, según el artículo $i° del Código.'),
            pw.Text('SE RESUELVE: ADMITIR a trámite la demanda; TRASLADO por DIEZ DÍAS. Señálese «año» 2027.'),
          ],
        ),
      );
    final t = await textoPdf(await d.save());
    expect(t, startsWith('RESOLUCIÓN NÚMERO CUATRO\nConsiderando 1.- Que, según el artículo 1° del Código.'));
    expect('Considerando'.allMatches(t), hasLength(90));
    expect(
      t.replaceAll('\n', ' '),
      endsWith('SE RESUELVE: ADMITIR a trámite la demanda; TRASLADO por DIEZ DÍAS. Señálese «año» 2027.'),
    );
  });

  test('junta los trozos de un renglón y separa las palabras por su distancia', () async {
    final t = await textoPdf(
      _pdf(
        _una(
          'BT /F1 12 Tf 50 700 Td [(SE)-300(RESU)20(ELVE)] TJ 0 -16 Td (Segundo) Tj 60 0 Td (rengl\\363n) Tj ET',
          _helvetica,
        ),
      ),
    );
    expect(t, 'SE RESUELVE\nSegundo renglón');
  });

  test('deja fuera los sellos de firma: letra diminuta o puesta de lado', () async {
    final t = await textoPdf(
      _pdf(
        _una(
          'BT /F1 5 Tf 20 700 Td (Firmado digitalmente por ALGUIEN) Tj ET '
          'BT /F1 12 Tf 0 1 -1 0 15 300 Tm (SELLO DE LADO) Tj ET '
          'BT /F1 12 Tf 100 700 Td (DECLARAR FUNDADA la demanda) Tj ET',
          _helvetica,
        ),
      ),
    );
    expect(t, 'DECLARAR FUNDADA la demanda');
  });

  test('letras con tabla propia, de uno y de dos bytes', () async {
    final tabla = _flujo(
      'begincmap 1 begincodespacerange <0000> <FFFF> endcodespacerange '
      '2 beginbfchar <0001> <0053> <0002> <00CD> endbfchar 1 beginbfrange <0010> <0012> <0041> endbfrange endcmap',
    );
    final t = await textoPdf(
      _pdf([
        ..._una(
          'BT /F1 12 Tf 50 700 Td <00010002001000110012> Tj ET',
          '<< /Type /Font /Subtype /Type0 /Encoding /Identity-H /ToUnicode 6 0 R /DescendantFonts [<< /DW 600 >>] >>',
        ),
        tabla,
      ]),
    );
    expect(t, 'SÍABC');

    final conCambios = await textoPdf(
      _pdf(
        _una(
          r'BT /F1 12 Tf 50 700 Td (A\001\002\003) Tj ET',
          '<< /Type /Font /Subtype /Type1 /BaseFont /Times-Roman /Encoding << /Differences [1 /Ntilde /oacute /uni00BA] >> >>',
        ),
      ),
    );
    expect(conCambios, 'AÑóº');
  });

  test('comprimido, en ASCII85 y con los objetos metidos en paquetes', () async {
    final contenido = 'BT /F1 12 Tf 50 700 Td (Notif\\355quese) Tj ET';
    final z = const ZLibEncoder().encode(latin1.encode(contenido));
    final paquete = '4 0 5 45 '.padRight(12);
    final dentro = '${'<< /Length 0 >>'.padRight(45)}$_helvetica';
    final comprimido = Uint8List.fromList([
      ...latin1.encode(
        '%PDF-1.5\n1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n'
        '2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj\n'
        '3 0 obj << /Type /Page /Parent 2 0 R /Contents 6 0 R /Resources << /Font << /F1 5 0 R >> >> >> endobj\n'
        '6 0 obj << /Filter /FlateDecode /Length 9 0 R >> stream\n',
      ),
      ...z,
      ...latin1.encode('\nendstream endobj\n9 0 obj ${z.length} endobj\n8 0 obj '),
      ...latin1.encode(_flujo('$paquete$dentro', '/Type /ObjStm /N 2 /First ${paquete.length}')),
      ...latin1.encode(' endobj\ntrailer << /Root 1 0 R >>'),
    ]);
    expect(await textoPdf(comprimido), 'Notifíquese');

    // «Hola» en ASCII85.
    final a85 = await textoPdf(
      _pdf(
        _una(_ascii85(latin1.encode('BT /F1 12 Tf 50 700 Td (Hola) Tj ET')), _helvetica, mas: '/Filter /ASCII85Decode'),
      ),
    );
    expect(a85, 'Hola');
  });

  test('si se firmó después, vale la última versión; y puede traer algo delante', () async {
    final b = _pdf(
      _una('BT /F1 12 Tf 50 700 Td (Borrador) Tj ET', _helvetica),
      antes: 'basura del correo\n',
      despues: '4 0 obj\n${_flujo('BT /F1 12 Tf 50 700 Td (Definitivo) Tj ET')}\nendobj\ntrailer << /Root 1 0 R >>\n',
    );
    expect(await textoPdf(b), 'Definitivo');
  });

  test('un escaneo o un archivo cifrado no tienen texto', () async {
    expect(await textoPdf(_pdf(_una('q 500 0 0 700 0 0 cm /Im1 Do Q', _helvetica))), isEmpty);
    expect(
      await textoPdf(_pdf(_una('BT /F1 12 Tf 50 700 Td (xx) Tj ET', _helvetica), cola: '/Root 1 0 R /Encrypt 9 0 R')),
      isEmpty,
    );
  });

  test('lo que no es un PDF, o está cortado, no cuelga ni rompe', () async {
    expect(() => textoPdf(Uint8List.fromList(utf8.encode('esto no es un pdf'))), throwsFormatException);
    expect(() => textoPdf(Uint8List(0)), throwsFormatException);
    final d = pw.Document()..addPage(pw.Page(build: (_) => pw.Text('Texto de prueba para cortar')));
    final entero = await d.save();
    for (var n = 0; n < entero.length; n += entero.length ~/ 40) {
      try {
        await textoPdf(Uint8List.sublistView(entero, 0, n));
      } on FormatException {
        // Es lo esperado.
      }
    }
  });
}

String _ascii85(List<int> b) {
  final s = StringBuffer();
  for (var i = 0; i < b.length; i += 4) {
    final n = b.length - i < 4 ? b.length - i : 4;
    var v = 0;
    for (var k = 0; k < 4; k++) {
      v = v * 256 + (k < n ? b[i + k] : 0);
    }
    final letras = List.filled(5, 0);
    for (var k = 4; k >= 0; k--) {
      letras[k] = v % 85 + 33;
      v ~/= 85;
    }
    s.write(String.fromCharCodes(letras.take(n + 1)));
  }
  return '$s~>';
}
