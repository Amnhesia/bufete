/// Lectura de un Word en blanco con membrete: tamaño y márgenes de página,
/// cabecera, pie, imágenes flotantes y marca de agua.
///
/// Solo se usa para dibujar la vista previa y el PDF. El Word que se descarga
/// conserva la cabecera original tal cual, así que lo que aquí no se entienda
/// (formas, cuadros de texto, imágenes EMF) sigue apareciendo en Word.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import 'documento.dart';
import 'margenes.dart';

export 'margenes.dart';

const _emuPorPunto = 12700;

/// Trozo de texto de la cabecera o el pie.
class TextoHoja {
  const TextoHoja(this.texto, {this.negrita = false, this.cursiva = false, this.tamano, this.color, this.fuente});
  final String texto;
  final bool negrita;
  final bool cursiva;
  final double? tamano;
  final String? color;
  final String? fuente;
}

class ImagenHoja {
  const ImagenHoja(this.bytes, this.ancho, this.alto, {this.opacidad = 1});
  final Uint8List bytes;
  final double ancho;
  final double alto;
  final double opacidad;
}

class LineaHoja {
  const LineaHoja({required this.color, required this.grosor});
  final String color;
  final double grosor;
}

/// Párrafo de cabecera o pie: texto e imágenes en línea, con filetes.
class ParrafoHoja {
  const ParrafoHoja(this.piezas, {this.alineacion = Alineacion.izquierda, this.arriba, this.abajo});

  /// [TextoHoja] o [ImagenHoja].
  final List<Object> piezas;
  final Alineacion alineacion;
  final LineaHoja? arriba;
  final LineaHoja? abajo;

  double altoAproximado(double ancho) {
    var letra = 0.0, imagen = 0.0, largo = 0.0;
    for (final p in piezas) {
      if (p is ImagenHoja) {
        imagen = math.max(imagen, p.alto);
        largo += p.ancho;
      } else if (p is TextoHoja) {
        final t = p.tamano ?? 10;
        letra = math.max(letra, t);
        largo += p.texto.length * t * .5;
      }
    }
    final lineas = ancho <= 0 ? 1 : math.max(1, (largo / ancho).ceil());
    return math.max(imagen, letra * 1.2 * lineas) + (arriba == null ? 0 : 4) + (abajo == null ? 0 : 4);
  }

  bool get vacio => piezas.every((p) => p is TextoHoja && p.texto.trim().isEmpty) && arriba == null && abajo == null;
}

/// Imagen colocada en una posición fija de la página; se repite en todas.
class Flotante {
  const Flotante(this.imagen, {required this.x, required this.y, this.detras = true});
  final ImagenHoja imagen;
  final double x;
  final double y;
  final bool detras;
}

class MarcaTexto {
  const MarcaTexto(this.texto,
      {this.color = '#C0C0C0', this.opacidad = .5, this.rotacion = -45, this.fuente, this.ancho = 440, this.alto = 110});
  final String texto;
  final String color;
  final double opacidad;

  /// Grados, en sentido horario.
  final double rotacion;
  final String? fuente;
  final double ancho;
  final double alto;
}

class HojaDocx {
  const HojaDocx({
    this.ancho = 595.3,
    this.alto = 841.9,
    this.margenes = const Margenes(),
    this.cabecera = const [],
    this.pie = const [],
    this.flotantes = const [],
    this.marca,
    this.omitidos = 0,
    this.releer,
  });

  /// A4 sin membrete.
  static const vacia = HojaDocx();

  final double ancho;
  final double alto;
  final Margenes margenes;
  final List<ParrafoHoja> cabecera;
  final List<ParrafoHoja> pie;
  final List<Flotante> flotantes;
  final MarcaTexto? marca;

  /// Elementos que no se pueden dibujar en la vista previa (EMF, formas…).
  final int omitidos;

  /// Vuelve a leer el membrete con otros márgenes: hay imágenes colocadas
  /// respecto a ellos.
  final HojaDocx Function(Margenes)? releer;

