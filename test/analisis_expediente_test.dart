import 'package:bufete/core/analisis/analisis.dart';
import 'package:bufete/core/dias_habiles.dart';
import 'package:bufete/data/modelos.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

const _actora = Posicion.actora;
const _demandada = Posicion.demandada;

/// Un expediente con sus actuados. Cada línea es «fecha | acto | sumilla» (del
/// CEJ, con número de resolución correlativo) o «fecha | nota» (a mano).
Analisis leer(
  String materia,
  String? proceso,
  Posicion? posicion,
  List<String> lineas, {
  String hoy = '2026-11-12',
  String titulo = 'Proceso',
  String? autos,
  String? cejEstado,
}) {
  var res = 0;
  final actos = <Actuacion>[];
  for (final (i, l) in lineas.indexed) {
    final p = l.split(' | ');
    actos.add(
      Actuacion(
        id: 'a${i + 1}',
        expedienteId: 'e',
        fecha: DateTime.parse('${p[0]} 12:00'),
        texto: p.length == 2 ? p[1] : 'CEJ · ${p[1]}${p[1] == 'ESCRITO' ? '' : ' · Res. ${++res}'} — ${p[2]}',
        origen: p.length == 2 ? 'manual' : 'cej',
      ),
    );
  }
  return analizar(
    Expediente(
      id: 'e',
      referencia: 'E-1',
      titulo: titulo,
      materia: materia,
      procedimiento: proceso,
      clienteId: 'c',
      autos: autos,
      apertura: DateTime(2026),
      posicion: posicion,
      cejEstado: cejEstado,
    ),
    // En la app llegan del más reciente al más antiguo.
    actos.reversed.toList(),
    calendario: const CalendarioProcesal(),
    hoy: DateTime.parse('$hoy 09:00'),
  );
}

String _ver(Deber d) {
  final f = d.vence;
  final dia = f == null ? 'sin fecha' : f.toIso8601String().substring(0, d.conHora ? 16 : 10);
  final marca = switch (d.estado) {
    EstadoDeber.pendiente => '',
    _ => ' ${d.estado.name}',
  };
  return '${d.regla} $dia$marca${d.opcional ? ' (opcional)' : ''}';
}

List<String> propios(Analisis a) => a.pendientes.map(_ver).toList();
List<String> ajenos(Analisis a) => a.contraparte.map(_ver).toList();

