/// Ayudas para la Consulta de Expedientes Judiciales (CEJ) del Poder Judicial.
///
/// El CEJ no tiene una API pública y pide resolver un captcha en cada
/// consulta, así que la aplicación no entra por su cuenta: descompone el
/// número de expediente para rellenar el formulario, la persona escribe el
/// captcha, y se lee el detalle que devuelve la página (lo trae el complemento
/// del navegador o se pega a mano).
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

  String get distritoNombre => distritoJudicial(distrito) ?? 'Distrito $distrito';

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

/// Distritos judiciales por los dos primeros dígitos del código. Los otros dos
/// son la sede: 1001 es la ciudad del Cusco y 1007, Sicuani.
const _distritos = {
  '01': 'Amazonas',
  '02': 'Áncash',
  '03': 'Apurímac',
  '04': 'Arequipa',
  '05': 'Ayacucho',
  '06': 'Cajamarca',
  '07': 'Callao',
  '08': 'Cañete',
  '09': 'Lima Norte',
  '10': 'Cusco',
  '11': 'Huancavelica',
  '12': 'Huánuco',
  '13': 'Huaura',
  '14': 'Ica',
  '15': 'Junín',
  '16': 'La Libertad',
  '17': 'Lambayeque',
  '18': 'Lima',
  '19': 'Loreto',
  '20': 'Piura',
  '21': 'Puno',
  '22': 'San Martín',
  '23': 'Tacna',
  '24': 'Ucayali',
  '25': 'Santa',
  '26': 'Tumbes',
  '27': 'Madre de Dios',
  '28': 'Moquegua',
  '29': 'Pasco',
  '30': 'Lima Sur',
  '31': 'Sullana',
  '32': 'Lima Este',
  '33': 'Puente Piedra - Ventanilla',
  '34': 'Selva Central',
};

/// Chanchamayo se numeró dentro de Junín hasta que tuvo corte propia.
const _sedesTrasladadas = {'1505': 'Selva Central'};

/// Nombre del distrito judicial de un código de cuatro dígitos; null si no se
/// conoce (los de la justicia penal nacional, por ejemplo).
String? distritoJudicial(String codigo) =>
    _sedesTrasladadas[codigo] ?? (codigo.length == 4 ? _distritos[codigo.substring(0, 2)] : null);

/// Un movimiento del expediente tal como aparece en el CEJ.
class MovimientoCej {
  const MovimientoCej({
    required this.fecha,
    this.resolucion,
    this.tipoNotificacion,
    this.acto,
    this.fojas,
    this.sumilla,
    this.sumillaPrevia,
    this.descripcion,
    this.proveido,
    this.ingreso = false,
  });

  final DateTime fecha;
  final String? resolucion;
  final String? tipoNotificacion;
  final String? acto;
  final String? fojas;
  final String? sumilla;

  /// Cómo se leyó la sumilla en versiones anteriores, si era distinta.
  final String? sumillaPrevia;
  final String? descripcion;
  final DateTime? proveido;

  /// Trae «Fecha de Ingreso» en lugar de «Fecha de Resolución»: lo presentó
  /// una de las partes.
  final bool ingreso;

  bool get esEscrito => ingreso || (acto ?? '').toLowerCase().startsWith('escrito');

  /// Identificador estable para no importar dos veces el mismo movimiento.
  ///
  /// El número de resolución de un escrito no cuenta: el CEJ lo completa
  /// después, cuando el juzgado lo provee, y el escrito sigue siendo el mismo.
  String get clave => _huella(esEscrito ? null : resolucion, sumilla);

  /// Las claves con las que pudo registrarse: la de ahora, la que tenía un
  /// escrito cuando su número de resolución sí contaba y las de la sumilla como
  /// se leía antes.
  List<String> get claves => [
    for (final s in [sumilla, ?sumillaPrevia]) ...[
      _huella(esEscrito ? null : resolucion, s),
      if (esEscrito && resolucion != null) _huella(resolucion, s),
    ],
  ];

  /// Si ya está entre las claves [registradas].
  bool registradoEn(Set<String> registradas) => claves.any(registradas.contains);

