/// Lectura del lenguaje de las resoluciones: plazos («tercer día», «05 días
/// hábiles»), fechas («quince de enero del dos mil veintisiete») y horas.
///
/// Las sumillas del CEJ se escriben deprisa: con y sin tildes, abreviadas y
/// con erratas. Todo se compara sobre el texto normalizado.
library;

import '../plazos_legales.dart' show Computo;

/// Palabras que se reconocen aunque el CEJ haya perdido una tilde o una eñe y
/// ponga un signo en su lugar («RESOLUCI?N»).
const _vocabulario = [
  'RESOLUCION',
  'APELACION',
  'CASACION',
  'CONCILIACION',
  'CONTESTACION',
  'NOTIFICACION',
  'EJECUCION',
  'LIQUIDACION',
  'EXCEPCION',
  'RECONVENCION',
  'CONTRADICCION',
  'ACUSACION',
  'PRISION',
  'INVESTIGACION',
  'FORMALIZACION',
  'OPOSICION',
  'TASACION',
  'PRESENTACION',
  'REPOSICION',
  'CONVOCATORIA',
  'DIA',
  'DIAS',
  'TERMINO',
  'SEÑALA',
  'SEÑALESE',
  'SEÑALAR',
  'TENGASE',
  'CORRASE',
  'CONCEDASE',
  'REQUIERASE',
  'ADMITASE',
  'ARCHIVESE',
  'NOTIFIQUESE',
  'SUMARISIMO',
  'UNICA',
  'UNICO',
  'MIERCOLES',
  'SABADO',
  'MAÑANA',
  'HABIL',
  'HABILES',
  'PENSION',
  'DECLARACION',
  'INSPECCION',
  'OBLIGACION',
  'PROTECCION',
  'AÑO',
  'PUBLICO',
  'JURIDICA',
  'VALIDA',
  'PERICIA',
  'AUDIENCIA',
];

final _roto = RegExp('[\u00c0-\u024fA-Za-z]*[A-Za-z][?\ufffd][A-Za-z]+|[?\ufffd][A-Za-z]{3,}');
final _vocabularioLlano = [for (final p in _vocabulario) _sinTildes(p)];

String _sinTildes(String s) {
  const de = 'ÁÉÍÓÚÜÀÈÌÒÙÑ';
  const a = 'AEIOUUAEIOUN';
  final b = StringBuffer();
  for (final c in s.split('')) {
    final i = de.indexOf(c);
    b.write(i < 0 ? c : a[i]);
  }
  return b.toString();
}

const _abreviaturas = {
  r'\bA LA DDA\b': 'A LA DEMANDADA',
  r'\bDDA\b': 'DEMANDA',
  r'\b(DDTE|DTE|DEMTE|DDANTE)\b': 'DEMANDANTE',
  r'\b(DDO|DDADO|DEMDO)\b': 'DEMANDADO',
  r'\bAUD\.?(?= (DE|UNICA|VIRTUAL))': 'AUDIENCIA',
  r'\bTRANSLADO\b': 'TRASLADO',
  r'\bAUDENCIA\b': 'AUDIENCIA',
  r'(?<=(ADMIT\w{0,4}|INADMISIBLE|CONTESTADA)( A TRAMITE)?( LA)? )DEMANADA\b': 'DEMANDA',
  r'\bPTE\b\.?(?=$|[ ,;])': 'PRESENTE',
  r'\bTGS?E?\b\.?(?= (PRESENTE|POR))': 'TENGASE',
  r'\bRESOL\b\.?': 'RESOLUCION',
  r'\bNOTIF\b\.?': 'NOTIFICACION',
  r'\bEXPTE?\b\.?': 'EXPEDIENTE',
  r'\bSENT\b\.': 'SENTENCIA',
  r'\bAPERC\b\.?': 'APERCIBIMIENTO',
  r'\bCERTIF\b\.?': 'CERTIFICADO',
  r'\bCONSED': 'CONCED',
  r'\bEXCEPSION': 'EXCEPCION',
  r'\bAPELASION\b': 'APELACION',
  r'\bREVELD': 'REBELD',
  r'\bRECONVENSION\b': 'RECONVENCION',
  r'\bSEPTIEMBRE\b': 'SETIEMBRE',
  r'\bR\.?A\.?C\b\.?': 'RECURSO DE AGRAVIO CONSTITUCIONAL',
  r'\bVISTA DE CAUSA\b': 'VISTA DE LA CAUSA',
  r'\bM\.? ?C\.? ?(?=(DE|EN FORMA))': 'MEDIDA CAUTELAR ',
};
final _expansiones = [for (final e in _abreviaturas.entries) (RegExp(e.key), e.value)];

