import 'package:bufete/core/analisis/actos.dart';
import 'package:bufete/core/analisis/lenguaje.dart';
import 'package:bufete/data/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

final _dia = DateTime(2026, 12, 10, 12);

/// Un actuado tal como lo guarda el seguimiento del CEJ.
ActoLeido cej(String acto, String sumilla, {String res = 'CUATRO', DateTime? fecha}) => leerActo(
  Actuacion(
    id: 'a',
    expedienteId: 'e',
    fecha: fecha ?? _dia,
    texto: 'CEJ · $acto · Res. $res — $sumilla (fojas 3)',
    origen: 'cej',
  ),
);

ActoLeido nota(String texto, {DateTime? fecha}) =>
    leerActo(Actuacion(id: 'n', expedienteId: 'e', fecha: fecha ?? _dia, texto: texto));

void main() {
  group('plazos escritos en el texto', () {
    final casos = <String, List<Termino>>{
      'CÓRRASE TRASLADO POR EL PLAZO DE TRES DÍAS': [const Termino(3)],
      'TRASLADO POR 3 DIAS': [const Termino(3)],
      'POR EL TÉRMINO DE CINCO (05) DÍAS HÁBILES': [const Termino(5)],
      'CONCÉDASE 05 (CINCO) DÍAS PARA SUBSANAR': [const Termino(5)],
      'DENTRO DEL TERCER DÍA DE NOTIFICADO': [const Termino(3)],
      'EN EL PLAZO DE TERCERO DIA': [const Termino(3)],
      'CUMPLA EN EL PLAZO DE VEINTICUATRO HORAS': [const Termino(24, unidad: UnidadPlazo.horas)],
      'DENTRO DE LAS 48 HORAS': [const Termino(48, unidad: UnidadPlazo.horas)],
      'EN EL PLAZO DE 10 DIAS CALENDARIO': [const Termino(10, naturales: true)],
      'PLAZO DE TREINTA DIAS NATURALES': [const Termino(30, naturales: true)],
      'CONTESTE DENTRO DE TREINTA DÍAS': [const Termino(30)],
      // No son plazos para nadie.
      'CONDENA A 30 DIAS MULTA': [],
      'PENA DE SESENTA DÍAS-MULTA': [],
      'AUDIENCIA A LAS 10 HORAS': [],
      'HACE 5 DIAS SE PRESENTO': [],
      'EL DIA 12 HORAS 10:00': [],
      'INVESTIGACION PREPARATORIA POR EL PLAZO DE 120 DIAS': [],
      'PRISION PREVENTIVA POR EL PLAZO DE TREINTA DIAS': [],
      'DESCANSO MEDICO DE 15 DIAS': [],
    };
    for (final MapEntry(key: texto, value: esperado) in casos.entries) {
      test(texto, () => expect(leerTerminos(normalizar(texto)), esperado));
    }
  });

  group('fechas y horas', () {
    final casos = <String, DateTime>{
      'PARA EL 15/01/2027 A LAS 10:30 HORAS': DateTime(2027, 1, 15, 10, 30),
      'EL DÍA 15-01-2027 A HORAS 9.00': DateTime(2027, 1, 15, 9),
      '15.01.2027, 03:00 PM': DateTime(2027, 1, 15, 15),
      '15/01/27 HORA: 11:15': DateTime(2027, 1, 15, 11, 15),
      'QUINCE DE ENERO DEL DOS MIL VEINTISIETE A LAS NUEVE DE LA MAÑANA': DateTime(2027, 1, 15, 9),
      '15 DE ENERO DEL AÑO 2027 A LAS DIEZ Y TREINTA DE LA MAÑANA': DateTime(2027, 1, 15, 10, 30),
      // Sin año: el próximo enero, no el pasado.
      'EL DIA QUINCE DE ENERO A LAS TRES DE LA TARDE': DateTime(2027, 1, 15, 15),
      '15 DE ENERO DEL PRÓXIMO AÑO A LAS 2:45 P.M.': DateTime(2027, 1, 15, 14, 45),
      '28 DE DICIEMBRE DEL AÑO EN CURSO A LAS 8 AM': DateTime(2026, 12, 28, 8),
      '05 DE SETIEMBRE DE 2027, 12:00 HRS': DateTime(2027, 9, 5, 12),
      '5 SEPTIEMBRE 2027 A LAS 4:00': DateTime(2027, 9, 5, 16),
      'VIERNES 15 DE ENERO DE 2027 A LAS DOCE DEL MEDIODIA': DateTime(2027, 1, 15, 12),
      '15 ENE 2027 10H30': DateTime(2027, 1, 15, 10, 30),
    };
    for (final MapEntry(key: texto, value: esperado) in casos.entries) {
      test(texto, () {
        final n = normalizar(texto);
        final f = leerFechas(n, _dia);
        expect(f, hasLength(1));
        final h = leerHora(sinFechas(n, f));
        expect(h, isNotNull);
        expect(f.first.dia.add(Duration(minutes: h!)), esperado);
      });
    }

    test('fechas imposibles o de otra época no cuentan', () {
      expect(leerFechas(normalizar('31/02/2027'), _dia), isEmpty);
      expect(leerFechas(normalizar('NACIDO EL 15/01/1987'), _dia), isEmpty);
      expect(leerFechas(normalizar('EXPEDIENTE 00123-2026-0-1801-JR-CI-05'), _dia), isEmpty);
    });

    test('avisa si el día de la semana no es el de la fecha', () {
      expect(leerFechas(normalizar('LUNES 15 DE ENERO DE 2027'), _dia).single.diaSemana, 'LUNES');
      expect(leerFechas(normalizar('VIERNES 15 DE ENERO DE 2027'), _dia).single.diaSemana, isNull);
    });
  });

  test('recupera las letras que el CEJ pierde', () {
    expect(normalizar('RESOLUCI?N, T?NGASE, D\ufffdAS, AUDIENCIA ?NICA'), 'RESOLUCION, TENGASE, DIAS, AUDIENCIA UNICA');
    expect(normalizar('Resolución N° 5: córrase'), 'RESOLUCION N 5: CORRASE');
  });

  group('resoluciones', () {
    const H = Hecho.values;
    assert(H.isNotEmpty);
    // (acto, sumilla) → lo que decide, ni más ni menos.
    final casos = <(String, String), Set<Hecho>>{
      // Postulatoria civil.
      (
        'AUTO',
        'SE DECLARA INADMISIBLE LA DEMANDA, CONCEDIÉNDOSE 3 DÍAS PARA SUBSANAR BAJO APERCIBIMIENTO DE RECHAZARSE Y ARCHIVARSE',
      ): {
        Hecho.demandaInadmisible,
      },
      ('AUTO', 'INADMISIBLE LA DEMANDA'): {Hecho.demandaInadmisible},
      ('AUTO', 'DECLARAR INADMISIBLE. SUBSANE EN 5 DÍAS'): {Hecho.demandaInadmisible},
      ('AUTO', 'SE RECHAZA LA DEMANDA Y SE ORDENA EL ARCHIVO DEFINITIVO'): {Hecho.demandaRechazada},
      ('AUTO', 'DECLARAR IMPROCEDENTE LA DEMANDA INTERPUESTA POR JUAN PEREZ'): {Hecho.demandaRechazada},
      ('AUTO', 'NO HABIENDO SUBSANADO, RECHAZAR LA DEMANDA'): {Hecho.demandaRechazada},
      (
        'AUTO ADMISORIO',
        'ADMITIR A TRÁMITE LA DEMANDA EN LA VÍA DEL PROCESO ABREVIADO; TRASLADO AL DEMANDADO POR 10 DÍAS',
      ): {
        Hecho.demandaAdmitida,
      },
      ('AUTO', 'ADMISORIO DE LA DEMANDA'): {Hecho.demandaAdmitida},
      (
        'AUTO',
        'POR SUBSANADA LA DEMANDA. ADMÍTASE Y CÓRRASE TRASLADO DE LA DEMANDA POR 30 DÍAS BAJO APERCIBIMIENTO DE SER DECLARADO REBELDE',
      ): {
        Hecho.demandaAdmitida, Hecho.subsanado, //
      },
      ('DECRETO', 'TÉNGASE POR CONTESTADA LA DEMANDA Y POR OFRECIDOS LOS MEDIOS PROBATORIOS'): {
        Hecho.contestacionAdmitida,
      },
      ('DECRETO', 'POR CONTESTADA LA DEMANDA; DE LAS EXCEPCIONES DEDUCIDAS: TRASLADO AL DEMANDANTE POR 5 DÍAS'): {
        Hecho.contestacionAdmitida, Hecho.excepcionesDeducidas, //
      },
      ('AUTO', 'INADMISIBLE LA CONTESTACIÓN DE DEMANDA, SUBSANE EN DOS DÍAS'): {Hecho.contestacionInadmisible},
      ('AUTO', 'RECHAZAR LA CONTESTACIÓN DE LA DEMANDA POR EXTEMPORÁNEA'): {Hecho.contestacionRechazada},
      ('AUTO', 'ADMITIR LA RECONVENCIÓN Y CORRER TRASLADO A LA PARTE DEMANDANTE POR DIEZ DÍAS'): {
        Hecho.reconvencionAdmitida,
      },
      ('AUTO', 'DECLARAR REBELDE AL DEMANDADO'): {Hecho.rebeldia},
      ('AUTO', 'SE DECLARA LA REBELDÍA DE LA PARTE DEMANDADA Y SANEADO EL PROCESO'): {Hecho.rebeldia, Hecho.saneado},
      ('DECRETO', 'AL ESCRITO DEL DEMANDANTE QUE SOLICITA SE DECLARE REBELDE: TÉNGASE PRESENTE'): {Hecho.presente},
      ('DECRETO', 'LEVÁNTESE LA REBELDÍA DEL DEMANDADO'): {},
      // Saneamiento y prueba.
      ('AUTO', 'INFUNDADA LA EXCEPCIÓN DE FALTA DE LEGITIMIDAD PARA OBRAR; SANEADO EL PROCESO'): {
        Hecho.excepcionInfundada,
        Hecho.saneado,
      },
      ('AUTO', 'FUNDADA LA EXCEPCIÓN DE PRESCRIPCIÓN EXTINTIVA, NULO TODO LO ACTUADO Y CONCLUIDO EL PROCESO'): {
        Hecho.excepcionFundada, Hecho.nulidad, Hecho.archivo, //
      },
      (
        'AUTO',
        'DECLARAR SANEADO EL PROCESO; PROPONGAN LAS PARTES SUS PUNTOS CONTROVERTIDOS EN EL PLAZO DE TRES DÍAS',
      ): {
        Hecho.saneado, Hecho.proponerPuntos, //
      },
      ('AUTO DE SANEAMIENTO', 'EXISTENCIA DE UNA RELACIÓN JURÍDICA PROCESAL VÁLIDA'): {Hecho.saneado},
      ('AUTO', 'FIJAR COMO PUNTOS CONTROVERTIDOS: 1) DETERMINAR SI PROCEDE EL PAGO. ADMITIR LOS MEDIOS PROBATORIOS'): {
        Hecho.puntosFijados, Hecho.pruebasAdmitidas, //
      },
      ('AUTO', 'SE PRESCINDE DE LA AUDIENCIA DE PRUEBAS. JUZGAMIENTO ANTICIPADO'): {Hecho.juzgamientoAnticipado},
      ('DECRETO', 'SE CITA A AUDIENCIA DE PRUEBAS PARA EL 20 DE ENERO DE 2027 A LAS 9:00 AM'): {Hecho.audienciaCitada},
      ('DECRETO', 'REPROGRAMAR LA AUDIENCIA ÚNICA DEL 15/12/2026 PARA EL 20/01/2027 A HORAS 11:00'): {
        Hecho.audienciaCitada,
      },
      ('ACTA', 'ACTA DE AUDIENCIA DE PRUEBAS'): {Hecho.audienciaRealizada},
      ('ACTA', 'AUDIENCIA NO SE REALIZÓ POR INCONCURRENCIA DE LAS PARTES'): {Hecho.audienciaFrustrada},
      ('DECRETO', 'DEL DICTAMEN PERICIAL: TRASLADO A LAS PARTES POR TRES DÍAS'): {Hecho.pericia},
      ('DECRETO', 'PÓNGASE LOS AUTOS A DESPACHO PARA SENTENCIAR'): {Hecho.enDespacho},
      ('DECRETO', 'DÉJESE EN DESPACHO PARA RESOLVER'): {Hecho.enDespacho},
      // Traslados y mandatos.
      ('DECRETO', 'A LA NULIDAD DEDUCIDA: TRASLADO A LA PARTE CONTRARIA POR TRES DÍAS'): {Hecho.traslado},
      ('DECRETO', 'CORRE TRASLADO'): {Hecho.traslado},
      ('DECRETO', 'TÉNGASE POR ABSUELTO EL TRASLADO CONFERIDO'): {Hecho.subsanado},
      (
        'DECRETO',
        'CUMPLA EL DEMANDANTE CON ADJUNTAR ARANCEL JUDICIAL EN EL PLAZO DE DOS DÍAS BAJO APERCIBIMIENTO DE TENERSE POR NO PRESENTADO EL ESCRITO',
      ): {
        Hecho.requerimiento,
      },
      ('DECRETO', 'PRECISE LA RECURRENTE SU PEDIDO EN EL TÉRMINO DE TERCERO DÍA'): {Hecho.requerimiento},
      ('DECRETO', 'CONCÉDASE EL PLAZO ADICIONAL DE CINCO DÍAS'): {Hecho.plazoAmpliado},
      ('DECRETO', 'A LO SOLICITADO: NO HA LUGAR'): {Hecho.pedidoDenegado},
      ('AUTO', 'IMPROCEDENTE LA NULIDAD DEDUCIDA POR LA DEMANDADA'): {Hecho.pedidoDenegado},
      ('AUTO', 'INFUNDADA LA NULIDAD'): {Hecho.pedidoDenegado},
      ('AUTO', 'NULO TODO LO ACTUADO HASTA EL AUTO ADMISORIO'): {Hecho.nulidad},
      // Trámite.
      ('DECRETO', 'TÉNGASE PRESENTE'): {Hecho.presente},
      ('DECRETO', 'AGRÉGUESE A LOS AUTOS'): {Hecho.presente},
      ('DECRETO', 'POR APERSONADO Y SEÑALADO SU DOMICILIO PROCESAL'): {Hecho.presente},
      ('DECRETO', 'EXPÍDASE COPIAS CERTIFICADAS'): {Hecho.presente},
      ('AUTO', 'SE AVOCA AL CONOCIMIENTO DEL PROCESO EL JUEZ QUE SUSCRIBE'): {Hecho.avocamiento},
      ('RAZON', 'DEVOLUCIÓN DE CÉDULA DE NOTIFICACIÓN DEL DEMANDADO'): {Hecho.notificacionFallida},
      ('AUTO', 'NOTIFÍQUESE AL DEMANDADO POR EDICTOS'): {Hecho.edictos},
      ('AUTO', 'SE INHIBE DE CONOCER LA DEMANDA POR RAZÓN DE TERRITORIO'): {Hecho.incompetencia},
      // Sentencias y recursos.
      ('SENTENCIA', 'FUNDADA LA DEMANDA'): {Hecho.sentencia},
      ('SENTENCIA', 'DECLARA FUNDADA EN PARTE LA DEMANDA DE INDEMNIZACIÓN'): {Hecho.sentencia},
      ('SENTENCIA', 'INFUNDADA LA DEMANDA CON COSTAS Y COSTOS'): {Hecho.sentencia},
      ('SENTENCIA', 'IMPROCEDENTE LA DEMANDA'): {Hecho.sentencia},
      ('SENTENCIA DE VISTA', 'CONFIRMARON LA SENTENCIA APELADA'): {Hecho.sentenciaVista},
      ('SENTENCIA DE VISTA', 'REVOCARON LA SENTENCIA Y REFORMÁNDOLA DECLARARON INFUNDADA LA DEMANDA'): {
        Hecho.sentenciaVista,
      },
      ('AUTO DE VISTA', 'CONFIRMARON EL AUTO QUE DECLARA IMPROCEDENTE LA MEDIDA CAUTELAR'): {Hecho.autoVista},
      ('AUTO', 'CONCEDER APELACIÓN CON EFECTO SUSPENSIVO; ELÉVESE LOS AUTOS AL SUPERIOR'): {
        Hecho.apelacionConcedida,
        Hecho.elevado,
      },
      ('AUTO', 'CONCÉDASE LA APELACIÓN SIN EFECTO SUSPENSIVO Y SIN LA CALIDAD DE DIFERIDA'): {Hecho.apelacionConcedida},
      ('AUTO', 'IMPROCEDENTE EL RECURSO DE APELACIÓN POR EXTEMPORÁNEO'): {Hecho.recursoDenegado},
      ('AUTO', 'INADMISIBLE LA APELACIÓN, CONCEDE DOS DÍAS PARA SUBSANAR EL ARANCEL'): {Hecho.escritoInadmisible},
      ('AUTO', 'DECLARAR CONSENTIDA LA SENTENCIA'): {Hecho.consentida},
      ('AUTO', 'TÉNGASE POR CONSENTIDA Y EJECUTORIADA LA RESOLUCIÓN NÚMERO OCHO'): {Hecho.consentida},
      ('DECRETO', 'DEVUELTOS LOS AUTOS DEL SUPERIOR: CÚMPLASE LO EJECUTORIADO'): {Hecho.bajada, Hecho.consentida},
      ('DECRETO', 'SEÑALA VISTA DE LA CAUSA PARA EL DÍA 22/01/2027 A LAS 09:15'): {Hecho.audienciaCitada},
      ('DECRETO', 'TRASLADO DE LA APELACIÓN POR DIEZ DÍAS'): {Hecho.traslado},
      ('AUTO', 'DECLARAR EL ABANDONO DEL PROCESO'): {Hecho.abandono},
      ('AUTO', 'APROBAR LA CONCILIACIÓN ARRIBADA POR LAS PARTES. CONCLUIDO EL PROCESO'): {
        Hecho.conciliado,
        Hecho.archivo,
      },
      ('AUTO', 'TENER POR DESISTIDO AL DEMANDANTE DEL PROCESO'): {Hecho.desistimiento},
      ('DECRETO', 'ARCHÍVESE DEFINITIVAMENTE LOS ACTUADOS'): {Hecho.archivo},
      // Cautelar.
      ('AUTO', 'CONCEDER MEDIDA CAUTELAR DE EMBARGO EN FORMA DE INSCRIPCIÓN HASTA POR S/ 50,000.00'): {
        Hecho.cautelarConcedida,
      },
      ('AUTO', 'IMPROCEDENTE LA SOLICITUD DE MEDIDA CAUTELAR'): {Hecho.cautelarDenegada},
      ('AUTO', 'INADMISIBLE LA SOLICITUD CAUTELAR, SUBSANE EN TRES DÍAS'): {Hecho.escritoInadmisible},
      // Ejecución.
      (
        'AUTO',
        'MANDATO EJECUTIVO: ORDENAR QUE EL EJECUTADO PAGUE S/ 20,000 EN EL PLAZO DE CINCO DÍAS BAJO APERCIBIMIENTO DE EJECUCIÓN FORZADA',
      ): {
        Hecho.mandatoEjecutivo,
      },
      ('AUTO FINAL', 'INFUNDADA LA CONTRADICCIÓN, LLÉVESE ADELANTE LA EJECUCIÓN'): {Hecho.autoFinal},
      ('DECRETO', 'A LA CONTRADICCIÓN: TRASLADO AL EJECUTANTE POR TRES DÍAS'): {Hecho.traslado},
      ('DECRETO', 'DE LA TASACIÓN PRESENTADA POR LOS PERITOS: TRASLADO A LAS PARTES POR TRES DÍAS'): {Hecho.tasacion},
      ('DECRETO', 'CONVÓCASE A REMATE PÚBLICO EN PRIMERA CONVOCATORIA PARA EL 28 DE ENERO DE 2027 A LAS 12:00 HORAS'): {
        Hecho.remateConvocado,
      },
      ('ACTA', 'REMATE DECLARADO DESIERTO POR FALTA DE POSTORES'): {Hecho.remateDesierto},
      (
        'AUTO',
        'REQUIÉRASE AL DEMANDADO PARA QUE CUMPLA CON PAGAR LA SUMA ORDENADA EN EL PLAZO DE CINCO DÍAS BAJO APERCIBIMIENTO DE EMBARGO',
      ): {
        Hecho.requerimientoPago,
      },
      ('DECRETO', 'DE LA LIQUIDACIÓN DE INTERESES LEGALES: PÓNGASE EN CONOCIMIENTO DE LAS PARTES POR TRES DÍAS'): {
        Hecho.liquidacion,
      },
      // Familia.
      (
        'AUTO',
        'ADMITIR LA DEMANDA DE ALIMENTOS EN LA VÍA DEL PROCESO ÚNICO. TRASLADO POR CINCO DÍAS. SE CITA A AUDIENCIA ÚNICA PARA EL 08/01/2027 A LAS 10:00',
      ): {
        Hecho.demandaAdmitida, Hecho.audienciaCitada, //
      },
      ('DECRETO', 'DE LA LIQUIDACIÓN DE PENSIONES DEVENGADAS: TRASLADO AL OBLIGADO POR TRES DÍAS'): {Hecho.liquidacion},
      (
        'AUTO',
        'APROBAR LA LIQUIDACIÓN DE PENSIONES DEVENGADAS Y REQUERIR AL DEMANDADO QUE PAGUE EN TRES DÍAS BAJO APERCIBIMIENTO DE REMITIRSE COPIAS AL MINISTERIO PÚBLICO',
      ): {
        Hecho.liquidacionAprobada, Hecho.requerimientoPago, //
      },
      ('AUTO', 'SE CONCEDE ASIGNACIÓN ANTICIPADA DE ALIMENTOS'): {Hecho.cautelarConcedida},
      ('AUTO', 'DICTAR MEDIDAS DE PROTECCIÓN A FAVOR DE LA AGRAVIADA'): {Hecho.medidasProteccion},
      ('DECRETO', 'CÍTESE PARA LA TOMA DE MUESTRAS DE ADN EL 12/01/2027 A LAS 11 AM'): {Hecho.audienciaCitada},
      // Laboral.
      (
        'AUTO',
        'ADMITIR A TRÁMITE LA DEMANDA EN LA VÍA DEL PROCESO ORDINARIO LABORAL; CITA A AUDIENCIA DE CONCILIACIÓN PARA EL 19 DE ENERO DEL 2027 A LAS 09:30 AM',
      ): {
        Hecho.demandaAdmitida, Hecho.audienciaCitada, //
      },
      (
        'ACTA',
        'AUDIENCIA DE CONCILIACIÓN. SIN ACUERDO. SE CITA A AUDIENCIA DE JUZGAMIENTO PARA EL 15/02/2027 A LAS 11:00 HORAS',
      ): {
        Hecho.audienciaCitada, Hecho.audienciaRealizada, Hecho.sinAcuerdo, //
      },
      ('AUTO', 'CONCEDER RECURSO DE CASACIÓN Y ELEVAR LOS AUTOS A LA CORTE SUPREMA'): {
        Hecho.casacionConcedida,
        Hecho.elevado,
      },
      // Constitucional.
      ('AUTO', 'ADMITIR LA DEMANDA DE AMPARO, TRASLADO POR DIEZ DÍAS'): {Hecho.demandaAdmitida},
      ('AUTO', 'CONCEDER EL RECURSO DE AGRAVIO CONSTITUCIONAL'): {Hecho.agravioConcedido},
      // Penal.
      ('AUTO', 'TRASLADO DEL REQUERIMIENTO DE ACUSACIÓN A LAS PARTES POR DIEZ DÍAS'): {Hecho.acusacion},
      ('AUTO', 'DEL REQUERIMIENTO DE SOBRESEIMIENTO: TRASLADO A LOS SUJETOS PROCESALES POR DIEZ DÍAS'): {
        Hecho.sobreseimientoPedido,
      },
      ('AUTO', 'FUNDADO EL REQUERIMIENTO DE SOBRESEIMIENTO'): {Hecho.sobreseido},
      ('AUTO', 'SE CITA A AUDIENCIA DE CONTROL DE ACUSACIÓN PARA EL 14/01/2027 A LAS 08:30 VIA GOOGLE MEET'): {
        Hecho.audienciaCitada,
      },
      ('AUTO', 'FUNDADO EL REQUERIMIENTO DE PRISIÓN PREVENTIVA POR EL PLAZO DE NUEVE MESES'): {Hecho.prisionPreventiva},
      ('AUTO', 'INFUNDADO EL REQUERIMIENTO DE PRISIÓN PREVENTIVA; COMPARECENCIA CON RESTRICCIONES'): {
        Hecho.prisionDenegada,
      },
      ('AUTO DE ENJUICIAMIENTO', 'DICTAR AUTO DE ENJUICIAMIENTO CONTRA EL ACUSADO'): {Hecho.enjuiciamiento},
      ('AUTO', 'AUTO DE CITACIÓN A JUICIO ORAL PARA EL 03/02/2027 A LAS 09:00'): {Hecho.audienciaCitada},
      ('SENTENCIA', 'CONDENA AL ACUSADO A CUATRO AÑOS DE PENA PRIVATIVA DE LIBERTAD SUSPENDIDA Y 30 DÍAS MULTA'): {
        Hecho.sentencia,
      },
      ('SENTENCIA', 'ABSUELVE AL ACUSADO DE LA ACUSACIÓN FISCAL'): {Hecho.sentencia},
      ('AUTO', 'TÉNGASE POR CONSTITUIDO EN ACTOR CIVIL AL AGRAVIADO'): {Hecho.actorCivil},
      ('DISPOSICION', 'FORMALIZAR Y CONTINUAR LA INVESTIGACIÓN PREPARATORIA POR EL PLAZO DE 120 DÍAS'): {
        Hecho.formalizacion,
      },
      ('DISPOSICION', 'NO PROCEDE FORMALIZAR NI CONTINUAR CON LA INVESTIGACIÓN PREPARATORIA; ARCHIVO DE LOS ACTUADOS'):
          {Hecho.noFormaliza},
    };
    for (final MapEntry(key: (acto, sumilla), value: esperado) in casos.entries) {
      test('$acto: $sumilla', () {
        final a = cej(acto, sumilla);
        expect(a.origen, OrigenActo.organo);
        expect(a.hechos, esperado);
      });
    }
  });

  group('detalles de la resolución', () {
    test('destinatario, plazo, asunto y apercibimiento', () {
      final a = cej('DECRETO', 'A LA NULIDAD: TRASLADO A LA PARTE DEMANDANTE POR TRES DÍAS');
      expect((a.destino, a.asunto, a.terminos.single), (Destino.actora, Asunto.nulidad, const Termino(3)));
      final b = cej(
        'DECRETO',
        'CUMPLA EL DEMANDADO CON PRESENTAR SUS LIBROS EN CINCO DÍAS BAJO APERCIBIMIENTO DE MULTA',
      );
      expect((b.destino, b.apercibimiento), (Destino.demandada, 'MULTA'));
      expect(cej('DECRETO', 'TRASLADO A LAS PARTES POR 3 DÍAS').destino, Destino.ambas);
      expect(cej('DECRETO', 'TRASLADO A LA CONTRARIA').destino, Destino.contraria);
    });

    test('fallo de la sentencia', () {
      final casos = {
        'FUNDADA LA DEMANDA': Fallo.fundada,
        'FUNDADA EN PARTE': Fallo.fundadaEnParte,
        'INFUNDADA LA DEMANDA': Fallo.infundada,
        'IMPROCEDENTE LA DEMANDA': Fallo.improcedente,
        'FUNDADA LA DEMANDA E INFUNDADA LA RECONVENCION': Fallo.fundada,
        'CONDENA AL ACUSADO': Fallo.condena,
        'ABSOLVER AL ACUSADO DE LOS CARGOS': Fallo.absuelve,
      };
      for (final MapEntry(key: t, value: f) in casos.entries) {
        expect(cej('SENTENCIA', t).fallo, f, reason: t);
      }
      expect(cej('SENTENCIA DE VISTA', 'CONFIRMA LA SENTENCIA').fallo, Fallo.confirma);
      expect(cej('SENTENCIA DE VISTA', 'REVOCA LA SENTENCIA').fallo, Fallo.revoca);
      expect(cej('SENTENCIA DE VISTA', 'DECLARARON NULA LA SENTENCIA').fallo, Fallo.anula);
    });

    test('audiencia: clase, fecha, hora y forma', () {
      final a = cej(
        'AUTO',
        'CITA A AUDIENCIA DE JUZGAMIENTO VIRTUAL PARA EL 15/02/2027 A LAS 11:00 HORAS (GOOGLE MEET)',
      ).citacion!;
      expect(
        (a.clase, a.fecha, a.conHora, a.lugar),
        (ClaseAudiencia.juzgamiento, DateTime(2027, 2, 15, 11), true, 'Virtual (Google Meet)'),
      );
      final r = cej(
        'DECRETO',
        'REPROGRAMAR LA AUDIENCIA ÚNICA DEL 12/01/2027 PARA EL 20/01/2027 A HORAS 11:00',
      ).citacion!;
      expect((r.clase, r.fecha, r.reprogramada), (ClaseAudiencia.unica, DateTime(2027, 1, 20, 11), true));
      final s = cej('DECRETO', 'SEÑÁLESE FECHA PARA LA AUDIENCIA ÚNICA').citacion!;
      expect((s.clase, s.fecha), (ClaseAudiencia.unica, null));
      final m = cej(
        'AUTO',
        'REMATE: PRIMERA CONVOCATORIA 11/01/2027, SEGUNDA CONVOCATORIA 18/01/2027, 10:00 HORAS',
      ).citaciones;
      expect(m.map((c) => c.fecha), [DateTime(2027, 1, 11, 10), DateTime(2027, 1, 18, 10)]);
    });

    test('la fecha de la propia resolución no es la de la audiencia', () {
      expect(cej('DECRETO', 'LIMA, 10 DE DICIEMBRE DE 2026. TÉNGASE PRESENTE').citaciones, isEmpty);
      expect(cej('ACTA', 'AUDIENCIA ÚNICA REALIZADA EL 10/12/2026').citaciones, isEmpty);
    });
  });

  group('escritos', () {
    final casos = <String, Set<ClaseEscrito>>{
      'CONTESTA DEMANDA': {ClaseEscrito.contestacion},
      'CONTESTA DEMANDA Y DEDUCE EXCEPCIONES': {ClaseEscrito.contestacion, ClaseEscrito.excepciones},
      'SUBSANA DEMANDA': {ClaseEscrito.subsanacion},
      'ABSUELVE TRASLADO': {ClaseEscrito.absolucion},
      'INTERPONE RECURSO DE APELACIÓN': {ClaseEscrito.apelacion},
      'DEMANDANTE: SOLICITA SE DECLARE REBELDE': {ClaseEscrito.rebeldia},
      'SOLICITA IMPULSO DEL PROCESO': {ClaseEscrito.impulso},
      'DEMANDA': {ClaseEscrito.demanda},
      'SE APERSONA AL PROCESO': {ClaseEscrito.apersonamiento},
      'INTERPONE DEMANDA': {ClaseEscrito.demanda},
      'PRESENTA ALEGATOS': {ClaseEscrito.alegatos},
      'SOLICITA INFORME ORAL': {ClaseEscrito.informeOral},
      'ADJUNTA VOUCHER': {ClaseEscrito.pago},
      'EL QUE SE INDICA': {ClaseEscrito.otro},
    };
    for (final MapEntry(key: sumilla, value: esperado) in casos.entries) {
      test(sumilla, () {
        final a = cej('ESCRITO', sumilla);
        expect(a.origen, OrigenActo.escrito);
        expect(a.escritos, esperado);
        expect(a.hechos, isEmpty);
      });
    }

    test('quién lo presenta', () {
      expect(cej('ESCRITO', 'DEMANDANTE ABSUELVE TRASLADO').autor, Destino.actora);
      expect(cej('ESCRITO', 'DDO: PRESENTA ALEGATOS').autor, Destino.demandada);
      expect(cej('ESCRITO', 'CONTESTA DEMANDA').autor, isNull);
      expect(autorPorClase({ClaseEscrito.contestacion}), Destino.demandada);
    });
  });

  group('notas a mano', () {
    test('las del estudio', () {
      for (final t in [
        'Presentada la demanda por mesa de partes electrónica.',
        'Presentamos la demanda',
        'Contestamos la demanda',
        'Se presentó el recurso de apelación',
        'Remitidas boletas de pago y liquidación al juzgado.',
      ]) {
        final a = nota(t);
        expect((a.origen, a.propio), (OrigenActo.escrito, true), reason: t);
      }
      final otra = nota('El demandado contestó la demanda');
      expect((otra.origen, otra.propio), (OrigenActo.escrito, false));
    });

    test('las notificaciones dan la fecha', () {
      final a = nota('Notificada la contestación con excepciones. Plazo de 5 días para absolver.');
      expect(a.hechos, {Hecho.contestacionAdmitida, Hecho.excepcionesDeducidas});
      expect(a.notificado, _dia);
      expect(a.terminos.single, const Termino(5));
      final b = nota('Nos notificaron la sentencia el 07/12/2026: infundada la demanda');
      expect(b.hechos, {Hecho.sentencia});
      expect(b.fallo, Fallo.infundada);
      expect(b.notificado, DateTime(2026, 12, 7));
      // Esa fecha es la de la resolución, no la de la notificación.
      expect(nota('Notificada la resolución del 05/12/2026: traslado por 3 días').notificado, _dia);
      final c = nota('Resolución N° 5 notificada el 7 de diciembre de 2026 por casilla: traslado por tres días');
      expect((c.notificado, c.casilla, c.resolucion), (DateTime(2026, 12, 7), true, '5'));
    });

    test('las del órgano', () {
      expect(nota('Resolución N° 1: se admite a trámite la demanda.').hechos, {Hecho.demandaAdmitida});
      expect(nota('Admitida la demanda. Se cita a audiencia de conciliación.').hechos, {
        Hecho.demandaAdmitida, Hecho.audienciaCitada, //
      });
      expect(nota('Notificada la resolución que agota la vía administrativa.').hechos, {Hecho.viaAgotada});
      expect(nota('Acta de conciliación sin acuerdo en el MTPE.').hechos, {Hecho.sinAcuerdo});
      expect(nota('Se suspende la conciliación a pedido de ambas partes.').origen, OrigenActo.organo);
    });

    test('las que no son del proceso', () {
      for (final t in [
        'Primera entrevista. Partida de nacimiento y gastos recibidos.',
        'Apertura del expediente y contrato de locación de servicios firmado.',
        'Llamada con el cliente: pregunta por la audiencia.',
        'Reunión para preparar la contestación de la demanda',
      ]) {
        expect(nota(t).origen, OrigenActo.nota, reason: t);
        expect(nota(t).hechos, isEmpty, reason: t);
      }
    });
  });
}
