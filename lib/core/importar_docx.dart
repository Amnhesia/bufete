/// Lectura del cuerpo de un Word (.docx) para convertirlo en plantilla o
/// mostrar su texto.
///
/// Conserva lo que entienden las plantillas: alineación de cada párrafo,
/// negrita, subrayado, viñetas y listas numeradas (el número queda escrito).
/// Los datos variables que ya vienen marcados en el Word — `[NOMBRE]`,
/// `«DNI»`, campos de combinación de correspondencia, `XXXXX` — se convierten
/// en `{{datos}}` del formulario.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

import 'membrete_docx.dart' show ErrorMembrete, abrirDocx;
import 'plantillas.dart';

class ErrorImportacion implements Exception {
  const ErrorImportacion(this.mensaje);
  final String mensaje;

  @override
  String toString() => mensaje;
}

class ModeloImportado {
  const ModeloImportado({required this.cuerpo, required this.convertidos, this.avisos = const []});

  /// Texto con el marcado de las plantillas.
  final String cuerpo;

  /// Cuántos datos variables se detectaron y convirtieron en `{{dato}}`.
  final int convertidos;
  final List<String> avisos;

  List<CampoPlantilla> get campos => camposDe(cuerpo);
}

const _w = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';

Iterable<XmlElement> _hijos(XmlElement e, String nombre) => e.childElements
    .where((c) => c.name.local == nombre && c.name.namespaceUri == _w);
XmlElement? _hijo(XmlElement e, String nombre) => _hijos(e, nombre).firstOrNull;
String? _val(XmlElement? e) => e?.getAttribute('val', namespaceUri: _w);

/// Propiedad booleana de Word: `<w:b/>` o `<w:b w:val="true"/>` activan;
/// `w:val="0"`, `false` u `off` desactivan.
bool? _activo(XmlElement? rpr, String nombre) {
  if (rpr == null) return null;
  final e = _hijo(rpr, nombre);
  if (e == null) return null;
  final v = _val(e);
  return v == null || !(v == '0' || v == 'false' || v == 'off');
}

bool? _subrayado(XmlElement? rpr) {
  if (rpr == null) return null;
  final u = _hijo(rpr, 'u');
  if (u == null) return null;
  return _val(u) != 'none';
}

XmlDocument? _parte(Archive zip, String ruta) {
  final f = zip.find(ruta);
  if (f == null) return null;
  return XmlDocument.parse(utf8.decode(f.content, allowMalformed: true));
}

class _Estilo {
  _Estilo(this.base, this.jc, this.negrita, this.subrayado, this.numId, this.ilvl);
  final String? base;
  final String? jc;
  final bool? negrita;
  final bool? subrayado;
  final String? numId;
  final int? ilvl;
}

class _Nivel {
  _Nivel(this.formato, this.texto, this.inicio);
  final String formato;
  final String texto;
  final int inicio;
}

/// Trozo de texto con su formato.
class _Trozo {
  _Trozo(this.texto, this.negrita, this.subrayado);
  String texto;
  final bool negrita;
  final bool subrayado;
}

class _Lector {
  _Lector(this.zip, {required this.marcado}) {
    _leerEstilos();
    _leerNumeracion();
  }

  final Archive zip;

  /// Con marcado de plantilla o texto plano.
  final bool marcado;

  final _estilos = <String, _Estilo>{};
  final _num = <String, String>{}; // numId → abstractNumId
  final _inicios = <String, Map<int, int>>{}; // numId → ilvl → inicio forzado
  final _niveles = <String, Map<int, _Nivel>>{}; // abstractNumId → ilvl → nivel
  final _contadores = <String, Map<int, int>>{};
  final avisos = <String>{};
  var convertidos = 0;

  /// Los XXXX del documento, en orden: se nombran al final, cuando ya se
  /// conocen todos los demás datos (ver [_nombrarSueltos]).
  final sueltos = <(String, String)>[];