  /// La misma hoja con los márgenes del escrito, si tiene los suyos.
  HojaDocx conMargenes(Margenes? otros) {
    if (otros == null) return this;
    final m = otros.conCabeceraDe(margenes);
    if (flotantes.isNotEmpty && releer != null) return releer!(m);
    return HojaDocx(
      ancho: ancho,
      alto: alto,
      margenes: m,
      cabecera: cabecera,
      pie: pie,
      flotantes: flotantes,
      marca: marca,
      omitidos: omitidos,
      releer: releer,
    );
  }

  /// Hasta dónde se puede llevar cada margen: medio centímetro del borde, sin
  /// tapar la cabecera ni el pie, y con sitio para escribir.
  (double, double) limites(Borde b, {Margenes? actuales}) {
    final m = actuales ?? margenes;
    final minimo = switch (b) {
      Borde.superior => _bajo(cabecera, margenes.cabecera, margenes.superior),
      Borde.inferior => _bajo(pie, margenes.pie, margenes.inferior),
      _ => _minimo,
    };
    final maximo = (b.horizontal ? ancho : alto) - m.de(b.opuesto) - 5 * puntosPorCm;
    return (minimo, math.max(minimo, maximo));
  }

  static const _minimo = .5 * puntosPorCm;

  /// Borde de la cabecera o el pie que da al texto. El original manda si ya
  /// estaba más cerca.
  double _bajo(List<ParrafoHoja> parrafos, double distancia, double original) {
    if (parrafos.isEmpty) return _minimo;
    final alto = parrafos.fold(0.0, (suma, p) => suma + p.altoAproximado(anchoUtil));
    return math.max(_minimo, math.min(original, distancia + alto));
  }

  double get anchoUtil => ancho - margenes.izquierdo - margenes.derecho;
  double get altoUtil => alto - margenes.superior - margenes.inferior;
}

class ErrorMembrete implements Exception {
  const ErrorMembrete(this.mensaje);
  final String mensaje;

  @override
  String toString() => mensaje;
}

const _w = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
const _r = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
const _wp = 'http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing';
const _a = 'http://schemas.openxmlformats.org/drawingml/2006/main';
const _v = 'urn:schemas-microsoft-com:vml';
const _mc = 'http://schemas.openxmlformats.org/markup-compatibility/2006';

String? _attr(XmlElement e, String nombre, [String ns = _w]) => e.getAttribute(nombre, namespaceUri: ns);
double _twip(String? v, double defecto) => v == null ? defecto : (double.tryParse(v) ?? defecto * 20) / 20;
Iterable<XmlElement> _hijos(XmlElement e, String nombre, [String ns = _w]) =>
    e.childElements.where((c) => c.localName == nombre && c.namespaceUri == ns);
XmlElement? _hijo(XmlElement e, String nombre, [String ns = _w]) => _hijos(e, nombre, ns).firstOrNull;

/// Abre el .docx. Lanza [ErrorMembrete] si no es un Word válido.
Archive abrirDocx(Uint8List bytes) {
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes);
  } on Object {
    throw const ErrorMembrete('El archivo no es un documento de Word (.docx).');
  }
  if (zip.find('word/document.xml') == null) {
    throw const ErrorMembrete('El archivo no es un documento de Word (.docx).');
  }
  return zip;
}

XmlDocument _xml(Archive zip, String ruta) {
  final f = zip.find(ruta);
  if (f == null) throw ErrorMembrete('Falta $ruta en el documento.');
  return XmlDocument.parse(_utf8(f.content));
}

String _utf8(Uint8List b) => utf8.decode(b, allowMalformed: true);

