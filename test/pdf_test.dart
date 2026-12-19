import 'dart:io';

import 'package:bufete/core/documento.dart';
import 'package:bufete/core/membrete_docx.dart';
import 'package:bufete/features/escritos/pdf_escrito.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PDF con membrete, alineaciones y párrafos vacíos', () async {
    final hoja = leerMembrete(File('assets/membretes/institucional.docx').readAsBytesSync());
    final parrafos = desdeMarcado('''>>Expediente: 01187-2026-0-1817-JP-FC-02
>>Cuaderno: Principal
>>**Sumilla: Me apersono**

**SEÑOR JUEZ:**

Que, por medio del presente, ++dentro del plazo de ley++, cumplo con lo ordenado.
- Anexo 1-A
^^…………………………………………
^^**ROSA QUISPE MENDOZA**''');
    final bytes = await generarPdf(parrafos, titulo: 'Prueba', hoja: hoja);
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    Directory('build/pruebas').createSync(recursive: true);
    File('build/pruebas/escrito.pdf').writeAsBytesSync(bytes);
  });
}