  String _huella(String? resolucion, String? sumilla) {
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

/// «2026-12-15 Res. TRES AUTO.pdf».
String nombreDocumentoCej(MovimientoCej m, String extension) => '${_nombreDocumento(m, m.resolucion)}.$extension';

/// Los nombres, sin extensión, con los que pudo guardarse el archivo de [m]:
/// el CEJ numera un escrito cuando el juzgado lo provee.
Set<String> nombresDocumentoCej(MovimientoCej m) => {
      _nombreDocumento(m, m.resolucion),
      if (m.esEscrito) _nombreDocumento(m, null),
    };

String _nombreDocumento(MovimientoCej m, String? res) {
  final nombre = [
    m.fecha.toIso8601String().substring(0, 10),
    if (res != null) res.toLowerCase().startsWith('res') ? res : 'Res. $res',
    m.acto ?? 'Documento',
  ].join(' ');
  return nombre.length > 120 ? nombre.substring(0, 120).trimRight() : nombre;
}

/// «ARCHIVO DEFINITIVO», «CONCLUIDO»…
bool archivadoEnCej(String? estado) => RegExp('archiv|conclui', caseSensitive: false).hasMatch(estado ?? '');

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

  /// «EN TRÁMITE · POSTULATORIA».
  String? get situacion {
    final partes = {?estado, ?etapa};
    return partes.isEmpty ? null : partes.join(' · ');
  }

  /// El Poder Judicial lo da por terminado.
  bool get archivado => archivadoEnCej(estado);

  bool get vacia => movimientos.isEmpty && cabecera.isEmpty;
}

/// Etiquetas del CEJ y el campo al que corresponden. El asterisco es una letra
/// con tilde o un signo: el CEJ no la envía siempre igual («Resolución»,
/// «ResoluciÃ³n», «Resoluci?n»).
const _etiquetasMovimiento = {
  'fecha de resoluci*n': 'fecha',
  'fecha de ingreso': 'ingreso',
  'resoluci*n': 'resolucion',
  'tipo de notificaci*n': 'notificacion',
  'acto': 'acto',
  'fojas': 'fojas',
  'folios': 'fojas',
  'fojas/folios': 'fojas',
  'prove*do': 'proveido',
  'sumilla': 'sumilla',
  'descripci*n de usuario': 'descripcion',
  'descargado/notificado': null,
  'descargado': null,
  // Las cédulas de cada resolución: no son datos del movimiento.
  'destinatario': null,
  'anexo(s)': null,
  'fecha de env*o': null,
  'forma de entrega': null,
};

const _etiquetasCabecera = {
  'expediente n*': 'expediente',
  'expediente': 'expediente',
  '*rgano jurisdiccional': 'organo',
  'distrito judicial': 'distrito',
  'juez': 'juez',
  'especialista legal': 'especialista',
  'fecha de inicio': 'inicio',
  'proceso': 'proceso',
  'observaci*n': null,
  'especialidad': 'especialidad',
  'materia(s)': 'materia',
  'materia': 'materia',
  'estado': 'estado',
  'etapa procesal': 'etapa',
  'fecha conclusi*n': 'conclusion',
  'ubicaci*n': 'ubicacion',
  'motivo conclusi*n': null,
};

final _etiquetas = [
  for (final (tabla, movimiento) in [(_etiquetasMovimiento, true), (_etiquetasCabecera, false)])
    for (final MapEntry(key: nombre, value: campo) in tabla.entries)
      (
        patron: RegExp(
          '^${RegExp.escape(nombre).replaceAll(r'\*', r'[^\s:]{0,5}')}\\s*(?::(.*))?\$'.replaceAll(' ', r'\s+'),
          caseSensitive: false,
        ),
        campo: campo,
        movimiento: movimiento,
      ),
];

// Los bytes de una letra con tilde, leídos por separado.
const _windows1252 = {'‘': 0x91, '’': 0x92, '“': 0x93, '”': 0x94, '‰': 0x89, 'š': 0x9A, 'œ': 0x9C};
final _dobleCodificacion = RegExp('([ÂÃ])([\u0080-\u00BF‘’“”‰šœ])');
final _invisibles = RegExp('[\u00AD\u200B-\u200F\u2060\uFEFF]');

/// El texto sin letras mal codificadas («Ã³» por «ó») ni caracteres invisibles.
String _sano(String s) => s
    .replaceAllMapped(_dobleCodificacion, (m) {
      final segundo = _windows1252[m[2]!] ?? m[2]!.codeUnitAt(0);
      return String.fromCharCode((m[1] == 'Ã' ? 0xC0 : 0x80) | segundo & 0x3F);
    })
    .replaceAll(_invisibles, '');

final _fecha = RegExp(r'\b(\d{1,2})[/.-](\d{1,2})[/.-](\d{4})(?:\s+(\d{1,2}):(\d{2}))?');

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

/// La sumilla como se leía antes, para reconocer lo ya registrado.
const _previa = 'sumilla previa';

String? _limpio(String? s) {
  final v = s?.replaceAll(RegExp(r'\s+'), ' ').trim();
  // El CEJ escribe «-------» cuando no hay dato.
  return v == null || v.isEmpty || RegExp(r'^[-–—\s]+$').hasMatch(v) ? null : v;
}

/// Lee el texto copiado de la página del CEJ (Ctrl+A, Ctrl+C sobre el
/// detalle del expediente). Admite que cada etiqueta y su valor vengan en la
/// misma línea («Acto: DECRETO») o en líneas separadas.
LecturaCej leerTextoCej(String texto) {
  // Las tablas copiadas del navegador separan las celdas con tabuladores.
  final lineas = _sano(texto)
      .replaceAll('\r', '')
      .split(RegExp(r'[\n\t]'))
      .map((l) => l.replaceAll('\u00a0', ' ').trim())
      .where((l) => l.isNotEmpty)
      .toList();

  /// Etiqueta al principio de la línea, seguida de «:» o del final de línea.
  ({String? campo, String? valor, bool movimiento})? etiqueta(String linea) {
    for (final e in _etiquetas) {
      if (e.patron.firstMatch(linea) case final m?) {
        return (campo: e.campo, valor: _limpio(m[1]), movimiento: e.movimiento);
      }
    }
    return null;
  }

  const fechas = {'fecha', 'ingreso'};
  final cabecera = <String, String>{};
  final movimientos = <MovimientoCej>[];
  Map<String, String>? actual;
  String? abierta;

  void cerrar() {
    final m = actual;
    actual = null;
    if (m == null) return;
    final resuelto = _leerFecha(m['fecha']), ingresado = _leerFecha(m['ingreso']);
    final escrito = ingresado != null && (resuelto == null || (m['acto'] ?? '').toLowerCase().startsWith('escrito'));
    final fecha = escrito ? ingresado : resuelto;
    if (fecha == null || m.keys.every(fechas.contains)) return;
    movimientos.add(MovimientoCej(
      fecha: fecha,
      ingreso: escrito,
      resolucion: m['resolucion'],
      tipoNotificacion: m['notificacion'],
      acto: m['acto'],
      fojas: m['fojas'],
      sumilla: m['sumilla'],
      sumillaPrevia: m[_previa] == m['sumilla'] ? null : m[_previa],
      descripcion: m['descripcion'],
      proveido: _leerFecha(m['proveido']),
    ));
  }

  // Antes se pegaba a la sumilla todo lo que venía detrás, también las cédulas.
  void anotarPrevia(String linea) {
    final m = actual;
    if (m != null && m.containsKey('sumilla') && !linea.contains(':')) {
      m[_previa] = _limpio('${m[_previa] ?? m['sumilla']} $linea')!;
    }
  }

  for (var i = 0; i < lineas.length; i++) {
    final e = etiqueta(lineas[i]);
    if (e == null) {
      // Continuación de una sumilla larga.
      final m = actual;
      if (m != null && m.containsKey('sumilla') && !lineas[i].contains(':')) {
        anotarPrevia(lineas[i]);
        if (abierta == 'sumilla') m['sumilla'] = _limpio('${m['sumilla']} ${lineas[i]}')!;
      }
      continue;
    }
    abierta = e.campo;
    var valor = e.valor;
    if (valor == null && i + 1 < lineas.length && etiqueta(lineas[i + 1]) == null) {
      valor = _limpio(lineas[++i]);
      if (e.campo == null && valor != null) anotarPrevia(valor);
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

/// Un movimiento tal como lo envía el complemento: el texto de su recuadro y
/// si trae un documento para descargar.
typedef BloqueCej = ({String texto, bool documento});

/// Lo que trae el complemento. [origen] dice de qué recuadro salió cada
/// movimiento de la lectura, y [conDocumento], cuáles se pueden descargar.
class DetalleCej {
  const DetalleCej(this.lectura, {this.origen = const {}, this.conDocumento = const {}, this.sinLeer = const []});

  final LecturaCej lectura;

  /// Los recuadros que no se entendieron. Hay que decirlo: puede faltar una
  /// resolución.
  final List<BloqueCej> sinLeer;

  /// Clave del movimiento → posición de su recuadro en la página.
  final Map<String, int> origen;
  final Set<int> conDocumento;

  /// Las claves de los movimientos con documento; nulo si no se sabe, porque
  /// la página se leyó como texto.
  Set<String>? get conArchivo => origen.isEmpty
      ? null
      : {
          for (final m in lectura.movimientos)
            if (documentoDe(m) != null) m.clave,
        };

  /// La misma lectura, con el botón en los recuadros [indices].
  DetalleCej conBotonEn(Set<int> indices) => DetalleCej(lectura, origen: origen, conDocumento: indices, sinLeer: sinLeer);

  /// Posición del recuadro de [m], si tiene documento.
  int? documentoDe(MovimientoCej m) {
    final i = origen[m.clave];
    return i != null && conDocumento.contains(i) ? i : null;
  }
}

/// Lee el detalle del expediente enviado por el complemento. Cada recuadro se
/// lee por separado, así un campo raro en uno no estropea a los demás. Si no
/// llegan recuadros (el CEJ cambió de diseño), se lee [pagina] como si se
/// hubiera pegado.
DetalleCej leerDetalleCej({required String cabecera, List<BloqueCej> bloques = const [], String pagina = ''}) {
  if (bloques.isEmpty) return DetalleCej(leerTextoCej(pagina.trim().isEmpty ? cabecera : pagina));
  final origen = <String, int>{};
  final conDocumento = <int>{};
  final movimientos = <MovimientoCej>[];
  final sinLeer = <BloqueCej>[];
  for (final (i, b) in bloques.indexed) {
    final m = leerTextoCej(b.texto).movimientos.firstOrNull ?? _leerComoSea(b.texto);
    if (m == null) {
      sinLeer.add(b);
      continue;
    }
    if (origen[m.clave] case final previo?) {
      // El mismo movimiento repetido: vale el recuadro que trae el archivo.
      if (b.documento && !conDocumento.contains(previo)) {
        origen[m.clave] = i;
        conDocumento.add(i);
      }
      continue;
    }
    origen[m.clave] = i;
    if (b.documento) conDocumento.add(i);
    movimientos.add(m);
  }
  movimientos.sort((a, b) => b.fecha.compareTo(a.fecha));
  return DetalleCej(
    LecturaCej(movimientos: movimientos, cabecera: leerTextoCej(cabecera).cabecera),
    origen: origen,
    conDocumento: conDocumento,
    sinLeer: sinLeer,
  );
}

/// Con cada valor en la línea de su etiqueta, si venían en líneas separadas.
String _enPares(String texto) => texto.contains('\t') ? texto : texto.replaceAll(RegExp(r':\s*\n'), ':\t');

/// Un recuadro cuya fecha no lleva ninguna de las etiquetas conocidas: vale la
/// de la primera que empiece por «Fecha» o, si no hay, la primera casilla que
/// sea una fecha. Las de las cédulas, que van al final, no cuentan.
MovimientoCej? _leerComoSea(String texto) {
  final pares = [
    for (final l in _enPares(_sano(texto)).split('\n'))
      if (l.split('\t') case [final nombre, ...final valor]) (nombre.trim().toLowerCase(), valor.join(' ')),
  ];
  final suyos = pares.takeWhile((p) => !RegExp('^(destinatario|anexo|fecha de env)').hasMatch(p.$1)).toList();
  DateTime? sola(String s) => s.trim().length > 20 ? null : _leerFecha(s);
  final fecha = [
    ...suyos.where((p) => p.$1.startsWith('fecha')),
    ...suyos,
  ].map((p) => sola(p.$2)).nonNulls.firstOrNull;
  if (fecha == null) return null;
  String dos(int n) => '$n'.padLeft(2, '0');
  final m = leerTextoCej(
    'Fecha de Resolución:\t${dos(fecha.day)}/${dos(fecha.month)}/${fecha.year} ${dos(fecha.hour)}:${dos(fecha.minute)}\n'
    '$texto',
  ).movimientos.firstOrNull;
  return m?.acto == null && m?.sumilla == null ? null : m;
}

/// Las etiquetas de un recuadro, sin sus valores: para saber qué cambió en el
/// CEJ. Lo que no es una letra corriente va con su código.
String etiquetasDe(String texto) => [
  for (final l in _enPares(texto).split('\n').take(30))
    if (l.contains('\t'))
      l
          .split('\t')
          .first
          .replaceAllMapped(RegExp(r'[^\x20-\x7E]'), (m) => '<${m[0]!.codeUnitAt(0).toRadixString(16)}>'),
].join(' | ');

const _particulas = {'de', 'del', 'la', 'las', 'los', 'san', 'santa', 'y', 'e', 'da', 'dos', 'van', 'von'};
final _formaSocietaria = RegExp(
  r'[\s,]+(s\.?\s?a\.?(\s?[ac]\.?)?|s\.?\s?r\.?\s?l(tda)?\.?|e\.?\s?i\.?\s?r\.?\s?l\.?|s\.?\s?c\.?\s?r\.?\s?l\.?|s\.?\s?a\.?\s?s\.?|ltda\.?)$',
  caseSensitive: false,
);
final _institucion = RegExp(
  r'\b(banco|caja|cooperativa|municipalidad|ministerio|superintendencia|asociaci[oó]n|junta|empresa|universidad|'
  r'gobierno|poder|instituto|compañ[ií]a|constructora|inversiones|transportes|seguridad|fondo|corporaci[oó]n|grupo)\b',
  caseSensitive: false,
);

/// Con qué buscar en la casilla «Parte» del CEJ, que es obligatoria: los dos
/// apellidos de una persona (el CEJ pide «paterno y materno») o el comienzo de
/// una razón social, en mayúsculas y sin tildes, como los escribe el Poder
/// Judicial.
String parteCej(String nombre, {bool empresa = false}) {
  final limpio = nombre.replaceAll(RegExp(r'\s+'), ' ').trim();
  final sinForma = limpio.replaceFirst(_formaSocietaria, '');
  final palabras = sinForma.replaceAll(RegExp(r'[,;:"“”«»()]'), ' ').split(' ').where((p) => p.isNotEmpty).toList();
  if (palabras.isEmpty) return '';
  bool particula(String p) => _particulas.contains(p.toLowerCase());

  final Iterable<String> elegidas;
  if (empresa || sinForma != limpio || _institucion.hasMatch(limpio)) {
    final tres = palabras.take(3).toList();
    while (tres.length > 1 && particula(tres.last)) {
      tres.removeLast();
    }
    elegidas = tres;
  } else {
    // «María de la Cruz Torres»: las partículas van con el apellido que sigue.
    final unidades = <List<String>>[];
    var abierta = false;
    for (final p in palabras) {
      abierta ? unidades.last.add(p) : unidades.add([p]);
      abierta = particula(p);
    }
    elegidas = unidades.skip(unidades.length < 3 ? unidades.length - 1 : unidades.length - 2).expand((u) => u);
  }
  return _sinTildes(elegidas.join(' '));
}

/// En mayúsculas y sin tildes; la Ñ se conserva.
String _sinTildes(String s) {
  const tildes = {'Á': 'A', 'É': 'E', 'Í': 'I', 'Ó': 'O', 'Ú': 'U', 'Ü': 'U'};
  return s.toUpperCase().replaceAllMapped(RegExp('[ÁÉÍÓÚÜ]'), (m) => tildes[m[0]]!);
}

/// El dato del CEJ, si de verdad dice algo distinto del que ya hay: «GUTIERREZ
/// LIRA, RENZO» y «Renzo Gutiérrez Lira» son la misma persona.
String? distintoDelCej(String? delCej, String? actual) {
  if (delCej == null) return null;
  String base(String s) =>
      (_sinTildes(s).split(RegExp(r'[^0-9A-ZÑ°]+'))..removeWhere((p) => p.isEmpty)..sort()).join(' ');
  return base(delCej) == base(actual ?? '') ? null : delCej;
}
