// Medidas y colores comunes a la hoja, el editor y las miniaturas. Sin
// dependencias del editor, para que las miniaturas no lo arrastren a la carga
// inicial de la aplicación.
import 'package:flutter/widgets.dart';

import '../../../core/membrete_docx.dart';
import '../../../data/modelos.dart';

/// Píxeles por punto a zoom 100 % (96 ppp, como Word).
const pxPorPt = 96 / 72;

String familia(String? fuente) => fuenteConSerifa(fuente) ? 'SourceSerif' : 'PublicSans';

/// Altura de línea en Flutter equivalente al interlineado de Word: el
/// «sencillo» de Word ya deja algo más de un cuerpo de letra.
double alturaLinea(double factor) => 1.15 * factor;

Color colorHex(String? hex, [Color defecto = const Color(0xFF000000)]) {
  final h = hex?.replaceFirst('#', '');
  if (h == null || h.length != 6) return defecto;
  return Color(int.parse('FF$h', radix: 16));
}

String hexDe(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

/// Tamaño de la hoja en píxeles.
Size tamanoHoja(HojaDocx h, double escala) => Size(h.ancho * escala, h.alto * escala);
