/// Un expediente que está en el CEJ y todavía no en la aplicación: lo que dice
/// su detalle, puesto en los campos con los que se guarda aquí.
library;

import '../core/cej.dart';
import 'modelos.dart';

/// Una de las partes del proceso, como las nombra el CEJ.
class ParteCej {
  const ParteCej({required this.rol, required this.nombre, this.empresa = false});

  /// «DEMANDANTE», «IMPUTADO», «AGRAVIADO»…
  final String rol;

  /// «Juan Carlos Pérez Gómez», o la razón social tal como está inscrita.
  final String nombre;
  final bool empresa;

  /// A qué lado está; nulo si no es de ninguno, como un perito o el fiscal.
  Posicion? get posicion =>
      RegExp(
        r'^(DEMANDANTE|ACTORA?\b|ACCIONANTE|EJECUTANTE|SOLICITANTE|DENUNCIANTE|AGRAVIAD|VICTIMA|QUERELLANTE|RECURRENTE|BENEFICIARI|PARTE CIVIL|PETICIONANTE|FAVORECID)',
      ).hasMatch(_plano(rol))
      ? Posicion.actora
      : RegExp(
          r'^(DEMANDAD|CODEMANDAD|EJECUTAD|EMPLAZAD|DENUNCIAD|IMPUTAD|INVESTIGAD|ACUSAD|PROCESAD|SENTENCIAD|INCULPAD|QUERELLAD|OBLIGAD|REQUERID|TERCERO CIVIL)',
        ).hasMatch(_plano(rol))
      ? Posicion.demandada
      : null;

  @override
  String toString() => '$rol: $nombre';
}

String _plano(String s) {
  const de = 'ÁÉÍÓÚÜ', a = 'AEIOUU';
  return s.toUpperCase().split('').map((c) => de.contains(c) ? a[de.indexOf(c)] : c).join().trim();
}

final _tipoPersona = RegExp(r'^(PERSONA )?(NATURAL|JURIDICA)$');
final _titulosDeTabla = RegExp(
  r'^(PARTES?|TIPO( DE( PERSONA)?)?|DE PERSONA|PERSONA|APELLIDO( PATERNO| MATERNO)?( /.*)?|PATERNO|MATERNO|/|RAZON SOCIAL|NOMBRES?)\W*$',
);
final _rol = RegExp(
  r'^(DEMANDANTE|DEMANDAD[AO]|CODEMANDAD[AO]|ACTORA?( CIVIL)?|ACCIONANTE|EJECUTANTE|EJECUTAD[AO]|SOLICITANTE|EMPLAZAD[AO]|DENUNCIANTE|DENUNCIAD[AO]|'
  r'AGRAVIAD[AO]|VICTIMA|IMPUTAD[AO]|INVESTIGAD[AO]|ACUSAD[AO]|PROCESAD[AO]|SENTENCIAD[AO]|INCULPAD[AO]|QUERELLANTE|QUERELLAD[AO]|TERCERO( CIVIL.*)?|LITISCONSORTE.*)S?$',
);

/// Lee la tabla «Partes procesales», con una casilla por línea o separadas por
/// tabuladores: rol, tipo de persona, apellidos (o razón social) y nombres.
///
/// Se guía por el tipo de persona, que cada fila lleva siempre: las casillas
/// vacías no llegan, así que su lugar no se puede contar.
List<ParteCej> leerPartesCej(String texto) {
  final casillas = [
    for (final c in texto.split(RegExp(r'[\n\t]')))
      if (c.replaceAll(RegExp(r'\s+'), ' ').trim() case final v when v.isNotEmpty && !RegExp(r'^[-–—.:]+$').hasMatch(v))
        if (!_titulosDeTabla.hasMatch(_plano(v))) v,
  ];
  final r = <ParteCej>[];
  void anotar(String rol, List<String> nombre, {required bool empresa}) {
    if (nombre.isEmpty || rol.length > 60) return;
    // Los nombres van al final de la fila; los apellidos, antes.
    final entero = empresa ? nombre.first : [nombre.last, ...nombre.take(nombre.length - 1)].join(' ');
    final p = ParteCej(
      rol: rol.replaceFirst(RegExp(r'\s*:$'), '').toUpperCase(),
      nombre: empresa ? entero.toUpperCase() : _conMayusculas(entero),
      empresa: empresa,
    );
    if (!r.any((x) => x.rol == p.rol && x.nombre == p.nombre)) r.add(p);
  }

  final tipos = [
    for (final (i, c) in casillas.indexed)
      if (i > 0 && _tipoPersona.hasMatch(_plano(c))) i,
  ];
  if (tipos.isNotEmpty) {
    for (final (k, i) in tipos.indexed) {
      final hasta = k + 1 < tipos.length ? tipos[k + 1] - 1 : casillas.length;
      final natural = _plano(casillas[i]).endsWith('NATURAL');
      anotar(casillas[i - 1], casillas.sublist(i + 1, hasta).take(3).toList(), empresa: !natural);
    }
    return r;
  }
  // Sin esa columna: «DEMANDANTE: Juan Pérez Gómez», juntos o en dos casillas.
  for (final (i, c) in casillas.indexed) {
    final m = RegExp(r'^([^:]{4,40}):\s*(.+)$').firstMatch(c);
    if (m != null && _rol.hasMatch(_plano(m[1]!))) {
      anotar(m[1]!, [m[2]!], empresa: _esEmpresa(m[2]!));
    } else if (_rol.hasMatch(_plano(c.replaceFirst(RegExp(r':$'), ''))) && i + 1 < casillas.length) {
      final n = casillas[i + 1];
      if (!_rol.hasMatch(_plano(n))) anotar(c, [n], empresa: _esEmpresa(n));
    }
  }
  return r;
}

