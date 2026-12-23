import 'package:bufete/core/identidad_cej.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final datos = IdentidadCej(
    tipo: DocumentoCej.dni,
    numero: '12345678',
    verificador: '9',
    emision: DateTime(2020, 7, 1),
    nacimiento: DateTime(1990, 3, 5),
  );

  test('cada usuario tiene sus datos en el navegador', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    expect(IdentidadCej.leer(prefs, 'u1'), isNull);

    await datos.guardar(prefs, 'u1');
    expect(IdentidadCej.leer(prefs, 'u1')!.toMap(), {
      'tipo': 'dni',
      'numero': '12345678',
      'verificador': '9',
      'emision': '2020-07-01',
      'nacimiento': '1990-03-05',
    });
    expect(IdentidadCej.leer(prefs, 'u2'), isNull);

    await IdentidadCej.borrar(prefs, 'u1');
    expect(IdentidadCej.leer(prefs, 'u1'), isNull);
  });

  test('algo guardado a medias no rompe nada: se vuelve a pedir', () async {
    SharedPreferences.setMockInitialValues({'bufete.cej.identidad.u1': '{"tipo":"dni"}'});
    expect(IdentidadCej.leer(await SharedPreferences.getInstance(), 'u1'), isNull);
  });

  test('el resumen no enseña el número entero', () {
    expect(datos.resumen, 'DNI terminado en 678');
  });

  test('comprueba el documento y las fechas', () {
    final hoy = DateTime(2026, 12, 23);
    expect(validarNumeroCej(DocumentoCej.dni, '12345678'), isNull);
    expect(validarNumeroCej(DocumentoCej.dni, '1234567'), isNotNull);
    expect(validarNumeroCej(DocumentoCej.dni, ''), 'Obligatorio');
    expect(validarNumeroCej(DocumentoCej.ce, '001234567'), isNull);

    expect(leerFechaCorta('05/03/1990'), DateTime(1990, 3, 5));
    expect(leerFechaCorta('31/02/2020'), isNull);
    expect(validarFechaPasada('05/03/1990', hoy: hoy), isNull);
    expect(validarFechaPasada('05/03/90', hoy: hoy), isNotNull);
    expect(validarFechaPasada('24/12/2026', hoy: hoy), 'Es una fecha futura');
    expect(
      validarFechaPasada('01/01/1980', despuesDe: DateTime(1990), motivo: 'Es anterior al nacimiento', hoy: hoy),
      'Es anterior al nacimiento',
    );
  });

  test('la fecha lleva las barras sola mientras se escribe', () {
    String escribir(String teclas) {
      var v = TextEditingValue.empty;
      for (final t in teclas.split('')) {
        final texto = v.text + t;
        v = const FormatoFecha().formatEditUpdate(
          v,
          TextEditingValue(
            text: texto,
            selection: TextSelection.collapsed(offset: texto.length),
          ),
        );
      }
      return v.text;
    }

    expect(escribir('05031990'), '05/03/1990');
    expect(escribir('05/03/1990'), '05/03/1990');
    expect(escribir('5/3/1990'), '05/03/1990');
    expect(escribir('5-3-1990'), '05/03/1990');
    expect(escribir('050319901'), '05/03/1990');

    TextEditingValue v(String s) => TextEditingValue(
      text: s,
      selection: TextSelection.collapsed(offset: s.length),
    );
    // Pegada entera, y al borrar no se vuelven a poner las barras.
    expect(const FormatoFecha().formatEditUpdate(TextEditingValue.empty, v('5/3/1990')).text, '05/03/1990');
    expect(const FormatoFecha().formatEditUpdate(v('05/0'), v('05/')).text, '05/');
  });
}
