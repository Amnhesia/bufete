import 'dart:convert';

import 'package:bufete/core/cej.dart';
import 'package:crypto/crypto.dart';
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

    test('el distrito judicial sale de los dos primeros dígitos; el resto es la sede', () {
      // Códigos vistos en resoluciones publicadas de cada corte.
      const casos = {
        '0107': 'Amazonas', // Utcubamba
        '0201': 'Áncash',
        '0206': 'Áncash', // Huari
        '0301': 'Apurímac',
        '0401': 'Arequipa',
        '0501': 'Ayacucho',
        '0610': 'Cajamarca', // Chota
        '0701': 'Callao',
        '0801': 'Cañete',
        '0901': 'Lima Norte',
        '1007': 'Cusco', // Sicuani
        '1101': 'Huancavelica',
        '1201': 'Huánuco',
        '1217': 'Huánuco', // Tingo María
        '1308': 'Huaura',
        '1401': 'Ica',
        '1408': 'Ica', // Chincha
        '1501': 'Junín',
        '1505': 'Selva Central', // Chanchamayo
        '1601': 'La Libertad',
        '1706': 'Lambayeque',
        '1801': 'Lima',
        '1817': 'Lima', // juzgados comerciales
        '1903': 'Loreto',
        '2001': 'Piura',
        '2101': 'Puno',
        '2111': 'Puno', // Juliaca
        '2201': 'San Martín',
        '2208': 'San Martín', // Tarapoto
        '2301': 'Tacna',
        '2402': 'Ucayali',
        '2501': 'Santa',
        '2601': 'Tumbes',
        '2701': 'Madre de Dios',
        '2801': 'Moquegua',
        '2901': 'Pasco',
        '3002': 'Lima Sur',
        '3101': 'Sullana',
        '3207': 'Lima Este',
        '3301': 'Puente Piedra - Ventanilla',
        '3401': 'Selva Central',
      };
      casos.forEach((codigo, nombre) => expect(distritoJudicial(codigo), nombre, reason: codigo));
      expect(distritoJudicial('5001'), isNull);
      expect(NumeroCej.leer('00001-2020-0-9999-JR-CI-01')!.distritoNombre, 'Distrito 9999');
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

  group('escritos y datos vacíos', () {
    test('un escrito sigue siendo el mismo cuando el juzgado lo provee', () {
      const base = 'Fecha de Ingreso:\t10/12/2026 11:42\nActo:\tESCRITO\nSumilla:\tCONTESTACIÓN DE DEMANDA';
      final antes = leerTextoCej('$base\nResolución:\t-------\nProveido:\t').movimientos.single;
      final despues = leerTextoCej('$base\nResolución:\tCUATRO\nProveido:\t14/12/2026').movimientos.single;
      expect(antes.esEscrito, isTrue);
      expect(antes.resolucion, isNull, reason: 'los guiones del CEJ no son un dato');
      expect(despues.resolucion, 'CUATRO');
      expect(despues.registradoEn({antes.clave}), isTrue);
    });

    test('dos resoluciones del mismo día se distinguen por su número', () {
      final a = MovimientoCej(fecha: DateTime(2026, 12, 1), acto: 'AUTO', resolucion: 'DOS', sumilla: 'X');
      final b = MovimientoCej(fecha: DateTime(2026, 12, 1), acto: 'AUTO', resolucion: 'TRES', sumilla: 'X');
      expect(b.registradoEn({a.clave}), isFalse);
    });

    test('un escrito importado con la huella anterior no se repite', () {
      // Antes el número de resolución también contaba para los escritos.
      final anterior = 'cej:${sha1.convert(utf8.encode('2026-12-10|cuatro|escrito|apersonamiento|')).toString().substring(0, 20)}';
      final m = MovimientoCej(fecha: DateTime(2026, 12, 10), acto: 'ESCRITO', resolucion: 'CUATRO', sumilla: 'Apersonamiento');
      expect(m.clave, isNot(anterior));
      expect(m.registradoEn({anterior}), isTrue);
    });

    test('estado y etapa', () {
      final l = leerTextoCej('Estado:\tEN EJECUCIÓN\nEtapa Procesal:\tEJECUTORIA');
      expect(l.situacion, 'EN EJECUCIÓN · EJECUTORIA');
      expect(l.archivado, isFalse);
      expect(leerTextoCej('Estado:\tARCHIVO DEFINITIVO').archivado, isTrue);
      expect(const LecturaCej().situacion, isNull);
    });
  });

  group('detalle que trae el complemento', () {
    test('cada recuadro por separado, con su documento', () {
      final d = leerDetalleCej(
        cabecera: 'Expediente N°:\t04127-2026-0-1801-JR-CI-05\nEstado:\tEN TRÁMITE\nSumilla:\tDEMANDA',
        bloques: [
          (texto: 'Fecha de Resolución:\t02/04/2026\nResolución:\tUNO\nActo:\tAUTO ADMISORIO', documento: true),
          (texto: 'sin nada que leer', documento: true),
          (texto: 'Fecha de Resolución:\t15/12/2026\nResolución:\tTRES\nActo:\tAUTO', documento: false),
        ],
      );
      expect(d.lectura.expediente, '04127-2026-0-1801-JR-CI-05');
      expect([for (final m in d.lectura.movimientos) m.resolucion], ['TRES', 'UNO']);
      expect(d.documentoDe(d.lectura.movimientos.last), 0);
      expect(d.documentoDe(d.lectura.movimientos.first), isNull);
      expect(d.conArchivo, {d.lectura.movimientos.last.clave});
    });

    test('da las mismas huellas que el texto pegado', () {
      final pegado = leerTextoCej(_pegado).movimientos;
      final traido = leerDetalleCej(cabecera: '', bloques: [
        (
          texto: 'Fecha de Resolución:\t15/12/2026\nResolución:\tTRES\nTipo de Notificación:\tCEDULA\nActo:\tAUTO\n'
              'Fojas:\t3\nProveido:\t16/12/2026\nSumilla:\tTÉNGASE POR CONTESTADA LA DEMANDA; CÓRRASE TRASLADO DE LAS '
              'EXCEPCIONES POR EL PLAZO DE CINCO DÍAS\nDescripción de Usuario:\t',
          documento: true,
        ),
      ]).lectura.movimientos;
      expect(traido.single.clave, pegado.first.clave);
    });

    test('una resolución se lee aunque el CEJ escriba su etiqueta de otra forma', () {
      String recuadro(String etiqueta, {String fecha = '09/04/2025'}) =>
          '$etiqueta:\t$fecha\nResolución:\tSIETE\nActo:\tAUTO\nSumilla:\tREMITIR LOS ACTUADOS';
      final normal = leerTextoCej(recuadro('Fecha de Resolución')).movimientos.single;
      for (final texto in [
        recuadro('Fecha de Resolucion'),
        recuadro('Fecha de ResoluciÃ³n'),
        recuadro('Fecha de Resolucio\u0301n'),
        recuadro('Fecha de Resoluci\ufffdn'),
        recuadro('Fecha de Resoluci?n'),
        recuadro('Fecha\u00a0de\u200b Resolución '),
        recuadro('FECHA DE RESOLUCIÓN'),
        recuadro('Fecha de Emisión'),
        recuadro('Fecha'),
        recuadro('Fecha de Resolución', fecha: '09-04-2025'),
      ]) {
        final d = leerDetalleCej(cabecera: '', bloques: [(texto: texto, documento: true)]);
        expect(d.sinLeer, isEmpty, reason: texto);
        expect(d.lectura.movimientos.single.clave, normal.clave, reason: texto);
        expect(d.conArchivo, {normal.clave}, reason: texto);
        expect(d.lectura.movimientos.single.fecha, DateTime(2025, 4, 9, 12), reason: texto);
      }
      // Una letra mal codificada tampoco se queda en los datos.
      expect(leerTextoCej('Ã“rgano Jurisdiccional:\t1Â° JUZGADO DE CAÃ‘ETE').organo, '1° JUZGADO DE CAÑETE');
    });

    test('con una etiqueta desconocida no se toma la fecha de la cédula ni la de la sumilla', () {
      DateTime? fecha(String texto) => leerDetalleCej(
        cabecera: '',
        bloques: [(texto: texto, documento: true)],
      ).lectura.movimientos.firstOrNull?.fecha;
      const resto = 'Acto:\tAUTO\nSumilla:\tAUDIENCIA EL 20/06/2025 A LAS 09:00\nDestinatario:\tX\nFecha de envio:\t11/04/2025';
      expect(fecha('Día:\t09/04/2025\n$resto'), DateTime(2025, 4, 9, 12));
      expect(fecha('Día:\tonce\n$resto'), isNull);
      expect(fecha('Fecha:\n09/04/2025\nActo:\nAUTO\nSumilla:\nREMITIR'), DateTime(2025, 4, 9, 12));
    });

    test('lo que no se entiende se dice, sin datos del expediente', () {
      final d = leerDetalleCej(
        cabecera: '',
        bloques: [
          (texto: 'Fecha de Resolución:\t15/12/2026\nActo:\tAUTO', documento: false),
          (texto: 'Día:\tonce de marzo\nActo:\tAUTO\nSumilla:\tNOMBRE PRIVADO', documento: true),
        ],
      );
      expect(d.lectura.movimientos, hasLength(1));
      expect(d.sinLeer.single.documento, isTrue);
      expect(etiquetasDe(d.sinLeer.single.texto), 'D<ed>a: | Acto: | Sumilla:');
      expect(d.conBotonEn({1}).sinLeer, hasLength(1));
    });

    test('las cédulas de una resolución no se mezclan con su sumilla', () {
      const base = 'Fecha de Resolución:\t09/04/2025\nResolución:\tSIETE\nActo:\tAUTO\nSumilla:\tREMITIR LOS ACTUADOS';
      final m = leerTextoCej(
        '$base\nDescripción de Usuario:\tDESCARGADO POR: X\nDestinatario:\tSOTO RUIZ, ANA\nAnexo(s):\tRES 7\n'
        'Fecha de envio:\t11/04/2025 10:22\nForma de entrega:\tCasilla',
      ).movimientos.single;
      expect(m.sumilla, 'REMITIR LOS ACTUADOS');
      expect(m.descripcion, 'DESCARGADO POR: X');
      expect(m.fecha, DateTime(2025, 4, 9, 12));
      // Quien ya la tenía registrada con las cédulas pegadas no la ve dos veces.
      final antes = MovimientoCej(
        fecha: m.fecha,
        resolucion: 'SIETE',
        acto: 'AUTO',
        sumilla: 'REMITIR LOS ACTUADOS SOTO RUIZ, ANA RES 7 Casilla',
        descripcion: 'DESCARGADO POR: X',
      );
      expect(m.clave, isNot(antes.clave));
      expect(m.registradoEn({antes.clave}), isTrue);
    });

    test('sin recuadros se lee la página entera', () {
      final d = leerDetalleCej(cabecera: '', pagina: _pegado);
      expect(d.lectura.movimientos, hasLength(3));
      expect(d.conArchivo, isNull, reason: 'en el texto no se ve qué actuados tienen archivo');
    });
  });

  test('con qué se busca en la casilla «Parte»', () {
    expect(parteCej('Luis Alberto Ramírez Chávez'), 'RAMIREZ CHAVEZ');
    expect(parteCej('Rosa Quispe Mendoza'), 'QUISPE MENDOZA');
    expect(parteCej('Ana Ñahui'), 'ÑAHUI');
    expect(parteCej('María de la Cruz Torres'), 'DE LA CRUZ TORRES');
    expect(parteCej('José Luis Pérez del Castillo'), 'PEREZ DEL CASTILLO');
    expect(parteCej('Inversiones Santa Rosa S.A.C.', empresa: true), 'INVERSIONES SANTA ROSA');
    expect(parteCej('Transportes El Rápido E.I.R.L.'), 'TRANSPORTES EL RAPIDO');
    expect(parteCej('Logística Andina S.A.'), 'LOGISTICA ANDINA');
    expect(parteCej('Superintendencia de Transporte Terrestre de Personas, Carga y Mercancías'), 'SUPERINTENDENCIA DE TRANSPORTE');
    expect(parteCej('Junta de Propietarios del Edificio Los Álamos'), 'JUNTA DE PROPIETARIOS');
    expect(parteCej('  '), '');
  });

  test('un dato escrito de otra forma no es un cambio', () {
    expect(distintoDelCej('GUTIERREZ LIRA, RENZO', 'Renzo Gutiérrez Lira'), isNull);
    expect(distintoDelCej('EN TRAMITE', 'EN TRÁMITE'), isNull);
    expect(distintoDelCej('QUISPE RAMOS, LUIS', 'Karina Vásquez Soto'), 'QUISPE RAMOS, LUIS');
    expect(distintoDelCej('QUISPE RAMOS, LUIS', null), 'QUISPE RAMOS, LUIS');
    expect(distintoDelCej(null, 'Karina Vásquez Soto'), isNull);
  });
}
