import 'dart:typed_data';

import 'package:bufete/core/archivos.dart';
import 'package:bufete/core/cej.dart';
import 'package:bufete/data/caso_publico.dart';
import 'package:bufete/data/modelos.dart';
import 'package:bufete/data/providers.dart';
import 'package:bufete/data/repositorio.dart';
import 'package:bufete/data/repositorio_demo.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('es'));

  group('archivos', () {
    test('validación de tipo y tamaño', () {
      expect(validarArchivo('Resolución 3.PDF', 1000), isNull);
      expect(validarArchivo('foto.jpeg', 1000), isNull);
      expect(validarArchivo('script.exe', 1000), contains('no se admite'));
      expect(validarArchivo('sin_extension', 1000), contains('sin extensión'));
      expect(validarArchivo('vacio.pdf', 0), isNotNull);
      expect(validarArchivo('grande.pdf', limiteArchivo + 1), contains('25 MB'));
      expect(tipoMime('a.DOCX'), 'application/vnd.openxmlformats-officedocument.wordprocessingml.document');
      expect(vistaDe('a.pdf'), Vista.pdf);
      expect(vistaDe('a.png'), Vista.imagen);
      expect([for (final n in ['a.docx', 'a.doc', 'a.RTF']) vistaDe(n)], everyElement(Vista.word));
      expect(vistaDe('a.xlsx'), Vista.ninguna);
      expect(tamanoLegible(1536), '2 KB');
      expect(tamanoLegible(2621440), '2.5 MB');
    });

    test('el nombre se limpia de rutas y caracteres conflictivos', () {
      expect(nombreLimpio(r'C:\fakepath\Cédula: 12/2026.pdf'), isNot(contains(r'\')));
      expect(nombreLimpio('  a.pdf  '), 'a.pdf');
    });

    test('la categoría se adivina por el nombre', () {
      expect(CategoriaArchivo.segun('Cedula SINOE 14-12.pdf'), CategoriaArchivo.cedula);
      expect(CategoriaArchivo.segun('Resolución 5.pdf'), CategoriaArchivo.resolucion);
      expect(CategoriaArchivo.segun('Escrito de apelación.docx'), CategoriaArchivo.escrito);
      expect(CategoriaArchivo.segun('Contrato de locación.pdf'), CategoriaArchivo.contrato);
      expect(CategoriaArchivo.segun('Anexo 1-B boletas.pdf'), CategoriaArchivo.prueba);
      expect(CategoriaArchivo.segun('IMG_2201.jpg'), CategoriaArchivo.otro);
    });
  });

  group('lo que ve el cliente', () {
    final ahora = DateTime(2026, 12, 22, 15);
    const e = 'e1';
    final expediente = Expediente(
      id: e,
      referencia: '2026-001',
      titulo: 'Desalojo',
      clienteId: 'c1',
      materia: 'Civil',
      apertura: DateTime(2026, 1, 5),
      estado: EstadoExpediente.tramite,
    );
    final enlace = EnlaceCliente(id: 'l1', expedienteId: e, token: 'x' * 32, creado: DateTime(2026, 12, 1));
    Plazo plazo(String id, DateTime fecha, TipoPlazo tipo, {bool avisar = false, bool hecho = false, String? exp}) =>
        Plazo(
          id: id,
          titulo: id,
          fecha: fecha,
          tipo: tipo,
          expedienteId: exp ?? e,
          avisarCliente: avisar,
          completado: hecho,
        );

    final caso = armarCaso(
      ajustes: const Ajustes(despacho: 'Estudio Prueba'),
      expediente: expediente,
      enlace: enlace,
      plazos: [
        plazo('audiencia-hoy', DateTime(2026, 12, 22, 9), TipoPlazo.audiencia),
        plazo('reunion', DateTime(2027, 1, 8, 10), TipoPlazo.reunion),
        plazo('vencimiento-avisado', DateTime(2027, 1, 4), TipoPlazo.vencimiento, avisar: true),
        plazo('vencimiento-interno', DateTime(2027, 1, 4), TipoPlazo.vencimiento),
        plazo('tarea', DateTime(2027, 1, 4), TipoPlazo.tarea),
        plazo('audiencia-pasada', DateTime(2026, 12, 21, 9), TipoPlazo.audiencia),
        plazo('audiencia-cumplida', DateTime(2027, 2, 1), TipoPlazo.audiencia, hecho: true),
        plazo('de-otro', DateTime(2027, 2, 1), TipoPlazo.audiencia, exp: 'e2'),
      ],
      actuaciones: [
        Actuacion(id: 'a1', expedienteId: e, fecha: DateTime(2026, 12, 1), texto: 'Interna'),
        Actuacion(id: 'a2', expedienteId: e, fecha: DateTime(2026, 12, 2), texto: 'Admitida', visibleCliente: true),
        Actuacion(id: 'a3', expedienteId: e, fecha: DateTime(2026, 12, 9), texto: 'Audiencia fijada',
            visibleCliente: true),
        Actuacion(id: 'a4', expedienteId: 'e2', fecha: DateTime(2026, 12, 9), texto: 'Otro', visibleCliente: true),
      ],
      archivos: [
        Archivo(id: 'f1', expedienteId: e, nombre: 'interno.pdf', tipo: 'application/pdf', tamano: 1, ruta: 'e1/f1.pdf',
            creado: DateTime(2026, 12, 1)),
        Archivo(id: 'f2', expedienteId: e, nombre: 'resolucion.pdf', tipo: 'application/pdf', tamano: 1,
            ruta: 'e1/f2.pdf', creado: DateTime(2026, 12, 3), compartido: true, notas: 'Nota interna'),
      ],
      ahora: ahora,
    );

    test('solo fechas futuras pensadas para el cliente', () {
      expect(caso.proximas.map((f) => f.titulo), ['audiencia-hoy', 'vencimiento-avisado', 'reunion']);
      expect(caso.proximas.first.tipo, 'Audiencia');
    });

    test('solo novedades visibles y documentos compartidos, sin notas internas', () {
      expect(caso.novedades.map((n) => n.texto), ['Audiencia fijada', 'Admitida']);
      expect(caso.documentos.map((d) => d.nombre), ['resolucion.pdf']);
      expect(caso.toJson().toString(), isNot(contains('Nota interna')));
      expect(caso.despacho, 'Estudio Prueba');
      expect(caso.estado, 'En trámite');
    });

    test('ida y vuelta en JSON (lo que devuelve el servidor)', () {
      final otra = CasoPublico.fromJson(caso.toJson());
      expect(otra.toJson(), caso.toJson());
    });
  });

  group('demostración', () {
    late RepositorioDemo repo;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      repo = RepositorioDemo(await SharedPreferences.getInstance());
      await repo.iniciarSesion('rosa@estudio-demo.pe', RepositorioDemo.claveDemo);
    });

    test('trae dos documentos de ejemplo, uno compartido', () async {
      final todos = await repo.archivos();
      expect(todos, hasLength(2));
      final pdf = await repo.descargarArchivo(todos.first);
      expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
      expect(todos.where((a) => a.compartido).single.expedienteId, 'e3');
      // No se vuelven a cargar.
      expect(await repo.archivos(), hasLength(2));
    });

    test('subir, leer y borrar un archivo', () async {
      final bytes = Uint8List.fromList(List.generate(2048, (i) => i % 256));
      await expectLater(
        repo.subirArchivo(expedienteId: 'e1', nombre: 'virus.exe', bytes: bytes),
        throwsA(isA<ErrorDatos>()),
      );
      final a = await repo.subirArchivo(expedienteId: 'e1', nombre: 'Cédula 14-12.pdf', bytes: bytes);
      expect(a.categoria, CategoriaArchivo.cedula);
      expect(a.subidoPor, 'u-rosa');
      expect(a.ruta, startsWith('e1/'));
      expect(await repo.descargarArchivo(a), bytes);
      await repo.eliminarArchivo(a);
      expect((await repo.archivos(expedienteId: 'e1')).where((x) => x.id == a.id), isEmpty);
      await expectLater(repo.descargarArchivo(a), throwsA(isA<ErrorDatos>()));
    });

    test('enlace del cliente: uno en vigor, visitas, anulación y vencimiento', () async {
      final primero = await repo.crearEnlace('e3');
      final segundo = await repo.crearEnlace('e3', expira: DateTime.now().add(const Duration(days: 30)));
      final enlaces = await repo.enlaces('e3');
      expect(enlaces.where((l) => l.vigente()).single.id, segundo.id);
      expect(primero.token, isNot(segundo.token));
      expect(segundo.token, hasLength(32));

      await expectLater(repo.consultarCaso(primero.token), throwsA(isA<ErrorDatos>()));
      final caso = await repo.consultarCaso(segundo.token);
      expect(caso.referencia, isNotEmpty);
      expect(caso.novedades, isNotEmpty);
      expect(caso.documentos.single.nombre, startsWith('Resolución 1'));
      await repo.consultarCaso(segundo.token);
      expect((await repo.enlaces('e3')).firstWhere((l) => l.id == segundo.id).accesos, 2);

      // Solo los documentos compartidos y de ese expediente.
      final pdf = await repo.descargarDocumentoCaso(segundo.token, caso.documentos.single.id);
      expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
      final interno = (await repo.archivos(expedienteId: 'e1')).single;
      await expectLater(repo.descargarDocumentoCaso(segundo.token, interno.id), throwsA(isA<ErrorDatos>()));

      await repo.revocarEnlace(segundo);
      await expectLater(repo.consultarCaso(segundo.token), throwsA(isA<ErrorDatos>()));

      final vencido = await repo.crearEnlace('e3', expira: DateTime.now().subtract(const Duration(days: 1)));
      await expectLater(
        repo.consultarCaso(vencido.token),
        throwsA(isA<ErrorDatos>().having((e) => e.mensaje, 'mensaje', contains('venció'))),
      );
    });

    test('revisión del CEJ: sin duplicados y sin pisar datos', () async {
      final e = (await repo.expedientes()).firstWhere((x) => x.id == 'e1');
      final lectura = leerTextoCej('''
Fecha de Resolución: 15/12/2026
Resolución: TRES
Acto: AUTO
Sumilla: CORRE TRASLADO
Fecha de Resolución: 02/04/2026
Resolución: UNO
Acto: AUTO ADMISORIO
Sumilla: ADMITE
''');
      final nuevos = await repo.registrarRevisionCej(e, movimientos: lectura.movimientos, estado: 'EN TRÁMITE');
      expect(nuevos, hasLength(2));
      final otra = await repo.registrarRevisionCej(e, movimientos: lectura.movimientos);
      expect(otra, isEmpty);
      final historial = await repo.actuaciones('e1');
      expect(historial.where((a) => a.delCej), hasLength(2));
      final despues = (await repo.expedientes()).firstWhere((x) => x.id == 'e1');
      expect(despues.cejRevisado, isNotNull);
      expect(despues.cejEstado, 'EN TRÁMITE');
      expect(despues.especialista, e.especialista);
    });

    test('eliminar un expediente borra sus archivos y enlaces', () async {
      final a = (await repo.archivos(expedienteId: 'e1')).single;
      await repo.crearEnlace('e1');
      await repo.eliminarExpediente('e1');
      expect(await repo.archivos(expedienteId: 'e1'), isEmpty);
      expect(await repo.enlaces('e1'), isEmpty);
      await expectLater(repo.descargarArchivo(a), throwsA(isA<ErrorDatos>()));
    });

    test('restablecer vacía también los archivos', () async {
      final subido = await repo.subirArchivo(
          expedienteId: 'e2', nombre: 'boleta.pdf', bytes: Uint8List.fromList([1, 2, 3]));
      await repo.restablecer();
      await expectLater(repo.descargarArchivo(subido), throwsA(isA<ErrorDatos>()));
      expect(await repo.archivos(), hasLength(2));
    });
  });

  group('reintentos', () {
    test('un error del servidor no se repite; un corte de red, tres veces', () {
      expect(reintento(0, const ErrorDatos('Este enlace no existe o el estudio lo anuló.')), isNull);
      expect(reintento(0, Exception('sin conexión')), isNotNull);
      expect(reintento(2, Exception('sin conexión')), isNotNull);
      expect(reintento(3, Exception('sin conexión')), isNull);
    });

    test('un enlace anulado muestra el error en vez de quedarse cargando', () async {
      final c = ProviderContainer(retry: reintento);
      addTearDown(c.dispose);
      final p = FutureProvider<int>((ref) async => throw const ErrorDatos('anulado'));
      c.listen(p, (_, _) {});
      await expectLater(c.read(p.future), throwsA(isA<ErrorDatos>()));
      final estado = c.read(p);
      expect(estado, isA<AsyncError<int>>());
      expect(estado.isLoading, isFalse);
    });
  });
}
