/// Lo que decide una resolución, sacado del texto de su documento.
///
/// La sumilla del CEJ a veces no dice nada («AUTO: se resuelve»). El documento
/// sí, pero cuenta también antecedentes, citas y artículos que no son la
/// decisión: aquí se queda solo la parte resolutiva.
library;

/// Más largo no aporta: lo que abre plazos va al principio.
const _maximo = 3000;

/// Cómo empieza la parte que decide. Los juzgados la escriben a veces con las
/// letras separadas: «S E  R E S U E L V E».
final _empieza = RegExp(
  [
    r'\bS\s*E\s+R\s*E\s*S\s*U\s*E\s*L\s*V\s*E\b\s*[:.;\-–]*',
    r'\bR\s*E\s*S\s*U\s*E\s*L\s*V\s*[OE]\b\s*[:.;\-–]+',
    r'\bHA(N)?\s+RESUELTO\b\s*[:.;\-–]*',
    r'\bRESOLVIERON\b\s*[:.;\-–]*',
    r'\bF\s*A\s*L\s*L\s*[OA]\b\s*[:.;\-–]*',
    r'\b(SE\s+)?(D\s*I\s*S\s*P\s*O\s*N\s*E|DISPONGO|DISPUSO)\b\s*[:.;\-–]+',
    r'\bSE\s+(DECIDE|ACUERDA)\b\s*[:.;\-–]*',
    r'\b(PARTE\s+RESOLUTIVA|DECISI[OÓ]N(\s+(JUDICIAL|DEL\s+(JUZGADO|COLEGIADO)|DE\s+LA\s+SALA))?)\b\s*[:.;\-–]*(?=\s*\n)',
  ].join('|'),
  caseSensitive: false,
);

/// Una orden de las que llevan los decretos. Va antes o después de lo que
/// provee: «Al escrito…: traslado», «Téngase presente».
final _orden = RegExp(
  r'\b(T[EÉ]NGA(N)?SE|T[EÉ]NIENDO(SE)?\s+POR|SE\s+TIENE(N)?\s+(POR|PRESENTE)|TENER\s+(POR|PRESENTE)|C[OÓ]RRA(N)?SE|CORRER\s+TRASLADO|CORRE\s+TRASLADO|TRASLADO|'
  r'CONFI[EÉ]RASE|C[UÚ]MPLA(N|SE)?|REQUI[EÉ]RA(N)?SE|REQUERIR|REQUI[EÉ]RE(SE)?|P[OÓ]NGA(N)?SE|AGR[EÉ]GUE(N)?SE|SE[NÑ][AÁ]LE(N)?SE|SE\s+SE[NÑ]ALA|'
  r'SE[NÑ]ALAR|(RE)?PROGR[AÁ]ME(N)?SE|(RE)?PROGRAMAR|SE\s+(RE)?PROGRAMA|C[IÍ]TE(N)?SE|SE\s+CITA|CITAR|OF[IÍ]CIE(N)?SE|C[UÚ]RSE(N)?SE|D[EÉ]JE(N)?SE|D[EÉ]SE|INGRESEN|'
  r'EST[EÉ](N)?SE|NO\s+HA\s+LUGAR|HA\s+LUGAR|CONC[EÉ]DA(N)?SE|CONCEDER|SE\s+CONCEDE|EXP[IÍ]DA(N)?SE|REM[IÍ]TA(N)?SE|REMITIR|ENTR[EÉ]GUE(N)?SE|END[OÓ]SE(N)?SE|'
  r'EL[EÉ]VE(N)?SE|ELEVAR|DEVU[EÉ]LVA(N)?SE|ARCH[IÍ]VE(N)?SE|SOBRECARTE(N)?SE|SOBRECARTESE|SOBRECART[EÉ]SE|H[AÁ]GA(N)?SE|H[AÁ]GASE\s+EFECTIVO|DECLARAR|DECL[AÁ]RE(N)?SE|DECLARO|'
  r'APRU[EÉ]BE(N)?SE|APROBAR|ADM[IÍ]TA(N)?SE|ADMITIR|SUSP[EÉ]NDA(N)?SE|RESERVAR|RES[EÉ]RVE(N)?SE|PRECISE|ACLARE|ADJUNTE|SUBSANE|AVOC\w+|DISPONER|DISP[OÓ]NGA(N)?SE|ORDENAR|ORD[EÉ]NE(N)?SE|'
  r'PROS[IÍ]GA(N)?SE|IMPROCEDENTE|INADMISIBLE|POR\s+(RECIBID|DEVUELT|PRESENTAD|APERSONAD|ABSUELT|CUMPLID|OFRECID)[OA]S?)(?![A-Za-zÁÉÍÓÚÑáéíóúñ])',
  caseSensitive: false,
);

/// Hasta dónde llega: lo que sigue son firmas y sellos.
final _acaba = RegExp(
  r'\n\s*(S\.?\s*S\.?\s*(\n|$)|SS\.|FIRMADO|FDO\.|LO QUE NOTIFICO|\(?\d+\)?\s*(EXP|CAS)\. )|FIRMADO DIGITALMENTE|DOCUMENTO FIRMADO',
  caseSensitive: false,
);

