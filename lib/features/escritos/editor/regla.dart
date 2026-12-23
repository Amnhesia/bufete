import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/membrete_docx.dart';
import '../../../core/tema.dart';

/// Margen que se está moviendo y por dónde va, para dibujar la línea en la hoja.
typedef GuiaMargen = ({Borde borde, double puntos});

/// Regla en centímetros con los márgenes de la hoja, como la de Word: el cero
/// está donde empieza el texto y lo gris es margen. Los tiradores se arrastran;
/// el cambio se aplica al soltar. Con doble clic se escriben medidas exactas.
class Regla extends StatefulWidget {
  const Regla({
    super.key,
    required this.hoja,
    required this.escala,
    required this.limites,
    required this.onCambio,
    required this.guia,
    this.vertical = false,
    this.onExacto,
  });

  static const grosor = 20.0;

  final HojaDocx hoja;

  /// Píxeles por punto.
  final double escala;
  final (double, double) Function(Borde) limites;
  final void Function(Borde borde, double puntos) onCambio;
  final ValueNotifier<GuiaMargen?> guia;
  final bool vertical;
  final VoidCallback? onExacto;

  @override
  State<Regla> createState() => _ReglaState();
}

class _ReglaState extends State<Regla> {
  Borde? _moviendo;
  Borde? _encima;

  /// Sin redondear, para que el tirador siga al ratón.
  double _crudo = 0;
  double _valor = 0;

  Borde get _inicio => widget.vertical ? Borde.superior : Borde.izquierdo;
  Borde get _fin => widget.vertical ? Borde.inferior : Borde.derecho;

  double _de(Borde b) => _moviendo == b ? _valor : widget.hoja.margenes.de(b);

  double _ajustar(Borde b, double puntos) {
    final (minimo, maximo) = widget.limites(b);
    return alMilimetro(puntos).clamp(minimo, maximo);
  }

  void _empezar(Borde b) => setState(() {
    _moviendo = b;
    _valor = _crudo = widget.hoja.margenes.de(b);
    widget.guia.value = (borde: b, puntos: _valor);
  });

  void _mover(double pixeles) {
    final b = _moviendo;
    if (b == null) return;
    // El margen derecho y el inferior crecen hacia dentro.
    _crudo += (b == _inicio ? pixeles : -pixeles) / widget.escala;
    setState(() => _valor = _ajustar(b, _crudo));
    widget.guia.value = (borde: b, puntos: _valor);
  }

  void _soltar({bool aplicar = true}) {
    final b = _moviendo;
    if (b == null) return;
    final cambia = aplicar && (_valor - widget.hoja.margenes.de(b)).abs() > .01;
    setState(() => _moviendo = null);
    widget.guia.value = null;
    if (cambia) widget.onCambio(b, _valor);
  }

  void _paso(Borde b, int milimetros) {
    final antes = widget.hoja.margenes.de(b);
    final ahora = _ajustar(b, antes + milimetros * puntosPorCm / 10);
    if (ahora != antes) widget.onCambio(b, ahora);
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final esquema = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, c) {
        final largo = widget.vertical ? c.maxHeight : c.maxWidth;
        final inicio = _de(_inicio) * widget.escala;
        final fin = largo - _de(_fin) * widget.escala;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onDoubleTap: widget.onExacto,
                child: CustomPaint(
                  painter: _Marcas(
                    vertical: widget.vertical,
                    inicio: inicio,
                    fin: fin,
                    cm: puntosPorCm * widget.escala,
                    pagina: widget.vertical ? widget.hoja.altoUtil * widget.escala : null,
                    fondo: esquema.surface,
                    margen: Color.alphaBlend(t.tenue.withValues(alpha: .22), esquema.surface),
                    trazo: t.tenue,
                  ),
                ),
              ),
            ),
            _tirador(_inicio, inicio, t, esquema),
            _tirador(_fin, fin, t, esquema),
          ],
        );
      },
    );
  }

  Widget _tirador(Borde b, double donde, Tonos t, ColorScheme esquema) {
    const zona = 16.0;
    final activo = _moviendo == b;
    final barra = Container(
      width: widget.vertical ? Regla.grosor - 2 : 5,
      height: widget.vertical ? 5 : Regla.grosor - 2,
      decoration: BoxDecoration(
        color: activo || _encima == b ? esquema.primary : t.tenue,
        borderRadius: BorderRadius.circular(2.5),
        border: Border.all(color: esquema.surface),
      ),
    );
    final nombre = 'Margen ${b.etiqueta.toLowerCase()}';
    void arrastre(DragUpdateDetails d) => _mover(d.primaryDelta ?? 0);
    void fin(DragEndDetails _) => _soltar();

    final control = Semantics(
      label: nombre,
      value: enCm(_de(b)),
      increasedValue: enCm(_ajustar(b, _de(b) + puntosPorCm / 10)),
      decreasedValue: enCm(_ajustar(b, _de(b) - puntosPorCm / 10)),
      onIncrease: () => _paso(b, 1),
      onDecrease: () => _paso(b, -1),
      child: MouseRegion(
        cursor: widget.vertical ? SystemMouseCursors.resizeUpDown : SystemMouseCursors.resizeLeftRight,
        onEnter: (_) => setState(() => _encima = b),
        onExit: (_) => setState(() => _encima = null),
        child: Tooltip(
          // Nunca vacío: el aviso cambiaría de forma y se cortaría el arrastre.
          message: '$nombre: ${enCm(_de(b))}. Arrastra para cambiarlo.',
          waitDuration: const Duration(milliseconds: 500),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onDoubleTap: widget.onExacto,
            onHorizontalDragStart: widget.vertical ? null : (_) => _empezar(b),
            onHorizontalDragUpdate: widget.vertical ? null : arrastre,
            onHorizontalDragEnd: widget.vertical ? null : fin,
            onHorizontalDragCancel: widget.vertical ? null : () => _soltar(aplicar: false),
            onVerticalDragStart: widget.vertical ? (_) => _empezar(b) : null,
            onVerticalDragUpdate: widget.vertical ? arrastre : null,
            onVerticalDragEnd: widget.vertical ? fin : null,
            onVerticalDragCancel: widget.vertical ? () => _soltar(aplicar: false) : null,
            child: Center(child: barra),
          ),
        ),
      ),
    );

    final etiqueta = IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: const Color(0xFF1E2530), borderRadius: BorderRadius.circular(4)),
        child: Text(
          enCm(_de(b)),
          softWrap: false,
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
    );

    return widget.vertical
        ? Positioned(
            key: ValueKey(b),
            top: donde - zona / 2,
            left: 0,
            right: 0,
            height: zona,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(child: control),
                if (activo) Positioned(left: Regla.grosor + 6, top: -5, child: etiqueta),
              ],
            ),
          )
        : Positioned(
            key: ValueKey(b),
            left: donde - zona / 2,
            top: 0,
            bottom: 0,
            width: zona,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(child: control),
                if (activo) Positioned(left: zona + 2, top: Regla.grosor + 6, child: etiqueta),
              ],
            ),
          );
  }
}