/// Si [parteCej] lo trata como una razón social.
bool _esEmpresa(String nombre) => parteCej(nombre) == parteCej(nombre, empresa: true);

/// «PEREZ DE LA CRUZ» → «Perez de la Cruz».
String _conMayusculas(String s) {
  const particulas = {'de', 'del', 'la', 'las', 'los', 'y', 'e', 'da', 'dos', 'van', 'von'};
  final palabras = s.toLowerCase().split(RegExp(r'[\s,]+')).where((p) => p.isNotEmpty).toList();
  return [
    for (final (i, p) in palabras.indexed)
      i > 0 && particulas.contains(p)
          ? p
          : p.replaceFirstMapped(RegExp('^.|(?<=[-\'])\\p{L}', unicode: true), (m) => m[0]!.toUpperCase()),
  ].join(' ');
}

/// «OBLIGACION DE DAR SUMA DE DINERO» → «Obligación de dar suma de dinero». El
/// CEJ no pone tildes: se reponen solo donde no hay duda.
String enOracionCej(String s) {
  const palabras = {
    'unico': 'único', 'juridico': 'jurídico', 'juridica': 'jurídica', 'regimen': 'régimen', 'titulo': 'título', //
    'sumarisimo': 'sumarísimo', 'publica': 'pública', 'publico': 'público', 'publicos': 'públicos', 'habeas': 'hábeas',
    'credito': 'crédito', 'garantias': 'garantías', 'garantia': 'garantía', 'economica': 'económica',
    'economico': 'económico', 'area': 'área', 'cuantia': 'cuantía', 'via': 'vía',
    'minimo': 'mínimo', 'terceria': 'tercería',
  };
  final t = s
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .toLowerCase()
      .replaceAllMapped(
        RegExp(r'\p{L}+', unicode: true),
        (m) => palabras[m[0]!] ?? m[0]!.replaceFirst(RegExp(r'(?<=[cs])ion$'), 'ión'),
      );
  return t.isEmpty ? t : t[0].toUpperCase() + t.substring(1);
}

class FichaCej {
  FichaCej(this.numero, this.detalle, {this.partes = const [], this.buscado});

  final NumeroCej numero;
  final DetalleCej detalle;
  final List<ParteCej> partes;

  /// Lo que la persona escribió en la casilla «Parte» para encontrarlo.
  final String? buscado;

  LecturaCej get _l => detalle.lectura;
  String? _dato(String campo) => _l.cabecera[campo];

  String? get organo => _l.organo;
  String? get juez => _l.juez;
  String? get especialista => _l.especialista;
  String? get situacion => _l.situacion;
  int get movimientos => _l.movimientos.length;

  /// La primera materia; si el CEJ no la dice, el proceso.
  String get titulo {
    final materia = (_dato('materia') ?? '').split(RegExp(r'[;|]|,(?=\s)|\s-\s')).first.trim();
    final t = enOracionCej(materia.isNotEmpty ? materia : _dato('proceso') ?? 'Proceso judicial');
    return t.length > 120 ? '${t.substring(0, 119).trimRight()}…' : t;
  }

