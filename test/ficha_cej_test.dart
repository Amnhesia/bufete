import 'package:bufete/core/cej.dart';
import 'package:bufete/data/ficha_cej.dart';
import 'package:bufete/data/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

const _tabla = '''
Parte
Tipo de
Persona
Apellido Paterno /
Razón Social
Apellido Materno
Nombres
DEMANDANTE
JURIDICA
INVERSIONES DE PRUEBA S.A.C.
DEMANDADO
NATURAL
PEREZ
DE LA CRUZ
JUAN CARLOS
DEMANDADO
NATURAL
ROJAS
ELENA
MINISTERIO PUBLICO
JURIDICA
FISCALIA PROVINCIAL''';

FichaCej _ficha(
  String cabecera, {
  String partes = _tabla,
  String numero = '04127-2026-0-1801-JR-CI-05',
  String? buscado,
}) => FichaCej(
  NumeroCej.leer(numero)!,
  leerDetalleCej(
    cabecera: 'Expediente N°:\t$numero\n$cabecera',
    bloques: [(texto: 'Fecha de Resolución:\t02/04/2026\nActo:\tAUTO\nSumilla:\tADMITASE', documento: false)],
  ),
  partes: leerPartesCej(partes),
  buscado: buscado,
);

const _cabecera =
    'Órgano Jurisdiccional:\t5° JUZGADO CIVIL\nJuez:\tDIAZ LEON, ANA\nEspecialista Legal:\tSOTO RUIZ, INES\n'
    'Fecha de Inicio:\t12/03/2026\nProceso:\tUNICO DE EJECUCION\nEspecialidad:\tCIVIL\n'
    'Materia(s):\tOBLIGACION DE DAR SUMA DE DINERO\nEstado:\tEN TRAMITE\nEtapa Procesal:\tPOSTULATORIA\n'
    'Ubicación:\tESPECIALISTA';

Cliente _cliente(String id, String nombre) => Cliente(id: id, nombre: nombre);

