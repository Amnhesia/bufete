import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/documento.dart';
import '../../../core/membrete_docx.dart';
import 'medidas.dart';
import 'regla.dart';

/// Hoja de papel con el membrete dibujado: cabecera, pie, imágenes de fondo
/// y marca de agua. El contenido ([child]) ocupa el área entre márgenes y la
/// hoja crece con él; cada salto de página aproximado se marca con una línea.
class Hoja extends StatefulWidget {
  const Hoja({super.key, required this.hoja, required this.escala, required this.child, this.guia});

  final HojaDocx hoja;
  final double escala;
  final Widget child;

  /// Margen que se mueve en la regla: se marca con una línea.
  final ValueNotifier<GuiaMargen?>? guia;

  @override
  State<Hoja> createState() => _HojaState();
}

class _HojaState extends State<Hoja> {
  double _altoContenido = 0;

  @override
  Widget build(BuildContext context) {
    final h = widget.hoja;
    final e = widget.escala;
    final m = h.margenes;
    final altoUtil = h.altoUtil * e;
    final paginas = math.max(1, (_altoContenido / altoUtil).ceil());

    // Las imágenes de página completa se repiten; las pequeñas (logos), solo arriba.
    final fondos = h.flotantes.where((f) => f.imagen.alto > h.alto * .5);
    final sueltas = h.flotantes.where((f) => f.imagen.alto <= h.alto * .5);

    return Container(
      width: h.ancho * e,
      constraints: BoxConstraints(minHeight: h.alto * e),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(color: Color(0x1F000000), blurRadius: 3, offset: Offset(0, 1)),
          BoxShadow(color: Color(0x14000000), blurRadius: 18, offset: Offset(0, 8)),
        ],
      ),
      child: Stack(clipBehavior: Clip.hardEdge, children: [
        for (var p = 0; p < paginas; p++) ...[
          for (final f in fondos) _flotante(f, e, dy: p * h.alto * e),
          if (h.marca != null) _marca(h.marca!, h, e, centroY: m.superior * e + altoUtil * (p + .5)),
        ],
        for (final f in sueltas.where((f) => f.detras)) _flotante(f, e),
        Positioned(
          left: m.izquierdo * e,
          right: m.derecho * e,
          top: m.cabecera * e,
          child: IgnorePointer(child: _Parrafos(h.cabecera, e)),
        ),
        Positioned(
          left: m.izquierdo * e,
          right: m.derecho * e,
          bottom: m.pie * e,
          child: IgnorePointer(child: _Parrafos(h.pie, e)),
        ),
        for (var p = 1; p < paginas; p++)
          Positioned(
            left: 0,
            right: 0,
            top: m.superior * e + altoUtil * p,
            child: _SaltoDePagina(numero: p + 1),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(m.izquierdo * e, m.superior * e, m.derecho * e, m.inferior * e),
          child: _Medidor(
            onAlto: (a) {
              if ((a - _altoContenido).abs() > .5 && mounted) setState(() => _altoContenido = a);
            },
            child: widget.child,
          ),
        ),
        for (final f in sueltas.where((f) => !f.detras)) _flotante(f, e),
        if (widget.guia case final guia?)
          Positioned.fill(
            child: IgnorePointer(
              child: ValueListenableBuilder(
                valueListenable: guia,
                builder: (_, g, _) => g == null ? const SizedBox() : _LineaGuia(g, e),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _flotante(Flotante f, double e, {double dy = 0}) => Positioned(
        left: f.x * e,
        top: f.y * e + dy,
        width: f.imagen.ancho * e,
        height: f.imagen.alto * e,
        child: IgnorePointer(child: _Imagen(f.imagen)),
      );

  Widget _marca(MarcaTexto m, HojaDocx h, double e, {required double centroY}) {
    final ancho = m.ancho * e;
    final alto = m.alto * e;
    return Positioned(
      left: (h.ancho * e - ancho) / 2,
      top: centroY - alto / 2,
      width: ancho,
      height: alto,
      child: IgnorePointer(
        child: Transform.rotate(
          angle: m.rotacion * math.pi / 180,
          child: FittedBox(
            child: Text(
              m.texto,
              style: TextStyle(
                fontFamily: familia(m.fuente),
                fontWeight: FontWeight.w600,
                fontSize: 80,
                color: colorHex(m.color).withValues(alpha: m.opacidad),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LineaGuia extends StatelessWidget {
  const _LineaGuia(this.guia, this.escala);

  final GuiaMargen guia;
  final double escala;

  @override
  Widget build(BuildContext context) {
    final d = guia.puntos * escala;
    final linea = ColoredBox(color: Theme.of(context).colorScheme.primary);
    return Stack(children: [
      switch (guia.borde) {
        Borde.izquierdo => Positioned(left: d, top: 0, bottom: 0, width: 1, child: linea),
        Borde.derecho => Positioned(right: d, top: 0, bottom: 0, width: 1, child: linea),
        Borde.superior => Positioned(top: d, left: 0, right: 0, height: 1, child: linea),
        Borde.inferior => Positioned(bottom: d, left: 0, right: 0, height: 1, child: linea),
      },
    ]);
  }
}

class _Imagen extends StatelessWidget {
  const _Imagen(this.imagen);

  final ImagenHoja imagen;

  @override
  Widget build(BuildContext context) {
    final img = Image.memory(imagen.bytes, fit: BoxFit.fill, gaplessPlayback: true,
        errorBuilder: (_, _, _) => const SizedBox());
    return imagen.opacidad < 1 ? Opacity(opacity: imagen.opacidad, child: img) : img;
  }
}

/// Párrafos de cabecera o pie.
class _Parrafos extends StatelessWidget {
  const _Parrafos(this.parrafos, this.escala);

  final List<ParrafoHoja> parrafos;
  final double escala;

  @override
  Widget build(BuildContext context) {
    final e = escala;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final p in parrafos)
          Container(
            decoration: BoxDecoration(
              border: Border(
                top: p.arriba == null
                    ? BorderSide.none
                    : BorderSide(color: colorHex(p.arriba!.color), width: math.max(.5, p.arriba!.grosor * e)),
                bottom: p.abajo == null
                    ? BorderSide.none
                    : BorderSide(color: colorHex(p.abajo!.color), width: math.max(.5, p.abajo!.grosor * e)),
              ),
            ),
            padding: EdgeInsets.only(top: p.arriba == null ? 0 : 4 * e, bottom: p.abajo == null ? 0 : 4 * e),
            child: Text.rich(
              TextSpan(children: [
                for (final pieza in p.piezas)
                  if (pieza is ImagenHoja)
                    WidgetSpan(
                      alignment: PlaceholderAlignment.bottom,
                      child: SizedBox(
                        width: pieza.ancho * e,
                        height: pieza.alto * e,
                        child: _Imagen(pieza),
                      ),
                    )
                  else if (pieza is TextoHoja)
                    TextSpan(
                      text: pieza.texto,
                      style: TextStyle(
                        fontFamily: familia(pieza.fuente),
                        fontSize: (pieza.tamano ?? 10) * e,
                        fontWeight: pieza.negrita ? FontWeight.w700 : FontWeight.w400,
                        fontStyle: pieza.cursiva ? FontStyle.italic : FontStyle.normal,
                        color: colorHex(pieza.color, const Color(0xFF222222)),
                        height: 1.2,
                      ),
                    ),
              ]),
              textAlign: switch (p.alineacion) {
                Alineacion.centro => TextAlign.center,
                Alineacion.derecha => TextAlign.right,
                Alineacion.justificado => TextAlign.justify,
                Alineacion.izquierda => TextAlign.left,
              },
            ),
          ),
      ],
    );
  }
}

class _SaltoDePagina extends StatelessWidget {
  const _SaltoDePagina({required this.numero});

  final int numero;

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFFB9BEC6);
    return IgnorePointer(
      child: Row(children: [
        Expanded(child: CustomPaint(painter: _Discontinua(color), size: const Size.fromHeight(1))),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text('Página $numero',
              style: const TextStyle(fontFamily: 'PublicSans', fontSize: 10, color: Color(0xFF8A919B))),
        ),
        SizedBox(width: 24, child: CustomPaint(painter: _Discontinua(color), size: const Size.fromHeight(1))),
      ]),
    );
  }
}

class _Discontinua extends CustomPainter {
  _Discontinua(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, 0), Offset(math.min(x + 4, size.width), 0), p);
    }
  }

  @override
  bool shouldRepaint(_Discontinua old) => old.color != color;
}

/// Avisa del alto de su hijo cada vez que cambia.
class _Medidor extends SingleChildRenderObjectWidget {
  const _Medidor({required this.onAlto, required super.child});

  final ValueChanged<double> onAlto;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMedidor(onAlto);

  @override
  void updateRenderObject(BuildContext context, _RenderMedidor renderObject) => renderObject.onAlto = onAlto;
}

class _RenderMedidor extends RenderProxyBox {
  _RenderMedidor(this.onAlto);

  ValueChanged<double> onAlto;
  double? _ultimo;

  @override
  void performLayout() {
    super.performLayout();
    final a = size.height;
    if (a != _ultimo) {
      _ultimo = a;
      WidgetsBinding.instance.addPostFrameCallback((_) => onAlto(a));
    }
  }
}
