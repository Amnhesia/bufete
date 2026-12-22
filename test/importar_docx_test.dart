import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:bufete/core/datos_plantilla.dart';
import 'package:bufete/core/documento.dart';
import 'package:bufete/core/importar_docx.dart';
import 'package:bufete/core/plantillas.dart';
import 'package:flutter_test/flutter_test.dart';

const _ns = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
    'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"';

Uint8List _docx(String cuerpo, {String? estilos, String? numeracion, bool cabecera = false}) {
  final zip = Archive();
  void poner(String ruta, String texto) {
    final b = utf8.encode(texto);
    zip.addFile(ArchiveFile(ruta, b.length, b));
  }

  poner('[Content_Types].xml', '<?xml version="1.0"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"/>');
  poner('word/document.xml',
      '<?xml version="1.0" encoding="UTF-8"?><w:document $_ns><w:body>$cuerpo'
      '<w:sectPr>${cabecera ? '<w:headerReference w:type="default" r:id="rId1"/>' : ''}</w:sectPr>'
      '</w:body></w:document>');
  if (estilos != null) poner('word/styles.xml', '<?xml version="1.0"?><w:styles $_ns>$estilos</w:styles>');
  if (numeracion != null) poner('word/numbering.xml', '<?xml version="1.0"?><w:numbering $_ns>$numeracion</w:numbering>');
  return Uint8List.fromList(ZipEncoder().encodeBytes(zip));
}

String _p(String runs, {String? jc, String? estilo, String? num}) =>
    '<w:p><w:pPr>${estilo == null ? '' : '<w:pStyle w:val="$estilo"/>'}'
    '${num ?? ''}${jc == null ? '' : '<w:jc w:val="$jc"/>'}</w:pPr>$runs</w:p>';

String _r(String texto, {bool b = false, bool u = false, bool i = false}) =>
    '<w:r><w:rPr>${b ? '<w:b/>' : ''}${i ? '<w:i/>' : ''}${u ? '<w:u w:val="single"/>' : ''}</w:rPr>'
    '<w:t xml:space="preserve">$texto</w:t></w:r>';

