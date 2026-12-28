/// El texto de un PDF, para leer lo que resuelve una resolución.
///
/// No dibuja nada: recorre las páginas, traduce cada letra con la tabla de su
/// fuente y recompone los renglones por su posición. Un escaneo (solo imagen) o
/// un archivo cifrado no tienen texto que sacar: devuelve una cadena vacía.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Lanza [FormatException] si no es un PDF o está roto sin remedio. Cede el paso
/// cada pocas páginas, para no congelar la pantalla.
Future<String> textoPdf(Uint8List bytes, {int maximoPaginas = 200}) async {
  final pdf = _Pdf(bytes);
  if (pdf.cifrado) return '';
  final paginas = pdf.paginas();
  // Si es larguísimo, lo que decide está al final.
  final desde = math.max(0, paginas.length - maximoPaginas);
  final salida = <String>[];
  final reloj = Stopwatch()..start();
  for (final p in paginas.skip(desde)) {
    salida.add(_componer(_Pagina(pdf).leer(p)));
    if (reloj.elapsedMilliseconds > 12) {
      await Future<void>.delayed(Duration.zero);
      reloj.reset();
    }
  }
  return salida.where((s) => s.isNotEmpty).join('\n\n');
}

// ---- Objetos -----------------------------------------------------------------

class _Nombre {
  const _Nombre(this.valor);
  final String valor;
}

class _Ref {
  const _Ref(this.numero);
  final int numero;
}

/// Un operador, o cualquier palabra suelta.
class _Palabra {
  const _Palabra(this.valor);
  final String valor;
}

class _Flujo {
  _Flujo(this.dic, this.inicio);
  final Map<String, Object?> dic;

  /// Donde empiezan sus bytes, aún comprimidos.
  final int inicio;
}

const _fin = _Palabra('');

class _Lector {
  _Lector(this.b, [this.p = 0]);
  final Uint8List b;
  int p;

  static bool blanco(int c) => c == 32 || c == 10 || c == 13 || c == 9 || c == 12 || c == 0;
  static bool separa(int c) =>
      blanco(c) ||
      c == 0x28 ||
      c == 0x29 ||
      c == 0x3C ||
      c == 0x3E ||
      c == 0x5B ||
      c == 0x5D ||
      c == 0x7B ||
      c == 0x7D || //
      c == 0x2F ||
      c == 0x25;

  void saltar() {
    while (p < b.length) {
      if (blanco(b[p])) {
        p++;
      } else if (b[p] == 0x25) {
        while (p < b.length && b[p] != 10 && b[p] != 13) {
          p++;
        }
      } else {
        return;
      }
    }
  }

  /// El siguiente objeto; [_fin] si no queda nada. [refs]: «12 0 R» es una
  /// referencia (en el contenido de una página no las hay).
  Object? leer({bool refs = true, int hondo = 0}) {
    saltar();
    if (p >= b.length) return _fin;
    if (hondo > 60) throw const FormatException('anidado de más');
    final c = b[p];
    switch (c) {
      case 0x2F:
        p++;
        return _Nombre(_palabra(nombre: true));
      case 0x28:
        return _cadena();
      case 0x3C:
        if (p + 1 < b.length && b[p + 1] == 0x3C) {
          p += 2;
          return _diccionario(refs, hondo);
        }
        return _hexadecimal();
      case 0x5B:
        p++;
        final lista = <Object?>[];
        while (true) {
          saltar();
          if (p >= b.length) return lista;
          if (b[p] == 0x5D) {
            p++;
            return lista;
          }
          lista.add(leer(refs: refs, hondo: hondo + 1));
        }
      case 0x5D || 0x3E || 0x29 || 0x7B || 0x7D:
        p++;
        return _Palabra(String.fromCharCode(c));
    }
    final t = _palabra();
    if (t.isEmpty) {
      p++;
      return leer(refs: refs, hondo: hondo + 1);
    }
    final n = _numero(t);
    if (n == null) {
      return switch (t) {
        'true' => true,
        'false' => false,
        'null' => null,
        _ => _Palabra(t),
      };
    }
    if (refs && n is int && n >= 0) {
      // «12 0 R».
      final vuelta = p;
      saltar();
      final g = _palabra();
      if (g.isNotEmpty && g.codeUnits.every((x) => x >= 0x30 && x <= 0x39)) {
        saltar();
        if (p < b.length && b[p] == 0x52 && (p + 1 >= b.length || separa(b[p + 1]))) {
          p++;
          return _Ref(n);
        }
      }
      p = vuelta;
    }
    return n;
  }

  static num? _numero(String t) {
    final c = t.codeUnitAt(0);
    if (!(c >= 0x30 && c <= 0x39 || c == 0x2B || c == 0x2D || c == 0x2E)) return null;
    return num.tryParse(t) ??
        num.tryParse(t.startsWith('.') ? '0$t' : t.replaceFirst('-.', '-0.').replaceFirst(RegExp(r'^--'), '-')) ??
        (RegExp(r'^[-+]?\d*\.?$').hasMatch(t) ? num.tryParse('${t.replaceAll('.', '')}0') ?? 0 : null);
  }

  String _palabra({bool nombre = false}) {
    final s = StringBuffer();
    while (p < b.length && !separa(b[p])) {
      // «A#20B» en un nombre es «A B».
      if (nombre && b[p] == 0x23 && p + 2 < b.length) {
        final v = int.tryParse(String.fromCharCodes(b, p + 1, p + 3), radix: 16);
        if (v != null) {
          s.writeCharCode(v);
          p += 3;
          continue;
        }
      }
      s.writeCharCode(b[p++]);
    }
    return s.toString();
  }

