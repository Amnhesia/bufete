import 'dart:async';
import 'dart:convert';

import 'package:bufete/core/cej.dart';
import 'package:bufete/core/identidad_cej.dart';
import 'package:bufete/data/actualizador_cej.dart';
import 'package:bufete/data/modelos.dart';
import 'package:bufete/data/repositorio_demo.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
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
  List<Object?> get tipos => [for (final m in enviados) m['tipo']];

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
  Future<void> reposo() => Future<void>.delayed(const Duration(milliseconds: 60));

  ActualizadorCej actualizar(List<String> ids, {bool conDocumentos = true, IdentidadCej? Function()? identidad}) {
    final a = ActualizadorCej(
      canal: canal,
      repo: repo,
      cola: [for (final id in ids) exp(id)],
      parteDe: (e) => 'PARTE',
      conDocumentos: conDocumentos,
      identidad: identidad,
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
    expect(canal.tipos.last, 'cerrar');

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
  });

  test('la segunda vez no repite nada ni vuelve a pedir archivos', () async {
    actualizar(['e1'], conDocumentos: false);
    canal.responder(_detalle('04127-2026-0-1801-JR-CI-05'));
    await reposo();
    final n = (await repo.actuaciones('e1')).length;
    todos = await repo.expedientes();

    final b = actualizar(['e1']);
    canal.responder(_detalle('04127-2026-0-1801-JR-CI-05'));
    await reposo();
    expect(b.fase, FaseCej.terminado);
    expect(b.resultados.single.sinNovedades, isTrue);
    expect(canal.tipos, isNot(contains('documentos')));
    expect(await repo.actuaciones('e1'), hasLength(n));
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
    expect(a.resultados.single.fallidos.single, contains('2'));
  });

  test('varios seguidos, saltando uno', () async {
    final a = actualizar(['e1', 'e2', 'e3'], conDocumentos: false);
    canal.responder(_detalle('04127-2026-0-1801-JR-CI-05'));
    await reposo();
    expect(a.indice, 1);
    a.saltar();
    expect(a.indice, 2);
    canal.responder(_detalle('01187-2026-0-1817-JP-FC-02', estado: 'ARCHIVO DEFINITIVO'));
    await reposo();
    expect(a.fase, FaseCej.terminado);
    expect([for (final c in a.resultados) c.expediente.id], ['e1', 'e3']);
    expect(a.resultados.last.archivado, isTrue);
    expect(canal.tipos.where((t) => t == 'cerrar'), hasLength(1), reason: 'la ventana se cierra al final');
  });

  test('como mucho quince archivos, los más recientes', () async {
    final a = actualizar(['e1']);
    canal.responder(
      _detalle(
        '04127-2026-0-1801-JR-CI-05',
        textos: [
          for (var i = 20; i > 0; i--)
            'Fecha de Resolución:\t${'$i'.padLeft(2, '0')}/11/2026\nResolución:\t$i\nActo:\tDECRETO\nSumilla:\tN $i',
        ],
      ),
    );
    await reposo();
    expect(canal.enviados.last['indices'], [for (var i = 0; i < 15; i++) i]);
    expect(a.documentosPedidos, 15);
    canal.responder({'tipo': 'documentos_fin'});
    await reposo();
    expect(a.resultados.single.sinTraer, 5);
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
    expect(
      nombreDocumentoCej(MovimientoCej(fecha: DateTime(2026, 1, 9), resolucion: 'Resolución 5'), 'pdf'),
      '2026-01-09 Resolución 5 Documento.pdf',
    );
  });
}