void main() {
  group('partes del proceso', () {
    test('una casilla por línea, aunque falte un apellido', () {
      final p = leerPartesCej(_tabla);
      expect(p.map((x) => '$x'), [
        'DEMANDANTE: INVERSIONES DE PRUEBA S.A.C.',
        'DEMANDADO: Juan Carlos Perez de la Cruz',
        'DEMANDADO: Elena Rojas',
        'MINISTERIO PUBLICO: FISCALIA PROVINCIAL',
      ]);
      expect(p.map((x) => x.posicion), [Posicion.actora, Posicion.demandada, Posicion.demandada, null]);
      expect(p.map((x) => x.empresa), [true, false, false, true]);
    });

    test('separadas por tabuladores, como al copiar la página', () {
      final p = leerPartesCej(
        'Parte\tTipo de Persona\tApellido Paterno / Razón Social\tApellido Materno\tNombres\n'
        'AGRAVIADO\tNATURAL\tNÚÑEZ\tPAZ\tROSA\nIMPUTADO:\tPersona Natural\tLEÓN\t-------\tLUIS',
      );
      expect(p.map((x) => '$x'), ['AGRAVIADO: Rosa Núñez Paz', 'IMPUTADO: Luis León']);
      expect(p.map((x) => x.posicion), [Posicion.actora, Posicion.demandada]);
    });

    test('sin la columna del tipo de persona', () {
      expect(leerPartesCej('Demandante: JUAN PEREZ GOMEZ\nDemandado: BANCO DE PRUEBA').map((x) => '$x'), [
        'DEMANDANTE: Juan Perez Gomez',
        'DEMANDADO: BANCO DE PRUEBA',
      ]);
      expect(leerPartesCej('DEMANDANTE\nJUAN PEREZ GOMEZ\nDEMANDADO\nLUIS SOTO').map((x) => x.nombre), [
        'Juan Perez Gomez',
        'Luis Soto',
      ]);
    });

    test('si no hay nada que leer, no inventa', () {
      expect(leerPartesCej(''), isEmpty);
      expect(leerPartesCej('Parte\nTipo de Persona\nNombres'), isEmpty);
      expect(leerPartesCej('NATURAL'), isEmpty);
    });
  });

  group('ficha', () {
    test('cada dato en su campo', () {
      final f = _ficha(_cabecera, buscado: 'PEREZ DE LA CRUZ');
      expect((f.titulo, f.materia, f.proceso), ('Obligación de dar suma de dinero', 'Civil', 'Único de ejecución'));
      final e = f.expediente(
        id: 'x',
        referencia: '2026-009',
        clienteId: 'c',
        hoy: DateTime(2026, 12, 29),
        posicion: Posicion.demandada,
        responsableId: 'u',
      );
      expect(e.autos, '04127-2026-0-1801-JR-CI-05');
      expect((e.organo, e.especialista, e.apertura), ('5° JUZGADO CIVIL', 'SOTO RUIZ, INES', DateTime(2026, 3, 12)));
      expect(
        (e.contraparte, e.cejParte, e.posicion),
        ('INVERSIONES DE PRUEBA S.A.C.', 'PEREZ DE LA CRUZ', Posicion.demandada),
      );
      expect(e.notas, contains('Juez: DIAZ LEON, ANA'));
      expect(e.notas, contains('Ubicación: ESPECIALISTA'));
      expect(e.notas, contains('DEMANDADO: Elena Rojas'));
      expect(f.contraparteDe(Posicion.actora), 'Juan Carlos Perez de la Cruz, Elena Rojas');
      expect(f.contraparteDe(null), isNull);
    });

    test('la materia sale del número y, si no se conoce, del texto', () {
      String de(String numero, [String cabecera = '']) => _ficha(cabecera, numero: numero).materia;
      expect(de('00001-2026-0-1801-JR-LA-01'), 'Laboral');
      expect(de('00001-2026-0-1801-JP-FC-01'), 'Familia');
      expect(de('00001-2026-0-1801-JR-PE-01'), 'Penal');
      expect(de('00001-2026-0-1801-JR-CA-01'), 'Contencioso administrativo');
      expect(de('00001-2026-0-1801-JR-CI-01', 'Materia(s):\tACCION DE AMPARO'), 'Constitucional');
      expect(de('00001-2026-0-1801-JM-XX-01', 'Materia(s):\tALIMENTOS'), 'Familia');
      final salen = {
        for (final n in ['CI', 'LA', 'PE', 'CO', 'DC', 'ZZ']) de('00001-2026-0-1801-JR-$n-01'),
      };
      expect(materias, containsAll(salen));
    });

    test('sin materia ni partes, se puede guardar igual', () {
      final f = _ficha('Estado:\tEN TRAMITE', partes: '');
      final e = f.expediente(id: 'x', referencia: 'r', clienteId: 'c', hoy: DateTime(2026, 12, 29));
      expect((e.titulo, e.contraparte, e.notas, e.apertura), ('Proceso judicial', null, null, DateTime(2026, 12, 29)));
    });

    test('de varias materias, la primera; las demás van a las notas', () {
      final f = _ficha('Materia(s):\tDIVORCIO POR CAUSAL, TENENCIA');
      expect(f.titulo, 'Divorcio por causal');
      expect(f.notas, contains('Materias: DIVORCIO POR CAUSAL, TENENCIA'));
    });

    test('propone al que ya es cliente o al que se buscó', () {
      final f = _ficha(_cabecera, buscado: 'PEREZ DE LA CRUZ');
      expect(f.sugerida(const [])?.nombre, 'Juan Carlos Perez de la Cruz');
      expect(f.sugerida([_cliente('1', 'Rojas, Elena')])?.nombre, 'Elena Rojas');
      expect(_ficha(_cabecera).sugerida(const []), isNull);
      expect(_ficha(_cabecera, buscado: 'NADIE').sugerida(const []), isNull);
      // Sin importar las tildes ni el orden.
      final p = f.partes[1];
      expect(FichaCej.clienteDe(p, [_cliente('1', 'Otra'), _cliente('2', 'Pérez de la Cruz, Juan Carlos')])?.id, '2');
    });
  });
}
