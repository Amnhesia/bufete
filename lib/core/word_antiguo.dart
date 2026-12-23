/// Texto de los Word anteriores a .docx: el binario de 1997 a 2003 (.doc) y el
/// RTF. Es el formato en que el CEJ entrega muchas resoluciones.
library;

import 'dart:typed_data';

import 'importar_docx.dart';

/// Texto plano de un Word, un párrafo por línea, sea .docx, .doc o .rtf. Se
/// mira el contenido y no la extensión: los juzgados guardan unos como otros.
String textoWord(Uint8List b) {
  if (_empieza(b, const [0x50, 0x4B])) return textoDocx(b);
  final String texto;
  try {
    if (_empieza(b, const [0xD0, 0xCF, 0x11, 0xE0])) {
      texto = _textoDoc(b);
    } else if (_empieza(b, const [0x7B, 0x5C, 0x72, 0x74, 0x66])) {
      texto = _textoRtf(b);
    } else {
      throw const ErrorImportacion('No es un documento de Word que se pueda leer aquí.');
    }
    // En el navegador, leer fuera del archivo da un ArgumentError a secas.
  } on ArgumentError {
    throw const ErrorImportacion('El documento está dañado o incompleto.');
  }
  return texto
      .replaceAll(RegExp(r'[ \t\u00A0]+$', multiLine: true), '')
      .replaceAll(RegExp(r'\n{4,}'), '\n\n\n')
      .replaceAll(RegExp(r'^\n+|\n+$'), '');
}

bool _empieza(Uint8List b, List<int> firma) =>
    b.length >= firma.length && [for (var i = 0; i < firma.length; i++) b[i] == firma[i]].every((x) => x);

/// Los signos que Windows-1252 pone donde Latin-1 tiene controles.
const _windows1252 = '€\u0081‚ƒ„…†‡ˆ‰Š‹Œ\u008DŽ\u008F\u0090‘’“”•–—˜™š›œ\u009DžŸ';

String _letra(int c) => switch (c) {
  >= 0x80 && < 0xA0 => _windows1252[c - 0x80],
  // La viñeta de las listas, en la fuente Symbol. Lo demás de esa zona no
  // tiene una letra que lo represente.
  0xF0B7 => '•',
  >= 0xF000 && <= 0xF0FF => '',
  _ => String.fromCharCode(c),
};

// ---- .doc --------------------------------------------------------------------

/// Los .doc son un archivo de «sectores» con varias secuencias dentro, como un
/// disco pequeño. Aquí solo se saca la que se pide por su nombre.
class _Compuesto {
  _Compuesto(Uint8List bytes) : _b = bytes, _d = ByteData.sublistView(bytes) {
    _sector = 1 << _u16(30);
    _menor = 1 << _u16(32);
    if (_sector < 128 || _sector > 65536 || _menor > _sector) throw RangeError('sector');
    final tablas = [for (var i = 0; i < 109; i++) _u32(76 + i * 4)];
    // Los archivos grandes siguen la lista de tablas en otros sectores.
    var otro = _u32(68);
    for (var n = _u32(72); n > 0 && otro < _finDeCadena; n--) {
      if (tablas.length > _b.length ~/ 64) throw RangeError('tablas');
      final p = _posicion(otro);
      for (var i = 0; i < _sector ~/ 4 - 1; i++) {
        tablas.add(_u32(p + i * 4));
      }
      otro = _u32(p + _sector - 4);
    }
    for (final t in tablas.where((t) => t < _finDeCadena)) {
      final p = _posicion(t);
      _siguiente.addAll([for (var i = 0; i < _sector ~/ 4; i++) _u32(p + i * 4)]);
    }
    _directorio = _cadena(_u32(48));
    _limiteMenor = _u32(56);
  }

  static const _finDeCadena = 0xFFFFFFFA;

  final Uint8List _b;
  final ByteData _d;
  final _siguiente = <int>[];
  late final int _sector, _menor, _limiteMenor;
  late final Uint8List _directorio;

  int _u16(int i) => _d.getUint16(i, Endian.little);
  int _u32(int i) => _d.getUint32(i, Endian.little);
  int _posicion(int sector) => (sector + 1) * _sector;

