/// Generación del .docx del escrito.
///
/// Con membrete, se parte del Word subido y solo se sustituye el contenido
/// del cuerpo: cabecera, pie, marca de agua y márgenes quedan como estaban.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'documento.dart';
import 'membrete_docx.dart';

class FormatoDocx {
  const FormatoDocx({this.fuente = 'Arial', this.tamano = 12, this.interlineado = 1.5, this.espacioDespues = 6});

  final String fuente;

  /// En puntos.
  final double tamano;
  final double interlineado;
  final double espacioDespues;
}

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    // Caracteres de control que Word no admite.
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '');

String _hex(String? c) => (c ?? '').replaceFirst('#', '').toUpperCase();

String _run(Tramo t, FormatoDocx f) {
  final e = t.estilo;
  final fuente = _esc(e.fuente ?? f.fuente);
  final mediosPuntos = ((e.tamano ?? f.tamano) * 2).round();
  final rpr = StringBuffer()
    ..write('<w:rFonts w:ascii="$fuente" w:hAnsi="$fuente" w:cs="$fuente"/>')
    ..write(e.negrita ? '<w:b/><w:bCs/>' : '')
    ..write(e.cursiva ? '<w:i/><w:iCs/>' : '')
    ..write(e.tachado ? '<w:strike/>' : '')
    ..write(e.color != null ? '<w:color w:val="${_hex(e.color)}"/>' : '')
    ..write('<w:sz w:val="$mediosPuntos"/><w:szCs w:val="$mediosPuntos"/>')
    ..write(e.subrayado ? '<w:u w:val="single"/>' : '')
    ..write(e.fondo != null ? '<w:shd w:val="clear" w:color="auto" w:fill="${_hex(e.fondo)}"/>' : '')
    ..write(switch (e.posicion) {
      'sub' => '<w:vertAlign w:val="subscript"/>',
      'super' => '<w:vertAlign w:val="superscript"/>',
      _ => '',
    });
  final contenido = StringBuffer();
  final lineas = t.texto.split('\n');
  for (var i = 0; i < lineas.length; i++) {
    if (i > 0) contenido.write('<w:br/>');
    final tabs = lineas[i].split('\t');
    for (var j = 0; j < tabs.length; j++) {
      if (j > 0) contenido.write('<w:tab/>');
      if (tabs[j].isNotEmpty) contenido.write('<w:t xml:space="preserve">${_esc(tabs[j])}</w:t>');
    }
  }
  return '<w:r><w:rPr>$rpr</w:rPr>$contenido</w:r>';
}

/// Párrafos de WordprocessingML. Las listas se escriben con su viñeta o su
/// número como texto y sangría francesa: así se ven igual en cualquier Word
/// sin depender de las definiciones de numeración del membrete.
String cuerpoDocx(List<Parrafo> parrafos, FormatoDocx f) {
  final b = StringBuffer();
  final contadores = <int, int>{};
  for (final p in parrafos) {
    if (p.lista != 'ordered') contadores.clear();
    final jc = switch (p.alineacion) {
      Alineacion.izquierda => 'left',
      Alineacion.centro => 'center',
      Alineacion.derecha => 'right',
      Alineacion.justificado => 'both',
    };
    final linea = ((p.interlineado ?? f.interlineado) * 240).round();
    final despues = (f.espacioDespues * 20).round();
    var izquierda = (p.inicio * 20).round();
    final derecha = (p.derecha * 20).round();
    final primera = p.lista == null ? (p.primera * 20).round() : 0;
    var prefijo = '';
    var colgante = 0;
    if (p.lista != null) {
      izquierda += (anchoVineta * 20).round();
      colgante = (anchoVineta * 20).round();
      if (p.lista == 'ordered') {
        contadores.removeWhere((nivel, _) => nivel > p.sangria);
        final n = contadores[p.sangria] = (contadores[p.sangria] ?? 0) + 1;
        prefijo = '${numeroLista(n, p.sangria)}.\t';
      } else {
        prefijo = '•\t';
      }
    }
    b.write('<w:p><w:pPr>');
    b.write('<w:spacing w:before="0" w:after="$despues" w:line="$linea" w:lineRule="auto"/>');
    if (izquierda > 0 || derecha > 0 || primera > 0) {
      b.write('<w:ind w:left="$izquierda"${derecha > 0 ? ' w:right="$derecha"' : ''}'
          '${colgante > 0 ? ' w:hanging="$colgante"' : ''}${primera > 0 ? ' w:firstLine="$primera"' : ''}/>');
    }
    b.write('<w:jc w:val="$jc"/></w:pPr>');
    final tramos = [
      if (prefijo.isNotEmpty)
        Tramo(prefijo, estilo: p.tramos.isEmpty ? const Estilo() : _soloLetra(p.tramos.first.estilo)),
      ...p.tramos,
    ];
    for (final t in tramos) {
      if (t.texto.isNotEmpty) b.write(_run(t, f));
    }
    b.write('</w:p>');
  }
  return b.toString();
}

Estilo _soloLetra(Estilo e) => Estilo(fuente: e.fuente, tamano: e.tamano, color: e.color, negrita: e.negrita);

const _nsDocumento = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
    'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"';