  String? get proceso => _dato('proceso') == null ? null : enOracionCej(_dato('proceso')!);

  /// Una de las materias de la aplicación.
  String get materia {
    final texto = _plano(
      '${_dato('especialidad') ?? ''} ${_dato('materia') ?? ''} ${_dato('proceso') ?? ''} ${organo ?? ''}',
    );
    if (RegExp(r'\bAMPARO\b|HABEAS|ACCION DE CUMPLIMIENTO').hasMatch(texto)) return 'Constitucional';
    return switch (numero.especialidad) {
      'CI' => 'Civil',
      'CO' => 'Comercial',
      'LA' => 'Laboral',
      'FC' || 'FP' || 'FT' || 'FA' => 'Familia',
      'PE' => 'Penal',
      'CA' || 'CT' => 'Contencioso administrativo',
      'DC' => 'Constitucional',
      _ => switch (texto) {
        final t when t.contains('CONTENCIOSO ADM') => 'Contencioso administrativo',
        final t when t.contains('PENAL') => 'Penal',
        final t when t.contains('FAMILIA') || t.contains('ALIMENT') => 'Familia',
        final t when t.contains('LABORAL') || t.contains('TRABAJO') => 'Laboral',
        final t when t.contains('COMERCIAL') => 'Comercial',
        final t when t.contains('CONSTITUCIONAL') => 'Constitucional',
        _ => 'Civil',
      },
    };
  }

  /// La parte que con más probabilidad es el cliente: la que ya es cliente del
  /// estudio o, si no, la que se escribió para buscar.
  ParteCej? sugerida(Iterable<Cliente> clientes) {
    final suya = partes.where((p) => clienteDe(p, clientes) != null).firstOrNull;
    if (suya != null) return suya;
    final buscadas = _plano(buscado ?? '').split(' ').where((p) => p.length > 1).toSet();
    if (buscadas.isEmpty) return null;
    final posibles = partes.where((p) => _plano(p.nombre).split(RegExp(r'[^A-ZÑ0-9]+')).toSet().containsAll(buscadas));
    return posibles.length == 1 ? posibles.first : null;
  }

  /// El cliente del estudio con ese nombre, aunque esté escrito en otro orden.
  static Cliente? clienteDe(ParteCej p, Iterable<Cliente> clientes) =>
      clientes.where((c) => distintoDelCej(p.nombre, c.nombre) == null).firstOrNull;

  /// Contra quién litiga quien está en [posicion].
  String? contraparteDe(Posicion? posicion) {
    if (posicion == null) return null;
    final otras = [
      for (final p in partes)
        if (p.posicion == posicion.contraria) p.nombre,
    ];
    return switch (otras.length) {
      0 => null,
      <= 3 => otras.join(', '),
      _ => '${otras.take(3).join(', ')} y otros',
    };
  }

  /// Lo que no tiene un campo propio en el expediente.
  String get notas => [
    if (juez != null) 'Juez: $juez',
    if (_dato('inicio') != null) 'Fecha de inicio: ${_dato('inicio')}',
    if ((_dato('materia') ?? '').length > titulo.length + 3) 'Materias: ${_dato('materia')}',
    if (_dato('ubicacion') != null) 'Ubicación: ${_dato('ubicacion')}',
    if (_dato('conclusion') != null) 'Fecha de conclusión: ${_dato('conclusion')}',
    if (partes.isNotEmpty) 'Partes: ${partes.join('; ')}',
  ].join('\n');

  /// El expediente, listo para guardarse. El estado, el especialista y los
  /// movimientos los pone después la revisión, como en cualquier otro.
  Expediente expediente({
    required String id,
    required String referencia,
    required String clienteId,
    required DateTime hoy,
    String? titulo,
    String? materia,
    Posicion? posicion,
    String? responsableId,
  }) {
    final m = RegExp(r'(\d{1,2})/(\d{1,2})/(\d{4})').firstMatch(_dato('inicio') ?? '');
    return Expediente(
      id: id,
      referencia: referencia,
      titulo: titulo ?? this.titulo,
      clienteId: clienteId,
      materia: materia ?? this.materia,
      apertura: m == null ? hoy : DateTime(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!)),
      autos: '$numero',
      organo: organo,
      especialista: especialista,
      procedimiento: proceso,
      contraparte: contraparteDe(posicion),
      responsableId: responsableId,
      notas: notas.isEmpty ? null : notas,
      cejParte: buscado,
      posicion: posicion,
    );
  }
}