/// Mayúsculas, sin tildes ni eñes, con las abreviaturas desplegadas y un solo
/// espacio entre palabras.
String normalizar(String texto) {
  var s = _sinTildes(texto.toUpperCase());
  if (s.contains('?') || s.contains('\ufffd')) {
    s = s.replaceAllMapped(_roto, (m) {
      final patron = RegExp('^${m[0]!.replaceAll(RegExp('[?\ufffd]'), '.')}\$');
      return _vocabularioLlano.where(patron.hasMatch).firstOrNull ?? m[0]!;
    });
  }
  s = s
      .replaceAll(RegExp(r'[°ºª«»“”"‘’*_]'), ' ')
      .replaceAll(RegExp(r'[–—]'), '-')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  for (final (de, a) in _expansiones) {
    s = s.replaceAll(de, a);
  }
  return s.replaceAllMapped(_palabraLarga, (m) => _corregida(m[0]!));
}

/// Las palabras de las que depende la lectura. Una con una errata («AUDEINCIA»,
/// «TRMITE», «SENTECNIA») se lee como la que quiso ser.
const _claves = [
  'DEMANDA', 'DEMANDADA', 'DEMANDADO', 'DEMANDANTE', 'TRASLADO', 'TRAMITE', 'SENTENCIA', 'RESOLUCION', 'APELACION', //
  'AUDIENCIA', 'CONCILIACION', 'CONTESTACION', 'CONTESTADA', 'NOTIFICACION', 'LIQUIDACION', 'EXCEPCION', 'EXCEPCIONES',
  'CONTROVERTIDOS', 'SANEAMIENTO', 'INADMISIBLE', 'IMPROCEDENTE', 'INFUNDADA', 'INFUNDADO', 'APERCIBIMIENTO',
  'JUZGAMIENTO', 'CONSENTIDA', 'EJECUTORIADA', 'CAUTELAR', 'TENGASE', 'CORRASE', 'PRESENTE', 'REQUIERASE',
  'ADMITASE', 'CONCEDASE', 'ARCHIVESE', 'REPROGRAMAR', 'REBELDIA', 'ABSUELTO', 'EJECUCION', 'EMBARGO', 'DESISTIMIENTO',
  'INVESTIGACION', 'ACUSACION', 'SOBRESEIMIENTO', 'FORMALIZACION', 'PREVENTIVA', 'PROTECCION', 'RECONVENCION',
  'CONTRADICCION', 'CASACION', 'MANDATO', 'EJECUTIVO', 'ALIMENTOS', 'HABILES',
];
final _palabraLarga = RegExp(r'\b[A-Z]{6,16}\b');
final _corregidas = <String, String>{for (final p in _claves) p: p};

String _corregida(String palabra) => _corregidas[palabra] ??= _parecida(palabra) ?? palabra;

/// La única palabra clave a una errata de distancia. Empieza y termina igual:
/// si cambia el final suele ser otra palabra («traslada», «demandas»).
String? _parecida(String p) {
  if (RegExp(r'(ANDO|IENDO)$').hasMatch(p)) return null;
  String? hallada;
  for (final c in _claves) {
    if (c[0] != p[0] || c[c.length - 1] != p[p.length - 1] || !_aUnaErrata(p, c)) continue;
    if (hallada != null) return null;
    hallada = c;
  }
  return hallada;
}

/// Falta una letra, sobra una, o hay dos cambiadas de sitio. Una letra por otra
/// no cuenta: «casación» y «tasación» son cosas distintas.
bool _aUnaErrata(String a, String b) {
  var i = 0;
  while (i < a.length && i < b.length && a[i] == b[i]) {
    i++;
  }
  String resto(String s, int desde) => desde >= s.length ? '' : s.substring(desde);
  return switch (a.length - b.length) {
    1 => resto(a, i + 1) == resto(b, i),
    -1 => resto(a, i) == resto(b, i + 1),
    0 => i + 1 < a.length && a[i] == b[i + 1] && a[i + 1] == b[i] && resto(a, i + 2) == resto(b, i + 2),
    _ => false,
  };
}