  void _leerEstilos() {
    final doc = _parte(zip, 'word/styles.xml');
    if (doc == null) return;
    for (final s in doc.rootElement.findAllElements('style', namespaceUri: _w)) {
      final id = s.getAttribute('styleId', namespaceUri: _w);
      if (id == null) continue;
      final ppr = _hijo(s, 'pPr');
      final rpr = _hijo(s, 'rPr');
      final numPr = ppr == null ? null : _hijo(ppr, 'numPr');
      _estilos[id] = _Estilo(
        _val(_hijo(s, 'basedOn')),
        ppr == null ? null : _val(_hijo(ppr, 'jc')),
        _activo(rpr, 'b'),
        _subrayado(rpr),
        numPr == null ? null : _val(_hijo(numPr, 'numId')),
        numPr == null ? null : int.tryParse(_val(_hijo(numPr, 'ilvl')) ?? ''),
      );
    }
  }

  /// Sube por la cadena de estilos hasta encontrar el valor.
  T? _heredado<T>(String? id, T? Function(_Estilo e) valor) {
    final vistos = <String>{};
    while (id != null && vistos.add(id)) {
      final e = _estilos[id];
      if (e == null) return null;
      final v = valor(e);
      if (v != null) return v;
      id = e.base;
    }
    return null;
  }

  void _leerNumeracion() {
    final doc = _parte(zip, 'word/numbering.xml');
    if (doc == null) return;
    for (final a in doc.rootElement.findElements('abstractNum', namespaceUri: _w)) {
      final id = a.getAttribute('abstractNumId', namespaceUri: _w);
      if (id == null) continue;
      _niveles[id] = {
        for (final l in _hijos(a, 'lvl'))
          int.tryParse(l.getAttribute('ilvl', namespaceUri: _w) ?? '') ?? 0: _Nivel(
            _val(_hijo(l, 'numFmt')) ?? 'decimal',
            _val(_hijo(l, 'lvlText')) ?? '%1.',
            int.tryParse(_val(_hijo(l, 'start')) ?? '') ?? 1,
          ),
      };
    }
    for (final n in doc.rootElement.findElements('num', namespaceUri: _w)) {
      final id = n.getAttribute('numId', namespaceUri: _w);
      final abs = _val(_hijo(n, 'abstractNumId'));
      if (id == null || abs == null) continue;
      _num[id] = abs;
      for (final o in _hijos(n, 'lvlOverride')) {
        final ilvl = int.tryParse(o.getAttribute('ilvl', namespaceUri: _w) ?? '');
        final inicio = int.tryParse(_val(_hijo(o, 'startOverride')) ?? '');
        if (ilvl != null && inicio != null) (_inicios[id] ??= {})[ilvl] = inicio;
      }
    }
  }

  _Nivel? _nivel(String numId, int ilvl) => _niveles[_num[numId]]?[ilvl];

  /// Prefijo de la lista: `null` si no es lista, `- ` para viñetas o el
  /// número ya calculado («1. », «a) »).
  String? _prefijoLista(XmlElement? ppr, String? estilo) {
    final numPr = ppr == null ? null : _hijo(ppr, 'numPr');
    final numId = (numPr == null ? null : _val(_hijo(numPr, 'numId'))) ?? _heredado(estilo, (e) => e.numId);
    if (numId == null || numId == '0') return null;
    final ilvl =
        int.tryParse((numPr == null ? null : _val(_hijo(numPr, 'ilvl'))) ?? '') ?? _heredado(estilo, (e) => e.ilvl) ?? 0;
    final nivel = _nivel(numId, ilvl);
    if (nivel == null || nivel.formato == 'bullet') return '- ';
    if (nivel.formato == 'none') return '';

    final cuenta = _contadores.putIfAbsent(numId, () => {});
    cuenta[ilvl] = (cuenta[ilvl] ?? ((_inicios[numId]?[ilvl] ?? nivel.inicio) - 1)) + 1;
    // Al avanzar un nivel, los inferiores vuelven a empezar.
    cuenta.removeWhere((k, _) => k > ilvl);
    final texto = nivel.texto.replaceAllMapped(RegExp(r'%(\d)'), (m) {
      final l = int.parse(m.group(1)!) - 1;
      final n = _nivel(numId, l);
      return _numero(cuenta[l] ?? n?.inicio ?? 1, n?.formato ?? 'decimal');
    });
    return '$texto ';
  }

