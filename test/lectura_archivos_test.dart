import 'dart:typed_data';

import 'package:bufete/core/cej.dart';
import 'package:bufete/data/lectura_archivos.dart';
import 'package:bufete/data/modelos.dart';
import 'package:bufete/data/repositorio.dart';
import 'package:bufete/data/repositorio_demo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';

/// Falla al bajar los archivos mientras [sinRed].
class _Repo extends RepositorioDemo {
  _Repo(super.prefs);
  bool sinRed = false;
  int bajados = 0;

  @override
  Future<Uint8List> leerBytes(String ruta) {
    if (sinRed) throw const ErrorDatos('Sin conexión.');
    bajados++;
    return super.leerBytes(ruta);
  }
}

Future<Uint8List> _pdf(String texto) =>
    (pw.Document()..addPage(pw.MultiPage(build: (_) => [for (final l in texto.split('\n')) pw.Text(l)]))).save();

final _hoy = DateTime(2026, 11, 12, 9);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('es'));

  late _Repo repo;
  late Expediente e;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    repo = _Repo(await SharedPreferences.getInstance());
    await repo.iniciarSesion('rosa@estudio-demo.pe', 'demo');
    e = await repo.guardarExpediente(
      Expediente(
        id: repo.nuevoId(),
        referencia: 'P-1',
        titulo: 'Obligación de dar suma de dinero',
        materia: 'Civil',
        procedimiento: 'Abreviado',
        clienteId: (await repo.clientes()).first.id,
        apertura: DateTime(2026, 10),
        posicion: Posicion.demandada,
      ),
    );
  });

  /// Un actuado del CEJ, con su archivo si se da.
  Future<Actuacion> actuado(String acto, String sumilla, {Uint8List? archivo, String nombre = 'resolucion.pdf'}) async {
    final a = Actuacion(
      id: repo.nuevoId(),
      expedienteId: e.id,
      fecha: DateTime(2026, 11, 10, 12),
      texto: 'CEJ · $acto · Res. CUATRO${sumilla.isEmpty ? '' : ' — $sumilla'}',
      origen: 'cej',
      documento: archivo == null ? null : ArchivoEnCej.traido,
    );
    await repo.guardarActuacion(a);
    if (archivo != null) {
      await repo.subirArchivo(
        expedienteId: e.id,
        nombre: nombre,
        bytes: archivo,
        categoria: CategoriaArchivo.resolucion,
        actuacionId: a.id,
      );
    }
    return a;
  }

  Future<Actuacion> guardado(Actuacion a) async => (await repo.actuaciones(e.id)).singleWhere((x) => x.id == a.id);
  Future<List<Plazo>> agenda() async => [
    for (final p in await repo.plazos())
      if (p.expedienteId == e.id) p,
  ];

  const admisorio =
      'RESOLUCIÓN NÚMERO UNO\nAUTOS Y VISTOS; CONSIDERANDO: Que la demanda reúne los requisitos.\n'
      'SE RESUELVE: ADMITIR a trámite la demanda;\nTRASLADO a la parte demandada por el plazo de DIEZ DÍAS.\nNotifíquese.';

  test('lo que la sumilla calla sale del archivo y llega a la agenda', () async {
    final a = await actuado('AUTO', 'SE RESUELVE', archivo: await _pdf(admisorio));
    final n = await leerArchivos(repo, e.id, ahora: _hoy);
    expect(
      (await guardado(a)).extracto,
      'ADMITIR a trámite la demanda; TRASLADO a la parte demandada por el plazo de DIEZ DÍAS. Notifíquese.',
    );
    expect(n!.analisis!.ultimo!.titular, 'Admite la demanda');
    expect(n.agenda.marcar.map((p) => p.titulo), contains('Contestar la demanda'));
    final marcado = (await agenda()).singleWhere((p) => p.titulo == 'Contestar la demanda');
    expect(marcado.descripcion, contains('Sale de leer su archivo: compruébalo.'));

    // Ya está leído: no se baja ni se marca otra vez.
    final bajados = repo.bajados, marcas = (await agenda()).length;
    expect(await leerArchivos(repo, e.id, ahora: _hoy), isNull);
    expect((repo.bajados, (await agenda()).length), (bajados, marcas));
  });

  test('si la sumilla basta, el archivo ni se baja', () async {
    final a = await actuado(
      'DECRETO',
      'TÉNGASE POR APERSONADO Y A LOS AUTOS. REPROGRÁMESE LA AUDIENCIA ÚNICA PARA EL '
          '20/01/2027 A LAS 09:30',
      archivo: await _pdf(admisorio),
    );
    expect(await leerArchivos(repo, e.id, ahora: _hoy), isNull);
    expect(repo.bajados, 0);
    expect((await guardado(a)).extracto, isNull);
  });

  test('un escaneo queda anotado, para no volver a intentarlo', () async {
    final a = await actuado('AUTO', '', archivo: await _pdf(''));
    expect(await leerArchivos(repo, e.id, ahora: _hoy), isNull);
    expect((await guardado(a)).extracto, '');
    expect(await leerArchivos(repo, e.id, ahora: _hoy), isNull);
    expect(repo.bajados, 1);
  });

  test('una imagen o un archivo roto no rompen la lectura de los demás', () async {
    final roto = await actuado(
      'AUTO',
      '',
      archivo: Uint8List.fromList([0xFF, 0xD8, 0xFF, 1, 2, 3]),
      nombre: 'foto.jpg',
    );
    final a = await actuado('AUTO', '', archivo: await _pdf(admisorio));
    expect(await leerArchivos(repo, e.id, ahora: _hoy), isNotNull);
    expect((await guardado(roto)).extracto, '');
    expect((await guardado(a)).extracto, startsWith('ADMITIR'));
  });

  test('sin conexión se intenta la próxima vez', () async {
    final a = await actuado('AUTO', '', archivo: await _pdf(admisorio));
    repo.sinRed = true;
    expect(await leerArchivos(repo, e.id, ahora: _hoy), isNull);
    expect((await guardado(a)).extracto, isNull);
    repo.sinRed = false;
    expect(await leerArchivos(repo, e.id, ahora: _hoy), isNotNull);
  });

  test('dos a la vez no leen lo mismo ni marcan doble', () async {
    await actuado('AUTO', '', archivo: await _pdf(admisorio));
    final r = await Future.wait([for (var i = 0; i < 3; i++) leerArchivos(repo, e.id, ahora: _hoy)]);
    expect(r.nonNulls, hasLength(1));
    expect(repo.bajados, 1);
    expect((await agenda()).where((p) => p.titulo == 'Contestar la demanda'), hasLength(1));
  });

  test('lo que se confirmó mientras se leía no se pierde', () async {
    final a = await actuado('AUTO', '', archivo: await _pdf(admisorio));
    final leyendo = leerArchivos(repo, e.id, ahora: _hoy);
    await repo.guardarActuacion(a.conNotificacion(DateTime(2026, 11, 11)));
    await leyendo;
    final g = await guardado(a);
    expect(g.notificado, DateTime(2026, 11, 11));
    expect(g.extracto, startsWith('ADMITIR'));
  });

  test('el extracto sobrevive al guardado y a actualizar del CEJ', () async {
    final a = await actuado('AUTO', '', archivo: await _pdf(admisorio));
    await leerArchivos(repo, e.id, ahora: _hoy);
    await repo.registrarRevisionCej(e, movimientos: const <MovimientoCej>[]);
    expect(Actuacion.fromMap((await guardado(a)).toMap()).extracto, startsWith('ADMITIR'));
    expect(actoDe(a), 'AUTO');
  });
}
