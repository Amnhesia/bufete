/// Representación intermedia de un escrito: párrafos con formato.
///
/// Sale del texto de una plantilla (con un marcado mínimo) o del editor, y la
/// consumen la vista previa, el editor, el PDF y el Word.
library;

enum Alineacion {
  izquierda('left'),
  centro('center'),
  derecha('right'),
  justificado('justify');

  const Alineacion(this.valor);
  final String valor;

  static Alineacion desde(Object? v) =>
      values.firstWhere((a) => a.valor == v, orElse: () => Alineacion.izquierda);
}

class Estilo {
  const Estilo({
    this.negrita = false,
    this.cursiva = false,
    this.subrayado = false,
    this.tachado = false,
    this.fuente,
    this.tamano,
    this.color,
    this.fondo,
    this.posicion,
  });

  final bool negrita;
  final bool cursiva;
  final bool subrayado;
  final bool tachado;
  final String? fuente;

  /// En puntos tipográficos.
  final double? tamano;

  /// `#RRGGBB`.
  final String? color;
  final String? fondo;

  /// `sub` o `super`; null, en la línea.
  final String? posicion;

  Estilo copyWith({bool? negrita, bool? subrayado}) => Estilo(
        negrita: negrita ?? this.negrita,
        cursiva: cursiva,
        subrayado: subrayado ?? this.subrayado,
        tachado: tachado,
        fuente: fuente,
        tamano: tamano,
        color: color,
        fondo: fondo,
        posicion: posicion,
      );

  Map<String, dynamic> aDelta() => {
        if (negrita) 'bold': true,
        if (cursiva) 'italic': true,
        if (subrayado) 'underline': true,
        if (tachado) 'strike': true,
        'font': ?fuente,
        if (tamano != null) 'size': _num(tamano!),
        'color': ?color,
        'background': ?fondo,
        'script': ?posicion,
      };

  factory Estilo.deDelta(Map<String, dynamic> a) => Estilo(
        negrita: a['bold'] == true,
        cursiva: a['italic'] == true,
        subrayado: a['underline'] == true,
        tachado: a['strike'] == true,
        fuente: a['font'] as String?,
        tamano: a['size'] == null ? null : double.tryParse('${a['size']}'),
        color: a['color'] as String?,
        fondo: a['background'] as String?,
        posicion: a['script'] as String?,
      );
}