/// Relaciones de una parte: id → ruta dentro del zip.
Map<String, String> _relaciones(Archive zip, String parte) {
  final i = parte.lastIndexOf('/');
  final ruta = '${parte.substring(0, i)}/_rels/${parte.substring(i + 1)}.rels';
  final f = zip.find(ruta);
  if (f == null) return const {};
  final base = parte.substring(0, i);
  final doc = XmlDocument.parse(_utf8(f.content));
  return {
    for (final rel in doc.rootElement.childElements)
      if (rel.getAttribute('Id') != null && rel.getAttribute('Target') != null)
        rel.getAttribute('Id')!: _resolver(base, rel.getAttribute('Target')!),
  };
}

String _resolver(String base, String destino) {
  if (destino.startsWith('/')) return destino.substring(1);
  final partes = base.split('/');
  for (final p in destino.split('/')) {
    if (p == '..') {
      if (partes.isNotEmpty) partes.removeLast();
    } else if (p != '.') {
      partes.add(p);
    }
  }
  return partes.join('/');
}

/// Con [margenes], como si el Word tuviera esos en lugar de los suyos.
HojaDocx leerMembrete(Uint8List bytes, {Margenes? margenes}) {
  final zip = abrirDocx(bytes);
  final doc = _xml(zip, 'word/document.xml');
  final cuerpo = doc.rootElement.findElements('body', namespaceUri: _w).firstOrNull;
  final sect = cuerpo == null ? null : _hijo(cuerpo, 'sectPr');

  var ancho = 595.3, alto = 841.9;
  var m = const Margenes();
  String? idCabecera, idPie;
  if (sect != null) {
    final pg = _hijo(sect, 'pgSz');
    if (pg != null) {
      ancho = _twip(_attr(pg, 'w'), ancho);
      alto = _twip(_attr(pg, 'h'), alto);
      if (_attr(pg, 'orient') == 'landscape' && ancho < alto) (ancho, alto) = (alto, ancho);
    }
    final mg = _hijo(sect, 'pgMar');
    if (mg != null) {
      m = Margenes(
        superior: _twip(_attr(mg, 'top'), m.superior).abs(),
        inferior: _twip(_attr(mg, 'bottom'), m.inferior).abs(),
        izquierdo: _twip(_attr(mg, 'left'), m.izquierdo),
        derecho: _twip(_attr(mg, 'right'), m.derecho),
        cabecera: _twip(_attr(mg, 'header'), m.cabecera),
        pie: _twip(_attr(mg, 'footer'), m.pie),
      );
    }
    if (margenes != null) m = margenes.conCabeceraDe(m);
    String? ref(String tipo) {
      final refs = _hijos(sect, '${tipo}Reference').toList();
      final defecto = refs.where((e) => _attr(e, 'type') == 'default').firstOrNull ?? refs.firstOrNull;
      return defecto == null ? null : _attr(defecto, 'id', _r);
    }

    idCabecera = ref('header');
    idPie = ref('footer');
  }

  final rels = _relaciones(zip, 'word/document.xml');
  final lector = _Lector(zip, ancho, alto, m);
  final cabecera = idCabecera != null && rels[idCabecera] != null
      ? lector.parte(rels[idCabecera]!, enPie: false)
      : const <ParrafoHoja>[];
  final pie = idPie != null && rels[idPie] != null ? lector.parte(rels[idPie]!, enPie: true) : const <ParrafoHoja>[];

  return HojaDocx(
    ancho: ancho,
    alto: alto,
    margenes: m,
    cabecera: cabecera,
    pie: pie,
    flotantes: lector.flotantes,
    marca: lector.marca,
    omitidos: lector.omitidos,
    releer: (m) => leerMembrete(bytes, margenes: m),
  );
}

class _Lector {
  _Lector(this.zip, this.ancho, this.alto, this.m);

  final Archive zip;
  final double ancho;
  final double alto;
  final Margenes m;
  final flotantes = <Flotante>[];
  MarcaTexto? marca;
  int omitidos = 0;

  late Map<String, String> _rels;
  late bool _enPie;

