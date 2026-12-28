import 'package:bufete/core/analisis/actos.dart';
import 'package:bufete/core/analisis/analisis.dart';
import 'package:bufete/core/analisis/explicaciones.dart';
import 'package:bufete/core/analisis/lenguaje.dart';
import 'package:bufete/core/analisis/temas.dart';
import 'package:bufete/core/dias_habiles.dart';
import 'package:bufete/data/modelos.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

Actuacion _acto(String acto, String sumilla, {ArchivoEnCej? documento, String? extracto}) => Actuacion(
  id: 'a',
  expedienteId: 'e',
  fecha: DateTime(2026, 12, 10, 12),
  texto: 'CEJ · $acto · Res. CINCO${sumilla.isEmpty ? '' : ' — $sumilla'}',
  origen: 'cej',
  documento: documento,
  extracto: extracto,
);

Iterable<String> _deberes(String acto, String sumilla, {String materia = 'Civil', String? proceso = 'Abreviado'}) {
  final a = analizar(
    Expediente(
      id: 'e',
      referencia: 'E-1',
      titulo: 'Proceso',
      materia: materia,
      procedimiento: proceso,
      clienteId: 'c',
      apertura: DateTime(2026),
    ),
    [_acto(acto, sumilla)],
    calendario: const CalendarioProcesal(),
    hoy: DateTime(2026, 12, 11, 9),
  );
  return {
    for (final d in [...a.pendientes, ...a.contraparte]) d.regla,
  };
}

