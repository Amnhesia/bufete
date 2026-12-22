/// Hojas de cálculo de Excel (.xlsx) sin dependencias: texto, números,
/// importes, fechas y casillas Sí/No, con la fila de títulos fija y filtros.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

enum FormatoCelda { texto, entero, decimal, moneda, fecha, fechaHora, largo }

class ColumnaXlsx {
  const ColumnaXlsx(this.titulo, {this.formato = FormatoCelda.texto, this.ancho});

  final String titulo;
  final FormatoCelda formato;

  /// En caracteres; si falta, se calcula con el contenido.
  final double? ancho;
}

class HojaXlsx {
  HojaXlsx(this.nombre, this.columnas, this.filas);

  final String nombre;
  final List<ColumnaXlsx> columnas;

  /// Cada fila tiene un valor por columna: String, num, bool, DateTime o null.
  final List<List<Object?>> filas;
}

// Índices de `cellXfs` en styles.xml.
const _estiloTitulo = 1;
const _estilos = {
  FormatoCelda.texto: 0,
  FormatoCelda.fecha: 2,
  FormatoCelda.fechaHora: 3,
  FormatoCelda.moneda: 4,
  FormatoCelda.entero: 5,
  FormatoCelda.largo: 6,
  FormatoCelda.decimal: 7,
};

/// Columna en letras: 0 → A, 26 → AA.
String columnaXlsx(int i) {
  var s = '';
  for (var n = i + 1; n > 0; n = (n - 1) ~/ 26) {
    s = String.fromCharCode(65 + (n - 1) % 26) + s;
  }
  return s;
}

/// Número de serie de Excel (días desde el 30/12/1899) para una fecha local.
double serieExcel(DateTime d) {
  final dias = DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(1899, 12, 30)).inDays;
  return dias + (d.hour * 3600 + d.minute * 60 + d.second) / 86400;
}

final _controles = RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\uFFFE\uFFFF]');

