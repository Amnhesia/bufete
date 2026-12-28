import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import '../core/analisis/actos.dart';
import '../core/analisis/extracto.dart';
import '../core/importar_docx.dart';
import '../core/texto_pdf.dart';
import '../core/word_antiguo.dart';
import 'modelos.dart';
import 'novedades.dart';
import 'repositorio.dart';

/// Los que se leen de una vez; los demás, la próxima.
const _maximo = 60;

final _hechas = StreamController<(Repositorio, String, Novedades)>.broadcast(sync: true);

/// Avisa de lo que se descubre en los archivos de cada expediente, lo haya
/// pedido quien lo haya pedido: el expediente abierto y la actualización del
/// CEJ los leen a la vez, y solo el primero encuentra algo.
Stream<(Repositorio, String, Novedades)> get lecturasHechas => _hechas.stream;

final _enCurso = <(Repositorio, String), Future<Novedades?>>{};

/// Lee los archivos de los actuados cuya sumilla no basta, guarda lo que decide
/// cada uno y pone la agenda al día con lo que se descubra. Nulo si no había
/// nada que añadir.
///
/// Todo pasa en este equipo: el archivo no se envía a ninguna parte. Si ya se
/// están leyendo los del mismo expediente, espera y mira si queda alguno.
Future<Novedades?> leerArchivos(Repositorio repo, String expedienteId, {String? autorId, DateTime? ahora}) {
  final clave = (repo, expedienteId);
  final anterior = _enCurso[clave]?.then<void>((_) {}, onError: (Object _) {}) ?? Future<void>.value();
  late final Future<Novedades?> este;
  este = anterior.then((_) => _leer(repo, expedienteId, autorId, ahora)).whenComplete(() {
    if (identical(_enCurso[clave], este)) _enCurso.remove(clave);
  });
  return _enCurso[clave] = este;
}

Future<Novedades?> _leer(Repositorio repo, String id, String? autorId, DateTime? ahora) async {
  final actos = await repo.actuaciones(id);
  final sinMirar = [
    for (final a in actos)
      if (a.extracto == null && faltaDocumento(a)) a,
  ];
  if (sinMirar.isEmpty) return null;
  final archivos = {for (final f in await repo.archivos(expedienteId: id)) ?f.actuacionId: f};
  final extractos = <String, String>{};
  for (final a in sinMirar.where((a) => archivos.containsKey(a.id)).take(_maximo)) {
    final Uint8List bytes;
    try {
      bytes = await repo.descargarArchivo(archivos[a.id]!);
    } on ErrorDatos {
      // Sin conexión, por ejemplo: se intentará otra vez.
      continue;
    }
    extractos[a.id] = extractoDe(await textoDeArchivo(bytes), acto: actoDe(a));
  }
  if (extractos.isEmpty) return null;

  // Sobre la versión guardada: alguien pudo cambiarlo mientras se leía.
  Future<void> guardar() async {
    for (final a in await repo.actuaciones(id)) {
      final e = extractos[a.id];
      if (e != null && a.extracto == null) await repo.guardarActuacion(a.copyWith(extracto: e));
    }
  }

  final conTexto = {
    for (final MapEntry(:key, :value) in extractos.entries)
      if (value.isNotEmpty) key,
  };
  if (conTexto.isEmpty) {
    await guardar();
    return null;
  }
  final n = await conAgenda(repo, id, guardar, autorId: autorId, ahora: ahora, releidos: conTexto);
  _hechas.add((repo, id, n));
  return n;
}

/// El tipo de acto que le puso el CEJ: «AUTO», «DECRETO»…
String actoDe(Actuacion a) => RegExp(r'^CEJ · ([^·—]+)').firstMatch(a.texto)?[1]?.trim() ?? '';

/// El texto de un PDF o un Word; vacío si es una imagen, un escaneo, o un
/// archivo dañado o cifrado.
Future<String> textoDeArchivo(Uint8List b) async {
  final inicio = latin1.decode(b.length > 1024 ? Uint8List.sublistView(b, 0, 1024) : b);
  try {
    return inicio.contains('%PDF-') ? await textoPdf(b) : textoWord(b);
  } on FormatException {
    return '';
  } on ErrorImportacion {
    return '';
  } on RangeError {
    return '';
  }
}
