import 'dart:async';
import 'dart:convert';

import 'package:bufete/core/cej.dart';
import 'package:bufete/core/identidad_cej.dart';
import 'package:bufete/data/actualizador_cej.dart';
import 'package:bufete/data/modelos.dart';
import 'package:bufete/data/repositorio.dart';
import 'package:bufete/data/repositorio_demo.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';

/// Hace de complemento: guarda lo que pide la aplicación y responde a mano.
class _Canal implements CanalCej {
  final _c = StreamController<Map<Object?, Object?>>.broadcast();
  final enviados = <Map<String, Object?>>[];

  @override
  Stream<Map<Object?, Object?>> get mensajes => _c.stream;

  @override
  void enviar(Map<String, Object?> mensaje) => enviados.add(mensaje);

  String get id => enviados.lastWhere((m) => m['tipo'] == 'consultar')['id']! as String;

  /// Sin los acuses de cada archivo guardado.
  List<Object?> get tipos => [
    for (final m in enviados)
      if (m['tipo'] != 'guardado') m['tipo'],
  ];
  List<Map<String, Object?>> get acuses => [
    for (final m in enviados)
      if (m['tipo'] == 'guardado') {...m}..removeWhere((k, _) => k == 'tipo' || k == 'id'),
  ];

  void responder(Map<String, Object?> m) => _c.add({'id': id, ...m});
}

const _tres = 'Fecha de Resolución:\t15/12/2026\nResolución:\tTRES\nActo:\tAUTO\nSumilla:\tTRASLADO DE EXCEPCIONES';
const _escrito = 'Fecha de Ingreso:\t10/12/2026 11:42\nActo:\tESCRITO\nSumilla:\tCONTESTACIÓN DE DEMANDA';
const _uno = 'Fecha de Resolución:\t02/04/2026\nResolución:\tUNO\nActo:\tAUTO ADMISORIO\nSumilla:\tADMÍTASE';

Map<String, Object?> _detalle(
  String autos, {
  List<String> textos = const [_tres, _escrito, _uno],
  String estado = 'EN TRÁMITE',
}) => {
  'tipo': 'detalle',
  'cabecera':
      'Expediente N°:\t$autos\nEspecialista Legal:\tSOTO RUIZ, INÉS\nEstado:\t$estado\nEtapa Procesal:\tPOSTULATORIA',
  'movimientos': [
    for (final t in textos) {'texto': t, 'documento': !t.contains('ESCRITO')},
  ],
  'pagina': '',
  'codigo': autos,
  'parte': 'INVERSIONES SANTA ROSA',
};

const _e1 = '04127-2026-0-1801-JR-CI-05';

String _decreto(int i) =>
    'Fecha de Resolución:\t${'$i'.padLeft(2, '0')}/11/2026\nResolución:\t$i\nActo:\tDECRETO\nSumilla:\tN $i';