void main() {
  setUpAll(() async {
    Intl.defaultLocale = 'es';
    await initializeDateFormatting('es');
  });

  test('los temas están bien escritos', () {
    final titulos = <String>{};
    for (final t in todosLosTemas) {
      expect(() => RegExp(t.patron), returnsNormally, reason: t.titulo);
      // Se busca en un texto sin tildes ni minúsculas.
      expect(t.patron, isNot(matches('[áéíóúÁÉÍÓÚ]')), reason: t.titulo);
      expect(RegExp(t.patron).hasMatch(''), isFalse, reason: t.titulo);
      if (t.explicacion.isNotEmpty) expect(t.explicacion, endsWith('.'), reason: t.titulo);
      titulos.add(t.titulo);
    }
    expect(titulos.length, greaterThan(140));
  });

  test('cada materia tiene su nombre', () {
    const casos = {
      // Familia.
      ('AUTO', 'PRORROGAR LA PENSIÓN DE ALIMENTOS'): 'Cambio en la pensión de alimentos',
      ('AUTO', 'SE DECLARA DEUDOR ALIMENTARIO MOROSO Y ORDENA SU INSCRIPCIÓN'): 'Registro de deudores alimentarios',
      ('DECRETO', 'PRACTÍQUESE VISITA SOCIAL EN EL DOMICILIO DE LAS PARTES'): 'Evaluación social o psicológica',
      ('AUTO', 'DECLARAR A LA MENOR EN ESTADO DE DESPROTECCIÓN FAMILIAR'): 'Protección de un menor',
      ('AUTO', 'AUTORIZAR EL VIAJE DEL MENOR AL EXTRANJERO'): 'Pedido concedido: viaje de un menor',
      // Sucesiones y no contencioso.
      ('AUTO', 'DECLARAR HEREDEROS A SUS HIJOS'): 'Sucesión y herederos',
      ('AUTO', 'DECLARAR LA MUERTE PRESUNTA'): 'Ausencia o muerte presunta',
      // Penal.
      ('AUTO', 'LEVANTAR LAS ÓRDENES DE CAPTURA'): 'Levantamiento de la captura',
      ('AUTO', 'FUNDADA LA TUTELA DE DERECHOS'): 'Pedido concedido: tutela de derechos',
      ('AUTO', 'ABRIR INSTRUCCIÓN CONTRA EL PROCESADO'): 'Abre instrucción',
      ('AUTO', 'PRORROGAR EL PERIODO DE SUSPENSIÓN DE LA PENA'): 'Control de las reglas de conducta',
      ('AUTO', 'IMPROCEDENTE LA REVISIÓN DE LA PRISIÓN PREVENTIVA'): 'Deniega el cese de la prisión preventiva',
      // Laboral y contra el Estado.
      ('AUTO', 'TENER POR REPUESTO AL TRABAJADOR'): 'Reposición en el trabajo',
      ('DECRETO', 'TÉNGASE POR REMITIDO EL EXPEDIENTE ADMINISTRATIVO'): 'Expediente administrativo',
      // Constitucional y recursos.
      ('AUTO', 'DECLARAR LA REPRESIÓN DE ACTOS HOMOGÉNEOS'): 'Represión de actos homogéneos',
      ('SENTENCIA TC', 'FUNDADA LA DEMANDA DE AMPARO'): 'Tribunal Constitucional',
      ('DECRETO', 'INTEGRARON SALA LOS SEÑORES JUECES SUPERIORES'): 'Conformación de la sala',
      ('AUTO', 'NO HABER NULIDAD EN LA SENTENCIA RECURRIDA'): 'Recurso de nulidad resuelto',
      // Ejecución.
      ('AUTO', 'DESIGNAR MARTILLERO PÚBLICO'): 'Perito o auxiliar judicial',
      ('AUTO', 'ORDENAR EL LANZAMIENTO DE LOS OCUPANTES'): 'Lanzamiento o entrega del bien',
      // Trámite de todos los días.
      ('DECRETO', 'CARECE DE OBJETO PRONUNCIARSE'): 'No atiende el pedido',
      ('DECRETO', 'GÍRESE EXHORTO AL JUZGADO DE PAZ LETRADO'): 'Exhorto',
      ('NOTA', 'EL EXPEDIENTE SE ENCUENTRA EN CASILLERO'): 'Movimiento interno',
      ('ESCRITO', 'SOLICITA LEVANTAMIENTO DE EMBARGO'): 'Pide cambiar o levantar la medida cautelar',
      ('ESCRITO', 'PERITO ACEPTA CARGO'): 'El perito acepta el cargo',
      // Lo que se nombra sin decir qué se decidió.
      ('AUTO', 'RESUELVE NULIDAD'): 'Sobre una nulidad',
      ('AUTO', 'AUTO QUE CALIFICA LA DEMANDA'): 'Calificación de la demanda',
      ('AUTO', 'VISTOS Y CONSIDERANDO'): 'Auto',
    };
    for (final MapEntry(key: (acto, sumilla), value: titulo) in casos.entries) {
      expect(titularDe(leerActo(_acto(acto, sumilla))), titulo, reason: '$acto | $sumilla');
    }
  });

  test('lo que solo informa, o ya no admite recurso, no abre plazos', () {
    for (final (acto, sumilla) in const [
      ('DICTAMEN FISCAL', 'OPINA QUE SE DECLARE FUNDADA LA DEMANDA'),
      ('OFICIO', 'REMITE COPIA DE LA SENTENCIA QUE DECLARA FUNDADA LA DEMANDA'),
      ('RAZÓN', 'DOY CUENTA QUE EL DEMANDADO NO HA CUMPLIDO CON EL MANDATO'),
      ('DECRETO', 'CÚMPLASE CON LO EJECUTORIADO'),
      ('DECRETO', 'CUMPLA LA SECRETARÍA CON NOTIFICAR A LAS PARTES'),
      ('DECRETO', 'REQUIÉRASE A LA SALA LA DEVOLUCIÓN DEL PRINCIPAL'),
      ('AUTO', 'SE PRORROGA EL PLAZO PARA LA PRESENTACIÓN DEL INFORME PERICIAL'),
      ('AUTO', 'NULO EL AUTO CONCESORIO'),
      ('AUTO DE VISTA', 'NULO EL CONCESORIO E INADMISIBLE EL RECURSO DE APELACIÓN'),
      ('AUTO DE VISTA', 'DECLARARON NULA LA RESOLUCIÓN QUE CONCEDE LA APELACIÓN'),
      ('AUTO', 'NO HABER NULIDAD EN LA SENTENCIA RECURRIDA'),
      ('SENTENCIA TC', 'FUNDADA LA DEMANDA DE AMPARO'),
      ('AUTO', 'ELÉVESE EL SOBRESEIMIENTO AL FISCAL SUPERIOR'),
    ]) {
      expect(_deberes(acto, sumilla), isEmpty, reason: '$acto | $sumilla');
      expect(_deberes(acto, sumilla, materia: 'Penal', proceso: null), isEmpty, reason: 'penal: $acto | $sumilla');
    }
    expect(_deberes('DISPOSICIÓN', 'AMPLIAR EL PLAZO DE LAS DILIGENCIAS PRELIMINARES POR SESENTA DÍAS'), isEmpty);
  });

  test('una errata no impide leer, y no convierte una palabra en otra', () {
    for (final (mal, bien) in const [
      ('ADMITIR A TRMITE LA DEMNADA', 'ADMITIR A TRAMITE LA DEMANDA'),
      ('CORRE TRASALDO', 'CORRE TRASLADO'),
      ('SEÑALA AUDEINCIA', 'SENALA AUDIENCIA'),
      ('SENTECNIA', 'SENTENCIA'),
      ('INADMISSIBLE', 'INADMISIBLE'),
    ]) {
      expect(normalizar(mal), bien);
    }
    for (final bien in const [
      'TASACION', 'CASACION', 'TRASLADA', 'DEMANDAS', 'DEMANDANDO', 'NOTIFICANDO', 'EJECUTADO', 'CONTESTADO', //
      'PRESENTES', 'MANDATARIO', 'INVESTIGADO', 'ACUSADO', 'PROTECTORA', 'ALIMENTARIO', 'ALIMENTISTA',
    ]) {
      expect(normalizar(bien), bien);
    }
  });

  test('dónde leer lo que la sumilla no dice', () {
    String texto({ArchivoEnCej? documento, String? extracto}) =>
        explicar(leerActo(_acto('AUTO', 'SE RESUELVE', documento: documento, extracto: extracto)), Via.abreviado, null);
    expect(
      texto(),
      'La sumilla no dice qué se decide. Un auto suele poder apelarse en pocos días. Abre el documento y léelo.',
    );
    expect(texto(documento: ArchivoEnCej.traido), endsWith('Abre su archivo y léelo.'));
    expect(texto(documento: ArchivoEnCej.pendiente), contains('pulsa «Actualizar»'));
    expect(texto(documento: ArchivoEnCej.ninguno), contains('casilla electrónica'));
    expect(texto(documento: ArchivoEnCej.traido, extracto: ''), contains('no se pudo leer solo'));
  });
}