class _Marcas extends CustomPainter {
  _Marcas({
    required this.vertical,
    required this.inicio,
    required this.fin,
    required this.cm,
    required this.fondo,
    required this.margen,
    required this.trazo,
    this.pagina,
  });

  final bool vertical;

  /// Entre qué píxeles va el texto.
  final double inicio;
  final double fin;
  final double cm;

  /// Alto útil de una página: en la vertical se vuelve a contar en cada una.
  final double? pagina;
  final Color fondo;
  final Color margen;
  final Color trazo;

  @override
  void paint(Canvas canvas, Size size) {
    final largo = vertical ? size.height : size.width;
    final ancho = vertical ? size.width : size.height;
    Offset en(double a, double b) => vertical ? Offset(b, a) : Offset(a, b);

    canvas
      ..drawRect(Offset.zero & size, Paint()..color = margen)
      ..drawRect(Rect.fromPoints(en(inicio, 0), en(fin, ancho)), Paint()..color = fondo);

    final linea = Paint()
      ..color = trazo.withValues(alpha: .7)
      ..strokeWidth = 1;
    // Con la hoja pequeña no caben todos los números.
    final cada = cm >= 17 ? 1 : (cm >= 9 ? 2 : 5);

    void contar(double cero, double hasta, int sentido) {
      for (var medio = 0; ; medio++) {
        final x = cero + sentido * medio * cm / 2;
        if (sentido > 0 ? x > hasta : x < hasta) break;
        final n = medio ~/ 2;
        if (medio.isEven && n % cada == 0) {
          if (n == 0) continue;
          final texto = TextPainter(
            text: TextSpan(
              text: '$n',
              style: TextStyle(fontFamily: 'PublicSans', fontSize: 9.5, height: 1, color: trazo),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          final centro = en(x, ancho / 2);
          texto
            ..paint(canvas, centro - Offset(texto.width / 2, texto.height / 2))
            ..dispose();
        } else if (medio.isEven || cm >= 12) {
          final alto = medio.isEven ? 6.0 : 4.0;
          canvas.drawLine(en(x, (ancho - alto) / 2), en(x, (ancho + alto) / 2), linea);
        }
      }
    }

    contar(inicio, 0, -1);
    final paso = pagina;
    if (paso == null || paso <= 0) {
      contar(inicio, largo, 1);
    } else {
      for (var cero = inicio; cero < fin - 1; cero += paso) {
        final ultima = cero + paso >= fin - 1;
        if (cero > inicio) canvas.drawLine(en(cero, 0), en(cero, ancho), linea);
        contar(cero, ultima ? largo : math.min(cero + paso, fin) - cm / 4, 1);
      }
    }
  }

  @override
  bool shouldRepaint(_Marcas o) =>
      o.inicio != inicio ||
      o.fin != fin ||
      o.cm != cm ||
      o.pagina != pagina ||
      o.fondo != fondo ||
      o.margen != margen ||
      o.trazo != trazo;
}
