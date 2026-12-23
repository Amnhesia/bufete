import 'package:bufete/core/analisis/agenda.dart';
import 'package:bufete/data/modelos.dart';
import 'package:bufete/data/novedades.dart';
import 'package:bufete/data/repositorio.dart';
import 'package:bufete/data/repositorio_demo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late RepositorioDemo repo;

  setUpAll(() async {
    Intl.defaultLocale = 'es';
    await initializeDateFormatting('es');
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    repo = RepositorioDemo(await SharedPreferences.getInstance());
    await repo.iniciarSesion('rosa@estudio-demo.pe', RepositorioDemo.claveDemo);
  });

  Future<Expediente> abrir({
    Posicion? posicion = Posicion.demandada,
    String materia = 'Civil',
    String proceso = 'Proceso abreviado',
  }) => repo.guardarExpediente(
    Expediente(
      id: 'nuevo',
      referencia: 'E-9',
      titulo: 'Rojas con Díaz sobre desalojo',
      materia: materia,
      procedimiento: proceso,
      clienteId: 'c1',
      apertura: DateTime(2026, 10),
      posicion: posicion,
    ),
  );

  Actuacion cej(String id, String fecha, String acto, String sumilla, {int res = 1}) => Actuacion(
    id: id,
    expedienteId: 'nuevo',
    fecha: DateTime.parse('$fecha 12:00'),
    texto: 'CEJ · $acto · Res. $res — $sumilla',
    origen: 'cej',
  );
  Actuacion nota(String id, String fecha, String texto) =>
      Actuacion(id: id, expedienteId: 'nuevo', fecha: DateTime.parse('$fecha 12:00'), texto: texto);

  Future<Novedades> registrar(List<Actuacion> actos, String hoy) => conAgenda(repo, 'nuevo', () async {
    for (final a in actos) {
      await repo.guardarActuacion(a);
    }
  }, ahora: DateTime.parse('$hoy 09:00'));

  Future<List<Plazo>> agenda() async =>
      (await repo.plazos()).where((p) => p.expedienteId == 'nuevo').toList()
        ..sort((a, b) => a.fecha.compareTo(b.fecha));
  Future<List<String>> ver() async => [
    for (final p in await agenda())
      '${p.fecha.toLocal().toIso8601String().substring(0, p.todoElDia ? 10 : 16)} ${p.tipo.name}: ${p.titulo}${p.completado ? ' ✓' : ''}',
  ];

  final admisorio = cej(
    'a1',
    '2026-11-02',
    'AUTO ADMISORIO',
    'ADMITIR A TRÁMITE LA DEMANDA EN LA VÍA ABREVIADA, TRASLADO AL DEMANDADO', //
  );

  test('marca el plazo del cliente y no lo repite', () async {
    await abrir();
    final n = await registrar([admisorio], '2026-11-04');
    expect(n.error, isNull);
    expect(n.nuevos, {'a1'});
    expect(await ver(), ['2026-11-16 vencimiento: Contestar la demanda']);
    final p = (await agenda()).single;
    expect(p.clave, 'an:a1:contestar');
    expect(p.descripcion, contains('CPC'));
    expect(p.descripcion, contains('confirma cuándo se notificó'));
    expect(resumenAgenda(n.agenda), '1 fecha marcada en la agenda');

    final otra = await registrar([cej('a2', '2026-11-05', 'DECRETO', 'TÉNGASE PRESENTE', res: 2)], '2026-11-06');
    expect(otra.agenda.vacio, isTrue);
    expect((await agenda()).length, 1);
  });

  test('a la parte demandante no le marca el plazo del demandado', () async {
    await abrir(posicion: Posicion.actora);
    final n = await registrar([admisorio], '2026-11-04');
    expect(await ver(), isEmpty);
    expect(n.analisis!.contraparte.single.titulo, 'Contestar la demanda');
  });

  test('lo que se borra de la agenda no vuelve', () async {
    await abrir();
    await registrar([admisorio], '2026-11-04');
    await repo.eliminarPlazo((await agenda()).single.id);
    await registrar([cej('a2', '2026-11-05', 'DECRETO', 'TÉNGASE PRESENTE', res: 2)], '2026-11-06');
    expect(await ver(), isEmpty);
  });

  test('una audiencia reprogramada se mueve, no se duplica', () async {
    await abrir();
    final cita = cej(
      'a3',
      '2026-11-20',
      'AUTO',
      'SE SEÑALA AUDIENCIA DE PRUEBAS PARA EL 14/12/2026 A LAS 10:00 HORAS',
      res: 3, //
    );
    await registrar([cita], '2026-11-23');
    expect(await ver(), ['2026-12-14T10:00 audiencia: Audiencia de pruebas']);
    final id = (await agenda()).single.id;

    final n = await registrar([
      cej(
        'a4',
        '2026-12-01',
        'DECRETO',
        'REPROGRÁMESE LA AUDIENCIA DE PRUEBAS PARA EL 18/01/2027 A LAS 09:00 HORAS',
        res: 4,
      ),
    ], '2026-12-02');
    expect(await ver(), ['2027-01-18T09:00 audiencia: Audiencia de pruebas']);
    final p = (await agenda()).single;
    expect(p.id, id);
    expect(p.descripcion, startsWith('Antes: 14 dic 2026, 10:00'));
    expect(resumenAgenda(n.agenda), '1 fecha cambiada en la agenda');
  });

  test('confirmar la notificación mueve el plazo, salvo que alguien lo haya cambiado', () async {
    await abrir();
    await registrar([admisorio], '2026-11-04');
    Future<Novedades> confirmar(String dia) => conAgenda(
      repo,
      'nuevo',
      () => repo.guardarActuacion(admisorio.conNotificacion(DateTime.parse('$dia 12:00'))), //
      ahora: DateTime(2026, 11, 9, 9),
    );
    await confirmar('2026-11-06');
    expect(await ver(), ['2026-11-20 vencimiento: Contestar la demanda']);
    expect((await agenda()).single.descripcion, isNot(contains('confirma cuándo')));

    // Un margen propio se respeta.
    final p = (await agenda()).single;
    await repo.guardarPlazo(Plazo.fromMap({...p.toMap(), 'fecha': DateTime(2026, 11, 17).toUtc().toIso8601String()}));
    await confirmar('2026-11-05');
    expect(await ver(), ['2026-11-17 vencimiento: Contestar la demanda']);
  });

  test('una nota con la fecha de notificación corrige el plazo que ya estaba', () async {
    await abrir();
    await registrar([admisorio], '2026-11-04');
    await registrar([
      nota('n1', '2026-11-09', 'Notificado el auto admisorio (Res. 1). Plazo de 10 días para contestar.'),
    ], '2026-11-09');
    expect(await ver(), ['2026-11-23 vencimiento: Contestar la demanda']);
  });

  test('si el plazo ya habría vencido, pide confirmar la notificación', () async {
    await abrir();
    await registrar([admisorio], '2026-11-24');
    expect(await ver(), ['2026-11-24 tarea: Confirma cuándo se notificó: contestar la demanda']);
    await conAgenda(
      repo,
      'nuevo',
      () => repo.guardarActuacion(admisorio.conNotificacion(DateTime(2026, 11, 20, 12))), //
      ahora: DateTime(2026, 11, 24, 10),
    );
    expect(await ver(), ['2026-12-04 vencimiento: Contestar la demanda']);
  });

  test('lo muy antiguo no llena la agenda', () async {
    await abrir();
    await registrar([admisorio], '2027-03-24');
    expect(await ver(), isEmpty);
  });

  test('sin saber de qué lado está, marca la audiencia y espera para lo demás', () async {
    final e = await abrir(posicion: null, materia: 'Familia', proceso: 'Proceso único');
    final n = await registrar([
      cej(
        'a1',
        '2026-11-02',
        'AUTO ADMISORIO',
        'ADMITIR LA DEMANDA DE ALIMENTOS, TRASLADO AL DEMANDADO POR CINCO DÍAS; CÍTESE A AUDIENCIA ÚNICA EL 10/12/2026 A LAS 09:00',
      ),
    ], '2026-11-04');
    expect(await ver(), ['2026-12-10T09:00 audiencia: Audiencia única']);
    expect(n.agenda.sinParte, 1);
    expect(n.analisis!.faltaPosicion, isTrue);

    await conAgenda(
      repo,
      'nuevo',
      () => repo.guardarExpediente(e.copyWith(posicion: Posicion.demandada)),
      ahora: DateTime(2026, 11, 4, 10),
    );
    expect(await ver(), [
      '2026-11-09 vencimiento: Contestar la demanda',
      '2026-12-10T09:00 audiencia: Audiencia única',
    ]);
  });

  test('respeta lo que ya se había anotado a mano', () async {
    await abrir();
    await repo.guardarPlazo(
      Plazo(id: 'p1', titulo: 'Contestación de demanda (Rojas)', fecha: DateTime(2026, 11, 13), expedienteId: 'nuevo'),
    );
    final n = await registrar([admisorio], '2026-11-04');
    expect(await ver(), ['2026-11-13 vencimiento: Contestación de demanda (Rojas)']);
    final ya = enAgenda(n.analisis!.pendientes.first, await agenda())!;
    expect((ya.propio, ya.plazo.id, ya.desfase(n.analisis!.pendientes.first)), (false, 'p1', -3));
  });

  test('con el marcado automático apagado solo propone', () async {
    await abrir();
    await repo.guardarAjustes((await repo.ajustes()).copyWith(agendaAuto: false));
    final n = await registrar([admisorio], '2026-11-04');
    expect(await ver(), isEmpty);
    expect(n.analisis!.pendientes, isNotEmpty);
  });

  test('dice qué recordatorios sobran cuando el proceso sigue', () async {
    await abrir();
    await registrar([admisorio], '2026-11-04');
    final n = await registrar([nota('n1', '2026-11-10', 'Presentamos la contestación de la demanda.')], '2026-11-10');
    final s = sobrantes(n.analisis!, await agenda());
    expect(s.single.plazo.titulo, 'Contestar la demanda');
    expect(s.single.motivo, startsWith('Cumplido con'));
    // Proponer no es quitar.
    expect(await ver(), ['2026-11-16 vencimiento: Contestar la demanda']);
  });

  test('una audiencia con fecha y sin hora queda para todo el día', () async {
    await abrir();
    await registrar([
      cej('a3', '2026-11-20', 'AUTO', 'SE SEÑALA AUDIENCIA DE PRUEBAS PARA EL 14/12/2026'),
    ], '2026-11-23');
    expect(await ver(), ['2026-12-14 audiencia: Audiencia de pruebas']);
  });

  test('un fallo al escribir la agenda no pierde el actuado', () async {
    await abrir();
    final roto = _SinPlazos(await SharedPreferences.getInstance());
    await roto.iniciarSesion('rosa@estudio-demo.pe', RepositorioDemo.claveDemo);
    final n = await conAgenda(roto, 'nuevo', () => roto.guardarActuacion(admisorio), ahora: DateTime(2026, 11, 4, 9));
    expect(n.error, 'Sin permiso.');
    expect((await roto.actuaciones('nuevo')).single.id, 'a1');
    expect(n.agenda.vacio, isTrue);
  });

  test('si otra persona marcó antes una de las fechas, las demás se marcan', () async {
    await abrir();
    final otro = _MarcadaPorOtro(await SharedPreferences.getInstance());
    await otro.iniciarSesion('rosa@estudio-demo.pe', RepositorioDemo.claveDemo);
    final n = await conAgenda(
      otro,
      'nuevo',
      () => otro.guardarActuacion(
        cej(
          'a1',
          '2026-11-03',
          'AUTO ADMISORIO',
          'ADMITIR LA DEMANDA EN VÍA DE PROCESO ABREVIADO; TRASLADO POR DIEZ DÍAS; '
              'CÍTESE A AUDIENCIA DE SANEAMIENTO PARA EL 12/01/2027 A LAS 09:00',
        ),
      ),
      ahora: DateTime(2026, 11, 4, 9),
    );
    expect(n.error, isNull);
    expect(otro.intentos, 2);
    expect(n.agenda.marcar, hasLength(1));
    expect((await otro.plazos()).where((p) => p.expedienteId == 'nuevo'), hasLength(2));
  });
}

/// La primera fecha ya la puso otra persona un instante antes.
class _MarcadaPorOtro extends RepositorioDemo {
  _MarcadaPorOtro(super.prefs);

  int intentos = 0;

  @override
  Future<void> guardarPlazo(Plazo p) async {
    await super.guardarPlazo(p);
    if (intentos++ == 0) throw const ErrorDatos('Ya existe un registro con esos datos.');
  }
}

class _SinPlazos extends RepositorioDemo {
  _SinPlazos(super.prefs);

  @override
  Future<void> guardarPlazo(Plazo p) async => throw const ErrorDatos('Sin permiso.');
}
