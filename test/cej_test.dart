import 'package:bufete/core/cej.dart';
import 'package:flutter_test/flutter_test.dart';

/// Copia de la página de detalle del CEJ: las celdas de las tablas llegan
/// separadas por tabuladores.
const _pegado = '''
Reporte de Expediente
Expediente N°:\t04127-2026-0-1801-JR-CI-05\tÓrgano Jurisdiccional:\t5° JUZGADO CIVIL - SEDE ALZAMORA VALDEZ
Distrito Judicial:\tLIMA\tJuez:\tPAREDES SOTO, ANA LUCÍA
Especialista Legal:\tQUISPE RAMOS, LUIS\tFecha de Inicio:\t10/03/2026
Proceso:\tABREVIADO\tObservación:\t
Especialidad:\tCIVIL\tMateria(s):\tOBLIGACIÓN DE DAR SUMA DE DINERO
Estado:\tEN TRÁMITE\tEtapa Procesal:\tPOSTULATORIA
Fecha Conclusión:\t\tUbicación:\tJUZGADO
Motivo Conclusión:\t
Sumilla:\t

Seguimiento del Expediente
Fecha de Resolución:\t15/12/2026
Resolución:\tTRES\tTipo de Notificación:\tCEDULA
Acto:\tAUTO\tFojas:\t3
Proveido:\t16/12/2026
Sumilla:\tTÉNGASE POR CONTESTADA LA DEMANDA; CÓRRASE TRASLADO DE LAS EXCEPCIONES
POR EL PLAZO DE CINCO DÍAS
Descripción de Usuario:\t
Descargado/Notificado
Fecha de Ingreso:\t10/12/2026 11:42
Acto:\tESCRITO\tFojas:\t25
Sumilla:\tCONTESTACIÓN DE DEMANDA
Descripción de Usuario:\tESCRITO 18233-2026
Fecha de Resolución:\t02/04/2026
Resolución:\tUNO\tTipo de Notificación:\tCEDULA
Acto:\tAUTO ADMISORIO\tFojas:\t2
Sumilla:\tADMÍTASE A TRÁMITE EN VÍA DE PROCESO ABREVIADO
''';

void main() {
  group('número de expediente', () {
    test('se descompone en las partes del formulario del CEJ', () {
      final n = NumeroCej.leer('Exp. N° 4127 - 2026 - 0 - 1801 - jr - ci - 5')!;
      expect(n.numero, '04127');
      expect(n.anio, '2026');
      expect(n.incidente, '0');
      expect(n.distrito, '1801');
      expect(n.distritoNombre, 'Lima');
      expect(n.organo, 'JR');
      expect(n.especialidad, 'CI');
      expect(n.especialidadNombre, 'Civil');
      expect(n.juzgado, '05');
      expect('$n', '04127-2026-0-1801-JR-CI-05');
    });

    test('lo que no es un número judicial no se acepta', () {
      for (final t in [null, '', 'Carpeta fiscal 506-2026', 'Exp. 125-2026-LIMA', 'Notaría Ruiz, kardex 4411']) {
        expect(NumeroCej.leer(t), isNull, reason: '$t');
      }
    });
  });

  group('texto copiado del CEJ', () {
    test('cabecera y movimientos', () {
      final l = leerTextoCej(_pegado);
      expect(l.expediente, '04127-2026-0-1801-JR-CI-05');
      expect(l.organo, '5° JUZGADO CIVIL - SEDE ALZAMORA VALDEZ');
      expect(l.juez, 'PAREDES SOTO, ANA LUCÍA');
      expect(l.especialista, 'QUISPE RAMOS, LUIS');
      expect(l.estado, 'EN TRÁMITE');
      expect(l.etapa, 'POSTULATORIA');

      expect(l.movimientos, hasLength(3));
      final [ultimo, escrito, primero] = l.movimientos;
      expect(ultimo.fecha, DateTime(2026, 12, 15, 12));
      expect(ultimo.resolucion, 'TRES');
      expect(ultimo.tipoNotificacion, 'CEDULA');
      expect(ultimo.acto, 'AUTO');
      expect(ultimo.fojas, '3');
      expect(ultimo.proveido, DateTime(2026, 12, 16, 12));
      // La sumilla partida en dos líneas se une.
      expect(ultimo.sumilla,
          'TÉNGASE POR CONTESTADA LA DEMANDA; CÓRRASE TRASLADO DE LAS EXCEPCIONES POR EL PLAZO DE CINCO DÍAS');
      expect(ultimo.descripcion, isNull);
      expect(ultimo.texto,
          'CEJ · AUTO · Res. TRES — TÉNGASE POR CONTESTADA LA DEMANDA; CÓRRASE TRASLADO DE LAS EXCEPCIONES '
          'POR EL PLAZO DE CINCO DÍAS (fojas 3)');

      expect(escrito.fecha, DateTime(2026, 12, 10, 11, 42));
      expect(escrito.acto, 'ESCRITO');
      expect(escrito.resolucion, isNull);
      expect(escrito.texto, 'CEJ · ESCRITO — CONTESTACIÓN DE DEMANDA. ESCRITO 18233-2026 (fojas 25)');

      expect(primero.acto, 'AUTO ADMISORIO');
      expect(primero.fecha, DateTime(2026, 4, 2, 12));
    });

    test('etiqueta y valor en líneas separadas', () {
      final l = leerTextoCej('''
Fecha de Resolución
05/11/2026
Resolución
DOS
Acto
DECRETO
Sumilla
A SUS ANTECEDENTES
Fecha de Resolución
05/11/2026
Resolución
DOS
Acto
DECRETO
Sumilla
A SUS ANTECEDENTES
''');
      // El mismo movimiento pegado dos veces se cuenta una vez.
      expect(l.movimientos, hasLength(1));
      expect(l.movimientos.single.texto, 'CEJ · DECRETO · Res. DOS — A SUS ANTECEDENTES');
    });

    test('la clave no cambia con los espacios ni las mayúsculas, sí con el contenido', () {
      final a = MovimientoCej(fecha: DateTime(2026, 12, 15, 9), acto: 'AUTO', sumilla: 'Traslado  de excepciones');
      final b = MovimientoCej(fecha: DateTime(2026, 12, 15, 17), acto: 'auto', sumilla: 'TRASLADO DE EXCEPCIONES ');
      final c = MovimientoCej(fecha: DateTime(2026, 12, 15), acto: 'AUTO', sumilla: 'Traslado de la demanda');
      expect(a.clave, b.clave);
      expect(a.clave, isNot(c.clave));
      expect(a.clave, startsWith('cej:'));
    });

    test('texto sin movimientos ni fechas válidas', () {
      expect(leerTextoCej('').vacia, isTrue);
      expect(leerTextoCej('Hola, adjunto el escrito.\nSaludos').vacia, isTrue);
      final l = leerTextoCej('Fecha de Resolución: 31/02/2026\nActo: DECRETO');
      expect(l.movimientos, isEmpty);
    });
  });
}