/// Genera el Word. Con [membrete] (bytes del .docx en blanco) conserva su
/// cabecera, pie y marca de agua. Con [margenes] usa esos en lugar de los del
/// membrete o los de defecto.
Uint8List generarDocx(
  List<Parrafo> parrafos, {
  Uint8List? membrete,
  FormatoDocx formato = const FormatoDocx(),
  Margenes? margenes,
}) {
  final cuerpo = cuerpoDocx(parrafos, formato);
  if (membrete != null) return _sobreMembrete(membrete, cuerpo, margenes);

  final zip = Archive()
    ..add(ArchiveFile.string('[Content_Types].xml', _tipos))
    ..add(ArchiveFile.string('_rels/.rels', _relsRaiz))
    ..add(ArchiveFile.string('word/_rels/document.xml.rels', _relsDocumento))
    ..add(ArchiveFile.string('word/styles.xml', _estilos(formato)))
    ..add(ArchiveFile.string(
        'word/document.xml',
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<w:document $_nsDocumento><w:body>$cuerpo'
            '<w:sectPr><w:pgSz w:w="11906" w:h="16838"/>'
            '${_pgMar(margenes ?? const Margenes())}'
            '</w:sectPr></w:body></w:document>'));
  return ZipEncoder().encodeBytes(zip);
}

int _twips(double puntos) => (puntos * 20).round();

Map<String, String> _bordes(Margenes m) => {
  'top': '${_twips(m.superior)}',
  'right': '${_twips(m.derecho)}',
  'bottom': '${_twips(m.inferior)}',
  'left': '${_twips(m.izquierdo)}',
};

String _pgMar(Margenes m) =>
    '<w:pgMar ${_bordes(m).entries.map((e) => 'w:${e.key}="${e.value}"').join(' ')} '
    'w:header="${_twips(m.cabecera)}" w:footer="${_twips(m.pie)}" w:gutter="0"/>';

/// Cambia los cuatro bordes en la sección del membrete. Lo demás (distancia de
/// la cabecera y el pie, encuadernación) se queda como estaba.
String _conMargenes(String seccion, Margenes m) {
  final actual = RegExp(r'<w:pgMar\b[^>]*?/?>').firstMatch(seccion)?.group(0);
  if (actual != null) {
    var nuevo = actual;
    _bordes(m).forEach((lado, valor) {
      final attr = RegExp('w:$lado="[^"]*"');
      nuevo = attr.hasMatch(nuevo)
          ? nuevo.replaceFirst(attr, 'w:$lado="$valor"')
          : nuevo.replaceFirst('<w:pgMar', '<w:pgMar w:$lado="$valor"');
    });
    return seccion.replaceFirst(actual, nuevo);
  }
  // Sin márgenes propios: van detrás del tamaño de página, que es su sitio.
  final tamano = RegExp(r'<w:pgSz\b[^>]*?/>').firstMatch(seccion);
  if (tamano != null) return seccion.replaceRange(tamano.end, tamano.end, _pgMar(m));
  final abre = RegExp(r'<w:sectPr\b[^>]*?(/?)>').firstMatch(seccion);
  if (abre == null || abre.group(1) == '/') return '<w:sectPr>${_pgMar(m)}</w:sectPr>';
  final referencias = RegExp(r'<w:(?:header|footer)Reference\b[^>]*?/>').allMatches(seccion).lastOrNull;
  final donde = referencias?.end ?? abre.end;
  return seccion.replaceRange(donde, donde, _pgMar(m));
}

Uint8List _sobreMembrete(Uint8List membrete, String cuerpo, Margenes? margenes) {
  final zip = abrirDocx(membrete);
  final xml = utf8.decode(zip.find('word/document.xml')!.content, allowMalformed: true);
  final inicio = RegExp(r'<w:body(\s[^>]*)?>').firstMatch(xml);
  final fin = xml.lastIndexOf('</w:body>');
  if (inicio == null || fin < 0) throw const ErrorMembrete('El documento del membrete está dañado.');
  final interior = xml.substring(inicio.end, fin);
  // El último sectPr del cuerpo define página, márgenes, cabecera y pie.
  final sect = RegExp(r'<w:sectPr[\s>][\s\S]*?</w:sectPr>|<w:sectPr\s*/>').allMatches(interior).lastOrNull;
  var seccion = sect == null ? '' : interior.substring(sect.start, sect.end);
  if (margenes != null) seccion = _conMargenes(seccion, margenes);
  final nuevo = '${xml.substring(0, inicio.end)}$cuerpo$seccion${xml.substring(fin)}';
  zip.add(ArchiveFile.string('word/document.xml', nuevo));
  return ZipEncoder().encodeBytes(zip);
}

const _tipos = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
    '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
    '<Default Extension="xml" ContentType="application/xml"/>'
    '<Override PartName="/word/document.xml" '
    'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
    '<Override PartName="/word/styles.xml" '
    'ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
    '</Types>';

const _relsRaiz = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" '
    'Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" '
    'Target="word/document.xml"/></Relationships>';

const _relsDocumento = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" '
    'Target="styles.xml"/></Relationships>';

String _estilos(FormatoDocx f) {
  final fuente = _esc(f.fuente);
  final sz = (f.tamano * 2).round();
  return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:docDefaults><w:rPrDefault><w:rPr>'
      '<w:rFonts w:ascii="$fuente" w:hAnsi="$fuente" w:cs="$fuente" w:eastAsia="$fuente"/>'
      '<w:sz w:val="$sz"/><w:szCs w:val="$sz"/><w:lang w:val="es-PE" w:eastAsia="es-PE" w:bidi="ar-SA"/>'
      '</w:rPr></w:rPrDefault><w:pPrDefault><w:pPr>'
      '<w:spacing w:after="${(f.espacioDespues * 20).round()}" w:line="${(f.interlineado * 240).round()}" w:lineRule="auto"/>'
      '</w:pPr></w:pPrDefault></w:docDefaults>'
      '<w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/><w:qFormat/></w:style>'
      '</w:styles>';
}