void main() {
  test('alineación, negrita y subrayado', () {
    final m = importarModelo(_docx([
      _p(_r('DEMANDA DE ALIMENTOS', b: true), jc: 'center'),
      _p(_r('Sumilla: ') + _r('Me apersono', u: true), jc: 'right'),
      _p(''),
      _p(_r('SEÑOR JUEZ:', b: true)),
      _p(_r('Que, en ') + _r('representación', b: true) + _r(' de mi cliente, digo:'), jc: 'both'),
    ].join()));
    expect(m.cuerpo.split('\n'), [
      '^^ **DEMANDA DE ALIMENTOS**',
      '>> Sumilla: ++Me apersono++',
      '',
      '<< **SEÑOR JUEZ:**',
      'Que, en **representación** de mi cliente, digo:',
    ]);
    // Lo entiende el mismo intérprete que las plantillas de la aplicación.
    final parrafos = desdeMarcado(m.cuerpo);
    expect(parrafos.first.alineacion, Alineacion.centro);
    expect(parrafos.first.tramos.single.estilo.negrita, isTrue);
    expect(parrafos[1].alineacion, Alineacion.derecha);
    expect(parrafos[1].tramos.last.estilo.subrayado, isTrue);
    expect(parrafos.last.alineacion, Alineacion.justificado);
  });

  test('convierte en datos lo que ya está marcado como variable', () {
    final m = importarModelo(_docx([
      // Word suele partir el texto en varios fragmentos con el mismo formato.
      _p(_r('[NOM') + _r('BRE DEL CLIENTE], identificado con DNI N° ') + _r('XXXXXXXX'), jc: 'both'),
      _p(_r('por la suma de S/ XXXX, según «FECHA_CONTRATO» y {{ Monto Letras }}.'), jc: 'both'),
      _p(_r('[N° DE EXPEDIENTE] — el denominado «contrato» [sic] [1]'), jc: 'both'),
    ].join()));
    final lineas = m.cuerpo.split('\n');
    expect(lineas[0], '{{cliente.nombre}}, identificado con DNI N° {{dni:dni}}');
    expect(lineas[1], 'por la suma de S/ {{monto:moneda}}, según {{fecha_contrato:fecha}} y {{monto_letras:letras}}.');
    expect(lineas[2], '{{expediente.numero}} — el denominado «contrato» [sic] [1]');
    // {{ Monto Letras }} ya era un dato: se normaliza, pero no cuenta como convertido.
    expect(m.convertidos, 5);
    final campos = {for (final c in m.campos) c.clave: c.tipo};
    expect(campos['dni'], TipoCampo.dni);
    expect(campos['monto'], TipoCampo.moneda);
    expect(campos.containsKey('expediente.numero'), isTrue);
  });

  test('cada XXXX es un dato distinto y no se confunde con otros', () {
    final m = importarModelo(_docx([
      // Dos DNI distintos: cada uno con su número.
      _p(_r('Yo, DNI N° XXXXXXXX, y mi cónyuge, DNI N° XXXXXXXX,'), jc: 'both'),
      // Ya hay un dato «monto»: el XXXX no puede reutilizar ese nombre.
      _p(_r('pagaremos S/ XXXX además de [MONTO]; XXXX y XXXX.'), jc: 'both'),
    ].join()));
    final lineas = m.cuerpo.split('\n');
    expect(lineas[0], 'Yo, DNI N° {{dni_1:dni}}, y mi cónyuge, DNI N° {{dni_2:dni}},');
    expect(lineas[1], 'pagaremos S/ {{monto_1:moneda}} además de {{monto:moneda}}; {{dato_1}} y {{dato_2}}.');
    expect(m.convertidos, 6);
    expect(m.cuerpo.contains('\u0001'), isFalse);
  });

  test('campos de combinación de correspondencia', () {
    final m = importarModelo(_docx(_p(
      '${_r('Vendedor: ')}'
      '<w:r><w:fldChar w:fldCharType="begin"/></w:r>'
      '<w:r><w:instrText xml:space="preserve"> MERGEFIELD Vendedor_DNI \\* MERGEFORMAT </w:instrText></w:r>'
      '<w:r><w:fldChar w:fldCharType="separate"/></w:r>'
      '${_r('«Vendedor_DNI»')}'
      '<w:r><w:fldChar w:fldCharType="end"/></w:r>'
      '${_r(' y ')}'
      '<w:fldSimple w:instr=" MERGEFIELD Comprador "><w:r><w:t>«Comprador»</w:t></w:r></w:fldSimple>',
      jc: 'both',
    )));
    expect(m.cuerpo, 'Vendedor: {{vendedor_dni:dni}} y {{comprador}}');
    expect(m.convertidos, 2);
  });

  test('listas: viñetas y numeración calculada', () {
    const numeracion = '<w:abstractNum w:abstractNumId="1"><w:lvl w:ilvl="0"><w:start w:val="1"/>'
        '<w:numFmt w:val="decimal"/><w:lvlText w:val="%1."/></w:lvl>'
        '<w:lvl w:ilvl="1"><w:start w:val="1"/><w:numFmt w:val="lowerLetter"/><w:lvlText w:val="%2)"/></w:lvl>'
        '</w:abstractNum>'
        '<w:abstractNum w:abstractNumId="2"><w:lvl w:ilvl="0"><w:numFmt w:val="bullet"/><w:lvlText w:val="•"/></w:lvl>'
        '</w:abstractNum>'
        '<w:num w:numId="5"><w:abstractNumId w:val="1"/></w:num>'
        '<w:num w:numId="6"><w:abstractNumId w:val="2"/></w:num>';
    String num(int id, [int nivel = 0]) =>
        '<w:numPr><w:ilvl w:val="$nivel"/><w:numId w:val="$id"/></w:numPr>';
    final m = importarModelo(_docx([
      _p(_r('Primero'), num: num(5), jc: 'both'),
      _p(_r('detalle'), num: num(5, 1), jc: 'both'),
      _p(_r('otro'), num: num(5, 1), jc: 'both'),
      _p(_r('Segundo'), num: num(5), jc: 'both'),
      _p(_r('nuevo detalle'), num: num(5, 1), jc: 'both'),
      _p(_r('Anexo 1-A'), num: num(6)),
    ].join(), numeracion: numeracion));
    expect(m.cuerpo.split('\n'), [
      '1. Primero',
      'a) detalle',
      'b) otro',
      '2. Segundo',
      'a) nuevo detalle',
      '- Anexo 1-A',
    ]);
  });

  test('estilos heredados: alineación y negrita del estilo del párrafo', () {
    const estilos = '<w:style w:type="paragraph" w:styleId="Titulo"><w:basedOn w:val="Base"/>'
        '<w:rPr><w:b/></w:rPr></w:style>'
        '<w:style w:type="paragraph" w:styleId="Base"><w:pPr><w:jc w:val="center"/></w:pPr></w:style>';
    final m = importarModelo(_docx(_p(_r('CONTRATO DE ARRENDAMIENTO'), estilo: 'Titulo'), estilos: estilos));
    expect(m.cuerpo, '^^ **CONTRATO DE ARRENDAMIENTO**');
  });

  test('tablas, cambios sin aceptar, cursiva y cabecera generan avisos', () {
    final m = importarModelo(_docx(
      [
        _p('${_r('Texto ')}<w:ins><w:r><w:t>añadido</w:t></w:r></w:ins>'
            '<w:del><w:r><w:delText>borrado</w:delText></w:r></w:del>${_r(' final', i: true)}', jc: 'both'),
        '<w:tbl><w:tr><w:tc>${_p(_r('Firma del vendedor'), jc: 'center')}</w:tc>'
            '<w:tc>${_p(_r('Firma del comprador'), jc: 'center')}</w:tc></w:tr></w:tbl>',
      ].join(),
      cabecera: true,
    ));
    expect(m.cuerpo.split('\n'), ['Texto añadido final', '^^ Firma del vendedor', '^^ Firma del comprador']);
    expect(m.avisos.join(' '), allOf(contains('tablas'), contains('cambios sin aceptar'), contains('cursiva'),
        contains('cabecera')));
  });

  test('errores claros', () {
    expect(() => importarModelo(Uint8List.fromList([1, 2, 3])), throwsA(isA<ErrorImportacion>()));
    expect(() => importarModelo(_docx(_p(''))), throwsA(isA<ErrorImportacion>()));
  });

  test('texto plano para la vista previa', () {
    final b = _docx([_p(_r('Hola', b: true), jc: 'center'), _p(''), _p(_r('[NOMBRE]'))].join());
    expect(textoDocx(b), 'Hola\n\n[NOMBRE]');
  });

  test('los nombres conocidos pasan a ser datos automáticos', () {
    final m = importarModelo(_docx([
      _p(_r('[CORTE SUPERIOR]')),
      _p(_r('[expediente.honorarios_letras]')),
      _p(_r('[LUGAR Y FECHA]')),
      _p(_r('[DNI DEL CLIENTE]')),
    ].join()));
    expect(m.cuerpo.split('\n'), [
      '<< {{expediente.corte_superior}}',
      '<< {{expediente.honorarios_letras}}',
      '<< {{fecha.lugar_y_fecha}}',
      '<< {{cliente.documento}}',
    ]);
    for (final c in camposDe(m.cuerpo)) {
      expect(camposAutomaticos, contains(c.clave));
    }
  });
}
