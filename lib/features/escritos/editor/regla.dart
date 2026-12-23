import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/documento.dart';
import '../../../core/membrete_docx.dart';
import '../../../core/tema.dart';
import 'controlador.dart';

/// Margen que se está moviendo y por dónde va, para dibujar la línea en la hoja.
typedef GuiaMargen = ({Borde borde, double puntos});

/// Lo que se puede arrastrar en la regla. Los márgenes son de todo el escrito;
/// las sangrías, solo de los párrafos seleccionados.
enum Tirador {
  margenInicio,
  margenFin,
  izquierda,
  derecha,
  primera;

  bool get esMargen => this == margenInicio || this == margenFin;

  /// Crece hacia dentro de la hoja desde el borde derecho o el inferior.
  bool get alReves => this == margenFin || this == derecha;
}

/// Regla en centímetros con los márgenes de la hoja, como la de Word: el cero
/// está donde empieza el texto y lo gris es margen. Los tiradores se arrastran;
/// el cambio se aplica al soltar. Con doble clic se escriben medidas exactas.
///
/// Con [parrafo] aparecen los triángulos de sangría, que solo mueven lo
/// seleccionado. Mientras haya texto seleccionado se quitan los tiradores de
/// los márgenes laterales, para que arrastrar no cambie el resto del escrito.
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
    this.parrafo,
    this.onSangria,
    this.onSangriasExactas,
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

  /// Sangrías de lo seleccionado; null mientras no se haya entrado en la hoja.
  final MedidasParrafo? parrafo;
  final void Function(Tirador cual, double puntos)? onSangria;
  final VoidCallback? onSangriasExactas;

  @override
  State<Regla> createState() => _ReglaState();
}

/// Texto que queda como poco entre las dos sangrías.
const _textoMinimo = 2 * puntosPorCm;

class _ReglaState extends State<Regla> {
  Tirador? _moviendo;
  Tirador? _encima;

  /// Sin redondear, para que el tirador siga al ratón.
  double _crudo = 0;
  double _valor = 0;

  Borde get _inicio => widget.vertical ? Borde.superior : Borde.izquierdo;
  Borde get _fin => widget.vertical ? Borde.inferior : Borde.derecho;
  Borde _borde(Tirador t) => t == Tirador.margenInicio ? _inicio : _fin;

  /// Medida puesta en el documento.
  double _puesto(Tirador t) => switch (t) {
    Tirador.margenInicio => widget.hoja.margenes.de(_inicio),
    Tirador.margenFin => widget.hoja.margenes.de(_fin),
    Tirador.izquierda => widget.parrafo?.izquierda ?? 0,
    Tirador.derecha => widget.parrafo?.derecha ?? 0,
    Tirador.primera => widget.parrafo?.primera ?? 0,
  };

  double _de(Tirador t) => _moviendo == t ? _valor : _puesto(t);

  /// A cuántos puntos del borde de la hoja va el tirador.
  double _desdeElBorde(Tirador t) => switch (t) {
    Tirador.margenInicio || Tirador.margenFin => _de(t),
    Tirador.izquierda => _de(Tirador.margenInicio) + _de(t) + (widget.parrafo?.lista ?? false ? anchoVineta : 0),
    Tirador.primera => _de(Tirador.margenInicio) + _de(Tirador.izquierda) + _de(t),
    Tirador.derecha => _de(Tirador.margenFin) + _de(t),
  };

  double _ajustar(Tirador t, double puntos) {
    if (t.esMargen) {
      final (minimo, maximo) = widget.limites(_borde(t));
      return alMilimetro(puntos).clamp(minimo, maximo);
    }
    final m = widget.hoja.margenes;
    var sitio = widget.hoja.ancho - m.izquierdo - m.derecho - _textoMinimo;
    for (final otro in const [Tirador.izquierda, Tirador.derecha, Tirador.primera]) {
      if (otro != t) sitio -= _puesto(otro);
    }
    return alMilimetro(puntos).clamp(0, math.max(0, sitio));
  }

  void _guiar(Tirador t) => widget.guia.value = (borde: t.alReves ? _fin : _inicio, puntos: _desdeElBorde(t));