bool _enMayusculas(String s) => s == s.toUpperCase();

/// La parte del [documento] que decide, en una línea; vacía si no se encuentra.
/// [acto] es el tipo que dice el CEJ: «AUTO», «DECRETO»…
String extractoDe(String documento, {String acto = ''}) {
  final t = documento.replaceAll('\u00AD', '').replaceAll(RegExp(r'[ \t\u00A0]+'), ' ').trim();
  if (RegExp('[A-Za-zÁÉÍÓÚÑáéíóúñ]').allMatches(t).length < 40) return '';
  final decision = _resolutiva(t);
  final esDecreto = RegExp('^(DECRETO|PROVE[IÍ]DO|PROVIDENCIA)', caseSensitive: false).hasMatch(acto.trim());
  return _limpiar(decision ?? _ordenes(t, breve: esDecreto || t.length < 2500) ?? '');
}

/// Tras el último «SE RESUELVE:». En los antecedentes se cuenta lo que otras
/// resoluciones resolvieron, pero en minúsculas o sin los dos puntos.
String? _resolutiva(String t) {
  final todas = _empieza.allMatches(t).toList();
  int fuerza(RegExpMatch m) {
    final s = m[0]!;
    final cierra = RegExp(r'[:]').hasMatch(s) || RegExp(r'^\s*\n').hasMatch(t.substring(m.end));
    return (_enMayusculas(s) ? 2 : 0) + (cierra ? 1 : 0);
  }

  RegExpMatch? mejor;
  for (final m in todas) {
    final f = fuerza(m);
    if (f < 1) continue;
    // Un título («DECISIÓN») y luego «SE RESUELVE:»: vale el de más adentro.
    if (mejor == null || f >= fuerza(mejor)) mejor = m;
  }
  // La sala a veces decide sin fórmula: «CONFIRMARON la sentencia…».
  final sala = mejor == null
      ? RegExp(r'\b(CONFIRMARON|REVOCARON|INTEGRARON|(DECLARARON|DECLARAR)\s+(NUL|FUND|INFUND|IMPROC|INADM))')
            .firstMatch(t)
      : null;
  if (mejor == null && sala == null) return null;
  var resto = t.substring(mejor?.end ?? sala!.start);
  // Que no sea la última frase de un pie de página o de un voto en minoría.
  if (RegExp('[A-Za-z]').allMatches(resto).length < 15) return null;
  if (_acaba.firstMatch(resto) case final f?) resto = resto.substring(0, f.start);
  return resto;
}

/// Un decreto no tiene parte resolutiva: se toman sus órdenes, cada una con lo
/// que provee.
String? _ordenes(String t, {required bool breve}) {
  if (!breve) return null;
  final cabecera = RegExp(
    r'\bRESOLUCI[OÓ]N\s+(N[UÚ]MERO|N\s*[°º.]*|NRO\.?)?\s*[:.]?\s*[A-ZÁÉÍÓÚÑa-záéíóúñ0-9 ]{1,30}\.?-?\s*\n|\bDECRETO\b[^\n]{0,20}\n',
    caseSensitive: false,
  ).firstMatch(t);
  var cuerpo = cabecera == null ? t : t.substring(cabecera.end);
  if (_acaba.firstMatch(cuerpo) case final f?) cuerpo = cuerpo.substring(0, f.start);
  // Los renglones partidos son una sola frase.
  final frases = cuerpo
      .replaceAll(RegExp(r'\s*\n\s*'), ' ')
      .split(RegExp(r'(?<=[a-záéíóúñ\d)”"]{2})[.;](?:-)?\s+(?=[A-ZÁÉÍÓÚÑ\d«“])|;'));
  final ordenes = <String>[];
  for (final f in frases) {
    final m = _orden.firstMatch(f);
    if (m == null) continue;
    // Lo que se provee, si está justo delante: «Al escrito de nulidad: traslado».
    final antes = RegExp(
      r'(?:^|[.,;:]\s*|\s)((?:A LAS?|AL|A LOS|DEL|DE LAS?|DE LOS|RESPECTO|EN CUANTO)\s[^:.;]{3,110}[:,]\s*)$',
      caseSensitive: false,
    ).firstMatch(f.substring(0, m.start));
    ordenes.add('${antes?[1] ?? ''}${f.substring(m.start)}'.trim());
  }
  return ordenes.isEmpty ? null : ordenes.join('. ');
}

String _limpiar(String s) {
  var r = s.replaceAll(RegExp(r'\s+'), ' ').replaceFirst(RegExp(r'^[\s:.;,\-–]+'), '').trim();
  if (r.length > _maximo) {
    final corte = r.lastIndexOf(RegExp(r'[.;] '), _maximo);
    r = r.substring(0, corte > _maximo ~/ 2 ? corte + 1 : _maximo).trim();
  }
  return RegExp('[A-Za-zÁÉÍÓÚÑáéíóúñ]').allMatches(r).length < 12 ? '' : r;
}
