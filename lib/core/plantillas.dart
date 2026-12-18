import 'package:intl/intl.dart';

enum TipoCampo {
  texto,
  parrafo,
  fecha,
  numero,
  moneda;

  static TipoCampo desde(String? s) =>
      values.firstWhere((t) => t.name == s, orElse: () => TipoCampo.texto);
}

class CampoPlantilla {
  const CampoPlantilla(this.clave, this.tipo);

  final String clave;
  final TipoCampo tipo;

  /// Los campos con punto (`cliente.nombre`) se rellenan desde el expediente.
  bool get automatico => clave.contains('.');

  String get etiqueta {
    final base = clave.split('.').last.replaceAll('_', ' ');
    if (base.isEmpty) return clave;
    final grupo = clave.contains('.') ? clave.split('.').first : null;
    final texto = base[0].toUpperCase() + base.substring(1);
    return grupo == null ? texto : '$texto ($grupo)';
  }
}

/// Marcadores con la forma `{{clave}}` o `{{clave:tipo}}`.
final _marcador = RegExp(r'\{\{\s*([\p{L}\p{N}_.]+)(?:\s*:\s*(\w+))?\s*\}\}', unicode: true);
final _pendiente = RegExp(r'\[([\p{L}\p{N}_.]+)\]', unicode: true);

final _fechaEscrito = DateFormat("d 'de' MMMM 'de' y", 'es');
final _numero = NumberFormat.decimalPattern('es');
final _moneda = NumberFormat.currency(locale: 'es', symbol: '€');

/// Campos de la plantilla en orden de aparición, sin repetir.
List<CampoPlantilla> camposDe(String cuerpo) {
  final vistos = <String>{};
  final campos = <CampoPlantilla>[];
  for (final m in _marcador.allMatches(cuerpo)) {
    final clave = m.group(1)!;
    if (vistos.add(clave)) {
      campos.add(CampoPlantilla(clave, TipoCampo.desde(m.group(2))));
    }
  }
  return campos;
}

String formatearValor(String valor, TipoCampo tipo) {
  if (valor.isEmpty) return valor;
  switch (tipo) {
    case TipoCampo.fecha:
      final d = DateTime.tryParse(valor);
      return d == null ? valor : _fechaEscrito.format(d);
    case TipoCampo.numero:
    case TipoCampo.moneda:
      final n = num.tryParse(valor.replaceAll(',', '.'));
      if (n == null) return valor;
      return tipo == TipoCampo.moneda ? _moneda.format(n) : _numero.format(n);
    case TipoCampo.texto:
    case TipoCampo.parrafo:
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
Iterable<String> pendientes(String texto) =>
    _pendiente.allMatches(texto).map((m) => m.group(1)!);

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