  void _empezar(Tirador t) => setState(() {
    _moviendo = t;
    _valor = _crudo = _puesto(t);
    _guiar(t);
  });

  void _mover(double pixeles) {
    final t = _moviendo;
    if (t == null) return;
    _crudo += (t.alReves ? -pixeles : pixeles) / widget.escala;
    setState(() => _valor = _ajustar(t, _crudo));
    _guiar(t);
  }

  void _soltar({bool aplicar = true}) {
    final t = _moviendo;
    if (t == null) return;
    // Con sangrías distintas, soltar en el sitio del primero iguala el resto.
    final igualar = !t.esMargen && (widget.parrafo?.distintas ?? false) && _crudo != _puesto(t);
    final cambia = aplicar && (igualar || (_valor - _puesto(t)).abs() > .01);
    setState(() => _moviendo = null);
    widget.guia.value = null;
    if (cambia) _aplicar(t, _valor);
  }

  void _aplicar(Tirador t, double puntos) =>
      t.esMargen ? widget.onCambio(_borde(t), puntos) : widget.onSangria?.call(t, puntos);

  void _paso(Tirador t, int milimetros) {
    final antes = _puesto(t);
    final ahora = _ajustar(t, antes + milimetros * puntosPorCm / 10);
    if (ahora != antes) _aplicar(t, ahora);
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final esquema = Theme.of(context).colorScheme;
    final p = widget.parrafo;
    return LayoutBuilder(
      builder: (context, c) {
        final largo = widget.vertical ? c.maxHeight : c.maxWidth;
        double en(Tirador x) => x.alReves ? largo - _desdeElBorde(x) * widget.escala : _desdeElBorde(x) * widget.escala;
        final inicio = en(Tirador.margenInicio);
        final fin = en(Tirador.margenFin);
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
            // Al lado de los triángulos el tirador del margen va en lo gris.
            if (p == null || !p.seleccion || (_moviendo?.esMargen ?? false)) ...[
              _tirador(Tirador.margenInicio, inicio - (p == null ? 0 : _apartado), t, esquema),
              _tirador(Tirador.margenFin, fin + (p == null ? 0 : _apartado), t, esquema),
            ],
            if (p != null) ...[
              _tirador(Tirador.derecha, en(Tirador.derecha), t, esquema),
              _tirador(Tirador.izquierda, en(Tirador.izquierda), t, esquema),
              if (!p.lista) _tirador(Tirador.primera, en(Tirador.primera), t, esquema),
            ],
          ],
        );
      },
    );
  }

  static const _apartado = 10.0;

  String _nombre(Tirador x) => switch (x) {
    Tirador.izquierda => 'Sangría izquierda',
    Tirador.derecha => 'Sangría derecha',
    Tirador.primera => 'Sangría de primera línea',
    _ => 'Margen ${_borde(x).etiqueta.toLowerCase()}',
  };

  String _alcance(Tirador x) {
    final p = widget.parrafo;
    if (x.esMargen || p == null) return 'todo el escrito';
    if (p.parrafos > 1) return '${p.parrafos} párrafos';
    return p.seleccion ? 'el párrafo seleccionado' : 'este párrafo';
  }

  Widget _tirador(Tirador x, double donde, Tonos t, ColorScheme esquema) {
    final zona = x.esMargen ? 14.0 : 16.0;
    final activo = _moviendo == x;
    final color = activo || _encima == x ? esquema.primary : t.tenue;
    final Widget dibujo = x.esMargen
        ? Container(
            width: widget.vertical ? Regla.grosor - 2 : 5,
            height: widget.vertical ? 5 : Regla.grosor - 2,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2.5),
              border: Border.all(color: esquema.surface),
            ),
          )
        : CustomPaint(
            size: const Size(13, 9),
            painter: _Triangulo(
              color: color,
              borde: esquema.surface,
              haciaAbajo: x == Tirador.primera,
              hueco: widget.parrafo?.distintas ?? false,
            ),
          );
    final nombre = _nombre(x);
    void arrastre(DragUpdateDetails d) => _mover(d.primaryDelta ?? 0);
    void fin(DragEndDetails _) => _soltar();

    final control = Semantics(
      label: '$nombre, ${_alcance(x)}',
      value: enCm(_de(x)),
      increasedValue: enCm(_ajustar(x, _de(x) + puntosPorCm / 10)),
      decreasedValue: enCm(_ajustar(x, _de(x) - puntosPorCm / 10)),
      onIncrease: () => _paso(x, 1),
      onDecrease: () => _paso(x, -1),
      child: MouseRegion(
        cursor: widget.vertical ? SystemMouseCursors.resizeUpDown : SystemMouseCursors.resizeLeftRight,
        onEnter: (_) => setState(() => _encima = x),
        onExit: (_) => setState(() => _encima = _encima == x ? null : _encima),
        child: Tooltip(
          // Nunca vacío: el aviso cambiaría de forma y se cortaría el arrastre.
          message: '$nombre: ${enCm(_de(x))}. Arrastra para cambiar ${_alcance(x)}.',
          waitDuration: const Duration(milliseconds: 500),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onDoubleTap: x.esMargen ? widget.onExacto : widget.onSangriasExactas,
            onHorizontalDragStart: widget.vertical ? null : (_) => _empezar(x),
            onHorizontalDragUpdate: widget.vertical ? null : arrastre,
            onHorizontalDragEnd: widget.vertical ? null : fin,
            onHorizontalDragCancel: widget.vertical ? null : () => _soltar(aplicar: false),
            onVerticalDragStart: widget.vertical ? (_) => _empezar(x) : null,
            onVerticalDragUpdate: widget.vertical ? arrastre : null,
            onVerticalDragEnd: widget.vertical ? fin : null,
            onVerticalDragCancel: widget.vertical ? () => _soltar(aplicar: false) : null,
            child: Align(
              alignment: x.esMargen
                  ? Alignment.center
                  : (x == Tirador.primera ? Alignment.topCenter : Alignment.bottomCenter),
              child: dibujo,
            ),
          ),
        ),
      ),
    );

    final etiqueta = IgnorePointer(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(color: const Color(0xFF1E2530), borderRadius: BorderRadius.circular(4)),
        child: Text(
          x.esMargen ? enCm(_de(x)) : '${enCm(_de(x))} · ${_alcance(x)}',
          softWrap: false,
          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
    );

    if (widget.vertical) {
      return Positioned(
        key: ValueKey(x),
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
      );
    }
    // La primera línea ocupa la mitad de arriba y las otras la de abajo: con
    // la misma medida quedan una encima de la otra.
    final arriba = x == Tirador.izquierda ? Regla.grosor / 2 : 0.0;
    final alto = x == Tirador.izquierda || x == Tirador.primera ? Regla.grosor / 2 : Regla.grosor;
    return Positioned(
      key: ValueKey(x),
      left: donde - zona / 2,
      top: arriba,
      height: alto,
      width: zona,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: control),
          if (activo)
            Positioned(
              left: x.alReves && !x.esMargen ? null : zona + 2,
              right: x.alReves && !x.esMargen ? zona + 2 : null,
              top: Regla.grosor + 6 - arriba,
              child: etiqueta,
            ),
        ],
      ),
    );
  }
}

class _Triangulo extends CustomPainter {
  const _Triangulo({required this.color, required this.borde, required this.haciaAbajo, required this.hueco});

  final Color color;
  final Color borde;
  final bool haciaAbajo;

  /// Los párrafos seleccionados no miden lo mismo.
  final bool hueco;

  @override
  void paint(Canvas canvas, Size size) {
    // Casita: la punta señala la medida.
    final (w, h) = (size.width, size.height);
    final pts = [Offset(w / 2, 0), Offset(w - 1, h * .5), Offset(w - 1, h), Offset(1, h), Offset(1, h * .5)];
    final forma = Path()..addPolygon([for (final o in pts) haciaAbajo ? Offset(o.dx, h - o.dy) : o], true);
    canvas
      ..drawPath(forma, Paint()..color = hueco ? borde : color)
      ..drawPath(
        forma,
        Paint()
          ..color = hueco ? color : borde
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
  }

  @override
  bool shouldRepaint(_Triangulo o) =>
      o.color != color || o.borde != borde || o.haciaAbajo != haciaAbajo || o.hueco != hueco;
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