  Uint8List _cadena(int inicio) {
    final r = BytesBuilder(copy: false);
    var pasos = 0;
    for (var s = inicio; s < _finDeCadena; s = _siguiente[s]) {
      // Fuera de la tabla, o una cadena que se muerde la cola: está dañado.
      if (s >= _siguiente.length || ++pasos > _siguiente.length) throw RangeError('cadena');
      final p = _posicion(s);
      // El último sector puede estar cortado.
      r.add(Uint8List.sublistView(_b, p, p + _sector > _b.length ? _b.length : p + _sector));
    }
    return r.takeBytes();
  }

  (int inicio, int tamano)? _entrada(bool Function(String nombre, int tipo) es) {
    final d = ByteData.sublistView(_directorio);
    for (var i = 0; i + 128 <= _directorio.length; i += 128) {
      final largo = d.getUint16(i + 64, Endian.little);
      if (largo < 2 || largo > 64) continue;
      final nombre = String.fromCharCodes([for (var j = 0; j < largo - 2; j += 2) d.getUint16(i + j, Endian.little)]);
      if (es(nombre, _directorio[i + 66])) {
        return (d.getUint32(i + 116, Endian.little), d.getUint32(i + 120, Endian.little));
      }
    }
    return null;
  }

  Uint8List? secuencia(String nombre) {
    final e = _entrada((n, _) => n == nombre);
    if (e == null) return null;
    final (inicio, tamano) = e;
    if (tamano > _b.length) throw RangeError('tamaño');
    if (tamano >= _limiteMenor) return Uint8List.sublistView(_cadena(inicio), 0, tamano);

    // Las secuencias pequeñas van juntas dentro de la raíz, en trozos menores.
    final raiz = _entrada((_, tipo) => tipo == 5);
    if (raiz == null) return null;
    final todo = _cadena(raiz.$1);
    final tabla = ByteData.sublistView(_cadena(_u32(60)));
    final r = BytesBuilder(copy: false);
    for (var s = inicio; s < _finDeCadena && r.length < tamano; s = tabla.getUint32(s * 4, Endian.little)) {
      r.add(Uint8List.sublistView(todo, s * _menor, (s + 1) * _menor));
    }
    return Uint8List.sublistView(r.takeBytes(), 0, tamano);
  }
}

String _textoDoc(Uint8List bytes) {
  final archivo = _Compuesto(bytes);
  final doc = archivo.secuencia('WordDocument');
  if (doc == null) throw const ErrorImportacion('No es un documento de Word.');
  final d = ByteData.sublistView(doc);
  final opciones = d.getUint16(10, Endian.little);
  if (opciones & 0x0100 != 0) throw const ErrorImportacion('El documento está protegido con contraseña.');
  if (d.getUint16(2, Endian.little) < 0xC1) {
    throw const ErrorImportacion('Es de una versión de Word anterior a 1997.');
  }
  final tabla = archivo.secuencia(opciones & 0x0200 != 0 ? '1Table' : '0Table');
  if (tabla == null) throw RangeError('tabla');
  final t = ByteData.sublistView(tabla);

  // El texto está repartido en trozos; esta tabla dice dónde está cada uno.
  var i = d.getUint32(0x1A2, Endian.little);
  final fin = i + d.getUint32(0x1A6, Endian.little);
  while (i < fin && tabla[i] == 1) {
    i += 3 + t.getUint16(i + 1, Endian.little);
  }
  if (i >= fin || tabla[i] != 2) throw RangeError('trozos');
  final n = (t.getUint32(i + 1, Endian.little) - 4) ~/ 12;
  if (n * 12 > tabla.length) throw RangeError('trozos');
  i += 5;

  // Solo el cuerpo: después van las notas al pie y los encabezados.
  final cuerpo = d.getUint32(0x4C, Endian.little);
  final letras = <int>[];
  for (var k = 0; k < n && letras.length < cuerpo; k++) {
    final desde = t.getUint32(i + k * 4, Endian.little), hasta = t.getUint32(i + k * 4 + 4, Endian.little);
    final donde = t.getUint32(i + (n + 1) * 4 + k * 8 + 2, Endian.little);
    final deUnByte = donde & 0x40000000 != 0;
    final base = deUnByte ? (donde & 0x3FFFFFFF) ~/ 2 : donde & 0x3FFFFFFF;
    final largo = hasta - desde;
    if (largo < 0 || base + (deUnByte ? largo : largo * 2) > doc.length) throw RangeError('texto');
    for (var c = 0; c < largo && letras.length < cuerpo; c++) {
      letras.add(deUnByte ? doc[base + c] : d.getUint16(base + c * 2, Endian.little));
    }
  }

  final r = StringBuffer();
  // Los campos (número de página, enlaces) guardan su orden y su resultado:
  // de cada uno abierto, si se está todavía en la orden.
  final campos = <bool>[];
  var anterior = 0;
  for (final c in letras) {
    switch (c) {
      case 0x13:
        campos.add(true);
      case 0x14:
        if (campos.isNotEmpty) campos.last = false;
      case 0x15:
        if (campos.isNotEmpty) campos.removeLast();
      case _ when campos.contains(true):
        break;
      // Fin de celda; dos seguidos cierran la fila.
      case 0x07:
        r.write(anterior == 0x07 ? '\n' : '\t');
      case 0x0B || 0x0C || 0x0D:
        r.write('\n');
      case 0x09:
        r.write('\t');
      case 0x1E:
        r.write('-');
      case < 0x20:
        break;
      default:
        r.write(_letra(c));
    }
    anterior = c;
  }
  return r.toString();
}

