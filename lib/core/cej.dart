/// Ayudas para la Consulta de Expedientes Judiciales (CEJ) del Poder Judicial.
///
/// El CEJ no tiene una API pública y pide resolver un captcha en cada
/// consulta, así que la aplicación no entra por su cuenta: descompone el
/// número de expediente para rellenar el formulario y lee el texto de los
/// movimientos que el usuario copia de la página.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

const urlCej = 'https://cej.pj.gob.pe/cej/forms/busquedaform.html';

/// Número de expediente judicial: `00123-2026-0-1801-JR-CI-05`.
class NumeroCej {
  const NumeroCej({
    required this.numero,
    required this.anio,
    required this.incidente,
    required this.distrito,
    required this.organo,
    required this.especialidad,
    required this.juzgado,
  });

  final String numero;
  final String anio;
  final String incidente;

  /// Código del distrito judicial (1801 = Lima).
  final String distrito;

  /// JR juzgado especializado o mixto, JP paz letrado, SP sala superior…
  final String organo;

  /// CI civil, LA laboral, FC familia civil, PE penal, CA contencioso…
  final String especialidad;
  final String juzgado;

  static final _patron = RegExp(
      r'(\d{1,5})\s*-\s*(\d{4})\s*-\s*(\d{1,3})\s*-\s*(\d{4})\s*-\s*([A-Za-z]{2})\s*-\s*([A-Za-z]{2})\s*-\s*(\d{1,2})');

  static NumeroCej? leer(String? texto) {
    if (texto == null) return null;
    final m = _patron.firstMatch(texto);
    if (m == null) return null;
    return NumeroCej(
      numero: m.group(1)!.padLeft(5, '0'),
      anio: m.group(2)!,
      incidente: m.group(3)!,
      distrito: m.group(4)!,
      organo: m.group(5)!.toUpperCase(),
      especialidad: m.group(6)!.toUpperCase(),
      juzgado: m.group(7)!.padLeft(2, '0'),
    );
  }

  String get distritoNombre => distritosJudiciales[distrito] ?? 'Distrito $distrito';

  String get organoNombre => switch (organo) {
        'JR' => 'Juzgado especializado o mixto',
        'JP' => 'Juzgado de paz letrado',
        'JM' => 'Juzgado mixto',
        'SP' => 'Sala superior',
        'SU' => 'Sala suprema',
        'JX' => 'Juzgado de investigación preparatoria',
        'JT' => 'Juzgado de trabajo',
        _ => organo,
      };

  String get especialidadNombre => switch (especialidad) {
        'CI' => 'Civil',
        'CO' => 'Comercial',
        'LA' => 'Laboral',
        'FC' => 'Familia civil',
        'FP' => 'Familia penal',
        'FT' => 'Familia tutelar',
        'FA' => 'Familia',
        'PE' => 'Penal',
        'CA' => 'Contencioso administrativo',
        'DC' => 'Constitucional',
        'CT' => 'Contencioso tributario',
        _ => especialidad,
      };

  @override
  String toString() => '$numero-$anio-$incidente-$distrito-$organo-$especialidad-$juzgado';
}

/// Códigos de los distritos judiciales más habituales.
const distritosJudiciales = {
  '0101': 'Amazonas',
  '0201': 'Áncash',
  '0301': 'Apurímac',
  '0401': 'Arequipa',
  '0501': 'Ayacucho',
  '0601': 'Cajamarca',
  '0701': 'Callao',
  '0801': 'Cusco',
  '0901': 'Huancavelica',
  '1001': 'Huánuco',
  '1101': 'Ica',
  '1201': 'Junín',
  '1301': 'La Libertad',
  '1401': 'Lambayeque',
  '1601': 'Loreto',
  '1701': 'Madre de Dios',
  '1801': 'Lima',
  '1817': 'Lima Este',
  '1826': 'Lima Sur',
  '1903': 'Lima Norte',
  '2001': 'Piura',
  '2101': 'Puno',
  '2201': 'San Martín',
  '2301': 'Tacna',
  '2401': 'Tumbes',
  '2501': 'Ucayali',
  '2701': 'Santa',
  '2801': 'Sullana',
  '3001': 'Ventanilla',
  '3101': 'Lima Noroeste',
};