  static String _numero(int n, String formato) => switch (formato) {
        'lowerLetter' => _letra(n),
        'upperLetter' => _letra(n).toUpperCase(),
        'lowerRoman' => _romano(n).toLowerCase(),
        'upperRoman' => _romano(n),
        'ordinal' => '$n.°',
        _ => '$n',
      };

  static String _letra(int n) {
    var s = '';
    while (n > 0) {
      n--;
      s = String.fromCharCode(97 + n % 26) + s;
      n ~/= 26;
    }
    return s;
  }

  static String _romano(int n) {
    const valores = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1];
    const letras = ['M', 'CM', 'D', 'CD', 'C', 'XC', 'L', 'XL', 'X', 'IX', 'V', 'IV', 'I'];
    final b = StringBuffer();
    for (var i = 0; i < valores.length; i++) {
      while (n >= valores[i]) {
        b.write(letras[i]);
        n -= valores[i];
      }
    }
    return b.toString();
  }

  /// Todas las líneas del cuerpo.
  List<String> cuerpo() {
    final doc = _parte(zip, 'word/document.xml')!;
    final body = doc.rootElement.findElements('body', namespaceUri: _w).firstOrNull;
    if (body == null) return const [];
    final lineas = <String>[];
    _bloques(body, lineas);
    final sect = _hijo(body, 'sectPr');
    if (marcado && sect != null && (_hijos(sect, 'headerReference').isNotEmpty || _hijos(sect, 'footerReference').isNotEmpty)) {
      avisos.add('La cabecera y el pie de página no forman parte de la plantilla. Si llevan el membrete del '
          'estudio, sube el mismo Word como membrete.');
    }
    return lineas;
  }

  void _bloques(XmlElement contenedor, List<String> lineas) {
    for (final e in contenedor.childElements) {
      if (e.name.namespaceUri != _w) continue;
      switch (e.name.local) {
        case 'p':
          lineas.addAll(_parrafo(e));
        case 'tbl':
          avisos.add('Las tablas se pasaron a texto: cada celda en su propia línea.');
          for (final fila in _hijos(e, 'tr')) {
            for (final celda in _hijos(fila, 'tc')) {
              _bloques(celda, lineas);
            }
          }
        case 'sdt':
          final contenido = _hijo(e, 'sdtContent');
          if (contenido != null) _bloques(contenido, lineas);
        case 'customXml':
          _bloques(e, lineas);
      }
    }
  }

  List<String> _parrafo(XmlElement p) {
    final ppr = _hijo(p, 'pPr');
    final estilo = ppr == null ? null : _val(_hijo(ppr, 'pStyle'));
    final rprParrafo = ppr == null ? null : _hijo(ppr, 'rPr');
    final negritaBase = _heredado(estilo, (e) => e.negrita) ?? false;
    final subrayadoBase = _heredado(estilo, (e) => e.subrayado) ?? false;
    // Las marcas de párrafo eliminadas (control de cambios) no cuentan.
    if (rprParrafo != null && _hijo(rprParrafo, 'del') != null) avisos.add(_avisoCambios);

    final lineas = <List<_Trozo>>[[]];
    var campo = 0; // 0 fuera de campo, 1 instrucciones, 2 resultado
    var instr = StringBuffer();
    var combinacion = false;

    void poner(String texto, XmlElement? rpr) {
      if (texto.isEmpty) return;
      if (_activo(rpr, 'i') == true && marcado) {
        avisos.add('La cursiva no se conserva: las plantillas guardan negrita y subrayado.');
      }
      final rstyle = rpr == null ? null : _val(_hijo(rpr, 'rStyle'));
      final negrita = _activo(rpr, 'b') ?? _heredado(rstyle, (e) => e.negrita) ?? negritaBase;
      final subrayado = _subrayado(rpr) ?? _heredado(rstyle, (e) => e.subrayado) ?? subrayadoBase;
      lineas.last.add(_Trozo(texto, negrita, subrayado));
    }

    void campoCombinacion(String instruccion, XmlElement? rpr) {
      final m = RegExp(r'^\s*MERGEFIELD\s+"?([^"\\]+?)"?\s*(\\|$)', caseSensitive: false).firstMatch(instruccion);
      if (m == null) return;
      combinacion = true;
      final clave = _clave(m.group(1)!);
      if (clave == null) return;
      convertidos++;
      poner(marcado ? '{{$clave${_tipoPorClave(clave)}}}' : '«${m.group(1)!.trim()}»', rpr);
    }

    void recorrer(XmlElement e) {
      for (final c in e.childElements) {
        if (c.name.namespaceUri != _w) continue;
        switch (c.name.local) {
          case 'r':
            final rpr = _hijo(c, 'rPr');
            for (final x in c.childElements) {
              if (x.name.namespaceUri != _w) continue;
              switch (x.name.local) {
                case 'fldChar':
                  switch (x.getAttribute('fldCharType', namespaceUri: _w)) {
                    case 'begin':
                      campo = 1;
                      instr = StringBuffer();
                      combinacion = false;
                    case 'separate':
                      campoCombinacion(instr.toString(), rpr);
                      campo = 2;
                    case 'end':
                      if (campo == 1) campoCombinacion(instr.toString(), rpr);
                      campo = 0;
                  }
                case 'instrText':
                  if (campo == 1) instr.write(x.innerText);
                case 't':
                  // El resultado de un campo de combinación ya se puso como dato.
                  if (campo == 1 || (campo == 2 && combinacion)) break;
                  poner(x.innerText, rpr);
                case 'tab' || 'ptab':
                  if (campo != 1) poner(' ', rpr);
                case 'br' || 'cr':
                  if (x.getAttribute('type', namespaceUri: _w) == 'page') break;
                  lineas.add([]);
                case 'noBreakHyphen':
                  poner('-', rpr);
                case 'drawing' || 'pict' || 'object':
                  if (marcado) avisos.add('Las imágenes del cuerpo del documento no se importan.');
              }
            }
          case 'fldSimple':
            final instruccion = c.getAttribute('instr', namespaceUri: _w) ?? '';
            if (RegExp(r'^\s*MERGEFIELD', caseSensitive: false).hasMatch(instruccion)) {
              campoCombinacion(instruccion, _hijo(_hijo(c, 'r') ?? c, 'rPr'));
            } else {
              recorrer(c);
            }
          case 'ins' || 'moveTo':
            avisos.add(_avisoCambios);
            recorrer(c);
          case 'del' || 'moveFrom':
            avisos.add(_avisoCambios);
          case 'hyperlink' || 'smartTag' || 'customXml' || 'dir' || 'bdo':
            recorrer(c);
          case 'sdt':
            final contenido = _hijo(c, 'sdtContent');
            if (contenido != null) recorrer(contenido);
        }
      }
    }

    recorrer(p);

    final jc = (ppr == null ? null : _val(_hijo(ppr, 'jc'))) ?? _heredado(estilo, (e) => e.jc);
    final lista = _prefijoLista(ppr, estilo);
    return [
      for (final (i, trozos) in lineas.indexed) _linea(trozos, jc, i == 0 ? lista : null),
    ];
  }

  String _linea(List<_Trozo> trozos, String? jc, String? lista) {
    // Word parte el texto en muchos fragmentos con el mismo formato: se unen
    // para que los marcadores (`[NOMBRE]`) no queden cortados.
    final unidos = <_Trozo>[];
    for (final t in trozos) {
      final u = unidos.lastOrNull;
      if (u != null && u.negrita == t.negrita && u.subrayado == t.subrayado) {
        u.texto += t.texto;
      } else {
        unidos.add(_Trozo(t.texto, t.negrita, t.subrayado));
      }
    }
    if (!marcado) return (lista ?? '') + unidos.map((t) => t.texto).join();

    final b = StringBuffer();
    var negrita = false, subrayado = false;
    final textoPrevio = StringBuffer();
    for (final t in unidos) {
      final texto = _convertir(t.texto.replaceAll('**', '*').replaceAll('++', '+'), textoPrevio.toString());
      textoPrevio.write(t.texto);
      // Los espacios de los extremos quedan fuera de las marcas.
      final vacio = texto.trim().isEmpty;
      if (!vacio && t.negrita != negrita) {
        b.write('**');
        negrita = t.negrita;
      }
      if (!vacio && t.subrayado != subrayado) {
        b.write('++');
        subrayado = t.subrayado;
      }
      b.write(texto);
    }
    if (subrayado) b.write('++');
    if (negrita) b.write('**');
    var texto = b.toString().replaceAll(RegExp(r'\s+$'), '');
    if (texto.trim().isEmpty) return '';

    if (lista == '- ') return '- ${texto.trimLeft()}';
    if (lista != null) texto = '$lista${texto.trimLeft()}';
    return switch (jc) {
      'center' => '^^ $texto',
      'right' || 'end' => '>> $texto',
      'both' || 'distribute' || 'justify' || 'lowKashida' || 'mediumKashida' || 'highKashida' => texto,
      // Sin alineación, Word deja el párrafo a la izquierda.
      _ => '<< $texto',
    };
  }

  /// Convierte en `{{dato}}` lo que en el Word ya está marcado como variable.
  String _convertir(String texto, String anterior) {
    String dato(String original, {String? tipo}) {
      final clave = _clave(original);
      if (clave == null) return original;
      convertidos++;
      return '{{$clave${tipo ?? _tipoPorClave(clave)}}}';
    }

    // {{ya marcado}}, aunque tenga espacios o mayúsculas.
    texto = texto.replaceAllMapped(RegExp(r'\{\{\s*([^{}:]+?)\s*(?::\s*(\w+))?\s*\}\}'), (m) {
      final clave = _clave(m.group(1)!);
      if (clave == null) return m.group(0)!;
      final tipo = m.group(2);
      return '{{$clave${tipo == null ? _tipoPorClave(clave) : ':${TipoCampo.desde(tipo).name}'}}}';
    });
    // [NOMBRE DEL CLIENTE], [dni]
    texto = texto.replaceAllMapped(RegExp(r'\[([^\[\]\n]{2,60})\]'), (m) {
      final dentro = m.group(1)!.trim();
      final l = dentro.toLowerCase();
      final referencia = RegExp(r'^(\d+|[ivxlcdm]+|sic|…|\.\.\.)$').hasMatch(l) || !RegExp(r'\p{L}', unicode: true).hasMatch(l);
      return referencia ? m.group(0)! : dato(dentro);
    });
    // «NOMBRE», «nombre_cliente» (combinación de correspondencia escrita a mano).
    // Las comillas normales («así») no se tocan: solo mayúsculas o guiones bajos.
    texto = texto.replaceAllMapped(RegExp(r'«([\p{L}\p{N}_ ]{2,40})»', unicode: true), (m) {
      final d = m.group(1)!;
      final mayusculas = d == d.toUpperCase() && RegExp(r'\p{Lu}.*\p{Lu}', unicode: true).hasMatch(d);
      return mayusculas || (d.contains('_') && !d.contains(' ')) ? dato(d) : m.group(0)!;
    });
    // <<NOMBRE>> y {NOMBRE}
    texto = texto.replaceAllMapped(RegExp(r'<<\s*([\p{L}\p{N}_ ]{2,40}?)\s*>>', unicode: true), (m) => dato(m.group(1)!));
    texto = texto.replaceAllMapped(
        RegExp(r'(?<!\{)\{\s*([\p{Lu}\p{N}_ ]{2,40}?)\s*\}(?!\})', unicode: true), (m) => dato(m.group(1)!));
    // XXXXXXXX: cada uno es un dato distinto. Se mira lo que va delante para
    // adivinar el tipo (S/ XXXX → importe; DNI N° XXXXXXXX → DNI).
    texto = texto.replaceAllMapped(RegExp(r'(?<![\p{L}\p{N}])[Xx]{4,}(?![\p{L}\p{N}])', unicode: true), (m) {
      final antes = (anterior + texto.substring(0, m.start)).toLowerCase();
      final cola = antes.length > 14 ? antes.substring(antes.length - 14) : antes;
      final (base, tipo) = RegExp(r's/\.?\s*$').hasMatch(cola)
          ? ('monto', ':moneda')
          : RegExp(r'dni\s*(n[°º.]?|nro\.?)?\s*$').hasMatch(cola)
              ? ('dni', ':dni')
              : RegExp(r'ruc\s*(n[°º.]?|nro\.?)?\s*$').hasMatch(cola)
                  ? ('ruc', ':ruc')
                  : ('dato', '');
      sueltos.add((base, tipo));
      convertidos++;
      return '{{$_marcaSuelto${sueltos.length - 1}$_marcaSuelto}}';
    });
    return texto;
  }
}