// ---- .rtf --------------------------------------------------------------------

/// Partes del RTF que no son texto del documento.
const _sinTexto = {
  'fonttbl', 'colortbl', 'stylesheet', 'info', 'pict', 'object', 'fldinst', 'listtable', 'listoverridetable', //
  'header', 'headerl', 'headerr', 'headerf', 'footer', 'footerl', 'footerr', 'footerf', 'footnote', 'annotation',
  'themedata', 'colorschememapping', 'latentstyles', 'datastore', 'rsidtbl', 'generator', 'xmlnstbl', 'nonshppict',
};

String _textoRtf(Uint8List b) {
  final r = StringBuffer();
  // De cada grupo abierto: si se omite y cuántos caracteres de repuesto lleva
  // cada letra Unicode.
  final grupos = <(bool, int)>[];
  var omitir = false, repuesto = 1, saltar = 0;
  void escribir(String s) {
    if (saltar > 0) {
      saltar--;
    } else if (!omitir) {
      r.write(s);
    }
  }

  bool esLetra(int c) => (c >= 0x61 && c <= 0x7A) || (c >= 0x41 && c <= 0x5A);
  bool esCifra(int c) => c >= 0x30 && c <= 0x39;

  for (var i = 0; i < b.length;) {
    final c = b[i++];
    if (c == 0x7B) {
      grupos.add((omitir, repuesto));
      saltar = 0;
    } else if (c == 0x7D) {
      if (grupos.isEmpty) break;
      (omitir, repuesto) = grupos.removeLast();
      saltar = 0;
    } else if (c != 0x5C) {
      if (c >= 0x20) escribir(_letra(c));
    } else if (i >= b.length) {
      break;
    } else if (!esLetra(b[i])) {
      switch (String.fromCharCode(b[i++])) {
        case "'":
          if (i + 2 > b.length) return r.toString();
          escribir(_letra(int.tryParse(String.fromCharCodes(b, i, i + 2), radix: 16) ?? 0x20));
          i += 2;
        case '*':
          omitir = true;
        case '~':
          escribir('\u00A0');
        case '_':
          escribir('-');
        case '\n' || '\r':
          escribir('\n');
        case final s && ('\\' || '{' || '}'):
          escribir(s);
      }
    } else {
      final desde = i;
      while (i < b.length && esLetra(b[i])) {
        i++;
      }
      final orden = String.fromCharCodes(b, desde, i);
      final cifras = i;
      if (i < b.length && b[i] == 0x2D) i++;
      while (i < b.length && esCifra(b[i])) {
        i++;
      }
      final valor = int.tryParse(String.fromCharCodes(b, cifras, i));
      if (i < b.length && b[i] == 0x20) i++;
      switch (orden) {
        case 'par' || 'line' || 'sect' || 'page' || 'row' || 'nestrow':
          if (!omitir) r.write('\n');
        case 'tab' || 'cell' || 'nestcell':
          if (!omitir) r.write('\t');
        case 'emdash':
          escribir('—');
        case 'endash':
          escribir('–');
        case 'bullet':
          escribir('•');
        case 'lquote':
          escribir('‘');
        case 'rquote':
          escribir('’');
        case 'ldblquote':
          escribir('“');
        case 'rdblquote':
          escribir('”');
        case 'uc':
          repuesto = valor ?? 1;
        case 'u' when valor != null:
          escribir(_letra(valor & 0xFFFF));
          saltar = repuesto;
        case 'bin':
          i += valor == null || valor < 0 ? 0 : valor;
        case _ when _sinTexto.contains(orden):
          omitir = true;
      }
    }
  }
  return r.toString();
}
