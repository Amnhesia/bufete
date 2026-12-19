/// Importes en letras, como se escriben en minutas y contratos:
/// 1250.5 → "MIL DOSCIENTOS CINCUENTA Y 50/100 SOLES".
String importeEnLetras(num importe, {String moneda = 'SOLES'}) {
  final centimos = (importe * 100).round();
  final entero = centimos ~/ 100;
  final resto = (centimos % 100).toString().padLeft(2, '0');
  return '${numeroEnLetras(entero)} Y $resto/100 $moneda';
}

const _unidades = [
  'CERO', 'UNO', 'DOS', 'TRES', 'CUATRO', 'CINCO', 'SEIS', 'SIETE', 'OCHO', 'NUEVE', 'DIEZ',
  'ONCE', 'DOCE', 'TRECE', 'CATORCE', 'QUINCE', 'DIECISÉIS', 'DIECISIETE', 'DIECIOCHO',
  'DIECINUEVE', 'VEINTE', 'VEINTIUNO', 'VEINTIDÓS', 'VEINTITRÉS', 'VEINTICUATRO',
  'VEINTICINCO', 'VEINTISÉIS', 'VEINTISIETE', 'VEINTIOCHO', 'VEINTINUEVE',
];
const _decenas = [
  '', '', '', 'TREINTA', 'CUARENTA', 'CINCUENTA', 'SESENTA', 'SETENTA', 'OCHENTA', 'NOVENTA',
];
const _centenas = [
  '', 'CIENTO', 'DOSCIENTOS', 'TRESCIENTOS', 'CUATROCIENTOS', 'QUINIENTOS', 'SEISCIENTOS',
  'SETECIENTOS', 'OCHOCIENTOS', 'NOVECIENTOS',
];

String _menorDeMil(int n) {
  if (n == 100) return 'CIEN';
  final c = n ~/ 100;
  final r = n % 100;
  final partes = <String>[];
  if (c > 0) partes.add(_centenas[c]);
  if (r > 0) {
    if (r < 30) {
      partes.add(_unidades[r]);
    } else {
      final d = _decenas[r ~/ 10];
      partes.add(r % 10 == 0 ? d : '$d Y ${_unidades[r % 10]}');
    }
  }
  return partes.join(' ');
}

/// "UNO" se apocopa delante de MIL y de MILLÓN: VEINTIÚN MIL, UN MILLÓN.
String _apocope(String s) {
  if (s.endsWith('VEINTIUNO')) return '${s.substring(0, s.length - 9)}VEINTIÚN';
  if (s.endsWith('UNO')) return '${s.substring(0, s.length - 3)}UN';
  return s;
}

String numeroEnLetras(int n) {
  if (n < 0) return 'MENOS ${numeroEnLetras(-n)}';
  if (n == 0) return 'CERO';
  final partes = <String>[];
  final millones = n ~/ 1000000;
  final miles = (n % 1000000) ~/ 1000;
  final resto = n % 1000;
  if (millones > 0) {
    partes.add(millones == 1 ? 'UN MILLÓN' : '${_apocope(numeroEnLetras(millones))} MILLONES');
  }
  if (miles > 0) partes.add(miles == 1 ? 'MIL' : '${_apocope(_menorDeMil(miles))} MIL');
  if (resto > 0) partes.add(_menorDeMil(resto));
  return partes.join(' ');
}