const _marcaSuelto = '\u0001';

/// Pone nombre a los XXXX: «dni» si en el documento hay uno solo y ningún
/// otro dato se llama así; si no, «dni_1», «dni_2»… sin chocar con los demás.
String _nombrarSueltos(String cuerpo, List<(String, String)> sueltos) {
  if (sueltos.isEmpty) return cuerpo;
  final usados = {for (final m in RegExp(r'\{\{([^{}:\u0001]+)').allMatches(cuerpo)) m.group(1)!};
  final porBase = <String, int>{};
  for (final (base, _) in sueltos) {
    porBase[base] = (porBase[base] ?? 0) + 1;
  }
  final nombres = <String>[];
  for (final (base, _) in sueltos) {
    var nombre = base;
    if (porBase[base]! > 1 || usados.contains(base)) {
      var n = 1;
      while (usados.contains('${base}_$n')) {
        n++;
      }
      nombre = '${base}_$n';
    }
    usados.add(nombre);
    nombres.add(nombre);
  }
  return cuerpo.replaceAllMapped(RegExp('$_marcaSuelto(\\d+)$_marcaSuelto'), (m) {
    final i = int.parse(m.group(1)!);
    return '${nombres[i]}${sueltos[i].$2}';
  });
}

const _avisoCambios = 'El Word tenía cambios sin aceptar: se tomó el texto con los cambios aceptados.';

