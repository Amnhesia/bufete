import 'package:bufete/core/analisis/actos.dart' show leerActo;
import 'package:bufete/core/analisis/analisis.dart';
import 'package:bufete/core/dias_habiles.dart';
import 'package:bufete/data/modelos.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

/// Un auto suele resolver varias cosas a la vez. Lo importante tiene que
/// leerse igual venga solo o acompañado, y en cualquier orden.
const _decisiones = [
  ('AUTO', 'ADMITIR LA DEMANDA EN VÍA DE PROCESO ABREVIADO; TRASLADO POR DIEZ DÍAS', Hecho.demandaAdmitida),
  ('AUTO', 'DECLARAR INADMISIBLE LA DEMANDA, SUBSANE EN TRES DÍAS', Hecho.demandaInadmisible),
  ('AUTO', 'DECLARAR IMPROCEDENTE LA DEMANDA', Hecho.demandaRechazada),
  ('AUTO', 'DECLARAR REBELDE AL DEMANDADO', Hecho.rebeldia),
  ('AUTO', 'DECLARAR SANEADO EL PROCESO', Hecho.saneado),
  ('AUTO', 'DECLARAR FUNDADA LA EXCEPCIÓN DE PRESCRIPCIÓN EXTINTIVA', Hecho.excepcionFundada),
  ('AUTO', 'DECLARAR INFUNDADA LA EXCEPCIÓN DE CADUCIDAD', Hecho.excepcionInfundada),
  ('AUTO', 'MANDATO EJECUTIVO: CUMPLA EL EJECUTADO CON PAGAR EN CINCO DÍAS', Hecho.mandatoEjecutivo),
  ('AUTO', 'CONCEDER LA MEDIDA CAUTELAR DE EMBARGO EN FORMA DE RETENCIÓN', Hecho.cautelarConcedida),
  ('AUTO', 'CONCEDER APELACIÓN CON EFECTO SUSPENSIVO', Hecho.apelacionConcedida),
  ('AUTO', 'DECLARAR IMPROCEDENTE EL RECURSO DE APELACIÓN', Hecho.recursoDenegado),
  ('AUTO', 'DECLARAR EL ABANDONO DEL PROCESO', Hecho.abandono),
  ('AUTO', 'DECLARAR CONSENTIDA LA SENTENCIA', Hecho.consentida),
  ('AUTO', 'REQUERIR AL DEMANDADO PAGUE S/ 45,000.00 EN CINCO DÍAS', Hecho.requerimientoPago),
  ('AUTO', 'APROBAR LA LIQUIDACIÓN DE INTERESES', Hecho.liquidacionAprobada),
  ('AUTO', 'DICTAR MEDIDAS DE PROTECCIÓN EN FAVOR DE LA AGRAVIADA', Hecho.medidasProteccion),
  ('AUTO', 'DECLARAR FUNDADO EL REQUERIMIENTO DE PRISIÓN PREVENTIVA POR NUEVE MESES', Hecho.prisionPreventiva),
  ('AUTO', 'DECLARAR REO CONTUMAZ AL ACUSADO', Hecho.contumacia),
  ('AUTO', 'DECLARAR LA NULIDAD DE TODO LO ACTUADO', Hecho.nulidad),
  ('DECRETO', 'DE LA NULIDAD FORMULADA: TRASLADO A LA PARTE DEMANDADA POR TRES DÍAS', Hecho.traslado),
  ('DECRETO', 'DE LA NULIDAD FORMULADA: TRASLADO A LA PARTE DEMANDANTE POR TRES DÍAS', Hecho.traslado),
  ('DECRETO', 'DE LA LIQUIDACIÓN DE INTERESES: TRASLADO A LAS PARTES POR TRES DÍAS', Hecho.liquidacion),
  ('SENTENCIA', 'DECLARAR FUNDADA LA DEMANDA', Hecho.sentencia),
  ('SENTENCIA', 'DECLARAR INFUNDADA LA DEMANDA', Hecho.sentencia),
  ('SENTENCIA DE VISTA', 'CONFIRMARON LA SENTENCIA APELADA', Hecho.sentenciaVista),
];

