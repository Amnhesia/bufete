import 'package:bufete/core/analisis/actos.dart';
import 'package:bufete/core/analisis/extracto.dart';
import 'package:bufete/data/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

/// El documento entero, con su encabezado y sus considerandos.
String _documento(String cuerpo) => '''
2° JUZGADO CIVIL
EXPEDIENTE : 01234-2026-0-1001-JR-CI-02
MATERIA : OBLIGACION DE DAR SUMA DE DINERO
DEMANDANTE : EMPRESA DE PRUEBA S.A.C.

RESOLUCIÓN NÚMERO CUATRO
Ciudad, diez de diciembre
del año dos mil veintiséis.-

$cuerpo''';

ActoLeido _leer(String acto, String sumilla, String documento) => leerActo(
  Actuacion(
    id: 'a',
    expedienteId: 'e',
    fecha: DateTime(2026, 12, 10, 12),
    texto: 'CEJ · $acto · Res. CUATRO${sumilla.isEmpty ? '' : ' — $sumilla'}',
    origen: 'cej',
    extracto: extractoDe(_documento(documento), acto: acto),
  ),
);

Set<String> _hechos(ActoLeido a) => {for (final h in a.hechos) h.name};

void main() {
  const considerandos =
      'AUTOS Y VISTOS; y CONSIDERANDO: Primero.- Que, mediante resolución número uno se resuelve declarar inadmisible la '
      'demanda, concediendo a la parte demandante el plazo de cinco días. Segundo.- Que, conforme al artículo 426° del '
      'Código Procesal Civil, el Juez declara inadmisible la demanda cuando no tenga los requisitos legales.';

  group('la parte que decide', () {
    test('es lo que sigue a «SE RESUELVE», no los antecedentes', () {
      final t = extractoDe(
        _documento(
          '$considerandos\nPor estas consideraciones, SE\nRESUELVE:\n\n1. ADMITIR a trámite la demanda.\n2. CORRER '
          'TRASLADO por diez días.\nNotifíquese.-\n\nS.S.\nJUEZ DE PRUEBA',
        ),
        acto: 'AUTO',
      );
      expect(t, '1. ADMITIR a trámite la demanda. 2. CORRER TRASLADO por diez días. Notifíquese.-');
    });

    test('con las letras separadas, «FALLO», «RESOLVIERON» o «PARTE RESOLUTIVA»', () {
      for (final f in [
        'S E  R E S U E L V E :',
        'FALLO:',
        'F A L L O :',
        'RESOLVIERON:',
        'HA RESUELTO:',
        'DECISIÓN\n',
      ]) {
        expect(
          extractoDe(_documento('$considerandos\n$f DECLARAR FUNDADA la demanda en todos sus extremos.')),
          'DECLARAR FUNDADA la demanda en todos sus extremos.',
          reason: f,
        );
      }
    });

    test('de «DECISIÓN» y «SE RESUELVE», el último', () {
      expect(
        extractoDe(
          _documento('$considerandos\nIII. DECISIÓN\nPor lo expuesto, SE RESUELVE: DECLARAR el abandono del proceso.'),
        ),
        'DECLARAR el abandono del proceso.',
      );
    });

    test('sin parte resolutiva, un auto largo no se adivina', () {
      expect(extractoDe(_documento(List.filled(12, considerandos).join('\n')), acto: 'AUTO'), isEmpty);
    });

    test('un escaneo o un archivo casi vacío no dicen nada', () {
      expect(extractoDe(''), isEmpty);
      expect(extractoDe('Página 1 de 3'), isEmpty);
    });

    test('un decreto son sus órdenes, con lo que provee cada una', () {
      expect(
        extractoDe(
          _documento(
            'Dado cuenta en la fecha con el escrito que antecede. A la nulidad deducida por la\nparte demandada: TRASLADO '
            'a la parte contraria por el plazo de TRES DÍAS. Al primer otrosí: Téngase presente.',
          ),
          acto: 'DECRETO',
        ),
        'A la nulidad deducida por la parte demandada: TRASLADO a la parte contraria por el plazo de TRES DÍAS. '
        'Al primer otrosí: Téngase presente.',
      );
    });

    test('no pasa de una medida razonable', () {
      final t = extractoDe(_documento('SE RESUELVE: ${'DECLARAR INFUNDADA la tacha formulada. ' * 200}'));
      expect(t.length, lessThanOrEqualTo(3000));
      expect(t, endsWith('.'));
    });
  });

  group('leído junto con la sumilla', () {
    test('una sumilla vacía se completa con el documento', () {
      final a = _leer('AUTO', '', '$considerandos SE RESUELVE: ADMITIR a trámite la demanda; TRASLADO por DIEZ DÍAS.');
      expect(_hechos(a), {'demandaAdmitida'});
      expect(a.terminos.single.toString(), '10 días hábiles');
      expect(a.delArchivo, isTrue);
    });

    test('la sumilla manda: el documento no cambia lo que ella dice', () {
      final a = _leer('AUTO', 'DECLARA INADMISIBLE LA DEMANDA', 'SE RESUELVE: ADMITIR a trámite la demanda.');
      expect(_hechos(a), {'demandaInadmisible'});
    });

    test('pone el plazo, la fecha o el sentido que la sumilla calla', () {
      final plazo = _leer(
        'AUTO',
        'INADMISIBLE LA DEMANDA',
        'SE RESUELVE: DECLARAR INADMISIBLE la demanda; CONCEDER el plazo de TRES DÍAS para subsanar.',
      );
      expect(_hechos(plazo), {'demandaInadmisible'});
      expect(plazo.terminos.single.toString(), '3 días hábiles');

      final fecha = _leer(
        'DECRETO',
        'SEÑALA FECHA DE AUDIENCIA DE PRUEBAS',
        'SEÑÁLESE fecha para la audiencia de pruebas el día VEINTE DE ENERO DE DOS MIL VEINTISIETE a las 09:30 horas.',
      );
      expect(fecha.citacion!.fecha, DateTime(2027, 1, 20, 9, 30));

      final fallo = _leer('SENTENCIA', 'SENTENCIA', '$considerandos FALLO: Declarando FUNDADA la demanda.');
      expect(fallo.fallo, Fallo.fundada);
    });

    test('lo que dice un oficio o una nota adjunta no abre plazos', () {
      expect(_hechos(_leer('NOTA', '', 'SE RESUELVE: ADMITIR a trámite la demanda.')), {'presente'});
    });

    test('resoluciones completas, con la redacción de los juzgados', () {
      for (final (acto, documento, hechos, plazo) in const [
        (
          'AUTO',
          'VISTOS: La demanda interpuesta; y, CONSIDERANDO: PRIMERO: Que, calificada la demanda reúne los requisitos de los '
              'artículos 424° y 425°. SE RESUELVE: 1) ADMITIR a trámite la demanda sobre ALIMENTOS, en la vía del PROCESO '
              'ÚNICO; 2) TRASLADO a la parte demandada por el plazo de CINCO DÍAS, bajo apercibimiento de seguirse el proceso '
              'en su rebeldía; AL PRIMER OTROSÍ: Téngase presente. Notificándose.-',
          {'demandaAdmitida'},
          '5 días hábiles',
        ),
        (
          'AUTO',
          'AUTOS Y VISTOS; y, CONSIDERANDO: Primero.- Que mediante Resolución N° 02 se resolvió dictar mandato ejecutivo '
              'ordenando que los ejecutados paguen la suma puesta a cobro en el plazo de cinco días. Segundo.- Que no han '
              'formulado contradicción. SE RESUELVE: ORDENAR se lleve adelante la ejecución forzada hasta que los '
              'ejecutados cumplan con pagar la suma de DIEZ MIL SOLES. NOTIFÍQUESE.-',
          {'autoFinal', 'ejecucionForzada'},
          null,
        ),
        (
          'DECRETO',
          'DADO CUENTA; Con el escrito presentado por el demandado sobre recurso de apelación contra la sentencia; '
              'previamente a proveer: CUMPLA el recurrente con adjuntar el arancel judicial, dentro del plazo de DOS DÍAS de '
              'notificado, bajo apercibimiento de rechazarse su recurso.- Interviniendo la especialista legal.-',
          {'requerimiento'},
          '2 días hábiles',
        ),
        (
          'DECRETO',
          'Téngase por recibido el expediente de la Sala Superior; CÚMPLASE lo ejecutoriado; hágase saber a las partes la '
              'bajada de autos.',
          {'consentida', 'bajada'},
          null,
        ),
        (
          'SENTENCIA DE VISTA',
          'VISTOS: En audiencia pública; y CONSIDERANDO: Primero.- Es materia de apelación la sentencia que declara '
              'infundada la demanda.\nPor tales fundamentos: REVOCARON la sentencia que declara infundada la demanda; '
              'REFORMÁNDOLA, la declararon FUNDADA; y los devolvieron.\nS.S.\nUNO\nDOS',
          {'sentenciaVista'},
          null,
        ),
        (
          'AUTO',
          'CONSIDERANDO: Que se declaró inadmisible la demanda concediéndose el plazo de tres días. Que no se ha cumplido con '
              'subsanar. SE RESUELVE: RECHAZAR la demanda y ORDENO el archivo de los actuados, devolviéndose los anexos.',
          {'demandaRechazada'},
          null,
        ),
      ]) {
        final a = _leer(acto, '', documento);
        expect(_hechos(a), hechos, reason: documento);
        expect(a.terminos.map((t) => '$t').firstOrNull, plazo, reason: documento);
      }
    });

    test('sin documento, todo queda como estaba', () {
      final a = _leer('AUTO', 'SE RESUELVE', '');
      expect(a.hechos, isEmpty);
      expect(a.delArchivo, isFalse);
    });
  });
}
