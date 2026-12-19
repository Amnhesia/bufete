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

  Estilo copyWith({bool? negrita, bool? subrayado}) => Estilo(
        negrita: negrita ?? this.negrita,
        cursiva: cursiva,
        subrayado: subrayado ?? this.subrayado,
        tachado: tachado,
        fuente: fuente,
        tamano: tamano,
        color: color,
        fondo: fondo,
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
      );
}

String _num(double v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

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
  });

  final List<Tramo> tramos;
  final Alineacion alineacion;

  /// `bullet` u `ordered`.
  final String? lista;
  final int sangria;
  final double? interlineado;

  String get texto => tramos.map((t) => t.texto).join();
  bool get vacio => texto.trim().isEmpty;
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
    for (final t in p.tramos) {
      if (t.texto.isEmpty) continue;
      final a = t.estilo.aDelta();
      if (t.pendiente != null) a['background'] = fondoPendiente;
      ops.add({'insert': t.texto, if (a.isNotEmpty) 'attributes': a});
    }
    final bloque = {
      if (p.alineacion != Alineacion.izquierda) 'align': p.alineacion.valor,
      'list': ?p.lista,
      if (p.sangria > 0) 'indent': p.sangria,
      'line-height': ?p.interlineado,
    };
    ops.add({'insert': '\n', if (bloque.isNotEmpty) 'attributes': bloque});
  }
  if (ops.isEmpty) ops.add({'insert': '\n'});
  return ops;
}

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
        // Solo un insert de "\n" suelto lleva atributos de bloque.
        final bloque = insert == '\n' ? attrs : const <String, dynamic>{};
        parrafos.add(Parrafo(
          actual,
          alineacion: Alineacion.desde(bloque['align']),
          lista: bloque['list'] as String?,
          sangria: (bloque['indent'] as num?)?.toInt() ?? 0,
          interlineado: (bloque['line-height'] as num?)?.toDouble(),
        ));
        actual = [];
      }
    }
  }
  if (actual.isNotEmpty) parrafos.add(Parrafo(actual, alineacion: Alineacion.izquierda));
  return parrafos;
}