const _acompanantes = [
  'AGRÉGUESE A LOS AUTOS',
  'NOTIFÍQUESE',
  'AL ESCRITO QUE ANTECEDE: TÉNGASE PRESENTE',
  'AL PRIMER OTROSÍ: NO HA LUGAR',
  'AL SEGUNDO OTROSÍ: IMPROCEDENTE LO SOLICITADO',
  'TÉNGASE POR VARIADO EL DOMICILIO PROCESAL Y POR SEÑALADA LA CASILLA ELECTRÓNICA',
  'AVOCÁNDOSE AL CONOCIMIENTO DEL PROCESO EL JUEZ QUE SUSCRIBE',
  'REQUIÉRASE A LA PARTE DEMANDANTE PARA QUE ADJUNTE EL ARANCEL EN DOS DÍAS',
  'CUMPLA LA PARTE DEMANDADA CON PRECISAR SU DOMICILIO EN DOS DÍAS',
  'OFÍCIESE A LOS REGISTROS PÚBLICOS',
  'IMPONER MULTA DE UNA URP AL DEMANDADO',
  'EXPÍDASE COPIAS CERTIFICADAS',
  'CÍTESE A AUDIENCIA PARA EL 12/01/2027 A LAS 09:00',
];

const _penales = {Hecho.prisionPreventiva, Hecho.contumacia};

void main() {
  setUpAll(() async {
    Intl.defaultLocale = 'es';
    await initializeDateFormatting('es');
  });

  Actuacion acto(String acto, String sumilla) => Actuacion(
    id: 'a',
    expedienteId: 'e',
    fecha: DateTime(2026, 11, 10, 12),
    texto: 'CEJ · $acto · Res. CINCO — $sumilla',
    origen: 'cej',
  );
  Set<Hecho> leer(String a, String sumilla) => leerActo(acto(a, sumilla)).hechos;

  /// Lo que hay que hacer, para cada lado: regla, quién y hasta cuándo.
  Set<String> deberes(String a, String sumilla, Hecho h) {
    final e = Expediente(
      id: 'e',
      referencia: 'E',
      titulo: 'Proceso',
      materia: _penales.contains(h)
          ? 'Penal'
          : h == Hecho.medidasProteccion
          ? 'Familia'
          : 'Civil',
      procedimiento: _penales.contains(h)
          ? null
          : h == Hecho.medidasProteccion
          ? 'Violencia familiar'
          : h == Hecho.mandatoEjecutivo
          ? 'Proceso único de ejecución'
          : 'Proceso abreviado',
      clienteId: 'c',
      apertura: DateTime(2026),
      posicion: Posicion.actora,
    );
    final r = analizar(e, [acto(a, sumilla)], calendario: const CalendarioProcesal(), hoy: DateTime(2026, 11, 11));
    return {for (final d in r.deberes) '${d.regla} ${d.para?.name} ${d.vence?.toIso8601String().substring(0, 10)}'};
  }

  for (final (clase, decision, hecho) in _decisiones) {
    test(decision, () {
      expect(leer(clase, decision), contains(hecho));
      final fallan = [
        for (final x in _acompanantes)
          for (final s in ['$decision; $x', '$x; $decision', '$decision. $x.', '1) $decision. 2) $x'])
            if (!leer(clase, s).contains(hecho)) '$s → ${leer(clase, s).map((h) => h.name).join('+')}',
      ];
      expect(fallan, isEmpty, reason: fallan.join('\n'));
    });

    test('$decision: mismo plazo para la misma parte', () {
      final solo = deberes(clase, decision, hecho);
      final fallan = [
        for (final x in _acompanantes)
          for (final s in ['$decision; $x', '$x; $decision', '$decision. $x.', '1) $decision. 2) $x'])
            // Con la audiencia ya citada no se proponen puntos controvertidos.
            if (!(hecho == Hecho.saneado && x.startsWith('CÍTESE')))
              if (solo.difference(deberes(clase, s, hecho)) case final faltan when faltan.isNotEmpty)
                '$s → falta $faltan; hay ${deberes(clase, s, hecho)}',
      ];
      expect(fallan, isEmpty, reason: fallan.join('\n'));
    });
  }
}
