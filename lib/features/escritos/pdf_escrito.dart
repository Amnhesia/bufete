import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

// Se carga de forma diferida: el paquete pdf solo se descarga en el navegador
// la primera vez que alguien genera un documento.

pw.ThemeData? _tema;

Future<pw.ThemeData> _cargarTema() async {
  if (_tema != null) return _tema!;
  final normal = pw.Font.ttf(await rootBundle.load('assets/fonts/SourceSerif4-Regular.ttf'));
  final negrita = pw.Font.ttf(await rootBundle.load('assets/fonts/SourceSerif4-SemiBold.ttf'));
  return _tema = pw.ThemeData.withFont(base: normal, bold: negrita);
}

/// Línea en mayúsculas y corta: encabezado de sección (HECHOS, SUPLICO…).
bool _esEncabezado(String linea) {
  final l = linea.trim();
  if (l.isEmpty || l.length > 70) return false;
  final letras = l.replaceAll(RegExp(r'[^A-Za-zÁÉÍÓÚÑÜáéíóúñü]'), '');
  return letras.length >= 4 && letras == letras.toUpperCase();
}

Future<Uint8List> generarPdf(String texto, {required String titulo}) async {
  final doc = pw.Document(title: titulo, creator: 'Bufete');
  final tema = await _cargarTema();
  const cuerpo = pw.TextStyle(fontSize: 12, lineSpacing: 5);

  final bloques = <pw.Widget>[];
  for (final parrafo in texto.split(RegExp(r'\n\s*\n'))) {
    final p = parrafo.trimRight();
    if (p.trim().isEmpty) continue;
    if (!p.contains('\n') && _esEncabezado(p)) {
      bloques.add(pw.Padding(
        padding: const pw.EdgeInsets.only(top: 6, bottom: 10),
        child: pw.Center(
          child: pw.Text(p.trim(), style: cuerpo.copyWith(fontWeight: pw.FontWeight.bold)),
        ),
      ));
      continue;
    }
    bloques.add(pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Text(p, style: cuerpo, textAlign: pw.TextAlign.justify),
    ));
  }

  doc.addPage(pw.MultiPage(
    theme: tema,
    pageFormat: PdfPageFormat.a4.copyWith(
      marginLeft: 3 * PdfPageFormat.cm,
      marginRight: 2 * PdfPageFormat.cm,
      marginTop: 2.5 * PdfPageFormat.cm,
      marginBottom: 2.5 * PdfPageFormat.cm,
    ),
    footer: (ctx) => ctx.pagesCount < 2
        ? pw.SizedBox()
        : pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text('${ctx.pageNumber} / ${ctx.pagesCount}',
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
          ),
    build: (_) => bloques,
  ));
  return doc.save();
}