void main() {
  setUpAll(() async {
    Intl.defaultLocale = 'es';
    await initializeDateFormatting('es');
  });

  const admisorio =
      '2026-11-02 | AUTO ADMISORIO | ADMITIR A TRÁMITE LA DEMANDA EN LA VÍA DEL PROCESO ABREVIADO, TRASLADO AL DEMANDADO';

  group('civil', () {
    test('la demanda admitida obliga al demandado, y al demandante solo a vigilar', () {
      final d = leer('Civil', null, _demandada, [
        admisorio,
        '2026-11-10 | Notificada la demanda en el domicilio del cliente',
      ]);
      expect(d.via.via, Via.abreviado);
      expect(d.etapa, Etapa.postulatoria);
      // Desde la notificación del 10: tres, cinco y diez días hábiles.
      expect(propios(d), ['contestar 2026-11-24', 'tachas 2026-11-13 (opcional)', 'excepciones 2026-11-17 (opcional)']);
      expect(d.pendientes.first.base, 'art. 491.5 CPC');
      expect(d.pendientes.first.porConfirmar, isFalse);

      final a = leer('Civil', null, _actora, [admisorio]);
      expect(propios(a), ['rebeldia 2026-11-17 (opcional)']);
      expect(ajenos(a), ['contestar 2026-11-16']);
      expect(a.contraparte.single.porConfirmar, isTrue);
    });

    test('contestada la demanda, el plazo se cierra', () {
      final d = leer('Civil', 'Abreviado', _demandada, [
        admisorio,
        '2026-11-10 | Notificada la demanda',
        '2026-11-20 | ESCRITO | CONTESTA DEMANDA',
      ], hoy: '2026-11-21');
      expect(d.deber('an:a1:contestar')!.estado, EstadoDeber.cumplido);
      final e = leer('Civil', 'Abreviado', _actora, [
        admisorio,
        '2026-11-20 | ESCRITO | CONTESTA DEMANDA Y DEDUCE EXCEPCIONES',
        '2026-11-25 | DECRETO | POR CONTESTADA LA DEMANDA; DE LAS EXCEPCIONES: TRASLADO POR CINCO DÍAS',
      ], hoy: '2026-11-26');
      expect(e.deber('an:a1:contestar')!.estado.abierto, isFalse);
      expect(e.deber('an:a1:rebeldia'), isNull);
      expect(propios(e), ['absolver-excepciones 2026-12-02', 'hechos-nuevos 2026-12-02 (opcional)']);
    });

    test('manda el plazo de la resolución sobre el de la ley, y avisa', () {
      final d = leer('Civil', 'Sumarísimo', _actora, [
        '2026-11-10 | AUTO | INADMISIBLE LA DEMANDA, SUBSANE EN CINCO DÍAS',
      ]);
      expect(propios(d), ['subsanar-demanda 2026-11-17']);
      expect(d.pendientes.single.fuente, FuentePlazo.resolucion);
      expect(d.pendientes.single.notas.first, contains('3 días hábiles'));
    });

    test('sin plazo en la sumilla ni en la ley, no inventa la fecha', () {
      final d = leer('Civil', 'Conocimiento', _actora, ['2026-11-10 | AUTO | SE DECLARA INADMISIBLE LA DEMANDA']);
      expect(propios(d), ['subsanar-demanda sin fecha']);
      expect(d.pendientes.single.fuente, FuentePlazo.sinPlazo);
    });

    test('la vía desconocida usa el plazo más corto y lo dice', () {
      final d = leer('Civil', null, _demandada, ['2026-11-10 | AUTO | ADMITIR A TRÁMITE LA DEMANDA, TRASLADO']);
      expect(d.via.segura, isFalse);
      expect(propios(d), ['contestar 2026-11-17']);
      expect(d.pendientes.single.notas.join(' '), contains('No se sabe la vía'));
    });

    test('la sentencia: apela quien pierde, y la ley fija el plazo aunque el texto traiga otro', () {
      const s = '2026-11-10 | SENTENCIA | FUNDADA LA DEMANDA; CUMPLA EL DEMANDADO CON PAGAR EN DOS DÍAS';
      for (final (via, dia) in [('Conocimiento', '24'), ('Abreviado', '17'), ('Sumarísimo', '13')]) {
        final d = leer('Civil', via, _demandada, [s]);
        expect(propios(d).first, 'apelar-sentencia 2026-11-$dia', reason: via);
        final a = leer('Civil', via, _actora, [s]);
        expect(a.pendientes.map((d) => d.regla), ['consentida'], reason: via);
      }
      final p = leer('Civil', 'Abreviado', _actora, ['2026-11-10 | SENTENCIA | INFUNDADA LA DEMANDA']);
      expect(propios(p), ['apelar-sentencia 2026-11-17']);
      final m = leer('Civil', 'Abreviado', _actora, ['2026-11-10 | SENTENCIA | FUNDADA EN PARTE LA DEMANDA']);
      expect(propios(m), ['apelar-sentencia 2026-11-17']);
    });

    test('por casilla corre desde el segundo día hábil', () {
      final d = leer('Civil', 'Abreviado', _demandada, [
        '2026-11-06 | SENTENCIA | FUNDADA LA DEMANDA',
        '2026-11-10 | Notificada la sentencia por casilla electrónica',
      ]);
      // Ingresa el martes 10, surte efecto el jueves 12, vence el jueves 19.
      expect(propios(d), ['apelar-sentencia 2026-11-19']);
    });

    test('recorrido completo hasta la ejecución', () {
      final lineas = [
        '2025-03-03 | ESCRITO | INTERPONE DEMANDA',
        '2025-03-10 | AUTO | ADMITIR LA DEMANDA EN VÍA DE CONOCIMIENTO',
        '2025-04-25 | ESCRITO | CONTESTA DEMANDA',
        '2025-05-05 | AUTO | POR CONTESTADA LA DEMANDA. SANEADO EL PROCESO. PROPONGAN PUNTOS CONTROVERTIDOS',
        '2025-05-20 | AUTO | FIJAR PUNTOS CONTROVERTIDOS. ADMITIR MEDIOS PROBATORIOS. AUDIENCIA DE PRUEBAS PARA EL 20/06/2025 A LAS 9:00 AM',
        '2025-06-20 | ACTA | ACTA DE AUDIENCIA DE PRUEBAS',
        '2025-07-10 | DECRETO | DÉJESE EN DESPACHO PARA SENTENCIAR',
        '2025-09-01 | SENTENCIA | FUNDADA LA DEMANDA',
        '2025-09-12 | ESCRITO | INTERPONE APELACIÓN',
        '2025-09-22 | AUTO | CONCEDER APELACIÓN CON EFECTO SUSPENSIVO, ELÉVESE',
        '2025-11-03 | DECRETO | VISTA DE LA CAUSA PARA EL 02/12/2025 A LAS 8:30 AM',
        '2026-01-15 | SENTENCIA DE VISTA | CONFIRMARON LA SENTENCIA',
        '2026-03-02 | DECRETO | DEVUELTOS LOS AUTOS. CÚMPLASE LO EJECUTORIADO',
        '2026-11-10 | AUTO | REQUIÉRASE AL DEMANDADO QUE PAGUE EN CINCO DÍAS BAJO APERCIBIMIENTO DE EMBARGO',
      ];
      final esperadas = [
        Etapa.postulatoria,
        Etapa.postulatoria,
        Etapa.postulatoria,
        Etapa.saneamiento,
        Etapa.probatoria,
        Etapa.probatoria,
        Etapa.decisoria,
        Etapa.sentenciado,
        Etapa.sentenciado,
        Etapa.impugnatoria,
        Etapa.impugnatoria,
        Etapa.sentenciaVista,
        Etapa.ejecucion,
        Etapa.ejecucion, //
      ];
      for (final (i, etapa) in esperadas.indexed) {
        expect(leer('Civil', 'Conocimiento', _demandada, lineas.take(i + 1).toList()).etapa, etapa, reason: lineas[i]);
      }
      final d = leer('Civil', 'Conocimiento', _demandada, lineas);
      // De toda la historia solo queda lo último.
      expect(propios(d), ['pagar 2026-11-17']);
      final a = leer('Civil', 'Conocimiento', _actora, lineas);
      expect(propios(a), ['apercibimiento 2026-11-18 (opcional)']);
      expect(ajenos(a), ['pagar 2026-11-17']);
    });

    test('la vista favorable no pide casación; la adversa, sí', () {
      final base = [
        '2026-08-03 | SENTENCIA | FUNDADA LA DEMANDA',
        '2026-08-17 | AUTO | CONCEDER APELACIÓN CON EFECTO SUSPENSIVO',
      ];
      final confirma = [...base, '2026-11-10 | SENTENCIA DE VISTA | CONFIRMARON LA SENTENCIA'];
      final revoca = [
        ...base,
        '2026-11-10 | SENTENCIA DE VISTA | REVOCARON LA SENTENCIA Y REFORMÁNDOLA LA DECLARARON INFUNDADA',
      ];
      expect(propios(leer('Civil', 'Conocimiento', _actora, confirma)), isEmpty);
      expect(propios(leer('Civil', 'Conocimiento', _demandada, confirma)), ['casacion 2026-11-24']);
      expect(propios(leer('Civil', 'Conocimiento', _actora, revoca)), ['casacion 2026-11-24']);
      expect(propios(leer('Civil', 'Conocimiento', _demandada, revoca)), isEmpty);
      // Lo que empieza en paz letrado no llega a casación.
      expect(propios(leer('Civil', 'Abreviado', _demandada, confirma, autos: '00123-2025-0-1801-JP-CI-01')), isEmpty);
    });

    test('denegado el recurso, queja de quien apeló', () {
      final lineas = [
        '2026-10-05 | SENTENCIA | INFUNDADA LA DEMANDA',
        '2026-10-12 | ESCRITO | DEMANDANTE INTERPONE APELACIÓN',
        '2026-11-10 | AUTO | IMPROCEDENTE EL RECURSO DE APELACIÓN POR EXTEMPORÁNEO',
      ];
      expect(propios(leer('Civil', 'Abreviado', _actora, lineas)), ['queja 2026-11-13']);
      expect(propios(leer('Civil', 'Abreviado', _demandada, lineas)), isEmpty);
    });

    test('traslados: a quién se dirigen y con qué plazo', () {
      final a = leer('Civil', 'Conocimiento', _actora, [
        '2026-11-05 | ESCRITO | DEMANDADO DEDUCE NULIDAD',
        '2026-11-10 | DECRETO | A LA NULIDAD: TRASLADO A LA PARTE CONTRARIA',
      ]);
      expect(propios(a), ['absolver 2026-11-13']);
      expect(a.pendientes.single.base, 'art. 176 CPC');
      final d = leer('Civil', 'Conocimiento', _demandada, [
        '2026-11-05 | ESCRITO | DEMANDADO DEDUCE NULIDAD',
        '2026-11-10 | DECRETO | A LA NULIDAD: TRASLADO A LA PARTE CONTRARIA',
      ]);
      expect(propios(d), isEmpty);
      // Si no se sabe a quién, se muestra con el aviso.
      final n = leer('Civil', 'Conocimiento', _demandada, ['2026-11-10 | DECRETO | TRASLADO POR CINCO DÍAS']);
      expect(propios(n), ['absolver 2026-11-17']);
      expect(n.pendientes.single.propio, isNull);
      expect(n.pendientes.single.notas.join(), contains('no dice a quién'));
    });

    test('los escritos de los que no se sabe el autor no cierran, solo avisan', () {
      final d = leer('Civil', 'Conocimiento', _actora, [
        '2026-11-03 | DECRETO | TRASLADO A LA DEMANDANTE POR TRES DÍAS',
        '2026-11-06 | ESCRITO | ABSUELVE TRASLADO',
      ]);
      expect(d.deber('an:a1:absolver')!.estado, EstadoDeber.quizaCumplido);
      final s = leer('Civil', 'Conocimiento', _actora, [
        '2026-11-03 | DECRETO | TRASLADO A LA DEMANDANTE POR TRES DÍAS',
        '2026-11-06 | Presentamos la absolución del traslado',
      ]);
      expect(s.deber('an:a1:absolver')!.estado, EstadoDeber.cumplido);
      final o = leer('Civil', 'Conocimiento', _actora, [
        '2026-11-09 | DECRETO | TRASLADO A LA DEMANDANTE POR TRES DÍAS',
        '2026-11-10 | ESCRITO | DEMANDADO: ABSUELVE TRASLADO',
      ]);
      expect(propios(o), ['absolver 2026-11-12']);
    });

    test('sin fecha de notificación un plazo pasado se verifica, no se da por perdido', () {
      final d = leer('Civil', 'Conocimiento', _actora, [
        '2026-11-03 | DECRETO | TRASLADO A LA DEMANDANTE POR TRES DÍAS',
      ]);
      expect(propios(d), ['absolver 2026-11-06 porVerificar']);
      final n = leer('Civil', 'Conocimiento', _actora, [
        '2026-11-03 | DECRETO | TRASLADO A LA DEMANDANTE POR TRES DÍAS',
        '2026-11-03 | Notificada la Res. 1',
      ]);
      expect(propios(n), ['absolver 2026-11-06 vencido']);
    });

    test('abandono: avisa antes de los cuatro meses y después lo aprovecha el demandado', () {
      const l = ['2026-07-20 | AUTO | DECLARAR SANEADO EL PROCESO'];
      final antes = leer('Civil', 'Conocimiento', _actora, l);
      expect(propios(antes), contains('impulso 2026-11-20'));
      final despues = leer('Civil', 'Conocimiento', _demandada, l, hoy: '2026-12-10');
      expect(propios(despues), contains('abandono 2026-12-10 (opcional)'));
      // Con la sentencia pendiente ya no hay abandono.
      final s = leer('Civil', 'Conocimiento', _actora, ['2026-07-20 | DECRETO | AUTOS PARA SENTENCIAR']);
      expect(propios(s), ['impulso 2026-11-12 (opcional)']);
    });

    test('el nombre de quien subió el actuado no cambia la lectura', () {
      String ver(String fin) => leer('Civil', 'Conocimiento', _demandada, [
        '2026-11-03 | DECRETO | TÉNGASE PRESENTE$fin',
      ]).lecturas.first.titular;
      expect(ver('. DESCARGADO POR: SENTENCIA APELACION, ANA'), ver(''));
    });

    test('si el CEJ lo da por archivado no se pide impulso', () {
      const l = ['2025-02-03 | OFICIO | REMITE EXPEDIENTE', '2025-04-09 | AUTO | REMÍTANSE LOS ACTUADOS AL JUZGADO'];
      expect(propios(leer('Civil', 'Abreviado', _actora, l)), ['impulso 2026-11-12 (opcional)']);
      final a = leer('Civil', 'Abreviado', _actora, l, cejEstado: 'ARCHIVO DEFINITIVO · GENERAL');
      expect(propios(a), isEmpty);
      expect(a.etapa, Etapa.concluido);
      expect(a.avisos.single, contains('ARCHIVO DEFINITIVO'));
      expect(leer('Civil', 'Abreviado', _actora, l, cejEstado: 'EN TRÁMITE').avisos, isEmpty);
    });

    test('juicio de ejecución', () {
      const m = '2026-11-10 | AUTO | MANDATO EJECUTIVO: ORDENAR QUE EL EJECUTADO PAGUE EN CINCO DÍAS';
      expect(propios(leer('Civil', 'Único de ejecución', _demandada, [m])), ['contradecir 2026-11-17']);
      expect(propios(leer('Civil', 'Único de ejecución', _actora, [m])), ['adelante 2026-11-18 (opcional)']);
      final f = leer('Civil', null, _demandada, [
        m,
        '2026-11-11 | AUTO FINAL | INFUNDADA LA CONTRADICCIÓN. LLÉVESE ADELANTE LA EJECUCIÓN',
      ]);
      expect(f.via.via, Via.ejecucion);
      expect(f.etapa, Etapa.ejecucion);
      expect(propios(f), ['apelar-auto-final 2026-11-16']);
      final r = leer('Civil', 'Ejecución de garantías', _actora, [
        '2026-11-09 | ACTA | TERCERA CONVOCATORIA: REMATE DECLARADO DESIERTO',
      ]);
      expect(propios(r), ['tras-remate 2026-11-23']);
    });
  });

  group('audiencias', () {
    test('la futura se muestra con hora; al reprogramarla, la nueva sustituye a la anterior', () {
      const uno = '2026-11-02 | AUTO | SE CITA A AUDIENCIA ÚNICA PARA EL 20/11/2026 A LAS 10:00 AM';
      final a = leer('Civil', 'Sumarísimo', _actora, [uno]);
      expect(propios(a), ['audiencia 2026-11-20T10:00']);
      final b = leer('Civil', 'Sumarísimo', _actora, [
        uno,
        '2026-11-11 | DECRETO | REPROGRAMAR LA AUDIENCIA ÚNICA PARA EL 27/11/2026 A LAS 11:00 AM',
      ]);
      expect(propios(b), ['audiencia 2026-11-27T11:00']);
      expect(b.pendientes.single.reemplaza, 'an:a1:audiencia');
      expect(b.deber('an:a1:audiencia')!.cierre, startsWith('Pasó al 27 nov 2026'));
    });

    test('suspendida sin nueva fecha', () {
      final a = leer('Civil', 'Sumarísimo', _actora, [
        '2026-11-02 | AUTO | SE CITA A AUDIENCIA ÚNICA PARA EL 20/11/2026 A LAS 10:00 AM',
        '2026-11-11 | DECRETO | SUSPÉNDASE LA AUDIENCIA PROGRAMADA',
      ]);
      expect(propios(a), ['nueva-fecha 2026-11-12 (opcional)']);
    });

    test('la que ya pasó no estorba', () {
      final a = leer('Civil', 'Sumarísimo', _actora, [
        '2026-10-02 | AUTO | SE CITA A AUDIENCIA ÚNICA PARA EL 20/10/2026 A LAS 10:00 AM',
      ]);
      expect(propios(a), isEmpty);
    });

    test('sin fecha en la sumilla, hay que averiguarla', () {
      final a = leer('Civil', 'Sumarísimo', _actora, ['2026-11-11 | AUTO | SEÑÁLESE FECHA PARA LA AUDIENCIA ÚNICA']);
      expect(propios(a), ['audiencia 2026-11-12']);
      expect(a.pendientes.single.tipo, TipoPlazo.tarea);
    });
  });

  group('laboral', () {
    test('en el ordinario se contesta en la audiencia de conciliación', () {
      const l = [
        '2026-11-02 | AUTO | ADMITIR LA DEMANDA EN LA VÍA DEL PROCESO ORDINARIO LABORAL. CITA A AUDIENCIA DE CONCILIACIÓN PARA EL 15/12/2026 A LAS 9:30 AM',
      ];
      final d = leer('Laboral', null, _demandada, l);
      expect(d.via.via, Via.laboralOrdinario);
      expect(propios(d), ['contestar 2026-12-15', 'audiencia 2026-12-15T09:30']);
      expect(propios(leer('Laboral', null, _actora, l)), ['audiencia 2026-12-15T09:30']);
    });

    test('abreviado, sentencia, liquidación y casación', () {
      expect(
        propios(leer('Laboral', 'Abreviado laboral', _demandada, ['2026-11-10 | AUTO | ADMITIR LA DEMANDA, TRASLADO'])),
        ['contestar 2026-11-24'],
      );
      expect(
        propios(leer('Laboral', 'Ordinario laboral', _demandada, ['2026-11-10 | SENTENCIA | FUNDADA LA DEMANDA'])),
        ['apelar-sentencia 2026-11-17'],
      );
      expect(
        propios(leer('Laboral', 'Ordinario laboral', _demandada, ['2026-11-10 | AUTO | INADMISIBLE LA DEMANDA'])),
        isEmpty,
      );
      expect(propios(leer('Laboral', 'Ordinario laboral', _actora, ['2026-11-10 | AUTO | INADMISIBLE LA DEMANDA'])), [
        'subsanar-demanda 2026-11-17',
      ]);
      expect(
        propios(
          leer('Laboral', 'Ordinario laboral', _demandada, [
            '2026-11-10 | DECRETO | DE LA LIQUIDACIÓN: TRASLADO A LAS PARTES',
          ]),
        ),
        ['observar-liquidacion 2026-11-17'],
      );
      expect(
        propios(
          leer('Laboral', 'Ordinario laboral', _demandada, [
            '2026-06-10 | SENTENCIA | FUNDADA LA DEMANDA',
            '2026-11-10 | SENTENCIA DE VISTA | CONFIRMARON LA SENTENCIA',
          ]),
        ),
        ['casacion 2026-11-24'],
      );
    });
  });

  group('familia', () {
    test('alimentos', () {
      const l = [
        '2026-11-10 | AUTO | ADMITIR LA DEMANDA DE ALIMENTOS EN LA VÍA DEL PROCESO ÚNICO, TRASLADO POR CINCO DÍAS. AUDIENCIA ÚNICA EL 27/11/2026 A LAS 9:00 AM',
      ];
      final d = leer('Familia', null, _demandada, l, titulo: 'Alimentos');
      expect(d.via.via, Via.alimentos);
      expect(propios(d), ['contestar 2026-11-17', 'audiencia 2026-11-27T09:00']);
      expect(
        propios(
          leer('Familia', null, _demandada, [
            '2026-11-10 | SENTENCIA | FUNDADA EN PARTE LA DEMANDA',
          ], titulo: 'Alimentos'),
        ),
        ['apelar-sentencia 2026-11-13'],
      );
      final p = leer('Familia', null, _demandada, [
        '2026-11-10 | AUTO | APROBAR LA LIQUIDACIÓN DE PENSIONES DEVENGADAS Y REQUERIR AL DEMANDADO QUE PAGUE EN TRES DÍAS BAJO APERCIBIMIENTO DE REMITIR COPIAS AL FISCAL',
      ], titulo: 'Alimentos');
      expect(propios(p), ['pagar 2026-11-13', 'apelar-liquidacion 2026-11-13 (opcional)']);
    });

    test('tenencia, divorcio, filiación y violencia', () {
      expect(leer('Familia', null, _actora, [], titulo: 'Tenencia y régimen de visitas').via.via, Via.familiaUnico);
      final v = leer('Familia', null, _demandada, [
        '2026-11-10 | AUTO | ADMITIR LA DEMANDA, TRASLADO POR TREINTA DÍAS',
      ], titulo: 'Divorcio por causal');
      expect(v.via.via, Via.conocimiento);
      expect(propios(v).first, 'contestar 2026-12-24');
      expect(
        propios(
          leer('Familia', null, _demandada, [
            '2026-11-10 | AUTO | ADMITIR LA DEMANDA DE FILIACIÓN',
          ], titulo: 'Filiación extramatrimonial'),
        ),
        ['contestar 2026-11-24'],
      );
      final m = leer('Familia', null, _demandada, [
        '2026-11-10 | AUTO | DICTAR MEDIDAS DE PROTECCIÓN A FAVOR DE LA AGRAVIADA',
      ], titulo: 'Violencia familiar');
      expect(m.etapa, Etapa.proteccion);
      expect(propios(m), ['apelar-proteccion 2026-11-13']);
    });
  });

  group('penal', () {
    test('de la denuncia al juicio', () {
      final archivo = leer('Penal', null, _actora, [
        '2026-11-10 | DISPOSICION | NO PROCEDE FORMALIZAR INVESTIGACIÓN PREPARATORIA. ARCHÍVESE',
      ]);
      expect(propios(archivo), ['elevacion 2026-11-17']);
      final f = leer('Penal', null, _actora, ['2026-11-10 | DISPOSICION | FORMALIZAR LA INVESTIGACIÓN PREPARATORIA']);
      expect(f.etapa, Etapa.investigacion);
      expect(propios(f), ['actor-civil 2027-03-10 (opcional)']);
      final ac = leer('Penal', null, _demandada, ['2026-11-10 | AUTO | TRASLADO DE LA ACUSACIÓN POR DIEZ DÍAS']);
      expect(ac.etapa, Etapa.intermedia);
      expect(propios(ac), ['acusacion 2026-11-24']);
      final so = leer('Penal', null, _actora, ['2026-11-10 | AUTO | DEL REQUERIMIENTO DE SOBRESEIMIENTO, TRASLADO']);
      expect(propios(so), ['oponer-sobreseimiento 2026-11-24']);
      expect(propios(leer('Penal', null, _actora, ['2026-11-10 | AUTO | FUNDADO EL SOBRESEIMIENTO'])), [
        'apelar-sobreseimiento 2026-11-13',
      ]);
    });

    test('la prisión preventiva cuenta los días inhábiles', () {
      // Notificada el viernes: vence el lunes, sin pasar de ahí.
      final d = leer('Penal', null, _demandada, [
        '2026-11-06 | AUTO | FUNDADO EL REQUERIMIENTO DE PRISIÓN PREVENTIVA POR EL PLAZO DE NUEVE MESES',
        '2026-11-06 | Notificada la prisión preventiva',
      ], hoy: '2026-11-07');
      expect(propios(d), ['apelar-prision 2026-11-09']);
      final s = leer('Penal', null, _demandada, [
        '2026-11-04 | AUTO | FUNDADA LA PRISIÓN PREVENTIVA',
      ], hoy: '2026-11-05');
      expect(propios(s), ['apelar-prision 2026-11-07']);
    });

    test('sentencia común y de proceso inmediato', () {
      const s = '2026-11-10 | SENTENCIA | CONDENA AL ACUSADO A CUATRO AÑOS DE PENA SUSPENDIDA';
      expect(propios(leer('Penal', null, _demandada, [s])), ['apelar-sentencia 2026-11-17']);
      expect(propios(leer('Penal', 'Proceso inmediato', _demandada, [s])), ['apelar-sentencia 2026-11-13']);
      expect(
        propios(leer('Penal', null, _demandada, ['2026-11-10 | SENTENCIA | ABSUELVE AL ACUSADO DE LA ACUSACIÓN'])),
        isEmpty,
      );
    });
  });

  group('contencioso, constitucional y administrativo', () {
    test('contencioso administrativo', () {
      final d = leer('Contencioso administrativo', null, _demandada, [
        '2026-11-10 | AUTO | ADMITIR LA DEMANDA, TRASLADO',
      ]);
      expect(propios(d), ['contestar 2026-11-24', 'tachas 2026-11-13 (opcional)', 'excepciones 2026-11-17 (opcional)']);
      // La casilla surte efecto al día siguiente, no al segundo.
      final c = leer('Contencioso administrativo', null, _actora, [
        '2026-11-06 | SENTENCIA | INFUNDADA LA DEMANDA',
        '2026-11-10 | Notificada la sentencia en la casilla',
      ]);
      expect(propios(c), ['apelar-sentencia 2026-11-18']);
    });

    test('amparo y hábeas corpus', () {
      const s = '2026-11-10 | SENTENCIA | IMPROCEDENTE LA DEMANDA';
      expect(propios(leer('Constitucional', 'Amparo', _actora, [s])), ['apelar-sentencia 2026-11-13']);
      expect(propios(leer('Constitucional', 'Hábeas corpus', _actora, [s])), ['apelar-sentencia 2026-11-12']);
      final r = [
        '2026-06-10 | SENTENCIA | INFUNDADA LA DEMANDA',
        '2026-11-10 | SENTENCIA DE VISTA | CONFIRMARON LA SENTENCIA',
      ];
      expect(propios(leer('Constitucional', 'Amparo', _actora, r)), ['agravio 2026-11-24']);
      final g = [
        '2026-06-10 | SENTENCIA | FUNDADA LA DEMANDA',
        '2026-11-10 | SENTENCIA DE VISTA | CONFIRMARON LA SENTENCIA',
      ];
      expect(propios(leer('Constitucional', 'Amparo', _demandada, g)), isEmpty);
    });

    test('vía administrativa', () {
      Analisis adm(String nota) => leer('Administrativo', null, null, ['2026-11-10 | $nota']);
      expect(propios(adm('Notificada la Resolución Directoral que impone multa')), [
        'recurso-administrativo 2026-12-01',
      ]);
      expect(propios(adm('Notificada la resolución que declara infundado el recurso de reconsideración')), [
        'recurso-administrativo 2026-12-01',
      ]);
      expect(
        adm('Notificada la resolución que declara infundado el recurso de reconsideración').pendientes.single.titulo,
        contains('apelación'),
      );
      expect(propios(adm('Notificada la resolución que declara infundado el recurso de apelación')), [
        'contencioso 2027-02-10',
      ]);
      expect(propios(adm('Notificada la resolución que agota la vía administrativa')), ['contencioso 2027-02-10']);
      expect(propios(adm('Notificada la resolución de ejecución coactiva')), ['coactiva 2026-11-19']);
      expect(propios(adm('Notificada la carta de inicio de procedimiento sancionador: descargos en 5 días')), [
        'cumplir 2026-11-17',
      ]);
    });

    test('tributario', () {
      Analisis trib(String nota) =>
          leer('Administrativo', null, null, ['2026-11-10 | $nota'], titulo: 'SUNAT · Impuesto a la renta');
      expect(propios(trib('Notificada la resolución de determinación')), ['reclamar 2026-12-10']);
      expect(propios(trib('Notificada la resolución de intendencia que declara infundada la reclamación')), [
        'apelar-tributario 2026-12-01',
      ]);
    });
  });

  group('honestidad', () {
    test('lo que no se reconoce se dice, y no abre plazos inventados', () {
      final a = leer('Civil', 'Abreviado', _actora, ['2026-11-10 | DECRETO | XYZ QWERTY 123']);
      expect(a.ultimo!.reconocido, isFalse);
      expect(a.ultimo!.titular, 'Decreto');
      expect(a.ultimo!.explicacion, contains('No encaja en ninguna regla'));
      expect(propios(a), isEmpty);
    });

    test('sin posición, muestra ambos lados y lo pide', () {
      final a = leer('Civil', 'Abreviado', null, ['2026-11-10 | AUTO | INADMISIBLE LA DEMANDA, SUBSANE EN TRES DÍAS']);
      expect(a.faltaPosicion, isTrue);
      expect(propios(a), ['subsanar-demanda 2026-11-13']);
      expect(a.pendientes.single.propio, isNull);
    });

    test('deduce la posición de las notas del estudio, no de los escritos ajenos', () {
      expect(leer('Civil', null, null, ['2026-11-02 | Presentada la demanda']).posicion, _actora);
      expect(leer('Civil', null, null, ['2026-11-02 | Contestamos la demanda']).posicion, _demandada);
      expect(leer('Civil', null, null, ['2026-11-02 | ESCRITO | CONTESTA DEMANDA']).posicion, isNull);
      expect(leer('Civil', null, null, ['2026-11-02 | El demandado contestó la demanda']).posicion, isNull);
      expect(
        leer('Civil', null, null, [
          '2026-11-02 | Presentada la demanda',
          '2026-11-09 | Contestamos la demanda',
        ]).posicion,
        isNull,
      );
    });

    test('concluido el proceso, no queda nada pendiente', () {
      final a = leer('Civil', 'Abreviado', _demandada, [
        admisorio,
        '2026-11-10 | AUTO | APROBAR LA CONCILIACIÓN. CONCLUIDO EL PROCESO. ARCHÍVESE',
      ]);
      expect(a.etapa, Etapa.concluido);
      expect(propios(a), isEmpty);
    });

    test('vacío', () {
      final a = leer('Civil', null, null, []);
      expect((a.etapa, a.ultimo, a.pendientes.length), (Etapa.inicio, null, 0));
    });
  });

  // Expedientes que alguna vez se leyeron mal: que no vuelva a pasar.
  group('autos con varios mandatos', () {
    test('la asignación anticipada no tapa el plazo para contestar', () {
      final d = leer('Familia', 'Proceso único', _demandada, [
        '2026-11-09 | AUTO ADMISORIO | ADMITIR LA DEMANDA DE ALIMENTOS; CÍTESE A AUDIENCIA ÚNICA PARA EL 10/12/2026 A LAS 09:00; FIJAR ASIGNACIÓN ANTICIPADA DE S/ 500',
      ]);
      expect(d.etapa, Etapa.postulatoria);
      expect(
        propios(d),
        containsAll(['contestar 2026-11-16', 'audiencia 2026-12-10T09:00', 'oponerse-cautelar 2026-11-12 (opcional)']),
      );
    });

    test('la sentencia que deja sin efecto la asignación sigue siendo sentencia', () {
      final a = leer('Familia', 'Proceso único', _demandada, [
        '2026-11-10 | SENTENCIA | FUNDADA EN PARTE LA DEMANDA DE ALIMENTOS; ORDENO QUE EL DEMANDADO ACUDA CON S/ 800 MENSUALES; DÉJESE SIN EFECTO LA ASIGNACIÓN ANTICIPADA',
      ]);
      expect(propios(a), ['apelar-sentencia 2026-11-13']);
    });

    test('el plazo de otro mandato no se toma por el de contestar', () {
      String contestar(String materia, String? proceso, String sumilla) =>
          propios(leer(materia, proceso, _demandada, ['2026-11-09 | AUTO ADMISORIO | $sumilla']))
              .firstWhere((d) => d.startsWith('contestar'));
      const ca = 'Contencioso administrativo';
      expect(
        contestar(
          ca,
          null,
          'ADMITIR LA DEMANDA; TRASLADO; ORDENAR LA REMISIÓN DEL EXPEDIENTE ADMINISTRATIVO EN QUINCE DÍAS',
        ),
        'contestar 2026-11-23',
      );
      expect(
        contestar(
          ca,
          null,
          'ADMITIR LA DEMANDA, TRASLADO POR DIEZ DÍAS, Y REMITA LA ENTIDAD EL EXPEDIENTE ADMINISTRATIVO EN QUINCE DÍAS',
        ),
        'contestar 2026-11-23',
      );
      expect(
        contestar(
          'Familia',
          'Proceso único',
          'ADMITIR LA DEMANDA DE ALIMENTOS, TRASLADO; FIJAR ASIGNACIÓN ANTICIPADA QUE DEPOSITARÁ EN TRES DÍAS',
        ),
        'contestar 2026-11-16',
      );
      expect(
        contestar(
          'Civil',
          'Sumarísimo',
          'ADMITIR LA DEMANDA. NOTIFÍQUESE PARA QUE EN CINCO DÍAS CONTESTE. OFÍCIESE A REGISTROS PÚBLICOS EN DOS DÍAS',
        ),
        'contestar 2026-11-16',
      );
    });

    test('el admisorio que enumera los plazos no da por propuestas las excepciones', () {
      final d = leer('Civil', 'Conocimiento', _demandada, [
        '2026-11-09 | AUTO ADMISORIO | ADMITIR LA DEMANDA; TRASLADO: CINCO DÍAS PARA TACHAS, DIEZ DÍAS PARA EXCEPCIONES Y TREINTA DÍAS PARA CONTESTAR',
      ]);
      expect(propios(d), ['contestar 2026-12-23', 'tachas 2026-11-16 (opcional)', 'excepciones 2026-11-23 (opcional)']);
      expect(ajenos(d), isEmpty);
    });

    test('las copias las presenta quien apeló', () {
      final a = leer('Civil', 'Abreviado', _actora, [
        '2026-11-01 | ESCRITO | DEMANDADO INTERPONE RECURSO DE APELACIÓN',
        '2026-11-09 | AUTO | CONCEDER APELACIÓN SIN EFECTO SUSPENSIVO; CUMPLA EL APELANTE CON PRESENTAR COPIAS EN TRES DÍAS',
      ]);
      expect(ajenos(a), ['cumplir 2026-11-12']);
      expect(propios(a), ['adhesion 2026-11-12 (opcional)']);
    });
  });

  group('decide y cita en el mismo auto', () {
    Set<Hecho> hechos(String sumilla) =>
        leer('Penal', null, _demandada, ['2026-11-11 | AUTO | $sumilla']).ultimo!.acto.hechos;
    const cita = 'CÍTESE A AUDIENCIA DE TUTELA DE DERECHOS PARA EL 12/01/2027 A LAS 09:00';

    test('no se pierde lo decidido', () {
      for (final (sumilla, hecho) in [
        ('DECLARAR FUNDADO EL REQUERIMIENTO DE PRISIÓN PREVENTIVA POR NUEVE MESES; $cita', Hecho.prisionPreventiva),
        ('EN AUDIENCIA DE LA FECHA DECLARA FUNDADA LA PRISIÓN PREVENTIVA; $cita', Hecho.prisionPreventiva),
        ('$cita; INFUNDADA LA SOLICITUD DE CESE DE PRISIÓN PREVENTIVA', Hecho.ceseDenegado),
        (
          'DICTAR MEDIDAS DE PROTECCIÓN EN FAVOR DE LA AGRAVIADA; CITAR A AUDIENCIA PARA EL 20/11/2026 A LAS 10:00',
          Hecho.medidasProteccion,
        ),
        ('DECLARAR FUNDADO EL SOBRESEIMIENTO RESPECTO DE LUIS DÍAZ; $cita', Hecho.sobreseido),
        (
          'TRASLADO DE LA ACUSACIÓN POR DIEZ DÍAS; CÍTESE A AUDIENCIA DE CONTROL DE ACUSACIÓN PARA EL 14/12/2026 A LAS 08:30',
          Hecho.acusacion,
        ),
        ('IMPONER COMPARECENCIA CON RESTRICCIONES; $cita', Hecho.prisionDenegada),
      ]) {
        expect(hechos(sumilla), containsAll([hecho, Hecho.audienciaCitada]), reason: sumilla);
      }
    });

    test('y la citación sola no decide nada', () {
      for (final sumilla in [
        'CITAR A AUDIENCIA DE PRISIÓN PREVENTIVA PARA EL 13/11/2026 A LAS 09:00',
        'REQUERIMIENTO DE PRISIÓN PREVENTIVA: SEÑÁLESE AUDIENCIA PARA EL 13/11/2026 A LAS 09:00',
        'CITAR A AUDIENCIA PARA DICTAR MEDIDAS DE PROTECCIÓN EL 13/11/2026 A LAS 09:00',
        'SEÑALAR AUDIENCIA DE CONTROL DE SOBRESEIMIENTO PARA EL 13/11/2026 A LAS 09:00',
        'PROGRAMAR AUDIENCIA DE CESE DE PRISIÓN PREVENTIVA PARA EL 13/11/2026 A LAS 09:00',
      ]) {
        expect(hechos(sumilla), {Hecho.audienciaCitada}, reason: sumilla);
      }
    });
  });

  group('etapas', () {
    Etapa etapa(String materia, String? proceso, List<String> l) => leer(materia, proceso, _actora, l).etapa;

    test('el acta que cita a la siguiente audiencia da por hecha esta', () {
      final d = leer('Laboral', 'Proceso ordinario laboral', _demandada, [
        '2026-10-01 | AUTO ADMISORIO | ADMITIR LA DEMANDA EN PROCESO ORDINARIO LABORAL',
        '2026-11-11 | ACTA | ACTA DE AUDIENCIA DE JUZGAMIENTO. SE DIFIERE EL FALLO Y SE CITA PARA LA NOTIFICACIÓN DE LA SENTENCIA EL 18/11/2026',
      ]);
      expect(d.etapa, Etapa.probatoria);
      expect(propios(d), ['audiencia 2026-11-18']);
    });

    test('casación', () {
      const previos = [
        '2025-03-01 | SENTENCIA | FUNDADA LA DEMANDA',
        '2025-10-01 | SENTENCIA DE VISTA | CONFIRMARON LA SENTENCIA',
      ];
      expect(
        etapa('Laboral', 'Ordinario', [
          ...previos,
          '2026-11-09 | AUTO CALIFICATORIO | IMPROCEDENTE EL RECURSO DE CASACIÓN; DEVUÉLVASE',
        ]),
        Etapa.ejecucion,
      );
      expect(
        etapa('Civil', 'Conocimiento', [
          ...previos,
          '2026-11-10 | SENTENCIA CASATORIA | FUNDADO EL RECURSO DE CASACIÓN; CASARON LA SENTENCIA DE VISTA',
        ]),
        Etapa.casacion,
      );
    });

    test('el archivo «consentida que sea» deja abierta la apelación', () {
      final a = leer('Civil', 'Abreviado', _actora, [
        '2026-11-10 | AUTO | DECLARAR IMPROCEDENTE LA DEMANDA; ARCHÍVESE CONSENTIDA QUE SEA LA PRESENTE',
      ]);
      expect(propios(a), ['apelar-rechazo 2026-11-13']);
      final b = leer('Civil', 'Abreviado', _actora, [
        '2026-08-10 | AUTO ADMISORIO | ADMITIR LA DEMANDA',
        '2026-11-10 | AUTO | FUNDADA LA EXCEPCIÓN DE COSA JUZGADA; NULO TODO LO ACTUADO Y CONCLUIDO EL PROCESO; ARCHÍVESE FIRME QUE SEA',
      ]);
      expect(b.ultimo!.titular, 'Excepción fundada');
      expect(propios(b).where((d) => d.contains('2026-11-13')), hasLength(1));
    });
  });

  group('penal: libertad del cliente', () {
    List<String> penal(List<String> l) => propios(leer('Penal', null, _demandada, l));

    test('detención, contumacia y pena revocada', () {
      expect(
        penal(['2026-11-11 | AUTO | DISPONE LA DETENCIÓN PRELIMINAR DEL IMPUTADO']).single,
        startsWith('detencion'),
      );
      expect(penal(['2026-11-05 | AUTO | DECLARAR REO CONTUMAZ AL ACUSADO Y ORDENAR SU CAPTURA']), isNotEmpty);
      final r = penal([
        '2025-11-05 | SENTENCIA | CONDENA A PEDRO A TRES AÑOS DE PENA SUSPENDIDA',
        '2025-12-05 | AUTO | CONSENTIDA LA SENTENCIA',
        '2026-11-10 | AUTO | REVOCAR LA SUSPENSIÓN DE LA PENA Y ORDENAR SU INTERNAMIENTO',
      ]);
      expect(r, hasLength(2));
      expect(r.last, endsWith('2026-11-13'));
    });

    test('el plazo contra la prisión cuenta días naturales', () {
      // Del miércoles 11: vence el sábado 14.
      expect(penal(['2026-11-11 | AUTO | DECLARAR FUNDADO EL REQUERIMIENTO DE PRISIÓN PREVENTIVA POR NUEVE MESES']), [
        endsWith('2026-11-14'),
      ]);
      expect(penal(['2026-11-11 | AUTO | INFUNDADA LA SOLICITUD DE CESE DE PRISIÓN PREVENTIVA']), [
        endsWith('2026-11-14'),
      ]);
    });
  });

  group('fuera del juzgado', () {
    List<String> entidad(String nota) => propios(leer('Administrativo', null, _actora, ['2026-11-10 | $nota']));

    test('cada notificación abre su propio recurso', () {
      expect(entidad('Me notificaron resolución directoral que sanciona con multa de 5 UIT'), [
        'recurso-administrativo 2026-12-01',
      ]);
      expect(entidad('Notificada la resolución de determinación de SUNAT'), ['reclamar 2026-12-10']);
      expect(entidad('Notificada la resolución de ejecución coactiva N° 1'), ['coactiva 2026-11-19']);
      expect(entidad('Notificado el inicio del procedimiento sancionador: 5 días para descargos'), [
        'cumplir 2026-11-17',
      ]);
    });
  });

  test('los textos concuerdan', () {
    final a = leer('Contencioso administrativo', null, _actora, [
      '2026-11-09 | AUTO | REQUERIR A LA DEMANDADA CUMPLA CON EMITIR LA RESOLUCIÓN ADMINISTRATIVA EN EL PLAZO DE QUINCE DÍAS',
      '2026-11-10 | DECRETO | DE LA NULIDAD FORMULADA POR LA DEMANDADA: TRASLADO A LA DEMANDANTE POR TRES DÍAS',
    ]);
    expect(a.ultimo!.titular, 'Traslado del pedido de nulidad');
    expect(
      a.lecturas.map((l) => l.explicacion).join(' '),
      allOf(contains('a la parte demandada'), isNot(contains('de el ')), isNot(contains('parte demandado'))),
    );
  });
}