/// Un movimiento del expediente tal como aparece en el CEJ.
class MovimientoCej {
  const MovimientoCej({
    required this.fecha,
    this.resolucion,
    this.tipoNotificacion,
    this.acto,
    this.fojas,
    this.sumilla,
    this.descripcion,
    this.proveido,
  });

  final DateTime fecha;
  final String? resolucion;
  final String? tipoNotificacion;
  final String? acto;
  final String? fojas;
  final String? sumilla;
  final String? descripcion;
  final DateTime? proveido;

  /// Identificador estable para no importar dos veces el mismo movimiento.
  String get clave {
    final base = [
      '${fecha.year}-${fecha.month}-${fecha.day}',
      resolucion,
      acto,
      sumilla,
      descripcion,
    ].map((s) => (s ?? '').toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim()).join('|');
    return 'cej:${sha1.convert(utf8.encode(base)).toString().substring(0, 20)}';
  }

  /// Texto para el historial del expediente.
  String get texto {
    final res = resolucion;
    final cabeza = [
      'CEJ',
      ?acto,
      if (res != null) res.toLowerCase().startsWith('res') ? res : 'Res. $res',
    ].join(' · ');
    final cuerpo = {?sumilla, ?descripcion}.join('. ');
    final r = cuerpo.isEmpty ? cabeza : '$cabeza — $cuerpo';
    return fojas == null ? r : '$r (fojas $fojas)';
  }
}

/// Lo que se pudo leer del texto copiado del CEJ.
class LecturaCej {
  const LecturaCej({this.movimientos = const [], this.cabecera = const {}});

  final List<MovimientoCej> movimientos;

  /// Datos generales del expediente: órgano, juez, especialista, estado…
  final Map<String, String> cabecera;

  String? get expediente => cabecera['expediente'];
  String? get organo => cabecera['organo'];
  String? get especialista => cabecera['especialista'];
  String? get juez => cabecera['juez'];
  String? get estado => cabecera['estado'];
  String? get etapa => cabecera['etapa'];

  bool get vacia => movimientos.isEmpty && cabecera.isEmpty;
}

/// Etiquetas del CEJ y el campo al que corresponden.
const _etiquetasMovimiento = {
  'fecha de resolucion': 'fecha',
  'fecha de resolución': 'fecha',
  'fecha de ingreso': 'ingreso',
  'resolucion': 'resolucion',
  'resolución': 'resolucion',
  'tipo de notificacion': 'notificacion',
  'tipo de notificación': 'notificacion',
  'acto': 'acto',
  'fojas': 'fojas',
  'folios': 'fojas',
  'fojas/folios': 'fojas',
  'proveido': 'proveido',
  'proveído': 'proveido',
  'sumilla': 'sumilla',
  'descripcion de usuario': 'descripcion',
  'descripción de usuario': 'descripcion',
  'descargado/notificado': null,
  'descargado': null,
};

const _etiquetasCabecera = {
  'expediente n°': 'expediente',
  'expediente nº': 'expediente',
  'expediente n.°': 'expediente',
  'expediente': 'expediente',
  'organo jurisdiccional': 'organo',
  'órgano jurisdiccional': 'organo',
  'distrito judicial': 'distrito',
  'juez': 'juez',
  'especialista legal': 'especialista',
  'fecha de inicio': 'inicio',
  'proceso': 'proceso',
  'observacion': null,
  'observación': null,
  'especialidad': 'especialidad',
  'materia(s)': 'materia',
  'materia': 'materia',
  'estado': 'estado',
  'etapa procesal': 'etapa',
  'fecha conclusion': 'conclusion',
  'fecha conclusión': 'conclusion',
  'ubicacion': 'ubicacion',
  'ubicación': 'ubicacion',
  'motivo conclusion': null,
  'motivo conclusión': null,
};

final _fecha = RegExp(r'(\d{1,2})/(\d{1,2})/(\d{4})(?:\s+(\d{1,2}):(\d{2}))?');

DateTime? _leerFecha(String? s) {
  if (s == null) return null;
  final m = _fecha.firstMatch(s);
  if (m == null) return null;
  final d = int.parse(m.group(1)!), mes = int.parse(m.group(2)!), a = int.parse(m.group(3)!);
  if (mes < 1 || mes > 12 || d < 1 || d > 31) return null;
  final f = DateTime(a, mes, d, int.tryParse(m.group(4) ?? '') ?? 12, int.tryParse(m.group(5) ?? '') ?? 0);
  // Fechas imposibles como 31/02 se desbordan al mes siguiente: se descartan.
  return f.month == mes ? f : null;
}