  List<ParrafoHoja> parte(String ruta, {required bool enPie}) {
    if (zip.find(ruta) == null) return const [];
    _rels = _relaciones(zip, ruta);
    _enPie = enPie;
    final raiz = _xml(zip, ruta).rootElement;
    final parrafos = <ParrafoHoja>[];
    for (final p in raiz.descendantElements.where((e) => e.localName == 'p' && e.namespaceUri == _w)) {
      // Los párrafos de dentro de un cuadro de texto se ignoran.
      if (p.ancestorElements.any((a) => a.localName == 'txbxContent')) continue;
      final par = _parrafo(p);
      if (!par.vacio) parrafos.add(par);
    }
    return parrafos;
  }

  ParrafoHoja _parrafo(XmlElement p) {
    final ppr = _hijo(p, 'pPr');
    var al = Alineacion.izquierda;
    LineaHoja? arriba, abajo;
    if (ppr != null) {
      al = switch (_hijo(ppr, 'jc')?.let((e) => _attr(e, 'val'))) {
        'center' => Alineacion.centro,
        'right' || 'end' => Alineacion.derecha,
        'both' || 'distribute' => Alineacion.justificado,
        _ => Alineacion.izquierda,
      };
      final bdr = _hijo(ppr, 'pBdr');
      LineaHoja? linea(String lado) {
        final b = bdr == null ? null : _hijo(bdr, lado);
        if (b == null || _attr(b, 'val') == 'none' || _attr(b, 'val') == 'nil') return null;
        final c = _attr(b, 'color');
        return LineaHoja(
          color: c == null || c == 'auto' ? '#000000' : '#$c',
          grosor: (double.tryParse(_attr(b, 'sz') ?? '4') ?? 4) / 8,
        );
      }

      arriba = linea('top');
      abajo = linea('bottom');
    }
    final piezas = <Object>[];
    for (final r in p.descendantElements.where((e) => e.localName == 'r' && e.namespaceUri == _w)) {
      if (r.ancestorElements.any((a) => a.localName == 'txbxContent' || a.localName == 'Fallback')) continue;
      final rpr = _hijo(r, 'rPr');
      for (final c in r.childElements) {
        switch (c.localName) {
          case 't':
            piezas.add(_texto(c.innerText, rpr));
          case 'tab':
            piezas.add(_texto('    ', rpr));
          case 'br':
            piezas.add(_texto('\n', rpr));
          case 'drawing':
            _dibujo(c, piezas);
          case 'pict':
            _vml(c);
          case 'AlternateContent' when c.namespaceUri == _mc:
            final eleccion = _hijo(c, 'Choice', _mc);
            final dibujo = eleccion?.descendantElements.where((e) => e.localName == 'drawing').firstOrNull;
            final blip = dibujo?.descendantElements.any((e) => e.localName == 'blip') ?? false;
            if (dibujo != null && blip) {
              _dibujo(dibujo, piezas);
            } else {
              final vml = _hijo(c, 'Fallback', _mc)?.descendantElements.where((e) => e.localName == 'pict');
              if (vml != null && vml.isNotEmpty) {
                _vml(vml.first);
              } else {
                omitidos++;
              }
            }
        }
      }
    }
    return ParrafoHoja(piezas, alineacion: al, arriba: arriba, abajo: abajo);
  }

  TextoHoja _texto(String t, XmlElement? rpr) {
    bool activo(String n) {
      final e = rpr == null ? null : _hijo(rpr, n);
      if (e == null) return false;
      final v = _attr(e, 'val');
      return v == null || (v != '0' && v != 'false');
    }

    final sz = rpr == null ? null : _hijo(rpr, 'sz')?.let((e) => double.tryParse(_attr(e, 'val') ?? ''));
    final color = rpr == null ? null : _hijo(rpr, 'color')?.let((e) => _attr(e, 'val'));
    final fuente = rpr == null ? null : _hijo(rpr, 'rFonts')?.let((e) => _attr(e, 'ascii') ?? _attr(e, 'hAnsi'));
    return TextoHoja(
      t,
      negrita: activo('b'),
      cursiva: activo('i'),
      tamano: sz == null ? null : sz / 2,
      color: color == null || color == 'auto' ? null : '#$color',
      fuente: fuente,
    );
  }