const _cardinales = {
  'UN': 1, 'UNO': 1, 'UNA': 1, 'DOS': 2, 'TRES': 3, 'CUATRO': 4, 'CINCO': 5, 'SEIS': 6, 'SIETE': 7, 'OCHO': 8, //
  'NUEVE': 9, 'DIEZ': 10, 'ONCE': 11, 'DOCE': 12, 'TRECE': 13, 'CATORCE': 14, 'QUINCE': 15, 'DIECISEIS': 16, //
  'DIECISIETE': 17, 'DIECIOCHO': 18, 'DIECINUEVE': 19, 'VEINTE': 20, 'VEINTIUN': 21, 'VEINTIUNO': 21, //
  'VEINTIDOS': 22, 'VEINTITRES': 23, 'VEINTICUATRO': 24, 'VEINTICINCO': 25, 'VEINTISEIS': 26, //
  'VEINTISIETE': 27, 'VEINTIOCHO': 28, 'VEINTINUEVE': 29, 'TREINTA': 30, 'TREINTA Y UNO': 31, //
  'TREINTA Y DOS': 32, 'CUARENTA': 40, 'CUARENTA Y CINCO': 45, 'CUARENTA Y OCHO': 48, 'CINCUENTA': 50, //
  'SESENTA': 60, 'SETENTA Y DOS': 72, 'NOVENTA': 90, 'CIENTO VEINTE': 120,
};
const _ordinales = {
  'PRIMER': 1, 'PRIMERO': 1, 'SEGUNDO': 2, 'TERCER': 3, 'TERCERO': 3, 'CUARTO': 4, 'QUINTO': 5, 'SEXTO': 6, //
  'SEPTIMO': 7, 'OCTAVO': 8, 'NOVENO': 9, 'DECIMO': 10,
};

String _alternancia(Iterable<String> palabras) =>
    (palabras.toList()..sort((a, b) => b.length - a.length)).map((p) => p.replaceAll(' ', r'\s+')).join('|');

final _palabras = _alternancia(_cardinales.keys);

int? _numero(String? s) {
  if (s == null) return null;
  final v = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return int.tryParse(v) ?? _cardinales[v] ?? _ordinales[v];
}

/// «CUATRO» o «12» como número, para ordenar las resoluciones.
int? leerNumero(String? s) {
  if (s == null) return null;
  final n = normalizar(s);
  final partes = n.split(' Y ');
  if (_numero(n) == null && partes.length == 2) {
    final (d, u) = (_numero(partes[0]), _numero(partes[1]));
    return d == null || u == null ? null : d + u;
  }
  return _numero(n);
}

enum UnidadPlazo { dias, horas, meses }

/// Un plazo escrito en la propia resolución.
class Termino {
  const Termino(this.cantidad, {this.unidad = UnidadPlazo.dias, this.naturales = false, this.posicion = 0});

  final int cantidad;
  final UnidadPlazo unidad;

  /// «Días calendario» o «días naturales».
  final bool naturales;

  /// Dónde aparece en el texto normalizado.
  final int posicion;

  Computo get computo => naturales || unidad == UnidadPlazo.horas ? Computo.naturales : Computo.habiles;

  /// En días: las 24 horas de una resolución acaban al día siguiente.
  int get dias => unidad == UnidadPlazo.horas ? (cantidad / 24).ceil() : cantidad;

  String get duracion => switch (unidad) {
    UnidadPlazo.horas => cantidad == 1 ? '1 hora' : '$cantidad horas',
    UnidadPlazo.meses => cantidad == 1 ? '1 mes' : '$cantidad meses',
    UnidadPlazo.dias => switch ((cantidad, naturales)) {
      (1, true) => '1 día calendario',
      (1, false) => '1 día hábil',
      (_, true) => '$cantidad días calendario',
      (_, false) => '$cantidad días hábiles',
    },
  };

  @override
  bool operator ==(Object other) =>
      other is Termino && other.cantidad == cantidad && other.unidad == unidad && other.naturales == naturales;

  @override
  int get hashCode => Object.hash(cantidad, unidad, naturales);

  @override
  String toString() => duracion;
}