String _xml(String s) => s
    .replaceAll(_controles, '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// Nombre de hoja válido y único: sin `[]:*?/\`, 31 caracteres como mucho.
String _nombreHoja(String nombre, Set<String> usados) {
  var base = nombre.replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ').trim().replaceAll(RegExp(r"^'+|'+$"), '');
  if (base.isEmpty) base = 'Hoja';
  if (base.length > 31) base = base.substring(0, 31);
  var n = base;
  for (var i = 2; !usados.add(n.toLowerCase()); i++) {
    final sufijo = ' ($i)';
    n = '${base.length + sufijo.length > 31 ? base.substring(0, 31 - sufijo.length) : base}$sufijo';
  }
  return n;
}

String _celda(String ref, Object? v, FormatoCelda formato) {
  if (v == null) return '';
  final estilo = _estilos[formato]!;
  final s = estilo == 0 ? '' : ' s="$estilo"';
  switch (v) {
    case final DateTime d:
      final esHora = formato == FormatoCelda.fechaHora;
      final serie = esHora ? serieExcel(d) : serieExcel(d).floorToDouble();
      return '<c r="$ref" s="${_estilos[esHora ? FormatoCelda.fechaHora : FormatoCelda.fecha]}"><v>$serie</v></c>';
    case final num n when n.isFinite:
      return '<c r="$ref"$s><v>$n</v></c>';
    case final bool b:
      return _texto(ref, b ? 'Sí' : 'No', '');
    default:
      final texto = '$v';
      if (texto.isEmpty) return '';
      return _texto(ref, texto, s);
  }
}

String _texto(String ref, String texto, String estilo) {
  // Límite de Excel por celda.
  final t = texto.length > 32767 ? texto.substring(0, 32767) : texto;
  return '<c r="$ref" t="inlineStr"$estilo><is><t xml:space="preserve">${_xml(t)}</t></is></c>';
}

double _anchoDe(ColumnaXlsx c, List<List<Object?>> filas, int i) {
  if (c.ancho != null) return c.ancho!;
  var max = c.titulo.length + 3.0;
  for (final f in filas.take(500)) {
    final v = i < f.length ? f[i] : null;
    final largo = switch (v) {
      null => 0,
      DateTime _ => c.formato == FormatoCelda.fechaHora ? 16 : 11,
      num n => n.toStringAsFixed(2).length + 3,
      _ => '$v'.split('\n').map((l) => l.length).fold(0, (a, b) => a > b ? a : b),
    };
    if (largo + 2 > max) max = largo + 2.0;
  }
  return max.clamp(8, c.formato == FormatoCelda.largo ? 80 : 50).toDouble();
}

String _hoja(HojaXlsx h) {
  final b = StringBuffer('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">');
  final ultima = columnaXlsx(h.columnas.length - 1);
  final filas = h.filas.length + 1;
  b.write('<dimension ref="A1:$ultima$filas"/>');
  b.write('<sheetViews><sheetView workbookViewId="0">'
      '<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>'
      '<selection pane="bottomLeft" activeCell="A2" sqref="A2"/></sheetView></sheetViews>');
  b.write('<sheetFormatPr defaultRowHeight="15"/><cols>');
  for (final (i, c) in h.columnas.indexed) {
    b.write('<col min="${i + 1}" max="${i + 1}" width="${_anchoDe(c, h.filas, i).toStringAsFixed(1)}" customWidth="1"/>');
  }
  b.write('</cols><sheetData><row r="1">');
  for (final (i, c) in h.columnas.indexed) {
    b.write(_texto('${columnaXlsx(i)}1', c.titulo, ' s="$_estiloTitulo"'));
  }
  b.write('</row>');
  for (final (n, f) in h.filas.indexed) {
    b.write('<row r="${n + 2}">');
    for (final (i, c) in h.columnas.indexed) {
      b.write(_celda('${columnaXlsx(i)}${n + 2}', i < f.length ? f[i] : null, c.formato));
    }
    b.write('</row>');
  }
  b.write('</sheetData><autoFilter ref="A1:$ultima$filas"/>'
      '<pageMargins left="0.7" right="0.7" top="0.75" bottom="0.75" header="0.3" footer="0.3"/></worksheet>');
  return b.toString();
}

const _estilosXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
    '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
    '<numFmts count="2"><numFmt numFmtId="164" formatCode="dd/mm/yyyy"/>'
    '<numFmt numFmtId="165" formatCode="dd/mm/yyyy hh:mm"/></numFmts>'
    '<fonts count="2"><font><sz val="11"/><name val="Calibri"/><family val="2"/></font>'
    '<font><b/><sz val="11"/><name val="Calibri"/><family val="2"/></font></fonts>'
    '<fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill>'
    '<fill><patternFill patternType="solid"><fgColor rgb="FFE8EAED"/><bgColor indexed="64"/></patternFill></fill></fills>'
    '<borders count="2"><border><left/><right/><top/><bottom/><diagonal/></border>'
    '<border><left/><right/><top/><bottom style="thin"><color rgb="FF9AA0A6"/></bottom><diagonal/></border></borders>'
    '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
    '<cellXfs count="8">'
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
    '<xf numFmtId="0" fontId="1" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1"/>'
    '<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
    '<xf numFmtId="165" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
    '<xf numFmtId="4" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
    '<xf numFmtId="1" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1">'
    '<alignment vertical="top" wrapText="1"/></xf>'
    '<xf numFmtId="2" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
    '</cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>';

/// Libro de Excel con las hojas dadas.
Uint8List crearXlsx(List<HojaXlsx> hojas, {String titulo = '', DateTime? fecha}) {
  if (hojas.isEmpty) throw ArgumentError('El libro necesita al menos una hoja.');
  final usados = <String>{};
  final nombres = [for (final h in hojas) _nombreHoja(h.nombre, usados)];
  final zip = Archive();
  void poner(String ruta, String texto) {
    final b = utf8.encode(texto);
    zip.addFile(ArchiveFile(ruta, b.length, b));
  }

  final cuando = (fecha ?? DateTime.now()).toUtc().toIso8601String().split('.').first;
  poner('[Content_Types].xml', '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '${[for (var i = 1; i <= hojas.length; i++) '<Override PartName="/xl/worksheets/sheet$i.xml" '
          'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'].join()}'
      '<Override PartName="/xl/styles.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>'
      '<Override PartName="/docProps/app.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/>'
      '</Types>');
  poner('_rels/.rels', '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
      'Target="xl/workbook.xml"/>'
      '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" '
      'Target="docProps/core.xml"/>'
      '<Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" '
      'Target="docProps/app.xml"/></Relationships>');
  poner('docProps/core.xml', '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" '
      'xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" '
      'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">'
      '<dc:title>${_xml(titulo)}</dc:title>'
      '<dcterms:created xsi:type="dcterms:W3CDTF">${cuando}Z</dcterms:created>'
      '<dcterms:modified xsi:type="dcterms:W3CDTF">${cuando}Z</dcterms:modified></cp:coreProperties>');
  poner('docProps/app.xml', '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties">'
      '<Application>Bufete</Application></Properties>');
  poner('xl/workbook.xml', '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<bookViews><workbookView activeTab="0"/></bookViews><sheets>'
      '${[for (final (i, n) in nombres.indexed) '<sheet name="${_xml(n)}" sheetId="${i + 1}" r:id="rId${i + 1}"/>'].join()}'
      '</sheets><definedNames>'
      '${[
    for (final (i, h) in hojas.indexed)
      '<definedName name="_xlnm._FilterDatabase" localSheetId="$i" hidden="1">'
          "'${_xml(nombres[i].replaceAll("'", "''"))}'!\$A\$1:\$${columnaXlsx(h.columnas.length - 1)}\$${h.filas.length + 1}"
          '</definedName>',
  ].join()}'
      '</definedNames></workbook>');
  poner('xl/_rels/workbook.xml.rels', '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '${[for (var i = 1; i <= hojas.length; i++) '<Relationship Id="rId$i" '
          'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" '
          'Target="worksheets/sheet$i.xml"/>'].join()}'
      '<Relationship Id="rId${hojas.length + 1}" '
      'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '</Relationships>');
  poner('xl/styles.xml', _estilosXml);
  for (final (i, h) in hojas.indexed) {
    if (h.columnas.isEmpty) throw ArgumentError('La hoja «${h.nombre}» no tiene columnas.');
    poner('xl/worksheets/sheet${i + 1}.xml', _hoja(h));
  }
  return Uint8List.fromList(ZipEncoder().encodeBytes(zip));
}
