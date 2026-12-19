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

  test('feriados nacionales del Perú', () {
    final f = feriadosNacionales(2026);
    expect(f, hasLength(16));
    expect(f, containsAll([
      DateTime(2026, 4, 2), // Jueves Santo
      DateTime(2026, 4, 3), // Viernes Santo
      DateTime(2026, 6, 7),
      DateTime(2026, 7, 23),
      DateTime(2026, 7, 28),
      DateTime(2026, 7, 29),
      DateTime(2026, 8, 6),
      DateTime(2026, 8, 30),
      DateTime(2026, 12, 9),
    ]));
  });

  test('fines de semana y feriados son inhábiles', () {
    expect(cal.esHabil(DateTime(2026, 3, 9)), isTrue); // lunes
    expect(cal.esHabil(DateTime(2026, 3, 14)), isFalse); // sábado
    expect(cal.esHabil(DateTime(2026, 7, 28)), isFalse);
    expect(cal.esHabil(DateTime(2026, 10, 8)), isFalse); // Combate de Angamos
    expect(cal.esHabil(DateTime(2026, 8, 3)), isTrue);
    expect(cal.esHabil(DateTime(2026, 12, 28)), isTrue); // sin vacaciones judiciales fijas
  });

  test('el cómputo empieza al día siguiente de la notificación', () {
    // Notificado el lunes 9/3/2026: 5 días hábiles → lunes 16/3.
    expect(cal.vencimiento(DateTime(2026, 3, 9), 5), DateTime(2026, 3, 16));
  });

  test('Fiestas Patrias no corren', () {
    // Notificado el lunes 27/7/2026: 28 y 29 son feriado; 30, 31 y lunes 3/8.
    final fin = cal.vencimiento(DateTime(2026, 7, 27), 3);
    expect(fin, DateTime(2026, 8, 3));
    expect(cal.habilesEntre(DateTime(2026, 7, 27), fin), 3);
  });

  test('Semana Santa', () {
    // Notificado el miércoles 1/4/2026: jueves y viernes santo no cuentan.
    expect(cal.vencimiento(DateTime(2026, 4, 1), 1), DateTime(2026, 4, 6));
  });

  test('Día del Juez, opcional', () {
    // Notificado el lunes 3/8/2026. El 4 es Día del Juez y el 6, Batalla de Junín.
    expect(cal.vencimiento(DateTime(2026, 8, 3), 3), DateTime(2026, 8, 10));
    const sinJuez = CalendarioProcesal(diaDelJuez: false);
    expect(sinJuez.vencimiento(DateTime(2026, 8, 3), 3), DateTime(2026, 8, 7));
  });

  test('feriados regionales y días no laborables', () {
    final cusco = CalendarioProcesal(festivos: {DateTime(2026, 6, 24)}); // Inti Raymi
    expect(cusco.vencimiento(DateTime(2026, 6, 23), 1), DateTime(2026, 6, 25));
    expect(cal.vencimiento(DateTime(2026, 6, 23), 1), DateTime(2026, 6, 24));
  });

  test('días calendario trasladan al siguiente hábil', () {
    // 10 días desde el 4/3/2026 → sábado 14 → lunes 16.
    expect(cal.vencimiento(DateTime(2026, 3, 4), 10, habiles: false), DateTime(2026, 3, 16));
  });
}