final _plazoCardinal = RegExp(
  '(?<![\\d/.:-])\\b(\\d{1,3}|$_palabras)\\s*(?:[(-]\\s*(?:\\d{1,3}|$_palabras)\\s*\\)?)?\\s*'
  r'(DIAS?|HORAS?|HRS|MES(?:ES)?)\b'
  r'(?:\s+(HABIL(?:ES)?|UTIL(?:ES)?|CALENDARIOS?|NATURAL(?:ES)?))?',
);
final _plazoOrdinal = RegExp('\\b(${_alternancia(_ordinales.keys)})\\s+DIA\\b(?:\\s+(HABIL|UTIL|CALENDARIO|NATURAL))?');
// Lo que anuncia un plazo, justo antes del número.
final _anuncia = RegExp(
  r'(PLAZO|TERMINO|DENTRO|LAPSO|TRASLADO|CONCED\w*|OTORG\w*|SUBSAN\w*|CUMPL\w*|ABSOLV\w*|ABSUELV\w*|CONTEST\w*|'
  r'CONOCIMIENTO|\bPOR|\bEN|\bA|APEL\w*|OBSERV\w*|REQUI\w*)[^.;]{0,45}$',
);
final _anunciaFirme = RegExp(r'(PLAZO|TERMINO|DENTRO|LAPSO|TRASLADO|CONCED\w*|OTORG\w*)[^.;]{0,45}$');
final _noEsPlazoAntes = RegExp(
  r'(\bHACE|\bCADA|TRANSCURRID\w+|MULTA (DE|EQUIVALENTE)|PENA (DE|PRIVATIVA)[^.;]{0,40}|PRISION PREVENTIVA[^.;]{0,40}|'
  r'ANTICIPACION[^.;]{0,20}|VENCID[OA]S? (EL|LOS|LA) (PLAZOS?|TERMINO)[^.;]{0,30}|VENCIDOS LOS|SIENDO EL PLAZO[^.;]{0,40}|DETENCION[^.;]{0,30}|INVESTIGACION( PREPARATORIA| PRELIMINAR)?,?( POR| EN)?( EL)?( PLAZO| TERMINO)?( LEGAL)?( DE)?|A LAS|A HORAS|'
  r'INCAPACIDAD[^.;]{0,20}|DESCANSO[^.;]{0,20}|\bDIA|FOJAS|SUSPENSION DEL PROCESO[^.;]{0,20})\s*$',
);
final _noEsPlazoDespues = RegExp(
  r'^\s*(-?\s*MULTA|DE (MULTA|PRISION|PENA|DETENCION|ANTICIPACION|ARRESTO|LICENCIA|DESCANSO|JORNADA)|ANTES)',
);

/// Plazos que fija el texto, en el orden en que aparecen.
///
/// Se descartan los números de días que no son un plazo para las partes:
/// «30 días multa», «prisión preventiva por nueve meses», «hace 5 días».
List<Termino> leerTerminos(String normal) {
  final r = <Termino>[];
  void anadir(Termino t) {
    if (!r.contains(t)) r.add(t);
  }

  for (final m in _plazoCardinal.allMatches(normal)) {
    final n = _numero(m[1]);
    if (n == null || n == 0) continue;
    final antes = normal.substring(0, m.start), despues = normal.substring(m.end);
    if (_noEsPlazoAntes.hasMatch(antes) || _noEsPlazoDespues.hasMatch(despues)) continue;
    final unidad = switch (m[2]![0]) {
      'H' => UnidadPlazo.horas,
      'M' => UnidadPlazo.meses,
      _ => UnidadPlazo.dias,
    };
    if (unidad == UnidadPlazo.horas) {
      // «A LAS 10 HORAS» es una hora, no un plazo.
      if (n % 12 != 0 ||
          !_anunciaFirme.hasMatch(antes) && !(n >= 24 && RegExp(r'\b(EN|POR)( LAS)? $').hasMatch(antes))) {
        continue;
      }
    } else if (unidad == UnidadPlazo.meses) {
      if (!RegExp(r'(PLAZO|TERMINO|DENTRO)[^.;]{0,20}$').hasMatch(antes)) continue;
    } else if (!_anuncia.hasMatch(antes) && !RegExp(r'^\s*(PARA|BAJO|DE NOTIFICAD|A FIN)').hasMatch(despues)) {
      continue;
    }
    final calidad = m[3] ?? '';
    anadir(
      Termino(n, unidad: unidad, naturales: calidad.startsWith('CAL') || calidad.startsWith('NAT'), posicion: m.start),
    );
  }
  for (final m in _plazoOrdinal.allMatches(normal)) {
    final antes = normal.substring(0, m.start);
    if (!RegExp(r'(DENTRO|PLAZO|TERMINO|HASTA|TARDAR|TRASLADO|\bAL|\bEN|\bPOR)[^.;]{0,25}$').hasMatch(antes)) continue;
    final calidad = m[2] ?? '';
    anadir(
      Termino(_numero(m[1])!, naturales: calidad.startsWith('CAL') || calidad.startsWith('NAT'), posicion: m.start),
    );
  }
  return r..sort((a, b) => a.posicion - b.posicion);
}