final _pdf = base64Encode(utf8.encode('%PDF-1.4 prueba'));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('es'));

  late RepositorioDemo repo;
  late _Canal canal;
  late List<Expediente> todos;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    repo = RepositorioDemo(await SharedPreferences.getInstance());
    canal = _Canal();
    todos = await repo.expedientes();
  });

  Expediente exp(String id) => todos.firstWhere((e) => e.id == id);
  Future<Expediente> guardado(String id) async => (await repo.expedientes()).firstWhere((e) => e.id == id);
  Future<Actuacion> acto(String parte) async =>
      (await repo.actuaciones('e1')).firstWhere((a) => a.delCej && a.texto.contains(parte));
  Future<void> reposo() => Future<void>.delayed(const Duration(milliseconds: 60));

  ActualizadorCej actualizar(
    List<String> ids, {
    bool conDocumentos = true,
    bool dejarAbierta = false,
    IdentidadCej? Function()? identidad,
    ValueChanged<Expediente>? alGuardar,
    bool Function(Expediente)? sinArchivos,
    ValueChanged<Expediente>? alConfirmar,
  }) {
    final a = ActualizadorCej(
      canal: canal,
      repo: repo,
      cola: [for (final id in ids) exp(id)],
      parteDe: (e) => 'PARTE',
      conDocumentos: conDocumentos,
      dejarAbierta: dejarAbierta,
      identidad: identidad,
      alGuardar: alGuardar,
      sinArchivos: sinArchivos,
      alConfirmarSinArchivos: alConfirmar,
    )..iniciar();
    addTearDown(a.dispose);
    return a;
  }

  test('de principio a fin: movimientos, estado, especialista y archivos', () async {
    final antes = (await repo.actuaciones('e1')).length;
    final a = actualizar(['e1']);
    final pedido = canal.enviados.single;
    expect(pedido['parte'], 'PARTE');
    expect(pedido['numero'], {
      'expediente': '04127',
      'anio': '2026',
      'incidente': '0',
      'distrito': '1801',
      'organo': 'JR',
      'especialidad': 'CI',
      'juzgado': '05',
    });

    canal.responder({'tipo': 'fase', 'fase': 'captcha'});
    await reposo();
    expect(a.fase, FaseCej.captcha);
    expect(a.fase.esperaPersona, isTrue);

    canal.responder(_detalle('04127-2026-0-1801-JR-CI-05'));
    await reposo();
    expect(a.fase, FaseCej.documentos);
    expect(canal.enviados.last['indices'], [0, 2], reason: 'el escrito no trae archivo');

    canal
      ..responder({'tipo': 'documento', 'indice': 0, 'datos': _pdf})
      ..responder({'tipo': 'documento', 'indice': 2, 'error': 'el CEJ respondió 500'})
      ..responder({'tipo': 'documentos_fin'});
    await reposo();
    expect(a.fase, FaseCej.terminado);
    expect(a.sigueAbierta, isTrue, reason: 'para bajar a mano el que falló');
    expect(canal.tipos.last, 'documentos');

    final c = a.resultados.single;
    expect([for (final m in c.nuevos) m.resolucion], ['TRES', null, 'UNO']);
    expect(c.estado, 'EN TRÁMITE · POSTULATORIA');
    expect(c.especialista, 'SOTO RUIZ, INÉS');
    expect(c.documentos, 1);
    expect(c.fallidos.single, contains('el CEJ respondió 500'));

    expect(await repo.actuaciones('e1'), hasLength(antes + 3));
    final e = await guardado('e1');
    expect(e.cejEstado, 'EN TRÁMITE · POSTULATORIA');
    expect(e.cejParte, 'INVERSIONES SANTA ROSA');
    expect(e.especialista, 'SOTO RUIZ, INÉS');
    expect(e.organo, exp('e1').organo, reason: 'el nombre que puso el estudio se respeta');
    expect(e.cejRevisado, isNotNull);
    final archivo = (await repo.archivos(expedienteId: 'e1')).firstWhere((x) => x.nombre.startsWith('2026-12-15'));
    expect(archivo.nombre, '2026-12-15 Res. TRES AUTO.pdf');
    expect(archivo.categoria, CategoriaArchivo.resolucion);
    expect(utf8.decode(await repo.descargarArchivo(archivo)), startsWith('%PDF'));
    final tres = await acto('TRES'), uno = await acto('UNO');
    expect(archivo.actuacionId, tres.id, reason: 'el archivo queda en su actuado');
    expect([tres.documento, uno.documento], [ArchivoEnCej.traido, ArchivoEnCej.fallido]);
    expect((await acto('ESCRITO')).documento, ArchivoEnCej.ninguno, reason: 'el CEJ no ofrece archivo');
    expect(c.ofrecidos, 2);
    expect([for (final (m, x) in c.traidos) (m.resolucion, x.id)], [('TRES', archivo.id)]);
  });

  test('consta qué actuados no tienen archivo, y se corrige si el CEJ lo publica después', () async {
    // Pegados a mano: no se sabe.
    await repo.registrarRevisionCej(exp('e1'), movimientos: leerTextoCej('$_uno\n$_escrito').movimientos);
    expect([(await acto('UNO')).documento, (await acto('ESCRITO')).documento], [null, null]);

    final sinNada = _detalle(_e1);
    for (final m in sinNada['movimientos']! as List<Map<String, Object>>) {
      m['documento'] = false;
    }
    final a = actualizar(['e1'], sinArchivos: (_) => true);
    canal.responder(sinNada);
    await reposo();
    expect(a.fase, FaseCej.terminado, reason: 'no hay nada que traer');
    expect(a.resultados.single.ofrecidos, 0);
    for (final x in ['UNO', 'TRES', 'ESCRITO']) {
      expect((await acto(x)).documento, ArchivoEnCej.ninguno, reason: x);
    }

    actualizar(['e1']);
    canal.responder(_detalle(_e1));
    await reposo();
    expect(canal.enviados.last['indices'], [0, 2]);
    expect((await acto('UNO')).documento, ArchivoEnCej.pendiente);
    expect((await acto('ESCRITO')).documento, ArchivoEnCej.ninguno);
  });

  test('la segunda vez solo pide lo que falló', () async {
    actualizar(['e1']);
    canal.responder(_detalle(_e1));
    await reposo();
    canal
      ..responder({'tipo': 'documento', 'indice': 0, 'datos': _pdf})
      ..responder({'tipo': 'documento', 'indice': 2, 'error': 'el CEJ respondió 500'})
      ..responder({'tipo': 'documentos_fin'});
    await reposo();
    final n = (await repo.actuaciones('e1')).length;

    final b = actualizar(['e1']);
    canal.responder(_detalle(_e1));
    await reposo();
    expect(canal.enviados.last['indices'], [2]);
    canal
      ..responder({'tipo': 'documento', 'indice': 2, 'datos': _pdf})
      ..responder({'tipo': 'documentos_fin'});
    await reposo();
    expect(b.resultados.single.nuevos, isEmpty);
    expect(b.resultados.single.documentos, 1);
    expect((await acto('UNO')).documento, ArchivoEnCej.traido);
    expect(await repo.actuaciones('e1'), hasLength(n));

    // Con todo en su sitio no se pide nada.
    todos = await repo.expedientes();
    canal.enviados.clear();
    final c = actualizar(['e1']);
    canal.responder(_detalle(_e1));
    await reposo();
    expect(c.fase, FaseCej.terminado);
    expect(c.resultados.single.sinNovedades, isTrue);
    expect(canal.tipos, isNot(contains('documentos')));
  });

  test('trae los archivos de actuados que ya estaban registrados', () async {
    // Pegados a mano: entonces no se sabía si tenían archivo.
    await repo.registrarRevisionCej(
      exp('e1'),
      movimientos: leerTextoCej([_tres, _escrito, _uno].join('\n')).movimientos,
    );
    expect((await acto('TRES')).documento, isNull);

    final a = actualizar(['e1'], conDocumentos: false);
    canal.responder(_detalle(_e1));
    await reposo();
    expect(a.fase, FaseCej.terminado);
    expect((await acto('TRES')).documento, ArchivoEnCej.pendiente, reason: 'consta aunque no se pida');

    final b = actualizar(['e1']);
    canal.responder(_detalle(_e1));
    await reposo();
    expect(b.fase, FaseCej.documentos);
    expect(canal.enviados.last['indices'], [0, 2]);
  });

  test('un archivo que ya se había traído se engancha sin descargarlo otra vez', () async {
    final m = leerTextoCej(_tres).movimientos.single;
    await repo.registrarRevisionCej(exp('e1'), movimientos: [m]);
    final suelto = await repo.subirArchivo(
      expedienteId: 'e1',
      nombre: nombreDocumentoCej(m, 'pdf'),
      bytes: base64Decode(_pdf),
      fecha: m.fecha,
      notas: 'Revisado por Carlos',
    );
    actualizar(['e1']);
    canal.responder(_detalle(_e1));
    await reposo();
    expect(canal.enviados.last['indices'], [2]);
    final a = (await repo.archivos(expedienteId: 'e1')).firstWhere((x) => x.id == suelto.id);
    expect(a.actuacionId, (await acto('TRES')).id);
    expect(a.notas, 'Revisado por Carlos');
  });

  test('dos actos iguales del mismo día no se confunden', () async {
    String decreto(String s) => 'Fecha de Resolución:\t15/12/2026\nResolución:\tTRES\nActo:\tDECRETO\nSumilla:\t$s';
    final textos = [decreto('PRIMERO'), decreto('SEGUNDO')];
    final segundo = leerTextoCej(textos.last).movimientos.single;
    await repo.subirArchivo(
      expedienteId: 'e1',
      nombre: nombreDocumentoCej(segundo, 'pdf'),
      bytes: base64Decode(_pdf),
      notas: 'SEGUNDO',
    );
    actualizar(['e1']);
    canal.responder(_detalle(_e1, textos: textos));
    await reposo();
    expect(canal.enviados.last['indices'], [0]);
    expect((await acto('SEGUNDO')).documento, ArchivoEnCej.traido);
    expect((await acto('PRIMERO')).documento, ArchivoEnCej.pendiente);
  });

  test('un archivo borrado no vuelve solo; se puede pedir otra vez', () async {
    actualizar(['e1']);
    canal.responder(_detalle(_e1));
    await reposo();
    canal
      ..responder({'tipo': 'documento', 'indice': 0, 'datos': _pdf})
      ..responder({'tipo': 'documento', 'indice': 2, 'datos': _pdf})
      ..responder({'tipo': 'documentos_fin'});
    await reposo();
    final tres = await acto('TRES');
    final suyo = (await repo.archivos(expedienteId: 'e1')).firstWhere((x) => x.actuacionId == tres.id);
    await repo.eliminarArchivo(suyo);

    final b = actualizar(['e1']);
    canal.responder(_detalle(_e1));
    await reposo();
    expect(b.fase, FaseCej.terminado);

    await repo.marcarArchivoCej(tres.id, ArchivoEnCej.pendiente);
    actualizar(['e1']);
    canal.responder(_detalle(_e1));
    await reposo();
    expect(canal.enviados.last['indices'], [0]);
  });

  test('borrar un actuado no borra su archivo, y al volver lo recupera', () async {
    actualizar(['e1']);
    canal.responder(_detalle(_e1, textos: [_tres]));
    await reposo();
    canal
      ..responder({'tipo': 'documento', 'indice': 0, 'datos': _pdf})
      ..responder({'tipo': 'documentos_fin'});
    await reposo();
    final antes = await acto('TRES');
    await repo.eliminarActuacion(antes.id);
    Future<Archivo> suyo() async =>
        (await repo.archivos(expedienteId: 'e1')).firstWhere((x) => x.nombre.startsWith('2026-12-15'));
    expect((await suyo()).actuacionId, isNull);

    final b = actualizar(['e1']);
    canal.responder(_detalle(_e1, textos: [_tres]));
    await reposo();
    expect(b.fase, FaseCej.terminado, reason: 'no hace falta descargarlo');
    final ahora = await acto('TRES');
    expect(ahora.id, isNot(antes.id));
    expect((await suyo()).actuacionId, ahora.id);
  });

  test('si el CEJ deja de entregar archivos no se insiste', () async {
    final a = actualizar(['e1']);
    canal.responder(_detalle(_e1, textos: [for (var i = 9; i > 0; i--) _decreto(i)]));
    await reposo();
    for (var i = 0; i < 3; i++) {
      canal.responder({'tipo': 'documento', 'indice': i, 'error': 'el CEJ respondió 403'});
    }
    await reposo();
    expect(a.fase, FaseCej.terminado);
    final c = a.resultados.single;
    expect(c.sinTraer, 6);
    expect(c.fallidos.last, contains('3 seguidos'));
    expect(a.sigueAbierta, isTrue);
    expect(canal.tipos.last, 'parar', reason: 'la ventana queda abierta, pero ya no descarga');

    // La próxima vez, primero los que no se llegaron a pedir.
    actualizar(['e1']);
    canal.responder(_detalle(_e1, textos: [for (var i = 9; i > 0; i--) _decreto(i)]));
    await reposo();
    expect(canal.enviados.last['indices'], [3, 4, 5, 6, 7, 8, 0, 1, 2]);
  });

  test('el detalle de otro expediente no se guarda', () async {
    final n = (await repo.actuaciones('e1')).length;
    final a = actualizar(['e1']);
    canal.responder(_detalle('09999-2026-0-1801-JR-CI-05'));
    await reposo();
    expect(a.fase, FaseCej.elegir);
    expect(a.detalle, contains('09999-2026-0-1801-JR-CI-05'));
    expect(await repo.actuaciones('e1'), hasLength(n));
    expect((await guardado('e1')).cejRevisado, exp('e1').cejRevisado);
  });

  test('una página que no se reconoce no cuenta como revisión', () async {
    final a = actualizar(['e1']);
    canal.responder({
      'tipo': 'detalle',
      'cabecera': 'Servicio no disponible',
      'movimientos': <Object>[],
      'pagina': 'Error',
    });
    await reposo();
    expect(a.fase, FaseCej.detenido);
    expect((await guardado('e1')).cejRevisado, exp('e1').cejRevisado);
  });

  test('si se cierra la ventana se puede reintentar', () async {
    final a = actualizar(['e1']);
    final primera = canal.id;
    canal.responder({'tipo': 'cerrada'});
    await reposo();
    expect(a.fase, FaseCej.detenido);
    a.reintentar();
    expect(canal.id, isNot(primera));
    // Lo que llegue tarde de la consulta anterior se ignora.
    canal.responder({..._detalle('04127-2026-0-1801-JR-CI-05'), 'id': primera});
    await reposo();
    expect(a.fase, FaseCej.abriendo);
    expect(a.resultados, isEmpty);
  });

  test('cerrar la ventana mientras se traen archivos conserva lo guardado', () async {
    final a = actualizar(['e1']);
    canal.responder(_detalle('04127-2026-0-1801-JR-CI-05'));
    await reposo();
    canal.responder({'tipo': 'cerrada'});
    await reposo();
    expect(a.fase, FaseCej.terminado);
    expect(a.resultados.single.nuevos, hasLength(3));
    expect(a.resultados.single.sinTraer, 2);
    expect((await acto('TRES')).documento, ArchivoEnCej.pendiente);
  });

  test('varios seguidos, saltando uno', () async {
    final a = actualizar(['e1', 'e2', 'e3'], conDocumentos: false);
    canal.responder(_detalle('04127-2026-0-1801-JR-CI-05'));
    await reposo();
    expect(a.indice, 1);
    a.saltar();
    expect(a.indice, 2);
    canal.responder(_detalle('01187-2026-0-3207-JP-FC-02', estado: 'ARCHIVO DEFINITIVO'));
    await reposo();
    expect(a.fase, FaseCej.terminado);
    expect([for (final c in a.resultados) c.expediente.id], ['e1', 'e3']);
    expect(a.resultados.last.archivado, isTrue);
    expect(canal.tipos.where((t) => t == 'cerrar'), hasLength(1), reason: 'la ventana se cierra al final');
  });

  test('«Abrir el CEJ» pone los datos, guarda lo nuevo y deja su ventana abierta', () async {
    final a = actualizar(['e1'], conDocumentos: false, dejarAbierta: true);
    expect(canal.tipos, ['consultar']);
    expect(canal.enviados.single['parte'], 'PARTE');
    canal.responder(_detalle(_e1));
    await reposo();
    expect(a.fase, FaseCej.terminado);
    expect(a.sigueAbierta, isTrue);
    expect(canal.tipos, ['consultar', 'documentos']);
    expect(canal.enviados.last['indices'], isEmpty, reason: 'solo cambia el aviso a «Listo»');
    expect(canal.tipos, isNot(contains('cerrar')));
  });

  test('«Abrir el CEJ» con archivos: abierta también si se dejan a medias', () async {
    final a = actualizar(['e1'], dejarAbierta: true);
    canal.responder(_detalle(_e1));
    await reposo();
    canal
      ..responder({'tipo': 'documento', 'indice': 0, 'datos': _pdf})
      ..responder({'tipo': 'documento', 'indice': 2, 'error': 'el CEJ respondió 500'})
      ..responder({'tipo': 'documentos_fin'});
    await reposo();
    expect(a.sigueAbierta, isTrue);
    expect(canal.tipos, ['consultar', 'documentos']);

    canal.enviados.clear();
    final b = actualizar(['e1'], dejarAbierta: true);
    canal.responder(_detalle(_e1));
    await reposo();
    expect(b.fase, FaseCej.documentos);
    b.saltar();
    expect(b.sigueAbierta, isTrue);
    expect(canal.tipos.last, 'parar');
  });

  test('lo que la persona baja después en la ventana del CEJ llega a su actuado', () async {
    final a = actualizar(['e1']);
    canal.responder(_detalle(_e1));
    await reposo();
    canal
      ..responder({'tipo': 'documento', 'indice': 0, 'error': 'el CEJ no dejó descargarlo (403)'})
      ..responder({'tipo': 'documentos_fin', 'informe': 'Intentos: 1'});
    await reposo();
    final c = a.resultados.single;
    expect((a.fase, a.sigueAbierta, c.fallidos.length, c.sinTraer), (FaseCej.terminado, true, 1, 1));
    expect(c.informe, 'Intentos: 1');
    expect(canal.acuses, isEmpty, reason: 'un fallo no se acusa');

    // El que falló y el que no llegó a pedirse.
    var avisos = 0;
    a.addListener(() => avisos++);
    for (final i in [0, 2]) {
      canal.responder({'tipo': 'documento', 'indice': i, 'datos': base64Encode(utf8.encode('%PDF-1.4 $i'))});
    }
    await reposo();
    expect((c.fallidos.length, c.sinTraer, c.documentos), (0, 0, 2));
    expect(avisos, greaterThanOrEqualTo(2));
    expect([(await acto('TRES')).documento, (await acto('UNO')).documento], everyElement(ArchivoEnCej.traido));

    // Otra vez el mismo, y uno cuyo botón no se había reconocido.
    canal
      ..responder({'tipo': 'documento', 'indice': 0, 'datos': _pdf})
      ..responder({'tipo': 'documento', 'indice': 1, 'datos': _pdf});
    await reposo();
    expect(canal.acuses, [
      {'indice': 0, 'ok': true},
      {'indice': 2, 'ok': true},
      {'indice': 0, 'ok': true, 'ya': true},
      {'indice': 1, 'ok': true},
    ]);
    expect((await acto('ESCRITO')).documento, ArchivoEnCej.traido);
    expect((await repo.archivos(expedienteId: 'e1')).where((x) => x.actuacionId != null), hasLength(3));

    canal.responder({'tipo': 'cerrada'});
    await reposo();
    expect((a.fase, a.sigueAbierta), (FaseCej.terminado, false));
  });

  test('si la sumilla no dice qué se decide, se lee el archivo que se acaba de traer', () async {
    final pdf = pw.Document()
      ..addPage(
        pw.Page(build: (_) => pw.Text('RESOLUCIÓN NÚMERO TRES\nSE RESUELVE: DECLARAR FUNDADA la excepción deducida.')),
      );
    final a = actualizar(['e1']);
    canal.responder(
      _detalle(
        _e1,
        textos: ['Fecha de Resolución:\t15/12/2026\nResolución:\tTRES\nActo:\tAUTO\nSumilla:\tSE RESUELVE'],
      ),
    );
    await reposo();
    canal
      ..responder({'tipo': 'documento', 'indice': 0, 'datos': base64Encode(await pdf.save())})
      ..responder({'tipo': 'documentos_fin'});
    await reposo();
    final c = a.resultados.single;
    for (var i = 0; c.leyendo && i < 100; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect((await acto('TRES')).extracto, 'DECLARAR FUNDADA la excepción deducida.');
    expect(c.novedades.analisis!.lectura((await acto('TRES')).id)!.titular, 'Excepción fundada');
    expect(c.novedades.nuevos, hasLength(1));
  });

  test('las resoluciones que antes se perdían aparecen, con su archivo', () async {
    // Registrado con una versión anterior: solo el escrito, y sin archivo.
    final viejo = leerTextoCej(_escrito).movimientos;
    await repo.registrarRevisionCej(exp('e1'), movimientos: viejo, conArchivo: {});
    expect((await acto('ESCRITO')).documento, ArchivoEnCej.ninguno);

    final a = actualizar(['e1'], sinArchivos: (_) => true);
    canal.responder(
      _detalle(_e1, textos: [_tres.replaceFirst('Fecha de Resolución', 'Fecha de ResoluciÃ³n'), _escrito]),
    );
    await reposo();
    expect(a.fase, FaseCej.documentos);
    expect(canal.enviados.last['indices'], [0]);
    canal
      ..responder({'tipo': 'documento', 'indice': 0, 'datos': _pdf})
      ..responder({'tipo': 'documentos_fin'});
    await reposo();
    final c = a.resultados.single;
    expect(([for (final m in c.nuevos) m.resolucion], c.documentos, c.sinLeer).toString(), '([TRES], 1, 0)');
    expect((await acto('TRES')).documento, ArchivoEnCej.traido);
  });

  test('un movimiento que no se entiende se avisa y no se confunde con «no tiene archivos»', () async {
    final a = actualizar(['e1']);
    final m = _detalle(_e1, textos: [_escrito, 'Día:\tonce\nActo:\tAUTO\nSumilla:\tPRIVADO'])
      ..['informe'] = 'Recuadros: 2';
    canal.responder(m);
    await reposo();
    final c = a.resultados.single;
    expect((a.fase, c.sinLeer, c.sinBoton), (FaseCej.terminado, 1, false));
    expect(c.informe, 'Recuadros: 2\n--- Sin leer: D<ed>a: | Acto: | Sumilla:');

    // Si la persona baja ese archivo, se le dice que no hay dónde ponerlo.
    final b = actualizar(['e1'], dejarAbierta: true);
    canal.responder(m);
    await reposo();
    expect(b.sigueAbierta, isTrue);
    canal.responder({'tipo': 'documento', 'indice': 1, 'datos': _pdf});
    await reposo();
    expect(canal.acuses.single, {'indice': 1, 'ok': false, 'error': 'no se entendió ese movimiento del CEJ'});
  });

  test('si vuelve al detalle con algo pendiente, se pide otra vez', () async {
    final a = actualizar(['e1']);
    canal.responder(_detalle(_e1));
    await reposo();
    canal
      ..responder({'tipo': 'documento', 'indice': 0, 'datos': _pdf})
      ..responder({'tipo': 'documento', 'indice': 2, 'error': 'el CEJ respondió «Verificando»'})
      ..responder({'tipo': 'documentos_fin'});
    await reposo();
    final n = (await repo.actuaciones('e1')).length;
    canal.enviados.clear();
    canal._c.add({'id': a.idConsulta, ..._detalle(_e1)});
    await reposo();
    expect(canal.tipos, ['documentos']);
    expect(canal.enviados.last['indices'], [2]);
    expect(await repo.actuaciones('e1'), hasLength(n));
  });

  test('los que quedaron en la computadora van a su actuado por su nombre', () async {
    final a = actualizar(['e1']);
    canal.responder(_detalle(_e1));
    await reposo();
    canal
      ..responder({'tipo': 'documento', 'indice': 0, 'disco': '01 2026-12-15 AUTO.pdf'})
      ..responder({'tipo': 'documento', 'indice': 2, 'disco': '03 2026-04-02 AUTO ADMISORIO (1).doc'})
      ..responder({'tipo': 'documentos_fin'});
    await reposo();
    final c = a.resultados.single;
    expect((c.fallidos.length, c.sinTraer, c.enComputadora.length, a.sigueAbierta), (0, 0, 2, false));
    expect((await acto('TRES')).documento, ArchivoEnCej.pendiente);

    Uint8List b(String s) => utf8.encode(s);
    final dudas = await a.adjuntarDescargados(c, [
      (nombre: '03 2026-04-02 AUTO ADMISORIO (1).doc', bytes: b('%PDF-1.4 uno')),
      (nombre: 'recibo de luz.pdf', bytes: b('%PDF-1.4 luz')),
      (nombre: '01 2026-12-15 AUTO.pdf', bytes: b('')),
    ]);
    expect(dudas, hasLength(2));
    expect(dudas.first, contains('recibo de luz.pdf'));
    expect(c.enComputadora, hasLength(1), reason: 'el vacío se puede volver a elegir');
    final uno = await acto('UNO');
    final suyo = (await repo.archivos(expedienteId: 'e1')).singleWhere((x) => x.actuacionId == uno.id);
    expect((suyo.nombre, uno.documento), ('2026-04-02 Res. UNO AUTO ADMISORIO.pdf', ArchivoEnCej.traido));

    // Con el nombre que le pone el navegador si se baja dos veces.
    expect(
      await a.adjuntarDescargados(c, [(nombre: '01 2026-12-15 AUTO (2).PDF', bytes: b('%PDF-1.4 tres'))]),
      isEmpty,
    );
    expect((c.enComputadora.length, c.documentos), (0, 2));
    expect((await acto('TRES')).documento, ArchivoEnCej.traido);
  });

  test('uno solo trae todos; en cola, como mucho quince, los más recientes', () async {
    final textos = [for (var i = 20; i > 0; i--) _decreto(i)];
    final a = actualizar(['e1', 'e2']);
    canal.responder(_detalle(_e1, textos: textos));
    await reposo();
    expect(canal.enviados.last['indices'], [for (var i = 0; i < 15; i++) i]);
    expect(a.documentosPedidos, 15);
    a.saltar();
    expect(a.resultados.single.sinTraer, 20);

    actualizar(['e1']);
    canal.responder(_detalle(_e1, textos: textos));
    await reposo();
    expect(canal.enviados.last['indices'], [for (var i = 0; i < 20; i++) i]);
  });

  test('la pausa del CEJ se avisa y se sigue cuando enciende el botón', () async {
    final a = actualizar(['e1']);
    canal.responder({'tipo': 'fase', 'fase': 'pausa', 'detalle': 'Escribe el código y pulsa Enter.'});
    await reposo();
    expect(a.fase, FaseCej.pausa);
    expect(a.fase.esperaPersona, isTrue);
    expect(a.detalle, 'Escribe el código y pulsa Enter.');
    canal.responder({'tipo': 'fase', 'fase': 'pausa_larga'});
    await reposo();
    expect(a.fase, FaseCej.pausaLarga);
    canal.responder(_detalle(_e1));
    await reposo();
    expect(a.fase, FaseCej.documentos);
  });

  Map<String, Object?> sinBotones(String autos) => {
    ..._detalle(autos),
    'movimientos': [
      for (final t in [_tres, _escrito, _uno]) {'texto': t, 'documento': false},
    ],
    'informe': 'Recuadros: 3',
  };

  test('si no se ve «Descargar», se pregunta y la persona enseña cuál es', () async {
    final a = actualizar(['e1']);
    canal.responder(sinBotones(_e1));
    await reposo();
    expect((a.fase, a.fase.esperaPersona, a.informe), (FaseCej.sinBoton, true, 'Recuadros: 3'));
    expect(canal.tipos.last, 'preguntar_boton');
    expect((await acto('AUTO')).documento, isNull, reason: 'aún no se sabe');

    // Pulsó el del tercer recuadro; en el primero hay otro igual.
    canal.responder({
      'tipo': 'botones',
      'indices': [2, 0],
    });
    await reposo();
    expect(a.fase, FaseCej.documentos);
    expect(canal.enviados.last['indices'], [2, 0], reason: 'primero el que pulsó');
    for (final i in [2, 0]) {
      canal.responder({'tipo': 'documento', 'indice': i, 'datos': base64Encode(utf8.encode('%PDF-1.4 $i'))});
    }
    canal.responder({'tipo': 'documentos_fin'});
    await reposo();
    final c = a.resultados.single;
    expect((c.documentos, c.ofrecidos, c.sinBoton, a.sigueAbierta), (2, 2, false, false));
    expect((await acto('ESCRITO')).documento, ArchivoEnCej.ninguno);
  });

  test('si la persona dice que no tiene, no se le pregunta más', () async {
    final confirmados = <String>{};
    ActualizadorCej otra() =>
        actualizar(['e1'], sinArchivos: (e) => confirmados.contains(e.id), alConfirmar: (e) => confirmados.add(e.id));
    // Lo dice en la ventana del CEJ o en la aplicación.
    for (final desdeElCej in [true, false]) {
      confirmados.clear();
      final a = otra();
      canal.responder(sinBotones(_e1));
      await reposo();
      desdeElCej ? canal.responder({'tipo': 'sin_archivos'}) : a.noTieneArchivos();
      await reposo();
      expect((a.fase, a.resultados.single.ofrecidos, confirmados.single), (FaseCej.terminado, 0, 'e1'));
    }
    final b = otra();
    canal.responder(sinBotones(_e1));
    await reposo();
    expect((b.fase, b.resultados.single.sinBoton), (FaseCej.terminado, false));
    expect((await acto('ESCRITO')).documento, ArchivoEnCej.ninguno);
  });

  test('sin saber si tiene, no se dice que no hay archivo; al actualizar varios no se detiene', () async {
    final a = actualizar(['e1']);
    canal.responder(sinBotones(_e1));
    await reposo();
    a.saltar();
    await reposo();
    expect((a.fase, a.resultados.single.sinBoton, a.resultados.single.ofrecidos), (FaseCej.terminado, true, null));
    expect((await acto('AUTO')).documento, isNull);

    final b = actualizar(['e1', 'e2']);
    canal.responder(sinBotones(_e1));
    await reposo();
    expect((b.indice, b.resultados.single.sinBoton), (1, true));
  });

  test('un archivo que falla también refresca la pantalla', () async {
    var avisos = 0;
    actualizar(['e1'], alGuardar: (_) => avisos++);
    canal.responder(_detalle(_e1));
    await reposo();
    final antes = avisos;
    final pedidos = (canal.enviados.last['indices'] as List).cast<int>();
    canal.responder({'tipo': 'documento', 'indice': pedidos.first, 'error': 'no salió'});
    await reposo();
    expect(avisos, antes + 1);
  });

  test('si se desmarca traer los archivos, se dice cuántos quedaron', () async {
    final a = actualizar(['e1'], conDocumentos: false);
    canal.responder(_detalle(_e1));
    await reposo();
    final c = a.resultados.single;
    expect((c.sinTraer, c.sinPedir), (2, true));
    expect(canal.tipos.last, 'cerrar');
  });

  test('los datos de identidad se ponen solos si están guardados', () async {
    IdentidadCej? datos;
    final a = actualizar(['e1'], identidad: () => datos);

    // Sin guardar: se avisa y no se envía nada.
    canal.responder({'tipo': 'fase', 'fase': 'identidad'});
    await reposo();
    expect(a.fase, FaseCej.identidad);
    expect(a.fase.esperaPersona, isTrue);
    expect(canal.tipos, ['consultar']);

    // Se guardan en ese momento y se ponen sin volver a empezar.
    datos = IdentidadCej(
      tipo: DocumentoCej.dni,
      numero: '12345678',
      emision: DateTime(2020, 7, 1),
      nacimiento: DateTime(1990, 3, 5),
    );
    a.ponerIdentidad();
    expect(canal.enviados.last, {
      'tipo': 'identidad',
      'id': canal.id,
      'datos': {
        'tipo': 'dni',
        'numero': '12345678',
        'verificador': null,
        'emision': '2020-07-01',
        'nacimiento': '1990-03-05',
      },
    });
    canal.responder({'tipo': 'fase', 'fase': 'identidad_lista', 'detalle': 'Código de verificación'});
    await reposo();
    expect(a.fase, FaseCej.identidadLista);
    expect(a.detalle, 'Código de verificación');

    // La próxima vez que el CEJ los pida van solos.
    canal.responder({'tipo': 'fase', 'fase': 'identidad'});
    await reposo();
    expect(canal.tipos, ['consultar', 'identidad', 'identidad']);
  });

  test('un expediente recién abierto pasa a «En trámite»', () async {
    expect(exp('e4').estado, EstadoExpediente.abierto);
    await repo.registrarRevisionCej(exp('e4'), estado: 'ARCHIVO DEFINITIVO');
    expect((await guardado('e4')).estado, EstadoExpediente.abierto);
    await repo.registrarRevisionCej(exp('e4'), estado: 'EN TRÁMITE');
    expect((await guardado('e4')).estado, EstadoExpediente.tramite);
  });

  test('tipo de archivo y nombre', () {
    Uint8List b(List<int> x) => Uint8List.fromList(x);
    expect(extensionPorContenido(utf8.encode('%PDF-1.7')), 'pdf');
    expect(extensionPorContenido(b([0xD0, 0xCF, 0x11, 0xE0, 1])), 'doc');
    expect(extensionPorContenido(utf8.encode('<html>')), isNull);
    expect(extensionPorContenido(b([])), isNull);
    expect(extensionPorContenido(b([]), 'res.doc'), isNull);
    expect(extensionPorContenido(utf8.encode('\n\n%PDF-1.4'), 'res.doc'), 'pdf', reason: 'manda el contenido');
    expect(extensionPorContenido(utf8.encode('<html xmlns:w="word">'), 'res_1.DOC'), 'doc');
    expect(extensionPorContenido(utf8.encode('MZ'), 'virus.exe'), isNull);
    expect(extensionPorContenido(b([0x50, 0x4B, 3, 4]), 'cuadro.xlsx'), 'xlsx');
    expect(extensionPorContenido(b([0x50, 0x4B, 3, 4]), 'cuadro.zip'), 'docx');
    expect(
      nombreDocumentoCej(MovimientoCej(fecha: DateTime(2026, 1, 9), resolucion: 'Resolución 5'), 'pdf'),
      '2026-01-09 Resolución 5 Documento.pdf',
    );
  });

  group('agregar un expediente que no está', () {
    const nuevo = '00077-2026-0-1801-JR-CI-09';
    Map<String, Object?> detalle([String autos = nuevo]) => {
      ..._detalle(autos),
      'partes': 'Parte\nTipo de Persona\nNombres\nDEMANDANTE\nJURIDICA\nEMPRESA NUEVA S.A.C.\nDEMANDADO\nNATURAL\nSOTO\nPAZ\nLUIS',
      'parte': 'SOTO PAZ',
    };

    ActualizadorCej agregar() {
      final a = ActualizadorCej.agregar(canal: canal, repo: repo, autorId: 'rosa', identidad: () => null)..iniciar();
      addTearDown(a.dispose);
      return a;
    }

    Future<Expediente> crear(ActualizadorCej a) async => repo.guardarExpediente(
      a.ficha!.expediente(
        id: repo.nuevoId(),
        referencia: 'N-1',
        clienteId: todos.first.clienteId,
        hoy: DateTime(2026, 12, 29),
        posicion: Posicion.demandada,
      ),
    );

    test('el CEJ se abre en blanco y nada se guarda hasta que se dice quién es el cliente', () async {
      final a = agregar();
      expect(canal.enviados.last, {'tipo': 'consultar', 'id': a.idConsulta, 'libre': true});
      canal.responder({'tipo': 'fase', 'fase': 'captcha'});
      await reposo();
      expect(a.fase, FaseCej.captcha);
      canal.responder(detalle());
      await reposo();
      expect((a.fase, a.cola.length, a.yaEstaba), (FaseCej.nuevo, 0, false));
      expect((await repo.expedientes()).length, todos.length);
      final f = a.ficha!;
      expect(
        ('${f.numero}', f.movimientos, f.partes.length, f.sugerida(const [])?.nombre),
        (nuevo, 3, 2, 'Luis Soto Paz'),
      );

      a.guardarNuevo(() => crear(a));
      await reposo();
      expect(a.fase, FaseCej.documentos);
      final e = (await repo.expedientes()).singleWhere((x) => x.autos == nuevo);
      expect(
        (e.contraparte, e.cejEstado, e.cejParte, e.posicion),
        ('EMPRESA NUEVA S.A.C.', 'EN TRÁMITE · POSTULATORIA', 'SOTO PAZ', Posicion.demandada),
      );
      expect(e.estado, EstadoExpediente.tramite);
      expect(e.cejRevisado, isNotNull);
      expect(await repo.actuaciones(e.id), hasLength(3));

      canal
        ..responder({'tipo': 'documento', 'indice': 0, 'datos': _pdf})
        ..responder({'tipo': 'documentos_fin'});
      await reposo();
      expect((a.fase, a.resultados.single.documentos), (FaseCej.terminado, 1));
      expect((await repo.archivos(expedienteId: e.id)).single.actuacionId, isNotNull);
    });

    test('si ya estaba, se actualiza y no se duplica', () async {
      final a = agregar();
      canal.responder(detalle(_e1));
      await reposo();
      expect((a.yaEstaba, a.actual.id, a.ficha), (true, 'e1', null));
      expect((await repo.expedientes()).length, todos.length);
      expect(await acto('TRES'), isNotNull);
    });

    test('la persona vuelve atrás y abre otro: vale el último', () async {
      final a = agregar();
      canal.responder(detalle());
      await reposo();
      canal.responder({'tipo': 'fase', 'fase': 'captcha'});
      await reposo();
      expect(a.fase, FaseCej.captcha);
      canal.responder(detalle('00088-2026-0-1801-JR-LA-02'));
      await reposo();
      expect(
        (a.fase, '${a.ficha!.numero}', a.ficha!.materia),
        (FaseCej.nuevo, '00088-2026-0-1801-JR-LA-02', 'Laboral'),
      );
    });

    test('con la ventana ya cerrada se guarda todo menos los archivos', () async {
      final a = agregar();
      canal.responder(detalle());
      await reposo();
      canal.responder({'tipo': 'cerrada'});
      await reposo();
      expect((a.fase, a.ventanaCerrada), (FaseCej.nuevo, true));
      a.guardarNuevo(() => crear(a));
      await reposo();
      final c = a.resultados.single;
      expect((a.fase, c.nuevos.length, c.sinTraer, c.sinPedir), (FaseCej.terminado, 3, 2, false));
    });

    test('si no se puede guardar, se dice y se puede reintentar', () async {
      final a = agregar();
      canal.responder(detalle());
      await reposo();
      a.guardarNuevo(() async => throw const ErrorDatos('Sin conexión.'));
      await reposo();
      expect((a.fase, a.detalle, a.cola.length), (FaseCej.nuevo, 'Sin conexión.', 0));
      a.guardarNuevo(() => crear(a));
      await reposo();
      expect((a.fase, a.cola.single.autos), (FaseCej.documentos, nuevo));
    });

    test('dos pulsaciones no lo guardan dos veces', () async {
      final a = agregar();
      canal.responder(detalle());
      await reposo();
      a
        ..guardarNuevo(() => crear(a))
        ..guardarNuevo(() => crear(a));
      await reposo();
      expect((await repo.expedientes()).where((x) => x.autos == nuevo), hasLength(1));
    });
  });
}
