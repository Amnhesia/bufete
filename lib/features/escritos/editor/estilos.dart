import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart';

import '../../../core/documento.dart';
import 'medidas.dart';

export 'medidas.dart';

/// Estilos del editor a una escala dada (píxeles por punto).
DefaultStyles estilosDocumento({
  required String fuente,
  required double tamano,
  required double interlineado,
  required double escala,
}) {
  final base = TextStyle(
    fontFamily: familia(fuente),
    fontSize: tamano * escala,
    height: alturaLinea(interlineado),
    color: const Color(0xFF111111),
    decoration: TextDecoration.none,
  );
  final despues = VerticalSpacing(0, 6 * escala);
  // Cada párrafo deja su espacio también dentro de un bloque con el mismo
  // formato, como en el Word y en el PDF.
  DefaultTextBlockStyle bloque(double factor) => DefaultTextBlockStyle(
      base.copyWith(height: alturaLinea(factor)), HorizontalSpacing.zero, despues, despues, null);
  return DefaultStyles(
    paragraph: bloque(interlineado),
    lineHeightNormal: bloque(1),
    lineHeightTight: bloque(1.15),
    lineHeightOneAndHalf: bloque(1.5),
    lineHeightDouble: bloque(2),
    lists: DefaultListBlockStyle(
      base, HorizontalSpacing.zero, despues, despues, null, null,
      indentWidthBuilder: (b, _, _, _) => sangriasBloque(b.style, escala),
    ),
    indent: bloque(interlineado),
    align: bloque(interlineado),
    leading: DefaultTextBlockStyle(base, HorizontalSpacing.zero, VerticalSpacing.zero, VerticalSpacing.zero, null),
    bold: const TextStyle(fontWeight: FontWeight.w700),
    italic: const TextStyle(fontStyle: FontStyle.italic),
    underline: const TextStyle(decoration: TextDecoration.underline),
    strikeThrough: const TextStyle(decoration: TextDecoration.lineThrough),
    color: const Color(0xFF111111),
    placeHolder: DefaultTextBlockStyle(
        base.copyWith(color: const Color(0xFF9AA0A8)), HorizontalSpacing.zero, VerticalSpacing.zero, VerticalSpacing.zero, null),
  );
}

/// Las fuentes de Word se dibujan con las dos familias incluidas y los
/// tamaños, que se guardan en puntos, se pasan a píxeles.
TextStyle estiloDeAtributo(Attribute<dynamic> a, double escala) {
  switch (a.key) {
    case 'font':
      return a.value == null ? const TextStyle() : TextStyle(fontFamily: familia('${a.value}'));
    case 'size':
      final pt = double.tryParse('${a.value}');
      return pt == null ? const TextStyle() : TextStyle(fontSize: pt * escala);
  }
  return const TextStyle();
}

double _medida(Style s, String clave) => (s.attributes[clave]?.value as num?)?.toDouble() ?? 0;

/// Sangrías de un bloque de párrafos en píxeles.
HorizontalSpacing sangriasBloque(Style s, double escala) {
  final nivel = (s.attributes[Attribute.indent.key]?.value as num?)?.toInt() ?? 0;
  final p = Parrafo(const [], sangria: nivel, izquierda: _medida(s, claveIzquierda));
  final vineta = s.containsKey(Attribute.list.key) ? anchoVineta : 0;
  return HorizontalSpacing((p.inicio + vineta) * escala, _medida(s, claveDerecha) * escala);
}

/// Viñeta o número de una lista, en el mismo sitio que en el PDF y el Word.
Widget? vinetaLista(Node linea, LeadingConfig c, double escala) {
  if (linea is! Line) return null;
  final texto = switch (c.attribute.value) {
    'ordered' => '${c.getIndexNumberByIndent}.',
    'bullet' => '•',
    _ => null,
  };
  if (texto == null) return null;
  return Padding(
    padding: EdgeInsets.only(left: sangriasBloque(linea.style, escala).left - anchoVineta * escala),
    child: Text(
      texto,
      // El texto de la hoja no hereda el reparto de la aplicación: sin esto el
      // número queda más alto que su línea.
      style: (c.style ?? const TextStyle()).copyWith(leadingDistribution: TextLeadingDistribution.proportional),
      softWrap: false,
      overflow: TextOverflow.visible,
    ),
  );
}

/// Dibuja los tabuladores. El del principio del párrafo es la sangría de
/// primera línea y mide lo que diga la regla; los demás, un paso fijo.
InlineSpan textoConTabuladores(
  Node nodo,
  int desde,
  String texto,
  TextStyle? estilo,
  GestureRecognizer? gesto,
  double escala,
) {
  TextSpan suelto(String t) => TextSpan(
        text: t,
        style: estilo,
        recognizer: gesto,
        mouseCursor: gesto == null ? null : SystemMouseCursors.click,
      );
  // Al partir un nodo mientras se compone, el hueco ya viene como objeto.
  if (!texto.contains(_tabulador)) return suelto(texto);

  final linea = nodo.parent;
  final alPrincipio = desde == 0 && nodo.isFirst && linea is Line && !linea.style.containsKey(Attribute.list.key);
  final primera = alPrincipio ? _medida(linea.style, clavePrimera) : 0.0;
  final alto = (estilo?.fontSize ?? 12 * escala) * .5;
  final hijos = <InlineSpan>[];
  var i = 0;
  for (final m in _tabulador.allMatches(texto)) {
    if (m.start > i) hijos.add(suelto(texto.substring(i, m.start)));
    final ancho = m.start == 0 && primera > 0 ? primera : pasoSangria;
    hijos.add(WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: SizedBox(width: ancho * escala, height: alto),
    ));
    i = m.end;
  }
  if (i < texto.length) hijos.add(suelto(texto.substring(i)));
  return TextSpan(style: estilo, children: hijos);
}

final _tabulador = RegExp('[\t\uFFFC]');