String? _limpio(String? s) {
  final v = s?.replaceAll(RegExp(r'\s+'), ' ').trim();
  return v == null || v.isEmpty || v == '-' || v == '--' ? null : v;
}

/// Lee el texto copiado de la página del CEJ (Ctrl+A, Ctrl+C sobre el
/// detalle del expediente). Admite que cada etiqueta y su valor vengan en la
/// misma línea («Acto: DECRETO») o en líneas separadas.
LecturaCej leerTextoCej(String texto) {
  // Las tablas copiadas del navegador separan las celdas con tabuladores.
  final lineas = texto
      .replaceAll('\r', '')
      .split(RegExp(r'[\n\t]'))
      .map((l) => l.replaceAll('\u00a0', ' ').trim())
      .where((l) => l.isNotEmpty)
      .toList();

  // Etiquetas más largas primero: «fecha de resolución» antes que «resolución».
  final etiquetas = [
    for (final e in _etiquetasMovimiento.entries) (e.key, e.value, true),
    for (final e in _etiquetasCabecera.entries) (e.key, e.value, false),
  ]..sort((a, b) => b.$1.length - a.$1.length);

  /// Etiqueta al principio de la línea, seguida de «:» o del final de línea.
  ({String? campo, String? valor, bool movimiento})? etiqueta(String linea) {
    final l = linea.toLowerCase();
    for (final (k, campo, movimiento) in etiquetas) {
      if (!l.startsWith(k)) continue;
      final resto = linea.substring(k.length).trimLeft();
      if (resto.isEmpty) return (campo: campo, valor: null, movimiento: movimiento);
      if (resto.startsWith(':')) return (campo: campo, valor: _limpio(resto.substring(1)), movimiento: movimiento);
    }
    return null;
  }

  const fechas = {'fecha', 'ingreso'};
  final cabecera = <String, String>{};
  final movimientos = <MovimientoCej>[];
  Map<String, String>? actual;

  void cerrar() {
    final m = actual;
    actual = null;
    if (m == null) return;
    final fecha = _leerFecha(m['fecha']) ?? _leerFecha(m['ingreso']);
    if (fecha == null || m.keys.every(fechas.contains)) return;
    movimientos.add(MovimientoCej(
      fecha: fecha,
      resolucion: m['resolucion'],
      tipoNotificacion: m['notificacion'],
      acto: m['acto'],
      fojas: m['fojas'],
      sumilla: m['sumilla'],
      descripcion: m['descripcion'],
      proveido: _leerFecha(m['proveido']),
    ));
  }

  for (var i = 0; i < lineas.length; i++) {
    final e = etiqueta(lineas[i]);
    if (e == null) {
      // Continuación de una sumilla larga.
      final m = actual;
      if (m != null && m.containsKey('sumilla') && !lineas[i].contains(':')) {
        m['sumilla'] = _limpio('${m['sumilla']} ${lineas[i]}')!;
      }
      continue;
    }
    var valor = e.valor;
    if (valor == null && i + 1 < lineas.length && etiqueta(lineas[i + 1]) == null) {
      valor = _limpio(lineas[++i]);
    }
    final campo = e.campo;
    if (campo == null || valor == null) continue;
    if (!e.movimiento) {
      if (actual == null) cabecera.putIfAbsent(campo, () => valor!);
      continue;
    }
    // Una fecha abre un movimiento nuevo cuando el actual ya tiene esa fecha
    // o ya tiene contenido.
    final m = actual;
    if (fechas.contains(campo) && m != null && (m.containsKey(campo) || !m.keys.every(fechas.contains))) {
      cerrar();
    }
    (actual ??= {})[campo] = valor;
  }
  cerrar();

  // Sin repetidos y del más reciente al más antiguo.
  final vistos = <String>{};
  final unicos = [
    for (final m in movimientos)
      if (vistos.add(m.clave)) m,
  ]..sort((a, b) => b.fecha.compareTo(a.fecha));
  return LecturaCej(movimientos: unicos, cabecera: cabecera);
}
