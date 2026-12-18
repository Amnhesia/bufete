import 'package:bufete/core/plantillas.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  const cuerpo = 'En {{despacho.ciudad}}, {{cliente.nombre}} reclama {{importe:moneda}} '
      'desde el {{fecha:fecha}}. {{cliente.nombre}} firma. {{ notas : parrafo }}';

  test('detecta campos sin repetir y con su tipo', () {
    final campos = camposDe(cuerpo);
    expect(campos.map((c) => c.clave), ['despacho.ciudad', 'cliente.nombre', 'importe', 'fecha', 'notas']);
    expect(campos[2].tipo, TipoCampo.moneda);
    expect(campos[4].tipo, TipoCampo.parrafo);
    expect(campos[1].automatico, isTrue);
    expect(campos[2].automatico, isFalse);
    expect(campos[1].etiqueta, 'Nombre (cliente)');
  });

  test('rellena y formatea', () {
    final texto = rellenar(cuerpo, {
      'despacho.ciudad': 'Madrid',
      'cliente.nombre': 'Ana Ruiz',
      'importe': '1250,5',
      'fecha': '2026-03-02',
      'notas': 'Sin más.',
    });
    expect(texto, contains('En Madrid, Ana Ruiz reclama 1.250,50'));
    expect(texto, contains('2 de marzo de 2026'));
    expect(texto, contains('Ana Ruiz firma. Sin más.'));
    expect(pendientes(texto), isEmpty);
  });

  test('admite tildes en las claves', () {
    final campos = camposDe('Según {{acreditación_poder}}.');
    expect(campos.single.etiqueta, 'Acreditación poder');
    expect(trocear(rellenar('Según {{acreditación_poder}}.', {})).toList(),
        [(false, 'Según '), (true, '[acreditación_poder]'), (false, '.')]);
  });

  test('marca lo que falta', () {
    final texto = rellenar(cuerpo, {'cliente.nombre': 'Ana'});
    expect(texto, contains('[despacho.ciudad]'));
    expect(pendientes(texto).toSet(), {'despacho.ciudad', 'importe', 'fecha', 'notas'});
  });
}
