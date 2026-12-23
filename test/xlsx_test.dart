import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:bufete/core/xlsx.dart';
import 'package:bufete/data/modelos.dart';
import 'package:bufete/features/ajustes/copia_excel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';

String _parte(Archive zip, String ruta) => utf8.decode(zip.find(ruta)!.content);

void main() {
  test('letras de columna y números de serie de fecha', () {
    expect([0, 25, 26, 27, 51, 52, 701, 702].map(columnaXlsx), ['A', 'Z', 'AA', 'AB', 'AZ', 'BA', 'ZZ', 'AAA']);
    expect(serieExcel(DateTime(1900, 3, 1)), 61);
    expect(serieExcel(DateTime(2026, 12, 22)), 46378);
    expect(serieExcel(DateTime(2026, 12, 22, 18)), 46378.75);
  });

  test('el libro es XML válido y escapa lo que hace falta', () {
    final bytes = crearXlsx([
      HojaXlsx('Datos: <prueba> & más', [
        const ColumnaXlsx('Texto'),
        const ColumnaXlsx('Importe', formato: FormatoCelda.moneda),
        const ColumnaXlsx('Fecha', formato: FormatoCelda.fecha),
        const ColumnaXlsx('Sí/No'),
      ], [
        ['A & B <c> "d" \u0001fin', 1250.5, DateTime(2026, 12, 22, 9, 30), true],
        [null, null, null, false],
      ]),
      HojaXlsx('Datos: <prueba> & más', [const ColumnaXlsx('Otra')], []),
    ]);
    final zip = ZipDecoder().decodeBytes(bytes);
    for (final f in zip.files.where((f) => f.name.endsWith('.xml') || f.name.endsWith('.rels'))) {
      expect(() => XmlDocument.parse(utf8.decode(f.content)), returnsNormally, reason: f.name);
    }
    final libro = _parte(zip, 'xl/workbook.xml');
    // Sin caracteres prohibidos y sin repetir el nombre de la hoja.
    expect(libro, contains('name="Datos  &lt;prueba&gt; &amp; más"'));
    expect(libro, contains('name="Datos  &lt;prueba&gt; &amp; más (2)"'));
    final hoja = _parte(zip, 'xl/worksheets/sheet1.xml');
    expect(hoja, contains('A &amp; B &lt;c&gt; &quot;d&quot; fin'));
    expect(hoja, contains('<c r="B2" s="4"><v>1250.5</v></c>'));
    // La fecha sin hora: solo la parte entera.
    expect(hoja, contains('<c r="C2" s="2"><v>46378.0</v></c>'));
    expect(hoja, contains('<t xml:space="preserve">Sí</t>'));
    expect(hoja, contains('<autoFilter ref="A1:D3"/>'));
  });

  test('copia de seguridad con todas las hojas', () {
    final ahora = DateTime(2026, 12, 22, 10);
    final d = DatosCopia(
      usuarios: const [Usuario(id: 'u1', nombre: 'Rosa Quispe', email: 'rosa@ejemplo.pe', rol: Rol.admin)],
      clientes: const [Cliente(id: 'c1', nombre: 'Inversiones Andinas S.A.C.', tipoDocumento: TipoDocumento.ruc)],
      expedientes: [
        Expediente(
          id: 'e1',
          referencia: '2026-001',
          titulo: 'Obligación de dar suma de dinero',
          clienteId: 'c1',
          materia: 'Civil',
          apertura: DateTime(2026, 3, 1),
          estado: EstadoExpediente.tramite,
          responsableId: 'u1',
          posicion: Posicion.demandada,
          honorarios: 8000,
        ),
      ],
      plazos: [Plazo(id: 'p1', titulo: 'Absolver excepciones', fecha: ahora, expedienteId: 'e1')],
      actuaciones: [
        Actuacion(id: 'a1', expedienteId: 'e1', fecha: ahora, texto: 'CEJ · AUTO ADMISORIO', origen: 'cej', notificado: DateTime(2026, 12, 21)),
      ],
      archivos: [
        Archivo(
          id: 'f1',
          expedienteId: 'e1',
          nombre: '2026-03-02 Res. UNO AUTO.pdf',
          tipo: 'application/pdf',
          tamano: 2048,
          ruta: 'e1/f1.pdf',
          creado: ahora,
          actuacionId: 'a1',
        ),
      ],
      horas: [
        RegistroHoras(id: 'h1', expedienteId: 'e1', fecha: ahora, minutos: 90, concepto: 'Estudio del caso'),
      ],
    );
    final bytes = copiaExcel(d, fecha: ahora);
    final zip = ZipDecoder().decodeBytes(bytes);
    final libro = XmlDocument.parse(_parte(zip, 'xl/workbook.xml'));
    expect(libro.findAllElements('sheet').map((s) => s.getAttribute('name')), [
      'Expedientes', 'Clientes', 'Agenda y plazos', 'Actuaciones', 'Horas', 'Escritos', 'Plantillas', 'Archivos',
      'Usuarios', 'Correos enviados',
    ]);
    final expedientes = _parte(zip, 'xl/worksheets/sheet1.xml');
    expect(expedientes, contains('Inversiones Andinas S.A.C.'));
    expect(expedientes, contains('Rosa Quispe'));
    expect(expedientes, contains('En trámite'));
    expect(expedientes, allOf(contains('El cliente es'), contains('Demandado')));
    // La notificación confirmada, de la que cuentan los plazos.
    expect(_parte(zip, 'xl/worksheets/sheet4.xml'), allOf(contains('Notificado'), contains('<v>46377.0</v>')));
    expect(
      _parte(zip, 'xl/worksheets/sheet8.xml'),
      allOf(contains('2026-03-02 Res. UNO AUTO.pdf'), contains('CEJ · AUTO ADMISORIO')),
    );
    final horas = _parte(zip, 'xl/worksheets/sheet5.xml');
    expect(horas, contains('<v>1.5</v>'));
    expect(horas, contains('2026-001'));

    // Para comprobarlo con LibreOffice desde la terminal.
    final salida = Directory('build/pruebas')..createSync(recursive: true);
    File('${salida.path}/copia.xlsx').writeAsBytesSync(bytes);
  });
}