String _sinTildes(String s) {
  const de = 'áéíóúüÁÉÍÓÚÜ';
  const a = 'aeiouuAEIOUU';
  return s.split('').map((c) {
    final i = de.indexOf(c);
    return i < 0 ? c : a[i];
  }).join();
}

/// Nombres que coinciden con un dato automático del expediente.
const _automaticos = {
  'numero_de_expediente': 'expediente.numero',
  'n_de_expediente': 'expediente.numero',
  'n_expediente': 'expediente.numero',
  'nro_expediente': 'expediente.numero',
  'nro_de_expediente': 'expediente.numero',
  'expediente': 'expediente.numero',
  'juzgado': 'expediente.juzgado',
  'organo_jurisdiccional': 'expediente.juzgado',
  'especialista': 'expediente.especialista',
  'especialista_legal': 'expediente.especialista',
  'cliente': 'cliente.nombre',
  'nombre_cliente': 'cliente.nombre',
  'nombre_del_cliente': 'cliente.nombre',
  'domicilio_cliente': 'cliente.domicilio',
  'domicilio_del_cliente': 'cliente.domicilio',
  'parte_contraria': 'expediente.contraparte',
  'contraparte': 'expediente.contraparte',
  'abogado': 'abogado.nombre',
  'nombre_del_abogado': 'abogado.nombre',
  'colegiatura': 'abogado.colegiatura',
  'registro_cal': 'abogado.colegiatura',
  'casilla_electronica': 'abogado.casilla',
  'domicilio_procesal': 'estudio.domicilio_procesal',
};