String _num(double v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

/// Lo que ocupa un nivel de sangría o un tabulador, en puntos (1,27 cm).
const pasoSangria = 36.0;

/// Sitio que ocupa la viñeta o el número de una lista, en puntos.
const anchoVineta = 18.0;

/// Sangrías puestas con la regla. No son atributos de Quill: van en el salto
/// de línea, como los demás de párrafo, y en puntos.
const claveIzquierda = 'sangria-izquierda';
const claveDerecha = 'sangria-derecha';
const clavePrimera = 'sangria-primera';

/// Redondea a centésimas para no guardar ni comparar ruido de coma flotante.
num medidaDelta(double v) {
  final r = (v * 100).round() / 100;
  return r == r.roundToDouble() ? r.toInt() : r;
}

class Tramo {
  const Tramo(this.texto, {this.estilo = const Estilo(), this.pendiente});

  final String texto;
  final Estilo estilo;

  /// Clave del dato sin rellenar, si el tramo es un `[marcador]`.
  final String? pendiente;
}

class Parrafo {
  const Parrafo(
    this.tramos, {
    this.alineacion = Alineacion.justificado,
    this.lista,
    this.sangria = 0,
    this.interlineado,
    this.izquierda = 0,
    this.derecha = 0,
    this.primera = 0,
  });

  final List<Tramo> tramos;
  final Alineacion alineacion;

  /// `bullet` u `ordered`.
  final String? lista;
  final int sangria;
  final double? interlineado;

  /// Sangrías en puntos. La izquierda se suma a los niveles de [sangria]; la
  /// de primera línea se escribe en el editor como un tabulador al principio.
  final double izquierda;
  final double derecha;
  final double primera;

  /// Dónde empieza el texto, sin contar la primera línea ni la viñeta.
  double get inicio {
    final v = sangria * pasoSangria + izquierda;
    return v < 0 ? 0 : v;
  }

  String get texto => tramos.map((t) => t.texto).join();
  bool get vacio => texto.trim().isEmpty;
}

/// Número de un punto de lista según su nivel: 1., a., i.
String numeroLista(int n, int nivel) {
  switch (nivel % 3) {
    case 1:
      var s = '';
      for (var v = n; v > 0; v = (v - 1) ~/ 26) {
        s = String.fromCharCode(97 + (v - 1) % 26) + s;
      }
      return s;
    case 2:
      const romanos = [
        (1000, 'm'), (900, 'cm'), (500, 'd'), (400, 'cd'), (100, 'c'), (90, 'xc'), //
        (50, 'l'), (40, 'xl'), (10, 'x'), (9, 'ix'), (5, 'v'), (4, 'iv'), (1, 'i'),
      ];
      var s = '';
      var v = n;
      for (final (valor, letras) in romanos) {
        for (; v >= valor; v -= valor) {
          s += letras;
        }
      }
      return s;
  }
  return '$n';
}

String textoPlano(List<Parrafo> parrafos) => parrafos.map((p) => p.texto).join('\n');

final _inline = RegExp(r'\*\*|\+\+|\[([\p{L}\p{N}_.]+)\]', unicode: true);

/// Interpreta el marcado de las plantillas:
///
/// - Línea que empieza por `>>` → alineada a la derecha (sumilla, lugar y fecha).
/// - `^^` → centrada (títulos, firma). `<<` → a la izquierda.
/// - `- ` → viñeta.
/// - `**texto**` → negrita; `++texto++` → subrayado.
/// - `[clave]` → dato pendiente.
///
/// El resto de párrafos sale justificado.
List<Parrafo> desdeMarcado(String texto) {
  final parrafos = <Parrafo>[];
  for (var linea in texto.split('\n')) {
    var alineacion = Alineacion.justificado;
    String? lista;
    if (linea.startsWith('>>')) {
      alineacion = Alineacion.derecha;
      linea = linea.substring(2).trimLeft();
    } else if (linea.startsWith('^^')) {
      alineacion = Alineacion.centro;
      linea = linea.substring(2).trimLeft();
    } else if (linea.startsWith('<<')) {
      alineacion = Alineacion.izquierda;
      linea = linea.substring(2).trimLeft();
    } else if (linea.startsWith('- ')) {
      lista = 'bullet';
      linea = linea.substring(2);
    }
    parrafos.add(Parrafo(_tramos(linea), alineacion: alineacion, lista: lista));
  }
  return parrafos;
}

List<Tramo> _tramos(String linea) {
  final tramos = <Tramo>[];
  var estilo = const Estilo();
  var desde = 0;
  for (final m in _inline.allMatches(linea)) {
    if (m.start > desde) tramos.add(Tramo(linea.substring(desde, m.start), estilo: estilo));
    switch (m.group(0)) {
      case '**':
        estilo = estilo.copyWith(negrita: !estilo.negrita);
      case '++':
        estilo = estilo.copyWith(subrayado: !estilo.subrayado);
      default:
        tramos.add(Tramo(m.group(0)!, estilo: estilo, pendiente: m.group(1)));
    }
    desde = m.end;
  }
  if (desde < linea.length) tramos.add(Tramo(linea.substring(desde), estilo: estilo));
  return tramos;
}

/// Color con que se resaltan los datos pendientes en el editor.
const fondoPendiente = '#fde4b8';

/// Operaciones Delta (formato de Quill).
List<Map<String, dynamic>> aDelta(List<Parrafo> parrafos) {
  final ops = <Map<String, dynamic>>[];
  for (final p in parrafos) {
    final primera = p.lista == null && p.primera > 0;
    if (primera) ops.add({'insert': '\t'});
    for (final t in p.tramos) {
      if (t.texto.isEmpty) continue;
      final a = t.estilo.aDelta();
      if (t.pendiente != null) a['background'] = fondoPendiente;
      ops.add({'insert': t.texto, if (a.isNotEmpty) 'attributes': a});
    }
    final medidas = {
      if (p.sangria > 0) 'indent': p.sangria,
      'line-height': ?p.interlineado,
      if (p.izquierda != 0) claveIzquierda: medidaDelta(p.izquierda),
      if (p.derecha != 0) claveDerecha: medidaDelta(p.derecha),
      if (primera) clavePrimera: medidaDelta(p.primera),
    };
    final bloque = {
      // Con otras medidas la alineación va siempre: sin ella el editor no deja
      // el espacio de después del párrafo.
      if (p.alineacion != Alineacion.izquierda || (medidas.isNotEmpty && p.lista == null))
        'align': p.alineacion.valor,
      'list': ?p.lista,
      ...medidas,
    };
    ops.add({'insert': '\n', if (bloque.isNotEmpty) 'attributes': bloque});
  }
  if (ops.isEmpty) ops.add({'insert': '\n'});
  return ops;
}

final _saltos = RegExp(r'^\n+$');

double? _medida(Object? v) => v is num ? v.toDouble() : null;

/// De Delta a párrafos. Los atributos de bloque van en el salto de línea.
List<Parrafo> desdeDelta(List<dynamic> ops) {
  final parrafos = <Parrafo>[];
  var actual = <Tramo>[];
  for (final op in ops.cast<Map<String, dynamic>>()) {
    final insert = op['insert'];
    if (insert is! String) continue;
    final attrs = (op['attributes'] as Map?)?.cast<String, dynamic>() ?? const {};
    final partes = insert.split('\n');
    for (var i = 0; i < partes.length; i++) {
      if (partes[i].isNotEmpty) {
        final pendiente = attrs['background'] == fondoPendiente
            ? RegExp(r'^\[(.+)\]$').firstMatch(partes[i])?.group(1)
            : null;
        actual.add(Tramo(partes[i], estilo: Estilo.deDelta(attrs), pendiente: pendiente));
      }
      if (i < partes.length - 1) {
        // Los atributos de bloque van en saltos sueltos; varios seguidos con
        // los mismos llegan juntos.
        final bloque = _saltos.hasMatch(insert) ? attrs : const <String, dynamic>{};
        final lista = bloque['list'] as String?;
        // Un tabulador al principio es la sangría de primera línea.
        var primera = 0.0;
        if (lista == null && actual.isNotEmpty && actual.first.texto.startsWith('\t')) {
          final t = actual.first;
          primera = _medida(bloque[clavePrimera]) ?? pasoSangria;
          actual = [
            if (t.texto.length > 1) Tramo(t.texto.substring(1), estilo: t.estilo, pendiente: t.pendiente),
            ...actual.skip(1),
          ];
        }
        parrafos.add(Parrafo(
          actual,
          alineacion: Alineacion.desde(bloque['align']),
          lista: lista,
          sangria: (bloque['indent'] as num?)?.toInt() ?? 0,
          interlineado: (bloque['line-height'] as num?)?.toDouble(),
          izquierda: _medida(bloque[claveIzquierda]) ?? 0,
          derecha: _medida(bloque[claveDerecha]) ?? 0,
          primera: primera,
        ));
        actual = [];
      }
    }
  }
  if (actual.isNotEmpty) parrafos.add(Parrafo(actual, alineacion: Alineacion.izquierda));
  return parrafos;
}