  Map<String, Object?> _diccionario(bool refs, int hondo) {
    final d = <String, Object?>{};
    while (true) {
      saltar();
      if (p >= b.length) return d;
      if (b[p] == 0x3E) {
        p = math.min(b.length, p + 2);
        return d;
      }
      final k = leer(refs: refs, hondo: hondo + 1);
      if (k is! _Nombre) {
        if (identical(k, _fin)) return d;
        continue;
      }
      d[k.valor] = leer(refs: refs, hondo: hondo + 1);
    }
  }

  Uint8List _hexadecimal() {
    p++;
    final v = <int>[];
    while (p < b.length && b[p] != 0x3E) {
      final c = b[p++];
      final x = c >= 0x30 && c <= 0x39
          ? c - 0x30
          : c >= 0x41 && c <= 0x46
          ? c - 55
          : c >= 0x61 && c <= 0x66
          ? c - 87
          : -1;
      if (x >= 0) v.add(x);
    }
    p++;
    if (v.length.isOdd) v.add(0);
    return Uint8List.fromList([for (var i = 0; i < v.length; i += 2) v[i] << 4 | v[i + 1]]);
  }

  Uint8List _cadena() {
    p++;
    final v = <int>[];
    var abiertos = 1;
    while (p < b.length) {
      var c = b[p++];
      if (c == 0x5C) {
        if (p >= b.length) break;
        c = b[p++];
        switch (c) {
          case 0x6E:
            v.add(10);
          case 0x72:
            v.add(13);
          case 0x74:
            v.add(9);
          case 0x62:
            v.add(8);
          case 0x66:
            v.add(12);
          case 13:
            if (p < b.length && b[p] == 10) p++;
          case 10:
            break;
          case >= 0x30 && <= 0x37:
            var o = c - 0x30;
            for (var i = 0; i < 2 && p < b.length && b[p] >= 0x30 && b[p] <= 0x37; i++) {
              o = o * 8 + b[p++] - 0x30;
            }
            v.add(o & 0xFF);
          default:
            v.add(c);
        }
        continue;
      }
      if (c == 0x28) abiertos++;
      if (c == 0x29 && --abiertos == 0) break;
      v.add(c);
    }
    return Uint8List.fromList(v);
  }
}

// ---- El archivo --------------------------------------------------------------

class _Pdf {
  _Pdf(this.b) {
    _indexar();
    if (_donde.isEmpty) throw const FormatException('No es un PDF que se pueda leer.');
  }

  final Uint8List b;

  /// Dónde está cada objeto. Se busca en todo el archivo en vez de fiarse del
  /// índice, que a menudo viene mal; si se repite, vale el último.
  final _donde = <int, int>{};
  final _dentro = <int, (int, Uint8List, int)>{};
  final _leidos = <int, Object?>{};
  final _colas = <Map<String, Object?>>[];
  bool cifrado = false;

  bool _hay(int i, String t) {
    if (i < 0 || i + t.length > b.length) return false;
    for (var k = 0; k < t.length; k++) {
      if (b[i + k] != t.codeUnitAt(k)) return false;
    }
    return true;
  }

  int _buscar(String t, int desde) {
    final c = t.codeUnitAt(0);
    for (var i = desde; i <= b.length - t.length; i++) {
      if (b[i] == c && _hay(i, t)) return i;
    }
    return -1;
  }

  static bool _cifra(int c) => c >= 0x30 && c <= 0x39;

  void _indexar() {
    final paquetes = <(int, _Flujo)>[];
    for (var i = 0; i < b.length - 3; i++) {
      final c = b[i];
      // «12 0 obj»: se mira hacia atrás desde «obj».
      if (c == 0x6F && b[i + 1] == 0x62 && b[i + 2] == 0x6A && (i + 3 >= b.length || _Lector.separa(b[i + 3]))) {
        var k = i - 1;
        while (k >= 0 && _Lector.blanco(b[k])) {
          k--;
        }
        final g = k;
        while (k >= 0 && _cifra(b[k])) {
          k--;
        }
        if (k == g || k < 0 || !_Lector.blanco(b[k])) continue;
        while (k >= 0 && _Lector.blanco(b[k])) {
          k--;
        }
        var n = 0, peso = 1;
        final fin = k;
        while (k >= 0 && _cifra(b[k]) && fin - k < 9) {
          n += (b[k] - 0x30) * peso;
          peso *= 10;
          k--;
        }
        if (k == fin) continue;
        _donde[n] = i + 3;
        _dentro.remove(n);
        final o = _en(i + 3);
        if (o is _Flujo) {
          final tipo = o.dic['Type'];
          if (tipo is _Nombre && tipo.valor == 'ObjStm') paquetes.add((n, o));
          if (tipo is _Nombre && tipo.valor == 'XRef') _colas.add(o.dic);
          if (tipo is _Nombre && tipo.valor == 'ObjStm') _abrirPaquete(n, o, i);
          // Lo comprimido no se recorre: puede parecer cualquier cosa.
          final largo = o.dic['Length'];
          if (largo is int && largo > 0 && _acaba(o.inicio + largo)) i = o.inicio + largo;
        }
      } else if (c == 0x74 && _hay(i, 'trailer')) {
        final d = _seguro(() => _Lector(b, i + 7).leer());
        if (d is Map<String, Object?>) _colas.add(d);
      }
    }
    cifrado = _colas.any((d) => d['Encrypt'] != null);
    // Lo que se buscó antes de saber dónde estaba todo.
    _leidos.clear();
  }

  bool _acaba(int i) {
    var k = i;
    while (k < b.length && k < i + 4 && _Lector.blanco(b[k])) {
      k++;
    }
    return _hay(k, 'endstream');
  }

