import 'package:bufete/core/dias_habiles.dart';
import 'package:bufete/core/plazos_legales.dart';
import 'package:bufete/data/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

Expediente _exp(String materia, String? proceso) => Expediente(
      id: 'x',
      referencia: 'x',
      titulo: 'x',
      clienteId: 'c',
      materia: materia,
      procedimiento: proceso,
      apertura: DateTime(2026),
    );

void main() {
  const cal = CalendarioProcesal();

  test('la tabla no tiene ids repetidos y cubre todas las vías', () {
    final ids = plazosLegales.map((p) => p.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
    expect(plazosLegales.every((p) => p.cantidad > 0 && p.base.isNotEmpty), isTrue);
    for (final a in AreaPlazo.values) {
      expect(plazosLegales.where((p) => p.area == a), isNotEmpty, reason: a.name);
    }
  });

  test('plazos clave del CPC', () {
    expect(plazoLegal('cpc-con-contestar')!.cantidad, 30);
    expect(plazoLegal('cpc-abr-contestar')!.cantidad, 10);
    expect(plazoLegal('cpc-sum-contestar')!.cantidad, 5);
    expect(plazoLegal('cpc-con-apelar')!.duracion, '10 días hábiles');
    expect(plazoLegal('pca-demanda')!.duracion, '3 meses');
  });

  test('vías sugeridas según el expediente', () {
    expect(areasSugeridas(null), isEmpty);
    expect(areasSugeridas(_exp('Civil', 'Proceso abreviado')),
        [AreaPlazo.abreviado, AreaPlazo.recursosCiviles]);
    expect(areasSugeridas(_exp('Laboral', 'Proceso ordinario laboral')), [AreaPlazo.laboral]);
    // «abreviado laboral» no es el abreviado del CPC.
    expect(areasSugeridas(_exp('Laboral', 'Proceso abreviado laboral')), [AreaPlazo.laboral]);
    expect(areasSugeridas(_exp('Familia', 'Proceso único')), [AreaPlazo.familia, AreaPlazo.recursosCiviles]);
    expect(areasSugeridas(_exp('Familia', 'Proceso sumarísimo')),
        [AreaPlazo.sumarisimo, AreaPlazo.recursosCiviles]);
    expect(areasSugeridas(_exp('Contencioso administrativo', 'Proceso especial')),
        [AreaPlazo.contencioso, AreaPlazo.recursosCiviles]);
    expect(areasSugeridas(_exp('Penal', null)), [AreaPlazo.penal]);
    expect(areasSugeridas(_exp('Civil', null)), [
      AreaPlazo.conocimiento,
      AreaPlazo.abreviado,
      AreaPlazo.sumarisimo,
      AreaPlazo.ejecucion,
      AreaPlazo.recursosCiviles,
    ]);
    expect(areasSugeridas(_exp('Notarial', 'Escritura pública')), isEmpty);
    expect(areasSugeridas(_exp('Conciliación', 'Conciliación extrajudicial')), isEmpty);
  });

  test('casilla electrónica: surte efecto al segundo día hábil', () {
    // Ingresa el lunes 14/12/2026: efecto el miércoles 16 y el plazo corre desde el jueves.
    final r = computarPlazo(cal, DateTime(2026, 12, 14), 3, Computo.habiles, casilla: true);
    expect(r.efecto, DateTime(2026, 12, 16));
    expect(r.vencimiento, DateTime(2026, 12, 21));
    // Por cédula, desde el día siguiente.
    final c = computarPlazo(cal, DateTime(2026, 12, 14), 3, Computo.habiles);
    expect(c.efecto, DateTime(2026, 12, 14));
    expect(c.vencimiento, DateTime(2026, 12, 17));
  });

  test('plazo en meses', () {
    expect(cal.vencimientoMeses(DateTime(2026, 10, 15), 3), DateTime(2027, 1, 15));
    // El 30 de febrero no existe: último día del mes, domingo 28 → lunes 1 de marzo.
    expect(cal.vencimientoMeses(DateTime(2026, 11, 30), 3), DateTime(2027, 3, 1));
    final r = computarPlazo(cal, DateTime(2026, 10, 15), 3, Computo.meses);
    expect(r.vencimiento, DateTime(2027, 1, 15));
  });

  test('el Día del Juez solo es inhábil en sede judicial', () {
    // Lunes 3/8/2026 + 1 día hábil: el martes 4 es el Día del Juez.
    expect(computarPlazo(cal, DateTime(2026, 8, 3), 1, Computo.habiles).vencimiento, DateTime(2026, 8, 5));
    expect(computarPlazo(cal, DateTime(2026, 8, 3), 1, Computo.habiles, judicial: false).vencimiento,
        DateTime(2026, 8, 4));
  });
}