/// Nombre de dato a partir del texto del marcador: `NOMBRE DEL CLIENTE` →
/// `cliente.nombre` si coincide con un dato automático, o `nombre_del_cliente`.
/// Null si no queda nada utilizable.
String? _clave(String texto) {
  final ya = texto.trim();
  if (camposAutomaticosValidos.contains(ya)) return ya;
  final c = nombreDeDato(ya);
  return c == null ? null : _automaticos[c] ?? c;
}

/// Convierte un texto libre en un nombre de dato válido: «Fecha de la
/// audiencia» → `fecha_de_la_audiencia`. Null si no queda ninguna letra.
String? nombreDeDato(String texto) {
  var c = _sinTildes(texto.trim().toLowerCase());
  c = c.replaceAll(RegExp(r'n[°º]'), 'n').replaceAll(RegExp(r'[^a-zñ0-9]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
  if (c.isEmpty || !RegExp(r'[a-zñ]').hasMatch(c)) return null;
  if (RegExp(r'^[0-9]').hasMatch(c)) c = 'dato_$c';
  if (c.length > 40) c = c.substring(0, 40).replaceAll(RegExp(r'_+$'), '');
  return c;
}

/// Claves con punto que ya son datos automáticos (se conservan tal cual).
const camposAutomaticosValidos = {
  'cliente.nombre', 'cliente.generales', 'cliente.identificacion', 'cliente.documento', 'cliente.domicilio',
  'cliente.ocupacion', 'cliente.estado_civil', 'cliente.representante', 'cliente.email', 'cliente.telefono',
  'expediente.numero', 'expediente.juzgado', 'expediente.especialista', 'expediente.proceso',
  'expediente.pretension', 'expediente.contraparte', 'expediente.referencia', 'expediente.honorarios',
  'abogado.nombre', 'abogado.colegiatura', 'abogado.casilla', 'estudio.nombre', 'estudio.ciudad',
  'estudio.domicilio_procesal',
};

/// Tipo que se deduce del nombre: `vendedor_dni` → `:dni`.
String _tipoPorClave(String clave) {
  if (clave.contains('.')) return '';
  if (clave == 'dni' || clave.endsWith('_dni')) return ':dni';
  if (clave == 'ruc' || clave.endsWith('_ruc')) return ':ruc';
  if (clave.contains('letras')) return ':letras';
  if (RegExp(r'(^|_)fecha(_|$)').hasMatch(clave)) return ':fecha';
  if (RegExp(r'(^|_)(monto|importe|precio|suma|pension|renta|capital|deuda)(_|$)').hasMatch(clave)) return ':moneda';
  return '';
}

Archive _abrir(Uint8List bytes) {
  try {
    return abrirDocx(bytes);
  } on ErrorMembrete catch (e) {
    throw ErrorImportacion(e.mensaje);
  }
}

/// Convierte un Word en el texto de una plantilla.
ModeloImportado importarModelo(Uint8List bytes) {
  final lector = _Lector(_abrir(bytes), marcado: true);
  final lineas = _ordenar(lector.cuerpo());
  if (lineas.isEmpty) throw const ErrorImportacion('El documento no tiene texto que importar.');
  return ModeloImportado(
    cuerpo: _nombrarSueltos(lineas.join('\n'), lector.sueltos),
    convertidos: lector.convertidos,
    avisos: lector.avisos.toList(),
  );
}

/// Texto plano del Word, párrafo por línea (para la vista previa).
String textoDocx(Uint8List bytes) => _ordenar(_Lector(_abrir(bytes), marcado: false).cuerpo()).join('\n');

/// Sin líneas vacías al principio ni al final, y como mucho dos seguidas.
List<String> _ordenar(List<String> lineas) {
  final r = <String>[];
  var vacias = 0;
  for (final l in lineas) {
    if (l.trim().isEmpty) {
      if (r.isEmpty || ++vacias > 2) continue;
      r.add('');
    } else {
      vacias = 0;
      r.add(l);
    }
  }
  while (r.isNotEmpty && r.last.isEmpty) {
    r.removeLast();
  }
  return r;
}
