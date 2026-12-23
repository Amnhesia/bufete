import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/documento.dart';
import '../../core/docx.dart';
import '../../core/membrete_docx.dart';
import '../../data/modelos.dart';

// Se carga de forma diferida: el paquete pdf solo se descarga en el navegador
// la primera vez que alguien genera un documento.

class _Familia {
  const _Familia(this.normal, this.negrita, this.cursiva);
  final pw.Font normal;
  final pw.Font negrita;
  final pw.Font cursiva;

  pw.Font de({required bool negrita, required bool cursiva}) =>
      negrita ? this.negrita : (cursiva ? this.cursiva : normal);
}

_Familia? _sans;
_Familia? _serif;

Future<pw.Font> _ttf(String f) async => pw.Font.ttf(await rootBundle.load('assets/fonts/$f'));

Future<void> _cargarFuentes() async {
  _sans ??= _Familia(
    await _ttf('PublicSans-Regular.ttf'),
    await _ttf('PublicSans-Bold.ttf'),
    await _ttf('PublicSans-Italic.ttf'),
  );
  _serif ??= _Familia(
    await _ttf('SourceSerif4-Regular.ttf'),
    await _ttf('SourceSerif4-SemiBold.ttf'),
    await _ttf('SourceSerif4-Italic.ttf'),
  );
}

_Familia _familia(String? fuente) => fuenteConSerifa(fuente) ? _serif! : _sans!;

PdfColor _color(String? hex, [PdfColor defecto = PdfColors.black]) {
  final h = hex?.replaceFirst('#', '');
  if (h == null || h.length != 6) return defecto;
  return PdfColor.fromInt(int.parse('FF$h', radix: 16));
}

pw.TextStyle _estilo(Estilo e, FormatoDocx f, {double? interlineado}) {
  final cuerpo = e.tamano ?? f.tamano;
  final tam = e.posicion == null ? cuerpo : cuerpo * _escalaVolada;
  final fam = _familia(e.fuente ?? f.fuente);
  final factor = interlineado ?? f.interlineado;
  return pw.TextStyle(
    font: fam.de(negrita: e.negrita, cursiva: e.cursiva),
    fontSize: tam,
    color: _color(e.color),
    lineSpacing: tam * 1.15 * (factor - 1) + tam * .12,
    decoration: pw.TextDecoration.combine([
      if (e.subrayado) pw.TextDecoration.underline,
      if (e.tachado) pw.TextDecoration.lineThrough,
    ]),
    background: e.fondo == null ? null : pw.BoxDecoration(color: _color(e.fondo)),
  );
}

/// Tamaño de los subíndices y superíndices respecto al texto.
const _escalaVolada = .65;

/// Hueco de [ancho] puntos dentro de una línea. Un espacio no cuenta como
/// palabra al justificar, así que el hueco no se estira; con dos trozos vacíos
/// y sin ancho propio, el avance es tres veces la separación entre letras.
pw.InlineSpan _hueco(double ancho) =>
    pw.TextSpan(text: ' ', style: pw.TextStyle(wordSpacing: 0, letterSpacing: ancho / 3));

List<pw.InlineSpan> _piezas(Parrafo p, FormatoDocx f) => [
      if (p.lista == null && p.primera > 0) _hueco(p.primera),
      for (final t in p.tramos)
        for (final (i, trozo) in t.texto.split('\t').indexed) ...[
          if (i > 0) _hueco(pasoSangria),
          if (trozo.isNotEmpty)
            pw.TextSpan(
              text: trozo,
              style: _estilo(t.estilo, f, interlineado: p.interlineado),
              baseline: switch (t.estilo.posicion) {
                'super' => (t.estilo.tamano ?? f.tamano) * .33,
                'sub' => (t.estilo.tamano ?? f.tamano) * -.14,
                _ => 0,
              },
            ),
        ],
    ];

