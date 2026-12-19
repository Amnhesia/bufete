import 'package:bufete/core/letras.dart';
import 'package:bufete/core/plantillas.dart';
import 'package:bufete/data/plantillas_base.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  const cuerpo = 'En {{estudio.ciudad}}, {{cliente.nombre}} reclama S/ {{importe:moneda}} '
      '({{importe_letras:letras}}) desde el {{fecha:fecha}}. {{cliente.nombre}} firma. {{ notas : parrafo }}';

  test('detecta campos sin repetir y con su tipo', () {
    final campos = camposDe(cuerpo);
    expect(campos.map((c) => c.clave),
        ['estudio.ciudad', 'cliente.nombre', 'importe', 'importe_letras', 'fecha', 'notas']);
    expect(campos[2].tipo, TipoCampo.moneda);
    expect(campos[3].tipo, TipoCampo.letras);
    expect(campos[5].tipo, TipoCampo.parrafo);
    expect(campos[1].automatico, isTrue);
    expect(campos[2].automatico, isFalse);
    expect(campos[1].etiqueta, 'Nombre (cliente)');
  });

  test('rellena y formatea en soles', () {
    final texto = rellenar(cuerpo, {
      'estudio.ciudad': 'Lima',
      'cliente.nombre': 'Ana Ruiz',
      'importe': '1250.5',
      'importe_letras': '1250.5',
      'fecha': '2026-03-02',
      'notas': 'Sin más.',
    });
    expect(texto, contains('En Lima, Ana Ruiz reclama S/ 1,250.50'));
    expect(texto, contains('(MIL DOSCIENTOS CINCUENTA Y 50/100 SOLES)'));
    expect(texto, contains('2 de marzo de 2026'));
    expect(texto, contains('Ana Ruiz firma. Sin más.'));
    expect(pendientes(texto), isEmpty);
  });

  test('lee importes escritos de varias formas', () {
    expect(leerNumero('S/ 1,250.50'), 1250.5);
    expect(leerNumero('1250,5'), 1250.5);
    expect(leerNumero('12,500'), 12500);
    expect(leerNumero('1,250,000'), 1250000);
    expect(leerNumero('abc'), isNull);
  });

  test('importes en letras', () {
    expect(numeroEnLetras(1), 'UNO');
    expect(numeroEnLetras(21), 'VEINTIUNO');
    expect(numeroEnLetras(100), 'CIEN');
    expect(numeroEnLetras(101), 'CIENTO UNO');
    expect(numeroEnLetras(21000), 'VEINTIÚN MIL');
    expect(numeroEnLetras(1000000), 'UN MILLÓN');
    expect(numeroEnLetras(2501301), 'DOS MILLONES QUINIENTOS UN MIL TRESCIENTOS UNO');
    expect(importeEnLetras(85000), 'OCHENTA Y CINCO MIL Y 00/100 SOLES');
    expect(importeEnLetras(99.99, moneda: 'DÓLARES AMERICANOS'),
        'NOVENTA Y NUEVE Y 99/100 DÓLARES AMERICANOS');
  });

  test('agrupa los datos de cada interviniente', () {
    final campos = camposDe('{{vendedor_dni:dni}} {{vendedor_nombre}} {{vendedor_estado_civil}} '
        '{{socio_1_ocupacion}} {{empleador_razon_social}} {{monto}}');
    expect(campos[0].base, 'vendedor');
    expect(campos[0].tipo, TipoCampo.dni);
    expect(campos.map((c) => c.grupo), ['vendedor', 'vendedor', 'vendedor', 'socio_1', 'empleador', null]);
    expect(campos[2].etiquetaCorta, 'Estado civil');
    expect(campos[3].etiquetaCorta, 'Ocupación');
    expect(CampoPlantilla.nombreGrupo('socio_1'), 'Socio 1');
  });

  test('admite tildes en las claves', () {
    final campos = camposDe('Según {{acreditación_poder}}.');
    expect(campos.single.etiqueta, 'Acreditación poder');
    expect(trocear(rellenar('Según {{acreditación_poder}}.', {})).toList(),
        [(false, 'Según '), (true, '[acreditación_poder]'), (false, '.')]);
  });

  test('marca lo que falta', () {
    final texto = rellenar(cuerpo, {'cliente.nombre': 'Ana'});
    expect(texto, contains('[estudio.ciudad]'));
    expect(pendientes(texto).toSet(), {'estudio.ciudad', 'importe', 'importe_letras', 'fecha', 'notas'});
  });

  test('las plantillas incluidas solo usan tipos y datos automáticos conocidos', () {
    const automaticos = {
      'cliente.nombre', 'cliente.generales', 'cliente.identificacion', 'cliente.documento',
      'cliente.domicilio', 'cliente.ocupacion', 'cliente.estado_civil', 'cliente.representante',
      'cliente.email', 'cliente.telefono', 'expediente.numero', 'expediente.juzgado',
      'expediente.especialista', 'expediente.proceso', 'expediente.pretension',
      'expediente.contraparte', 'expediente.referencia', 'expediente.honorarios',
      'abogado.nombre', 'abogado.colegiatura', 'abogado.casilla', 'estudio.nombre',
      'estudio.ciudad', 'estudio.domicilio_procesal', 'fecha_escrito',
    };
    final marcador = RegExp(r'\{\{\s*([\p{L}\p{N}_.]+)(?:\s*:\s*(\w+))?\s*\}\}', unicode: true);
    for (final p in plantillasBase) {
      for (final m in marcador.allMatches(p['cuerpo']!)) {
        final tipo = m.group(2);
        if (tipo != null) {
          expect(TipoCampo.values.map((t) => t.name), contains(tipo), reason: '${p['nombre']}: $tipo');
        }
        final clave = m.group(1)!;
        if (clave.contains('.') || clave == 'fecha_escrito') {
          expect(automaticos, contains(clave), reason: '${p['nombre']}: $clave');
        }
      }
      expect(p['cuerpo'], isNot(contains('{{{')), reason: p['nombre']);
    }
    expect(plantillasBase.length, greaterThanOrEqualTo(35));
  });
}