  Uint8List? _imagen(String? id) {
    if (id == null) return null;
    final ruta = _rels[id];
    if (ruta == null) return null;
    final ext = ruta.split('.').last.toLowerCase();
    if (!const {'png', 'jpg', 'jpeg', 'gif', 'bmp', 'webp'}.contains(ext)) {
      omitidos++;
      return null;
    }
    return zip.find(ruta)?.content;
  }

  void _dibujo(XmlElement dibujo, List<Object> piezas) {
    final cont = dibujo.childElements.firstOrNull;
    if (cont == null) return;
    final blip = cont.descendantElements.where((e) => e.localName == 'blip' && e.namespaceUri == _a).firstOrNull;
    final bytes = _imagen(blip?.getAttribute('embed', namespaceUri: _r));
    if (bytes == null) {
      if (blip == null) omitidos++;
      return;
    }
    final ext = _hijo(cont, 'extent', _wp);
    final w = (double.tryParse(ext?.getAttribute('cx') ?? '') ?? 0) / _emuPorPunto;
    final h = (double.tryParse(ext?.getAttribute('cy') ?? '') ?? 0) / _emuPorPunto;
    if (w <= 0 || h <= 0) return;
    final alfa = blip!.descendantElements.where((e) => e.localName == 'alphaModFix').firstOrNull;
    final opacidad = (double.tryParse(alfa?.getAttribute('amt') ?? '') ?? 100000) / 100000;
    final img = ImagenHoja(bytes, w, h, opacidad: opacidad);
    if (cont.localName == 'inline') {
      piezas.add(img);
      return;
    }
    final x = _posicion(_hijo(cont, 'positionH', _wp), w, horizontal: true);
    final y = _posicion(_hijo(cont, 'positionV', _wp), h, horizontal: false);
    flotantes.add(Flotante(img, x: x, y: y, detras: cont.getAttribute('behindDoc') == '1'));
  }

  (double, double) _zona(String? rel, {required bool horizontal}) {
    if (horizontal) {
      return switch (rel) {
        'page' => (0, ancho),
        'leftMargin' || 'insideMargin' => (0, m.izquierdo),
        'rightMargin' || 'outsideMargin' => (ancho - m.derecho, m.derecho),
        _ => (m.izquierdo, ancho - m.izquierdo - m.derecho),
      };
    }
    return switch (rel) {
      'page' => (0, alto),
      'topMargin' => (0, m.superior),
      'bottomMargin' => (alto - m.inferior, m.inferior),
      'margin' => (m.superior, alto - m.superior - m.inferior),
      // Párrafo o línea: donde empieza la cabecera o el pie.
      _ => _enPie ? (alto - m.pie - 12, 12) : (m.cabecera, 12),
    };
  }

  double _posicion(XmlElement? pos, double tam, {required bool horizontal}) {
    final (inicio, largo) = _zona(pos?.getAttribute('relativeFrom'), horizontal: horizontal);
    if (pos == null) return inicio;
    final offset = _hijo(pos, 'posOffset', _wp);
    if (offset != null) return inicio + (double.tryParse(offset.innerText) ?? 0) / _emuPorPunto;
    return switch (_hijo(pos, 'align', _wp)?.innerText) {
      'center' => inicio + (largo - tam) / 2,
      'right' || 'bottom' || 'outside' => inicio + largo - tam,
      _ => inicio,
    };
  }