const _meses = [
  ('ENERO', 'ENE'), ('FEBRERO', 'FEB'), ('MARZO', 'MAR'), ('ABRIL', 'ABR'), ('MAYO', 'MAY'), ('JUNIO', 'JUN'), //
  ('JULIO', 'JUL'), ('AGOSTO', 'AGO'), ('SETIEMBRE', 'SET|SEP'), ('OCTUBRE', 'OCT'), ('NOVIEMBRE', 'NOV'), //
  ('DICIEMBRE', 'DIC'),
];
const _semana = ['LUNES', 'MARTES', 'MIERCOLES', 'JUEVES', 'VIERNES', 'SABADO', 'DOMINGO'];

/// Una fecha escrita en el texto.
class FechaLeida {
  const FechaLeida(this.dia, this.inicio, this.fin, {this.diaSemana});

  final DateTime dia;
  final int inicio;
  final int fin;

  /// Día de la semana que dice el texto, si no es el de la fecha.
  final String? diaSemana;
}

final _fechaNumerica = RegExp(r'(?<![\d/.\-])(\d{1,2})\s?[/.\-]\s?(\d{1,2})\s?[/.\-]\s?(\d{4}|\d{2})(?![\d/\-])');
final _fechaLarga = RegExp(
  '(?<![\\d/.:-])\\b(\\d{1,2}|PRIMERO|$_palabras)\\s*(?:\\(\\s*\\d{1,2}\\s*\\)\\s*)?'
  '(?:DE\\s+|DEL\\s+MES\\s+DE\\s+|DEL\\s+|-\\s?|/\\s?)?'
  '(${_meses.map((m) => m.$1).join('|')}|(?:${_meses.map((m) => m.$2).join('|')})\\b\\.?)'
  '(?:\\s*(?:DE\\s+|DEL\\s+|,\\s*|-\\s?|/\\s?)?(?:ANO\\s+)?'
  '(\\d{4}|DOS\\s+MIL\\s+(?:$_palabras)|PRESENTE(?:\\s+ANO)?|(?:EN\\s+)?CURSO|PROXIMO(?:\\s+ANO)?))?',
);

DateTime? _dia(int anio, int mes, int dia) {
  final d = DateTime(anio, mes, dia);
  return mes >= 1 && mes <= 12 && dia >= 1 && d.month == mes ? d : null;
}

/// Fechas del texto. Sin año, se entiende la más próxima a [referencia], que
/// es la fecha de la resolución: «15 de enero» en una de diciembre es del año
/// siguiente.
List<FechaLeida> leerFechas(String normal, DateTime referencia) {
  final r = <FechaLeida>[];
  void anadir(DateTime? dia, RegExpMatch m) {
    if (dia == null || r.any((f) => m.start < f.fin && f.inicio < m.end)) return;
    final antes = normal.substring(0, m.start);
    final escrito = RegExp('(${_semana.join('|')}),?\\s*(?:DIA\\s+)?\$').firstMatch(antes)?.group(1);
    r.add(
      FechaLeida(
        dia,
        m.start,
        m.end,
        diaSemana: escrito == null || _semana[dia.weekday - 1] == escrito ? null : escrito,
      ),
    );
  }

  for (final m in _fechaLarga.allMatches(normal)) {
    final dia = _numero(m[1]);
    if (dia == null) continue;
    final mes = _meses.indexWhere((x) => x.$1 == m[2] || x.$2.split('|').contains(m[2]!.replaceAll('.', ''))) + 1;
    // «3 SET» o «10 MAR» sin año no bastan: podrían ser otra cosa.
    final abreviado = m[2] != _meses[mes - 1].$1;
    final a = m[3]?.replaceAll(RegExp(r'\s+'), ' ');
    if (abreviado && a == null) continue;
    int? anio;
    if (a != null) {
      anio = int.tryParse(a);
      if (anio == null && a.startsWith('DOS MIL ')) anio = 2000 + (_numero(a.substring(8)) ?? -1000);
      if (anio == null && (a.contains('PRESENTE') || a.contains('CURSO'))) anio = referencia.year;
      if (anio == null && a.contains('PROXIMO')) anio = referencia.year + 1;
    }
    if (anio == null) {
      final mismo = _dia(referencia.year, mes, dia);
      if (mismo == null) continue;
      anio = referencia.difference(mismo).inDays > 90 ? referencia.year + 1 : referencia.year;
    }
    anadir(_dia(anio, mes, dia), m);
  }
  for (final m in _fechaNumerica.allMatches(normal)) {
    final a = int.parse(m[3]!);
    anadir(_dia(a < 100 ? 2000 + a : a, int.parse(m[2]!), int.parse(m[1]!)), m);
  }
  final manana = RegExp(r'\bEL DIA DE MANANA\b').firstMatch(normal);
  if (manana != null) anadir(DateTime(referencia.year, referencia.month, referencia.day + 1), manana);
  // Fechas de otra época (nacimientos, títulos) no son de este proceso.
  r.removeWhere((f) => (f.dia.year - referencia.year).abs() > 3);
  return r..sort((a, b) => a.inicio - b.inicio);
}