pw.TextAlign _alinear(Alineacion a) => switch (a) {
      Alineacion.izquierda => pw.TextAlign.left,
      Alineacion.centro => pw.TextAlign.center,
      Alineacion.derecha => pw.TextAlign.right,
      Alineacion.justificado => pw.TextAlign.justify,
    };

/// Punto de una lista. Si no cabe en la página sigue en la siguiente, con la
/// viñeta solo en el primer trozo.
class _Punto extends pw.Padding {
  _Punto({required this.vineta, required double sangria, required double derecha, required pw.RichText child})
      : super(padding: pw.EdgeInsets.only(left: sangria + anchoVineta, right: derecha), child: child);

  final pw.Text vineta;

  @override
  void paint(pw.Context context) {
    super.paint(context);
    final trozo = saveContext();
    if (trozo is pw.RichTextContext && trozo.spanStart > 0) return;
    vineta.layout(context, const pw.BoxConstraints());
    final alto = vineta.box!.height;
    vineta.box = PdfRect(
      box!.left + (padding as pw.EdgeInsets).left - anchoVineta,
      box!.top - alto,
      vineta.box!.width,
      alto,
    );
    vineta.paint(context);
  }
}

List<pw.Widget> _cuerpo(List<Parrafo> parrafos, FormatoDocx f) {
  final bloques = <pw.Widget>[];
  final contadores = <int, int>{};
  for (final p in parrafos) {
    if (p.lista != 'ordered') contadores.clear();
    if (p.vacio && p.lista == null) {
      // Un párrafo vacío conserva su alto, como en Word.
      final tam = p.tramos.map((t) => t.estilo.tamano).nonNulls.firstOrNull ?? f.tamano;
      bloques.add(pw.SizedBox(height: tam * 1.15 * (p.interlineado ?? f.interlineado) + f.espacioDespues));
      continue;
    }
    final base = _estilo(const Estilo(), f, interlineado: p.interlineado);
    final texto = pw.RichText(
      textAlign: _alinear(p.alineacion),
      // Un párrafo que no cabe sigue en la página siguiente.
      overflow: pw.TextOverflow.span,
      text: pw.TextSpan(
        style: base,
        children: _piezas(p, f),
      ),
    );
    final sangria = p.inicio;
    if (p.lista != null) {
      String vineta;
      if (p.lista == 'ordered') {
        contadores.removeWhere((nivel, _) => nivel > p.sangria);
        final n = contadores[p.sangria] = (contadores[p.sangria] ?? 0) + 1;
        vineta = '${numeroLista(n, p.sangria)}.';
      } else {
        vineta = '•';
      }
      bloques
        ..add(_Punto(vineta: pw.Text(vineta, style: base), sangria: sangria, derecha: p.derecha, child: texto))
        ..add(pw.SizedBox(height: f.espacioDespues));
    } else if (p.alineacion == Alineacion.derecha || p.alineacion == Alineacion.centro) {
      // El texto solo se alinea dentro de su propio ancho: se le da el de la
      // línea completa. Son párrafos cortos (sumilla, firma), no hace falta partirlos.
      bloques
        ..add(pw.Padding(
          padding: pw.EdgeInsets.only(left: sangria, right: p.derecha),
          child: pw.SizedBox(width: double.infinity, child: texto),
        ))
        ..add(pw.SizedBox(height: f.espacioDespues));
    } else if (sangria > 0 || p.derecha > 0) {
      bloques
        ..add(pw.Padding(padding: pw.EdgeInsets.only(left: sangria, right: p.derecha), child: texto))
        ..add(pw.SizedBox(height: f.espacioDespues));
    } else {
      // Directo en la página para que los párrafos largos puedan partirse.
      bloques
        ..add(texto)
        ..add(pw.SizedBox(height: f.espacioDespues));
    }
  }
  return bloques;
}

pw.Widget _imagen(ImagenHoja i) {
  final img = pw.Image(pw.MemoryImage(i.bytes), width: i.ancho, height: i.alto, fit: pw.BoxFit.fill);
  return i.opacidad < 1 ? pw.Opacity(opacity: i.opacidad, child: img) : img;
}

