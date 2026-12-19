import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart';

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
  DefaultTextBlockStyle bloque(double factor) => DefaultTextBlockStyle(
      base.copyWith(height: alturaLinea(factor)), HorizontalSpacing.zero, despues, VerticalSpacing.zero, null);
  return DefaultStyles(
    paragraph: DefaultTextBlockStyle(base, HorizontalSpacing.zero, despues, VerticalSpacing.zero, null),
    lineHeightNormal: bloque(1),
    lineHeightTight: bloque(1.15),
    lineHeightOneAndHalf: bloque(1.5),
    lineHeightDouble: bloque(2),
    lists: DefaultListBlockStyle(base, HorizontalSpacing.zero, despues, VerticalSpacing.zero, null, null),
    indent: DefaultTextBlockStyle(base, HorizontalSpacing.zero, despues, VerticalSpacing.zero, null),
    align: DefaultTextBlockStyle(base, HorizontalSpacing.zero, despues, VerticalSpacing.zero, null),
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
