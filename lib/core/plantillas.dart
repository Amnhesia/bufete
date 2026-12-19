import 'package:intl/intl.dart';

import 'letras.dart';

enum TipoCampo {
  texto,
  parrafo,
  fecha,
  numero,
  moneda,

  /// Importe en letras: MIL DOSCIENTOS Y 00/100 SOLES.
  letras,

  /// Documento con consulta automática (RENIEC / SUNAT).
  dni,
  ruc;

  static TipoCampo desde(String? s) =>
      values.firstWhere((t) => t.name == s, orElse: () => TipoCampo.texto);

  bool get esNumerico => this == numero || this == moneda || this == letras;
  bool get consultable => this == dni || this == ruc;
}

class CampoPlantilla {
  const CampoPlantilla(this.clave, this.tipo);

  final String clave;
  final TipoCampo tipo;

  /// Los campos con punto (`cliente.nombre`) se rellenan desde el expediente.
  bool get automatico => clave.contains('.');

  /// Prefijo que comparten los campos que completa una consulta de documento:
  /// `vendedor_dni` → `vendedor` (rellena `vendedor_nombre`, `vendedor_domicilio`…).
  String get base => clave.replaceFirst(RegExp(r'_(dni|ruc|documento)$'), '');

  /// Parte a la que pertenece el dato (`vendedor` en `vendedor_estado_civil`),
  /// para agrupar en el formulario los datos de cada interviniente.
  String? get grupo {
    if (automatico) return null;
    for (final s in _sufijos.keys) {
      if (clave.endsWith('_$s') && clave.length > s.length + 1) return clave.substring(0, clave.length - s.length - 1);
    }
    return null;
  }

  /// Etiqueta dentro de su grupo: «Estado civil».
  String get etiquetaCorta => grupo == null ? etiqueta : _sufijos[clave.substring(grupo!.length + 1)]!;

  /// Nombre legible del grupo: `socio_1` → «Socio 1».
  static String nombreGrupo(String g) => _legible(g);

  String get etiqueta {
    final partes = clave.split('.');
    final texto = _legible(partes.last);
    if (texto.isEmpty) return clave;
    return partes.length > 1 ? '$texto (${partes.first})' : texto;
  }
}

const _sufijos = {
  'dni': 'DNI',
  'ruc': 'RUC',
  'documento': 'Documento',
  'nombre': 'Nombre completo',
  'razon_social': 'Razón social',
  'razón_social': 'Razón social',
  'domicilio': 'Domicilio',
  'ocupacion': 'Ocupación',
  'ocupación': 'Ocupación',
  'estado_civil': 'Estado civil',
  'representante': 'Representante legal',
  'nacionalidad': 'Nacionalidad',
};

/// Palabra completa; `\b` no reconoce las letras con tilde como parte de ella.
RegExp _palabra(String p) => RegExp('(?<![\\p{L}\\p{N}])$p(?![\\p{L}\\p{N}])', unicode: true);

final _correcciones = [
  (_palabra('dni'), 'DNI'),
  (_palabra('ruc'), 'RUC'),
  (_palabra('n'), 'N°'),
  (_palabra('ocupacion'), 'ocupación'),
  (_palabra('razon social'), 'razón social'),
];

String _legible(String clave) {
  var texto = clave.replaceAll('_', ' ').trim();
  for (final (patron, valor) in _correcciones) {
    texto = texto.replaceAll(patron, valor);
  }
  if (texto.isEmpty) return texto;
  return texto[0].toUpperCase() + texto.substring(1);
}

/// Marcadores con la forma `{{clave}}` o `{{clave:tipo}}`.
final _marcador = RegExp(r'\{\{\s*([\p{L}\p{N}_.]+)(?:\s*:\s*(\w+))?\s*\}\}', unicode: true);
final _pendiente = RegExp(r'\[([\p{L}\p{N}_.]+)\]', unicode: true);

final _fechaEscrito = DateFormat("d 'de' MMMM 'de' y", 'es');
final _numero = NumberFormat('#,##0.##', 'en_US');
final _importe = NumberFormat('#,##0.00', 'en_US');

/// Campos de la plantilla en orden de aparición, sin repetir.
List<CampoPlantilla> camposDe(String cuerpo) {
  final vistos = <String>{};
  final campos = <CampoPlantilla>[];
  for (final m in _marcador.allMatches(cuerpo)) {
    final clave = m.group(1)!;
    if (vistos.add(clave)) campos.add(CampoPlantilla(clave, TipoCampo.desde(m.group(2))));
  }
  return campos;
}

/// Lee importes como se escriben en Perú (1,250.50) y también 1250,50.
num? leerNumero(String valor) {
  var s = valor.replaceAll(RegExp(r'[^\d.,-]'), '');
  final comaDecimal = !s.contains('.') && ','.allMatches(s).length == 1 && RegExp(r',\d{1,2}$').hasMatch(s);
  if (comaDecimal) s = s.replaceAll(',', '.');
  return num.tryParse(s.replaceAll(',', ''));
}

String formatearValor(String valor, TipoCampo tipo) {
  if (valor.isEmpty) return valor;
  switch (tipo) {
    case TipoCampo.fecha:
      final d = DateTime.tryParse(valor);
      return d == null ? valor : _fechaEscrito.format(d);
    case TipoCampo.numero:
      final n = leerNumero(valor);
      return n == null ? valor : _numero.format(n);
    case TipoCampo.moneda:
      final n = leerNumero(valor);
      return n == null ? valor : _importe.format(n);
    case TipoCampo.letras:
      final n = leerNumero(valor);
      return n == null ? valor : importeEnLetras(n);
    case TipoCampo.texto:
    case TipoCampo.parrafo:
    case TipoCampo.dni:
    case TipoCampo.ruc:
      return valor;
  }
}

/// Sustituye los marcadores. Los que no tienen valor quedan como `[clave]`
/// para que salten a la vista al revisar el escrito.
String rellenar(String cuerpo, Map<String, String> valores) {
  return cuerpo.replaceAllMapped(_marcador, (m) {
    final clave = m.group(1)!;
    final valor = valores[clave]?.trim() ?? '';
    if (valor.isEmpty) return '[$clave]';
    return formatearValor(valor, TipoCampo.desde(m.group(2)));
  });
}

/// Claves sin rellenar en un texto ya procesado por [rellenar].
Iterable<String> pendientes(String texto) => _pendiente.allMatches(texto).map((m) => m.group(1)!);

/// Trozos del texto: `(true, '[clave]')` para lo pendiente, `(false, texto)` para el resto.
Iterable<(bool, String)> trocear(String texto) sync* {
  var desde = 0;
  for (final m in _pendiente.allMatches(texto)) {
    if (m.start > desde) yield (false, texto.substring(desde, m.start));
    yield (true, m.group(0)!);
    desde = m.end;
  }
  if (desde < texto.length) yield (false, texto.substring(desde));
}