pw.Widget _parrafosHoja(List<ParrafoHoja> parrafos) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        for (final p in parrafos)
          pw.Container(
            padding: pw.EdgeInsets.only(top: p.arriba == null ? 0 : 3, bottom: p.abajo == null ? 0 : 3),
            decoration: pw.BoxDecoration(
              border: pw.Border(
                top: p.arriba == null
                    ? pw.BorderSide.none
                    : pw.BorderSide(color: _color(p.arriba!.color), width: math.max(.5, p.arriba!.grosor)),
                bottom: p.abajo == null
                    ? pw.BorderSide.none
                    : pw.BorderSide(color: _color(p.abajo!.color), width: math.max(.5, p.abajo!.grosor)),
              ),
            ),
            child: pw.RichText(
              textAlign: _alinear(p.alineacion),
              text: pw.TextSpan(children: [
                for (final pieza in p.piezas)
                  if (pieza is ImagenHoja)
                    pw.WidgetSpan(child: _imagen(pieza))
                  else if (pieza is TextoHoja)
                    pw.TextSpan(
                      text: pieza.texto,
                      style: pw.TextStyle(
                        font: _familia(pieza.fuente).de(negrita: pieza.negrita, cursiva: pieza.cursiva),
                        fontSize: pieza.tamano ?? 10,
                        color: _color(pieza.color, PdfColor.fromInt(0xFF222222)),
                      ),
                    ),
              ]),
            ),
          ),
      ],
    );

pw.Widget _fondo(HojaDocx h) {
  final m = h.margenes;
  final marca = h.marca;
  return pw.FullPage(
    ignoreMargins: true,
    child: pw.Stack(children: [
      for (final f in h.flotantes.where((f) => f.detras))
        pw.Positioned(left: f.x, top: f.y, child: _imagen(f.imagen)),
      if (marca != null)
        pw.Positioned(
          left: 0,
          right: 0,
          top: m.superior,
          bottom: m.inferior,
          child: pw.Center(
            child: pw.Transform.rotateBox(
            angle: -marca.rotacion * math.pi / 180,
            child: pw.Opacity(
              opacity: marca.opacidad,
              child: pw.SizedBox(
                width: marca.ancho,
                height: marca.alto,
                child: pw.FittedBox(
                  child: pw.Text(marca.texto,
                      style: pw.TextStyle(
                          font: _familia(marca.fuente).negrita, fontSize: 80, color: _color(marca.color))),
                ),
              ),
            ),
          ),
          ),
        ),
      if (h.cabecera.isNotEmpty)
        pw.Positioned(left: m.izquierdo, right: m.derecho, top: m.cabecera, child: _parrafosHoja(h.cabecera)),
      if (h.pie.isNotEmpty)
        pw.Positioned(left: m.izquierdo, right: m.derecho, bottom: m.pie, child: _parrafosHoja(h.pie)),
      for (final f in h.flotantes.where((f) => !f.detras))
        pw.Positioned(left: f.x, top: f.y, child: _imagen(f.imagen)),
    ]),
  );
}

Future<Uint8List> generarPdf(
  List<Parrafo> parrafos, {
  required String titulo,
  HojaDocx hoja = HojaDocx.vacia,
  FormatoDocx formato = const FormatoDocx(),
}) async {
  await _cargarFuentes();
  final m = hoja.margenes;
  final doc = pw.Document(title: titulo, creator: 'Bufete');
  final fam = _familia(formato.fuente);
  doc.addPage(pw.MultiPage(
    pageTheme: pw.PageTheme(
      pageFormat: PdfPageFormat(hoja.ancho, hoja.alto,
          marginTop: m.superior, marginBottom: m.inferior, marginLeft: m.izquierdo, marginRight: m.derecho),
      theme: pw.ThemeData.withFont(base: fam.normal, bold: fam.negrita, italic: fam.cursiva),
      buildBackground: (_) => _fondo(hoja),
    ),
    build: (_) => _cuerpo(parrafos, formato),
  ));
  return doc.save();
}