final _horas = [
  // «A LAS 10:30 HORAS», «A HORAS 9.00», «HORA: 15:00».
  RegExp(
    r'(?:\bA\s+LAS?|\bA\s+HORAS|\bHORAS?\s*:?|\bHRS\.?\s*:?|\bDESDE\s+LAS)\s*(\d{1,2})(?:(?:\s?[:.H]\s?|\s+Y\s+)(\d{2}))?\s*'
    r'(?:HORAS|HRS?\.?|H\b)?\s*(?:CON\s+(\d{1,2}|\w+)\s+MINUTOS)?\s*'
    r'(A\.?\s?M\b|P\.?\s?M\b|DE\s+LA\s+MANANA|DE\s+LA\s+TARDE|DE\s+LA\s+NOCHE|DEL\s+MEDIO\s?DIA)?',
  ),
  // «10:30 AM», «09:00 HRS», «3 PM».
  RegExp(
    r'(?<![\d/.])(\d{1,2})\s?[:.H]\s?(\d{2})\s*(?:HORAS|HRS?\.?|H\b)?()\s*'
    r'(A\.?\s?M\b|P\.?\s?M\b|DE\s+LA\s+MANANA|DE\s+LA\s+TARDE|DE\s+LA\s+NOCHE|DEL\s+MEDIO\s?DIA)?',
  ),
  RegExp(r'(?<![\d/.:])(\d{1,2})()()\s*(A\.?\s?M\b|P\.?\s?M\b|DE\s+LA\s+MANANA|DE\s+LA\s+TARDE)'),
];
final _horaEscrita = RegExp(
  '\\b($_palabras)(?:\\s+Y\\s+(MEDIA|CUARTO|$_palabras))?(?:\\s+(?:HORAS|MINUTOS))?\\s+'
  r'(DE\s+LA\s+MANANA|DE\s+LA\s+TARDE|DE\s+LA\s+NOCHE|DEL\s+MEDIO\s?DIA|HORAS)',
);

/// Hora de la citación, en minutos desde medianoche. [normal] sin las fechas.
int? leerHora(String normal) {
  int? valida(int? h, int? min, String marca) {
    if (h == null || h > 23 || (min ?? 0) > 59) return null;
    var hora = h;
    final tarde = marca.startsWith('P') || marca.contains('TARDE') || marca.contains('NOCHE');
    if (tarde && hora < 12) hora += 12;
    // Ninguna audiencia es de madrugada: «a las 3:00» son las tres de la tarde.
    if (!tarde && !marca.startsWith('A') && !marca.contains('MANANA') && hora >= 1 && hora <= 6) hora += 12;
    return hora < 6 ? null : hora * 60 + (min ?? 0);
  }

  for (final patron in _horas) {
    for (final m in patron.allMatches(normal)) {
      final h = valida(int.tryParse(m[1]!), int.tryParse(m[2] ?? '') ?? _numero(m[3]), m[4] ?? '');
      if (h != null) return h;
    }
  }
  for (final m in _horaEscrita.allMatches(normal)) {
    final minutos = switch (m[2]) {
      null => 0,
      'MEDIA' => 30,
      'CUARTO' => 15,
      final s => _numero(s),
    };
    final h = valida(_numero(m[1]), minutos, m[3]!);
    if (h != null &&
        (m[3] != 'HORAS' || !RegExp(r'(PLAZO|TERMINO|DENTRO)\D{0,25}$').hasMatch(normal.substring(0, m.start)))) {
      return h;
    }
  }
  return null;
}

/// [normal] con las fechas en blanco, para que «10.01.2027» no se lea como
/// las diez y un minuto.
String sinFechas(String normal, List<FechaLeida> fechas) {
  var s = normal;
  for (final f in fechas) {
    s = s.replaceRange(f.inicio, f.fin, ' ' * (f.fin - f.inicio));
  }
  return s;
}