  static Object? _seguro(Object? Function() f) {
    try {
      return f();
    } on FormatException {
      return null;
    } on RangeError {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  Object? _en(int i) => _seguro(() {
    final l = _Lector(b, i);
    final o = l.leer();
    if (o is! Map<String, Object?>) return o;
    l.saltar();
    if (!_hay(l.p, 'stream')) return o;
    var k = l.p + 6;
    if (k < b.length && b[k] == 13) k++;
    if (k < b.length && b[k] == 10) k++;
    return _Flujo(o, k);
  });

  /// Los objetos que van comprimidos, varios juntos.
  void _abrirPaquete(int n, _Flujo f, int lugar) {
    final datos = abrir(f);
    final cuantos = f.dic['N'], primero = f.dic['First'];
    if (datos == null || cuantos is! int || primero is! int) return;
    final l = _Lector(datos);
    for (var i = 0; i < cuantos; i++) {
      final num = l.leer(refs: false), pos = l.leer(refs: false);
      if (num is! int || pos is! int) return;
      _dentro[num] = (lugar, datos, primero + pos);
    }
  }

  Object? objeto(int n) {
    if (_leidos.containsKey(n)) return _leidos[n];
    _leidos[n] = null;
    final o = switch (_dentro[n]) {
      (_, final datos, final pos) => _seguro(() => _Lector(datos, pos).leer()),
      null => switch (_donde[n]) {
        final i? => _en(i),
        null => null,
      },
    };
    return _leidos[n] = o;
  }

  Object? ver(Object? o) {
    var x = o;
    for (var i = 0; x is _Ref && i < 20; i++) {
      x = objeto(x.numero);
    }
    return x is _Ref ? null : x;
  }

  Map<String, Object?>? dic(Object? o) => switch (ver(o)) {
    final Map<String, Object?> m => m,
    final _Flujo f => f.dic,
    _ => null,
  };

  List<Object?> lista(Object? o) => switch (ver(o)) {
    final List<Object?> l => l,
    null => const [],
    final x => [x],
  };

  String? nombre(Object? o) => switch (ver(o)) {
    final _Nombre n => n.valor,
    _ => null,
  };

  /// Los bytes de un flujo ya descomprimidos; nulo si usa algo que no se
  /// entiende (una imagen, por ejemplo).
  Uint8List? abrir(_Flujo f) {
    final l = ver(f.dic['Length']);
    var hasta = l is int ? f.inicio + l : -1;
    if (hasta < f.inicio || hasta > b.length || !_acaba(hasta)) {
      hasta = _buscar('endstream', f.inicio);
      if (hasta < 0) return null;
    }
    Uint8List? datos = Uint8List.sublistView(b, f.inicio, hasta);
    final filtros = lista(f.dic['Filter'] ?? f.dic['F']);
    final ajustes = lista(f.dic['DecodeParms'] ?? f.dic['DP']);
    for (final (i, x) in filtros.indexed) {
      final d = datos;
      if (d == null) return null;
      datos = switch (nombre(x)) {
        'FlateDecode' || 'Fl' => _predecir(_inflar(d), i < ajustes.length ? dic(ajustes[i]) : null),
        'ASCII85Decode' || 'A85' => _ascii85(d),
        'ASCIIHexDecode' || 'AHx' => (_Lector(Uint8List.fromList([0x3C, ...d, 0x3E])).leer() as Uint8List?),
        'LZWDecode' || 'LZW' => _predecir(_lzw(d), i < ajustes.length ? dic(ajustes[i]) : null),
        _ => null,
      };
    }
    return datos;
  }

  static Uint8List? _inflar(Uint8List d) {
    if (d.length < 3) return null;
    // Sin comprobar la suma del final: muchos vienen cortados y se leen igual.
    final conCabecera = d[0] & 0x0F == 8 && (d[0] << 8 | d[1]) % 31 == 0;
    final salida = _seguro(() => Inflate(Uint8List.sublistView(d, conCabecera ? 2 : 0)).getBytes());
    return salida is Uint8List && salida.isNotEmpty ? salida : null;
  }

  Uint8List? _predecir(Uint8List? d, Map<String, Object?>? a) {
    int de(String k, int otro) => switch (ver(a?[k])) {
      final int n => n,
      _ => otro,
    };
    final p = de('Predictor', 1);
    if (d == null || p < 10) return d;
    final paso = math.max(1, de('Colors', 1) * de('BitsPerComponent', 8) ~/ 8);
    final ancho = (de('Colors', 1) * de('BitsPerComponent', 8) * de('Columns', 1) + 7) ~/ 8;
    final filas = d.length ~/ (ancho + 1);
    final s = Uint8List(filas * ancho);
    for (var y = 0; y < filas; y++) {
      final t = d[y * (ancho + 1)];
      for (var x = 0; x < ancho; x++) {
        final v = d[y * (ancho + 1) + 1 + x];
        final izq = x >= paso ? s[y * ancho + x - paso] : 0;
        final arr = y > 0 ? s[(y - 1) * ancho + x] : 0;
        final esq = x >= paso && y > 0 ? s[(y - 1) * ancho + x - paso] : 0;
        s[y * ancho + x] =
            v +
            switch (t) {
              1 => izq,
              2 => arr,
              3 => (izq + arr) ~/ 2,
              4 => _paeth(izq, arr, esq),
              _ => 0,
            };
      }
    }
    return s;
  }

  static int _paeth(int a, int b, int c) {
    final p = a + b - c;
    final pa = (p - a).abs(), pb = (p - b).abs(), pc = (p - c).abs();
    return pa <= pb && pa <= pc
        ? a
        : pb <= pc
        ? b
        : c;
  }

  static Uint8List _ascii85(Uint8List d) {
    final s = BytesBuilder();
    final g = <int>[];
    void soltar() {
      if (g.length < 2) return;
      final n = g.length;
      while (g.length < 5) {
        g.add(84);
      }
      var v = 0;
      for (final x in g) {
        v = v * 85 + x;
      }
      for (var i = 0; i < n - 1; i++) {
        s.addByte((v ~/ const [16777216, 65536, 256, 1][i]) % 256);
      }
      g.clear();
    }

    for (final c in d) {
      if (c == 0x7E) break;
      if (c == 0x7A && g.isEmpty) {
        s.add(const [0, 0, 0, 0]);
      } else if (c >= 0x21 && c <= 0x75) {
        g.add(c - 0x21);
        if (g.length == 5) soltar();
      }
    }
    soltar();
    return s.toBytes();
  }

  static Uint8List _lzw(Uint8List d) {
    final s = BytesBuilder();
    var tabla = <List<int>>[];
    void limpiar() => tabla = [
      for (var i = 0; i < 256; i++) [i],
      const [],
      const [],
    ];
    limpiar();
    var ancho = 9, bits = 0, n = 0;
    List<int>? previo;
    for (final c in d) {
      bits = (bits << 8 | c) & 0xFFFFFF;
      n += 8;
      while (n >= ancho) {
        final k = bits >> (n - ancho) & ((1 << ancho) - 1);
        n -= ancho;
        if (k == 257) return s.toBytes();
        if (k == 256) {
          limpiar();
          ancho = 9;
          previo = null;
          continue;
        }
        final List<int> e;
        if (k < tabla.length) {
          e = tabla[k];
        } else if (previo != null) {
          e = [...previo, previo.first];
        } else {
          return s.toBytes();
        }
        s.add(e);
        if (previo != null && tabla.length < 4096) tabla.add([...previo, e.first]);
        previo = e;
        ancho = tabla.length >= 2047
            ? 12
            : tabla.length >= 1023
            ? 11
            : tabla.length >= 511
            ? 10
            : 9;
      }
    }
    return s.toBytes();
  }

  /// Las páginas en su orden, cada una con los recursos que hereda.
  List<Map<String, Object?>> paginas() {
    final r = <Map<String, Object?>>[];
    final vistos = <int>{};
    void bajar(Object? nodo, Object? recursos, int hondo) {
      if (nodo is _Ref && !vistos.add(nodo.numero) || hondo > 40) return;
      final d = dic(nodo);
      if (d == null) return;
      final suyos = d['Resources'] ?? recursos;
      if (d['Kids'] != null) {
        for (final k in lista(d['Kids'])) {
          bajar(k, suyos, hondo + 1);
        }
      } else if (d['Contents'] != null || nombre(d['Type']) == 'Page') {
        r.add({...d, 'Resources': suyos});
      }
    }

    for (final c in _colas.reversed) {
      final raiz = dic(c['Root']);
      if (raiz?['Pages'] == null) continue;
      bajar(raiz!['Pages'], null, 0);
      if (r.isNotEmpty) return r;
      vistos.clear();
    }
    // Sin índice que valga: todas las que haya, por orden.
    for (final n in {..._donde.keys, ..._dentro.keys}) {
      final d = objeto(n);
      if (d is Map<String, Object?> && nombre(d['Type']) == 'Page') r.add({...d, 'Resources': d['Resources']});
    }
    return r;
  }

  final _fuentes = <Object, _Fuente>{};
  _Fuente fuente(Object? o) => _fuentes[o is _Ref ? o.numero : o ?? 0] ??= _Fuente(this, dic(o) ?? const {});
}

// ---- Fuentes -----------------------------------------------------------------

class _Fuente {
  _Fuente(_Pdf pdf, Map<String, Object?> d) {
    final compuesta = pdf.nombre(d['Subtype']) == 'Type0';
    doble = compuesta;
    if (pdf.ver(d['ToUnicode']) case final _Flujo f) {
      if (pdf.abrir(f) case final datos?) _leerTabla(datos);
    }
    if (compuesta) {
      final hija = pdf.dic(pdf.lista(d['DescendantFonts']).firstOrNull) ?? const {};
      _otro = switch (pdf.ver(hija['DW'])) {
        final num n => n / 1000,
        _ => 1,
      };
      final w = pdf.lista(hija['W']);
      for (var i = 0; i + 1 < w.length;) {
        final a = pdf.ver(w[i]), b = pdf.ver(w[i + 1]);
        if (a is! num) break;
        if (b is List) {
          for (final (k, x) in b.indexed) {
            if (pdf.ver(x) case final num n) _anchos[a.toInt() + k] = n / 1000;
          }
          i += 2;
        } else {
          final n = i + 2 < w.length ? pdf.ver(w[i + 2]) : null;
          if (b is! num || n is! num) break;
          for (var k = a.toInt(); k <= b && k - a < 70000; k++) {
            _anchos[k] = n / 1000;
          }
          i += 3;
        }
      }
      return;
    }
    // Una letra por byte: la tabla de base y los cambios que trae la fuente.
    final e = pdf.ver(d['Encoding']);
    final base = e is _Nombre
        ? e.valor
        : e is Map<String, Object?>
        ? pdf.nombre(e['BaseEncoding'])
        : null;
    _base = base == 'MacRomanEncoding' ? _macRoman : _windows;
    if (e is Map<String, Object?>) {
      var n = 0;
      for (final x in pdf.lista(e['Differences'])) {
        final v = pdf.ver(x);
        if (v is num) {
          n = v.toInt();
        } else if (v is _Nombre) {
          if (_porNombre(v.valor) case final s?) _cambios[n] = s;
          n++;
        }
      }
    }
    // Las de tipo 3 miden en su propia escala.
    final matriz = pdf.lista(d['FontMatrix']);
    final escala = matriz.length == 6 && pdf.ver(matriz[0]) is num ? (pdf.ver(matriz[0])! as num).abs() : 0.001;
    final primero = pdf.ver(d['FirstChar']);
    for (final (i, x) in pdf.lista(d['Widths']).indexed) {
      if (pdf.ver(x) case final num n when primero is num) _anchos[primero.toInt() + i] = n * escala.toDouble();
    }
    _otro = 0.5;
    if (_anchos.isEmpty) _medir(pdf.nombre(d['BaseFont']) ?? '');
  }

  /// Las catorce fuentes de siempre vienen sin anchos.
  void _medir(String nombre) {
    if (nombre.contains('Courier')) {
      _otro = 0.6;
      return;
    }
    final negrita = nombre.contains(RegExp('Bold|Negrita'));
    final tabla = nombre.contains(RegExp('Helvetica|Arial'))
        ? _conocidas[negrita ? 'HB' : 'H']!
        : _conocidas[negrita
              ? 'TB'
              : nombre.contains('Italic')
              ? 'TI'
              : 'T']!;
    for (var c = 32; c < 256; c++) {
      final letra = _cambios[c] ?? _base[c];
      // Con tilde mide lo mismo que sin ella.
      final i = _sinTilde(letra).codeUnitAt(0) - 32;
      _anchos[c] = i >= 0 && i < tabla.length ? tabla[i] / 1000 : _otro;
    }
  }

  late final bool doble;
  final _tabla = <int, String>{};
  final _largos = <int>{};
  final _cambios = <int, String>{};
  final _anchos = <int, double>{};
  double _otro = 0.5;
  String _base = _windows;

  double ancho(int c) => _anchos[c] ?? _otro;

  /// Las letras de una cadena, con el código de cada una.
  Iterable<(int, String)> letras(Uint8List s) sync* {
    final paso = doble || _largos.isNotEmpty && !_largos.contains(1) ? 2 : 1;
    for (var i = 0; i + paso <= s.length; i += paso) {
      final c = paso == 2 ? s[i] << 8 | s[i + 1] : s[i];
      yield (c, _tabla[c] ?? (paso == 2 ? '' : _cambios[c] ?? _base[c]));
    }
  }

  void _leerTabla(Uint8List datos) {
    final l = _Lector(datos);
    final pila = <Object?>[];
    int valor(Object? o) => o is Uint8List ? o.fold(0, (a, b) => a << 8 | b) : 0;
    String texto(Uint8List u) => u.length == 1
        ? String.fromCharCode(u[0])
        : String.fromCharCodes([for (var i = 0; i + 1 < u.length; i += 2) u[i] << 8 | u[i + 1]]);
    for (var vueltas = 0; vueltas < 400000; vueltas++) {
      final o = l.leer(refs: false);
      if (identical(o, _fin)) return;
      if (o is! _Palabra) {
        pila.add(o);
        continue;
      }
      switch (o.valor) {
        case 'endcodespacerange':
          for (final x in pila) {
            if (x is Uint8List) _largos.add(x.length);
          }
        case 'endbfchar':
          for (var i = 0; i + 1 < pila.length; i += 2) {
            if (pila[i + 1] case final Uint8List u) _tabla[valor(pila[i])] = texto(u);
          }
        case 'endbfrange':
          for (var i = 0; i + 2 < pila.length; i += 3) {
            final a = valor(pila[i]), z = math.min(valor(pila[i + 1]), a + 0xFFFF);
            switch (pila[i + 2]) {
              case final Uint8List u when u.isNotEmpty:
                final t = texto(u);
                final raiz = t.substring(0, t.length - 1), ultima = t.codeUnitAt(t.length - 1);
                for (var c = a; c <= z; c++) {
                  _tabla[c] = raiz + String.fromCharCode(ultima + c - a);
                }
              case final List<Object?> v:
                for (var c = a; c <= z && c - a < v.length; c++) {
                  if (v[c - a] case final Uint8List u) _tabla[c] = texto(u);
                }
            }
          }
      }
      pila.clear();
    }
  }
}

/// Ancho de cada letra, del espacio a la tilde, de las fuentes que todo lector
/// conoce: los PDF las usan sin decir cuánto mide cada una.
const _conocidas = {
  'T': [
    250, 333, 408, 500, 500, 833, 778, 180, 333, 333, 500, 564, 250, 333, 250, 278, 500, 500, 500, 500, 500,
    500, 500, 500, 500, 500, 278, 278, 564, 564, 564, 444, 921, 722, 667, 667, 722, 611, 556, 722, 722, 333,
    389, 722, 611, 889, 722, 722, 556, 722, 667, 556, 611, 722, 722, 944, 722, 722, 611, 333, 278, 333, 469,
    500, 333, 444, 500, 444, 500, 444, 333, 500, 500, 278, 278, 500, 278, 778, 500, 500, 500, 500, 333, 389,
    278, 500, 500, 722, 500, 500, 444, 480, 200, 480, 541, //
  ],
  'TB': [
    250, 333, 555, 500, 500, 1000, 833, 278, 333, 333, 500, 570, 250, 333, 250, 278, 500, 500, 500, 500, 500,
    500, 500, 500, 500, 500, 333, 333, 570, 570, 570, 500, 930, 722, 667, 722, 722, 667, 611, 778, 778, 389,
    500, 778, 667, 944, 722, 778, 611, 778, 722, 556, 667, 722, 722, 1000, 722, 722, 667, 333, 278, 333, 581,
    500, 333, 500, 556, 444, 556, 444, 333, 500, 556, 278, 333, 556, 278, 833, 556, 500, 556, 556, 444, 389,
    333, 556, 500, 722, 500, 500, 444, 394, 220, 394, 520, //
  ],
  'TI': [
    250, 333, 420, 500, 500, 833, 778, 214, 333, 333, 500, 675, 250, 333, 250, 278, 500, 500, 500, 500, 500,
    500, 500, 500, 500, 500, 333, 333, 675, 675, 675, 500, 920, 611, 611, 667, 722, 611, 611, 722, 722, 333,
    444, 667, 556, 833, 667, 722, 611, 722, 611, 500, 556, 722, 611, 833, 611, 556, 556, 389, 278, 389, 422,
    500, 333, 500, 500, 444, 500, 444, 278, 500, 500, 278, 278, 444, 278, 722, 500, 500, 500, 500, 389, 389,
    278, 500, 444, 667, 444, 444, 389, 400, 275, 400, 541, //
  ],
  'H': [
    278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278, 333, 278, 278, 556, 556, 556, 556, 556,
    556, 556, 556, 556, 556, 278, 278, 584, 584, 584, 556, 1015, 667, 667, 722, 722, 667, 611, 778, 722, 278,
    500, 667, 556, 833, 722, 778, 667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 278, 278, 278, 469,
    556, 333, 556, 556, 500, 556, 556, 278, 556, 556, 222, 222, 500, 222, 833, 556, 556, 556, 556, 333, 500,
    278, 556, 500, 722, 500, 500, 500, 334, 260, 334, 584, //
  ],
  'HB': [
    278, 333, 474, 556, 556, 889, 722, 238, 333, 333, 389, 584, 278, 333, 278, 278, 556, 556, 556, 556, 556,
    556, 556, 556, 556, 556, 333, 333, 584, 584, 584, 611, 975, 722, 722, 722, 722, 667, 611, 778, 722, 278,
    556, 722, 611, 833, 722, 778, 667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 333, 278, 333, 584,
    556, 333, 556, 611, 556, 611, 556, 333, 611, 611, 278, 278, 556, 278, 889, 611, 611, 611, 611, 389, 556,
    333, 611, 556, 778, 556, 556, 500, 389, 280, 389, 584, //
  ],
};

String _sinTilde(String letra) {
  for (final s in _tildes.values) {
    final i = s.indexOf(letra);
    if (i > 0 && i.isOdd) return s[i - 1];
  }
  return letra;
}

String? _porNombre(String n) {
  if (n.length == 1) return n;
  if (_nombres[n] case final s?) return s;
  // «aacute», «Ntilde»: la letra y su tilde.
  for (final MapEntry(:key, :value) in _tildes.entries) {
    if (n.length == key.length + 1 && n.endsWith(key)) {
      final i = value.indexOf(n[0]);
      if (i >= 0 && i.isEven) return value[i + 1];
    }
  }
  final u = RegExp(r'^(?:uni|u)([0-9A-Fa-f]{4,6})').firstMatch(n);
  if (u != null) return String.fromCharCode(int.parse(u[1]!, radix: 16));
  final punto = n.indexOf('.');
  return punto > 0 ? _porNombre(n.substring(0, punto)) : null;
}

/// Cada letra seguida de la que resulta con esa tilde.
const _tildes = {
  'acute': 'aáeéiíoóuúyýAÁEÉIÍOÓUÚYÝ',
  'grave': 'aàeèiìoòuùAÀEÈIÌOÒUÙ',
  'dieresis': 'aäeëiïoöuüyÿAÄEËIÏOÖUÜ',
  'circumflex': 'aâeêiîoôuûAÂEÊIÎOÔUÛ',
  'tilde': 'nñaãoõNÑAÃOÕ',
  'cedilla': 'cçCÇ',
};

const _nombres = {
  'space': ' ', 'nbspace': ' ', 'exclam': '!', 'quotedbl': '"', 'numbersign': '#', 'dollar': r'$', 'percent': '%', //
  'ampersand': '&', 'quotesingle': "'", 'quoteright': '’', 'quoteleft': '‘', 'parenleft': '(', 'parenright': ')',
  'asterisk': '*', 'plus': '+', 'comma': ',', 'hyphen': '-', 'minus': '-', 'period': '.', 'slash': '/',
  'zero': '0', 'one': '1', 'two': '2', 'three': '3', 'four': '4', 'five': '5', 'six': '6', 'seven': '7', 'eight': '8',
  'nine': '9', 'colon': ':', 'semicolon': ';', 'less': '<', 'equal': '=', 'greater': '>', 'question': '?', 'at': '@',
  'bracketleft': '[', 'backslash': r'\', 'bracketright': ']', 'asciicircum': '^', 'underscore': '_', 'grave': '`',
  'braceleft': '{', 'bar': '|', 'braceright': '}', 'asciitilde': '~', 'exclamdown': '¡', 'questiondown': '¿',
  'section': '§', 'degree': '°', 'ordfeminine': 'ª', 'ordmasculine': 'º', 'guillemotleft': '«', 'guillemotright': '»',
  'quotedblleft': '“', 'quotedblright': '”', 'quotedblbase': '„', 'quotesinglbase': '‚', 'endash': '–', 'emdash': '—',
  'bullet': '•', 'ellipsis': '…', 'acute': '´', 'dieresis': '¨', 'macron': '¯', 'cedilla': '¸', 'periodcentered': '·',
  'fi': 'fi', 'fl': 'fl', 'ff': 'ff', 'ffi': 'ffi', 'ffl': 'ffl', 'Euro': '€', 'sterling': '£', 'cent': '¢',
  'dotlessi': 'i', 'germandbls': 'ß', 'ae': 'æ', 'AE': 'Æ', 'oslash': 'ø', 'Oslash': 'Ø', 'aring': 'å', 'Aring': 'Å',
  'registered': '®', 'copyright': '©', 'trademark': '™', 'onehalf': '½', 'onequarter': '¼', 'threequarters': '¾',
  'twosuperior': '²', 'threesuperior': '³', 'onesuperior': '¹', 'mu': 'µ', 'paragraph': '¶', 'multiply': '×',
};

final _windows = _tablaDe(
  '€ ‚ƒ„…†‡ˆ‰Š‹Œ Ž  ‘’“”•–—˜™š›œ žŸ',
  [for (var c = 0xA0; c < 256; c++) String.fromCharCode(c)].join(),
);
final _macRoman = _tablaDe(
  'ÄÅÇÉÑÖÜáàâäãåçéèêëíìîïñóòôöõúùûü',
  '†°¢£§•¶ß®©™´¨≠ÆØ∞±≤≥¥µ∂∑∏π∫ªºΩæø¿¡¬√ƒ≈∆«»… ÀÃÕŒœ–—“”‘’÷◊ÿŸ⁄€‹›ﬁﬂ‡·‚„‰ÂÊÁËÈÍÎÏÌÓÔ ÒÚÛÙıˆ˜¯˘˙˚¸˝˛ˇ',
);
String _tablaDe(String de80, String deA0) =>
    [for (var c = 0; c < 128; c++) c < 32 || c == 127 ? ' ' : String.fromCharCode(c), de80, deA0].join();

// ---- Páginas -----------------------------------------------------------------

typedef _Matriz = (double, double, double, double, double, double);
const _Matriz _igual = (1, 0, 0, 1, 0, 0);

_Matriz _por(_Matriz m, _Matriz n) => (
  m.$1 * n.$1 + m.$2 * n.$3,
  m.$1 * n.$2 + m.$2 * n.$4,
  m.$3 * n.$1 + m.$4 * n.$3,
  m.$3 * n.$2 + m.$4 * n.$4,
  m.$5 * n.$1 + m.$6 * n.$3 + n.$5,
  m.$5 * n.$2 + m.$6 * n.$4 + n.$6,
);

/// Un trozo de texto y su sitio en la página.
class _Trozo {
  _Trozo(this.x, this.y, this.fin, this.cuerpo, this.texto);
  final double x, y, fin, cuerpo;
  final String texto;
}

class _Pagina {
  _Pagina(this.pdf);
  final _Pdf pdf;
  final trozos = <_Trozo>[];

  List<_Trozo> leer(Map<String, Object?> pagina) {
    final s = BytesBuilder();
    for (final c in pdf.lista(pagina['Contents'])) {
      if (pdf.ver(c) case final _Flujo f) {
        s
          ..add(pdf.abrir(f) ?? Uint8List(0))
          ..addByte(10);
      }
    }
    _correr(s.toBytes(), pdf.dic(pagina['Resources']) ?? const {}, _igual, 0);
    return trozos;
  }

  void _correr(Uint8List datos, Map<String, Object?> recursos, _Matriz inicial, int hondo) {
    final fuentes = pdf.dic(recursos['Font']) ?? const {};
    final objetos = pdf.dic(recursos['XObject']) ?? const {};
    final l = _Lector(datos);
    final a = <Object?>[];
    var ctm = inicial, tm = _igual, linea = _igual;
    _Fuente? fuente;
    var cuerpo = 0.0, entre = 0.0, palabra = 0.0, escala = 1.0, salto = 0.0, alza = 0.0;
    final guardados = <(_Matriz, _Fuente?, double, double, double, double, double, double)>[];
    double n(int i) => i < a.length && a[i] is num ? (a[i]! as num).toDouble() : 0;
    _Matriz m() => (n(0), n(1), n(2), n(3), n(4), n(5));
    void bajar(double x, double y) => tm = linea = _por((1, 0, 0, 1, x, y), linea);

    void escribir(Object? s) {
      final f = fuente;
      if (s is! Uint8List || f == null) return;
      final t = StringBuffer();
      final antes = _por((1, 0, 0, 1, 0, alza), _por(tm, ctm));
      var avance = 0.0;
      for (final (c, letra) in f.letras(s)) {
        t.write(letra);
        avance += (f.ancho(c) * cuerpo + entre + (c == 32 && !f.doble ? palabra : 0)) * escala;
      }
      tm = _por((1, 0, 0, 1, avance, 0), tm);
      final alto = cuerpo.abs() * math.sqrt(antes.$3 * antes.$3 + antes.$4 * antes.$4);
      // Lo que va de lado son sellos y firmas al margen.
      if (t.isEmpty || antes.$2.abs() > antes.$1.abs()) return;
      trozos.add(_Trozo(antes.$5, antes.$6, antes.$5 + avance * antes.$1, alto, t.toString()));
    }

    while (true) {
      final o = l.leer(refs: false);
      if (identical(o, _fin)) return;
      if (o is! _Palabra) {
        a.add(o);
        if (a.length > 5000) a.clear();
        continue;
      }
      switch (o.valor) {
        case 'q':
          guardados.add((ctm, fuente, cuerpo, entre, palabra, escala, salto, alza));
        case 'Q' when guardados.isNotEmpty:
          (ctm, fuente, cuerpo, entre, palabra, escala, salto, alza) = guardados.removeLast();
        case 'cm':
          ctm = _por(m(), ctm);
        case 'BT':
          tm = linea = _igual;
        case 'Tf' when a.length >= 2:
          final f = a[a.length - 2], c = a.last;
          if (f is _Nombre) fuente = pdf.fuente(fuentes[f.valor]);
          if (c is num) cuerpo = c.toDouble();
        case 'Tc':
          entre = n(0);
        case 'Tw':
          palabra = n(0);
        case 'Tz':
          escala = n(0) / 100;
        case 'TL':
          salto = n(0);
        case 'Ts':
          alza = n(0);
        case 'Td':
          bajar(n(0), n(1));
        case 'TD':
          salto = -n(1);
          bajar(n(0), n(1));
        case 'Tm':
          tm = linea = m();
        case 'T*':
          bajar(0, -salto);
        case 'Tj':
          escribir(a.lastOrNull);
        case "'":
          bajar(0, -salto);
          escribir(a.lastOrNull);
        case '"':
          palabra = n(0);
          entre = n(1);
          bajar(0, -salto);
          escribir(a.lastOrNull);
        case 'TJ':
          for (final x in a.lastOrNull is List ? a.last! as List : const <Object?>[]) {
            if (x is num) {
              tm = _por((1, 0, 0, 1, -x / 1000 * cuerpo * escala, 0), tm);
            } else {
              escribir(x);
            }
          }
        case 'Do' when hondo < 6:
          final f = a.lastOrNull is _Nombre ? pdf.ver(objetos[(a.last! as _Nombre).valor]) : null;
          if (f is _Flujo && pdf.nombre(f.dic['Subtype']) == 'Form') {
            final mm = pdf.lista(f.dic['Matrix']).map((x) => pdf.ver(x)).toList();
            final suya = mm.length == 6 && mm.every((x) => x is num)
                ? (
                    (mm[0]! as num).toDouble(),
                    (mm[1]! as num).toDouble(),
                    (mm[2]! as num).toDouble(),
                    (mm[3]! as num).toDouble(),
                    (mm[4]! as num).toDouble(),
                    (mm[5]! as num).toDouble(),
                  )
                : _igual;
            if (pdf.abrir(f) case final d?) {
              _correr(d, pdf.dic(f.dic['Resources']) ?? recursos, _por(suya, ctm), hondo + 1);
            }
          }
        case 'BI':
          // Una imagen metida en el contenido: se salta entera.
          for (var i = l.p; i < datos.length - 2; i++) {
            if (datos[i] == 0x45 &&
                datos[i + 1] == 0x49 &&
                _Lector.blanco(datos[i - 1]) &&
                _Lector.blanco(datos[i + 2])) {
              l.p = i + 2;
              break;
            }
          }
      }
      a.clear();
    }
  }
}

/// Junta los trozos en renglones, de arriba abajo.
String _componer(List<_Trozo> todos) {
  final conTexto = [
    for (final t in todos)
      if (t.texto.trim().isNotEmpty || t.texto.isNotEmpty && t.fin > t.x) t,
  ];
  if (conTexto.isEmpty) return '';
  // El tamaño de letra del cuerpo es el mayor de los que más se usan. Lo mucho
  // más pequeño son sellos de firma, cabeceras o pies, que se mezclarían con
  // los renglones; en un decreto corto pueden tener más letras que el decreto.
  final pesos = <int, int>{};
  var total = 0;
  for (final t in conTexto) {
    final n = t.texto.trim().length;
    total += n;
    pesos.update((t.cuerpo * 2).round(), (v) => v + n, ifAbsent: () => n);
  }
  final comun =
      [
        0,
        for (final MapEntry(:key, :value) in pesos.entries)
          if (value * 7 >= total) key,
      ].reduce(math.max) /
      2;
  // Lo que se escribe seguido, de izquierda a derecha, va junto: así no se
  // desordenan las letras si la fuente no dice bien cuánto mide cada una.
  final tiras = <List<_Trozo>>[];
  for (final t in conTexto) {
    if (t.cuerpo < comun * 0.7) continue;
    final u = tiras.lastOrNull?.last;
    // Un renglón admite el pequeño desnivel de un superíndice.
    if (u != null && (u.y - t.y).abs() < comun * 0.45 && t.x >= u.x) {
      tiras.last.add(t);
    } else {
      tiras.add([t]);
    }
  }
  tiras.sort((a, b) => b.first.y.compareTo(a.first.y));
  final renglones = <List<List<_Trozo>>>[];
  for (final t in tiras) {
    if (renglones.isNotEmpty && (renglones.last.first.first.y - t.first.y).abs() < comun * 0.45) {
      renglones.last.add(t);
    } else {
      renglones.add([t]);
    }
  }
  final s = StringBuffer();
  double? previo;
  for (final r in renglones) {
    r.sort((a, b) => a.first.x.compareTo(b.first.x));
    final linea = StringBuffer();
    _Trozo? ultimo;
    for (final t in r.expand((t) => t)) {
      // La negrita a veces se finge escribiendo dos veces lo mismo.
      if (ultimo != null && ultimo.texto == t.texto && (ultimo.x - t.x).abs() < comun * 0.1) continue;
      if (ultimo != null &&
          t.x - ultimo.fin > comun * 0.16 &&
          !ultimo.texto.endsWith(' ') &&
          !t.texto.startsWith(' ')) {
        linea.write(' ');
      }
      linea.write(t.texto);
      ultimo = t;
    }
    final texto = linea.toString().replaceAll(RegExp(r'[ \t\u00A0]+'), ' ').trim();
    if (texto.isEmpty) continue;
    if (previo != null) s.write(previo - r.first.first.y > comun * 2.2 ? '\n\n' : '\n');
    s.write(texto);
    previo = r.first.first.y;
  }
  return s.toString();
}
