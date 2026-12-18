import 'package:bufete/core/dias_habiles.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const cal = CalendarioProcesal();

  test('domingo de Pascua', () {
    expect(domingoDePascua(2024), DateTime(2024, 3, 31));
    expect(domingoDePascua(2025), DateTime(2025, 4, 20));
    expect(domingoDePascua(2026), DateTime(2026, 4, 5));
    expect(domingoDePascua(2027), DateTime(2027, 3, 28));
  });

  test('fines de semana, agosto y festivos son inhábiles', () {
    expect(cal.esHabil(DateTime(2026, 3, 9)), isTrue); // lunes
    expect(cal.esHabil(DateTime(2026, 3, 14)), isFalse); // sábado
    expect(cal.esHabil(DateTime(2026, 8, 10)), isFalse);
    expect(cal.esHabil(DateTime(2026, 4, 3)), isFalse); // Viernes Santo
    expect(cal.esHabil(DateTime(2026, 12, 28)), isFalse);
    expect(cal.esHabil(DateTime(2027, 1, 7)), isTrue);
  });

  test('el cómputo empieza al día siguiente de la notificación', () {
    // Notificado el lunes 9/3/2026: 5 días hábiles → lunes 16/3.
    expect(cal.vencimiento(DateTime(2026, 3, 9), 5), DateTime(2026, 3, 16));
  });

  test('agosto no corre', () {
    // Notificado el 28/7/2026 (martes). 20 días hábiles:
    // 29, 30 y 31 de julio = 3; los 17 restantes desde el martes 1 de septiembre.
    final fin = cal.vencimiento(DateTime(2026, 7, 28), 20);
    expect(fin, DateTime(2026, 9, 23));
    expect(cal.habilesEntre(DateTime(2026, 7, 28), fin), 20);
  });

  test('sin agosto inhábil, agosto cuenta', () {
    const laboral = CalendarioProcesal(agostoInhabil: false);
    // El 15 de agosto de 2026 cae en sábado, así que no altera el cómputo.
    expect(laboral.vencimiento(DateTime(2026, 7, 28), 20), DateTime(2026, 8, 25));
  });

  test('festivos locales', () {
    final madrid = CalendarioProcesal(festivos: {DateTime(2026, 5, 15)});
    // Notificado el jueves 14/5: 1 día hábil salta el viernes 15 (San Isidro).
    expect(madrid.vencimiento(DateTime(2026, 5, 14), 1), DateTime(2026, 5, 18));
  });

  test('días naturales trasladan al siguiente hábil', () {
    // 10 naturales desde el 4/3/2026 → sábado 14 → lunes 16.
    expect(cal.vencimiento(DateTime(2026, 3, 4), 10, habiles: false), DateTime(2026, 3, 16));
  });
}