  void _vml(XmlElement pict) {
    for (final forma in pict.descendantElements.where((e) => e.namespaceUri == _v && (e.localName == 'shape' || e.localName == 'rect'))) {
      final estilo = _estiloVml(forma.getAttribute('style') ?? '');
      final w = _medida(estilo['width']) ?? 0;
      final h = _medida(estilo['height']) ?? 0;
      final texto = forma.descendantElements.where((e) => e.localName == 'textpath').firstOrNull;
      if (texto != null && (texto.getAttribute('string') ?? '').trim().isNotEmpty) {
        final relleno = _hijo(forma, 'fill', _v);
        final fuente = _estiloVml(texto.getAttribute('style') ?? '')['font-family']?.replaceAll('"', '');
        marca = MarcaTexto(
          texto.getAttribute('string')!.trim(),
          color: _colorVml(forma.getAttribute('fillcolor')) ?? '#C0C0C0',
          opacidad: _opacidad(relleno?.getAttribute('opacity')) ?? .5,
          rotacion: double.tryParse(estilo['rotation'] ?? '')?.let((r) => r > 180 ? r - 360 : r) ?? 0,
          fuente: fuente,
          ancho: w > 0 ? w : 440,
          alto: h > 0 ? h : 110,
        );
        continue;
      }
      final datos = _hijo(forma, 'imagedata', _v);
      if (datos == null) continue;
      final bytes = _imagen(datos.getAttribute('id', namespaceUri: _r));
      if (bytes == null || w <= 0 || h <= 0) continue;
      // «Decolorar» de Word: ganancia y nivel de negro alterados.
      final lavada = datos.getAttribute('gain') != null || datos.getAttribute('blacklevel') != null;
      final img = ImagenHoja(bytes, w, h, opacidad: lavada ? .3 : 1);
      final x = _alinearVml(estilo, 'horizontal', w) ?? (_zona(_relVml(estilo, 'horizontal'), horizontal: true).$1 + (_medida(estilo['margin-left']) ?? 0));
      final y = _alinearVml(estilo, 'vertical', h) ?? (_zona(_relVml(estilo, 'vertical'), horizontal: false).$1 + (_medida(estilo['margin-top']) ?? 0));
      flotantes.add(Flotante(img, x: x, y: y));
    }
  }

  String? _relVml(Map<String, String> e, String eje) => switch (e['mso-position-$eje-relative']) {
        'page' => 'page',
        'margin' || 'text' => 'margin',
        _ => eje == 'horizontal' ? 'margin' : 'paragraph',
      };

  double? _alinearVml(Map<String, String> e, String eje, double tam) {
    final al = e['mso-position-$eje'];
    if (al == null || al == 'absolute') return null;
    final (inicio, largo) = _zona(_relVml(e, eje), horizontal: eje == 'horizontal');
    return switch (al) {
      'center' => inicio + (largo - tam) / 2,
      'right' || 'bottom' || 'outside' => inicio + largo - tam,
      _ => inicio,
    };
  }
}

Map<String, String> _estiloVml(String s) => {
      for (final par in s.split(';'))
        if (par.contains(':')) par.substring(0, par.indexOf(':')).trim(): par.substring(par.indexOf(':') + 1).trim(),
    };

/// Medida CSS de VML en puntos.
double? _medida(String? v) {
  if (v == null) return null;
  final m = RegExp(r'^(-?[\d.]+)\s*([a-z%]*)$').firstMatch(v.trim());
  if (m == null) return null;
  final n = double.tryParse(m.group(1)!);
  if (n == null) return null;
  return switch (m.group(2)) {
    'pt' => n,
    'in' => n * 72,
    'cm' => n * 72 / 2.54,
    'mm' => n * 72 / 25.4,
    'emu' => n / _emuPorPunto,
    _ => n * .75,
  };
}

double? _opacidad(String? v) {
  if (v == null) return null;
  if (v.endsWith('f')) return (double.tryParse(v.substring(0, v.length - 1)) ?? 65536) / 65536;
  return double.tryParse(v.startsWith('.') ? '0$v' : v);
}

String? _colorVml(String? v) {
  if (v == null) return null;
  final hex = RegExp(r'#([0-9a-fA-F]{6})').firstMatch(v)?.group(1);
  if (hex != null) return '#$hex';
  return switch (v.split(' ').first.toLowerCase()) {
    'silver' => '#C0C0C0',
    'gray' || 'grey' => '#808080',
    'red' => '#FF0000',
    'black' => '#000000',
    _ => null,
  };
}

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}
