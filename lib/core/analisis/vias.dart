/// Qué proceso es. De la vía dependen casi todos los plazos.
library;

import '../../data/modelos.dart';
import '../cej.dart';
import 'actos.dart';
import 'lenguaje.dart';

enum Via {
  conocimiento('Proceso de conocimiento'),
  abreviado('Proceso abreviado'),
  sumarisimo('Proceso sumarísimo'),
  civil('Proceso civil'),
  ejecucion('Proceso único de ejecución'),
  noContencioso('Proceso no contencioso'),
  laboralOrdinario('Proceso ordinario laboral'),
  laboralAbreviado('Proceso abreviado laboral'),
  laboralEjecucion('Ejecución laboral'),
  alimentos('Proceso de alimentos'),
  familiaUnico('Proceso único de familia'),
  filiacion('Filiación judicial'),
  violencia('Violencia familiar'),
  penal('Proceso penal común'),
  penalInmediato('Proceso penal inmediato'),
  contencioso('Proceso contencioso administrativo'),
  contenciosoUrgente('Contencioso administrativo urgente'),
  amparo('Proceso de amparo, hábeas data o cumplimiento'),
  habeasCorpus('Hábeas corpus'),
  administrativo('Procedimiento administrativo'),
  tributario('Procedimiento tributario'),
  conciliacion('Conciliación extrajudicial'),
  notarial('Trámite notarial'),
  otra('Proceso');

  const Via(this.etiqueta);
  final String etiqueta;

  /// Vías del Código Procesal Civil con etapas escritas.
  bool get civilComun => const {conocimiento, abreviado, sumarisimo, civil}.contains(this);
  bool get laboral => const {laboralOrdinario, laboralAbreviado, laboralEjecucion}.contains(this);
  bool get familia => const {alimentos, familiaUnico, filiacion, violencia}.contains(this);
  bool get esPenal => this == penal || this == penalInmediato;
  bool get constitucional => this == amparo || this == habeasCorpus;
  bool get esContencioso => this == contencioso || this == contenciosoUrgente;

  /// Ante la administración, no ante un juez.
  bool get administrativa => this == administrativo || this == tributario;
  bool get judicial => !const {administrativo, tributario, conciliacion, notarial}.contains(this);
}

/// La vía y qué tan segura es.
class ViaLeida {
  const ViaLeida(this.via, {this.segura = true, this.motivo});

  final Via via;

  /// Si es falso, se dedujo de la materia o del juzgado.
  final bool segura;
  final String? motivo;
}

ViaLeida detectarVia(Expediente e, List<ActoLeido> actos) {
  final proceso = normalizar(e.procedimiento ?? '');
  final materia = normalizar(e.materia);
  final titulo = normalizar(e.titulo);
  final organo = normalizar(e.organo ?? '');
  final numero = NumeroCej.leer(e.autos);
  final esp = numero?.especialidad;
  // Lo que dice el auto admisorio: «en la vía del proceso abreviado».
  final dicho = [
    for (final a in actos)
      if (a.delOrgano) ...RegExp(r'(VIA|PROCESO|TRAMITE)[^.;]{0,60}').allMatches(a.normal).map((m) => m[0]!),
  ].join(' | ');
  bool hay(String texto, String patron) => RegExp(patron).hasMatch(texto);
  final asunto = '$proceso | $titulo';

  ViaLeida cierta(Via v) => ViaLeida(v);
  ViaLeida supuesta(Via v, String motivo) => ViaLeida(v, segura: false, motivo: motivo);

  // Constitucional.
  if (hay(asunto, 'HABEAS CORPUS')) return cierta(Via.habeasCorpus);
  if (hay(asunto, r'\bAMPARO\b|HABEAS DATA|ACCION DE CUMPLIMIENTO|PROCESO DE CUMPLIMIENTO')) return cierta(Via.amparo);
  if (materia == 'CONSTITUCIONAL') {
    return actos.any((a) => a.normal.contains('HABEAS CORPUS')) ? cierta(Via.habeasCorpus) : cierta(Via.amparo);
  }

  // Fuera del juzgado.
  if (materia == 'NOTARIAL' || hay(organo, r'^NOTARIA')) return cierta(Via.notarial);
  if (materia == 'CONCILIACION' || hay(proceso, 'CONCILIACION EXTRAJUDICIAL')) return cierta(Via.conciliacion);
  if (materia == 'ADMINISTRATIVO' || materia.startsWith('TRIBUTARI')) {
    return materia != 'ADMINISTRATIVO' ||
            hay('$asunto | $organo', r'TRIBUTARI|SUNAT|TRIBUNAL FISCAL|\bSAT\b|ARBITRIO|IMPUESTO|PREDIAL') ||
            actos.any(
              (a) => hay(
                a.normal,
                r'TRIBUTARI|SUNAT|TRIBUNAL FISCAL|RESOLUCION DE DETERMINACION|IMPUESTO PREDIAL|ARBITRIOS',
              ),
            )
        ? cierta(Via.tributario)
        : cierta(Via.administrativo);
  }

  // Penal.
  if (materia == 'PENAL' ||
      (esp == 'PE' && materia != 'FAMILIA') ||
      hay(organo, 'FISCALIA (PROVINCIAL )?(PENAL|CORPORATIVA)')) {
    return hay('$asunto | $dicho', 'INMEDIATO') || actos.any((a) => a.tiene(Hecho.procesoInmediato))
        ? cierta(Via.penalInmediato)
        : cierta(Via.penal);
  }

  // Contencioso, antes que laboral: hay contencioso administrativo laboral.
  if (materia.contains('CONTENCIOSO') || esp == 'CA' || esp == 'CT' || hay(proceso, 'CONTENCIOSO')) {
    return hay('$asunto | $dicho', r'\bURGENTE\b') ? cierta(Via.contenciosoUrgente) : cierta(Via.contencioso);
  }

  if (materia == 'LABORAL' || esp == 'LA' || hay(proceso, 'LABORAL')) {
    if (hay(proceso, 'EJECUCI|EJECUTIV')) return cierta(Via.laboralEjecucion);
    if (hay(proceso, 'ABREVIADO') || hay(dicho, 'ABREVIADO')) return cierta(Via.laboralAbreviado);
    if (hay(proceso, 'ORDINARIO') || hay(dicho, 'ORDINARIO')) return cierta(Via.laboralOrdinario);
    if (numero?.organo == 'JP') {
      return supuesta(Via.laboralAbreviado, 'los juzgados de paz letrados siguen el abreviado');
    }
    final audiencias = {for (final a in actos) ...a.citaciones.map((c) => c.clase)};
    if (audiencias.contains(ClaseAudiencia.conciliacion) || audiencias.contains(ClaseAudiencia.juzgamiento)) {
      return supuesta(Via.laboralOrdinario, 'las audiencias son las del ordinario');
    }
    if (audiencias.contains(ClaseAudiencia.unica)) return supuesta(Via.laboralAbreviado, 'se citó a audiencia única');
    return supuesta(Via.laboralOrdinario, 'es el proceso laboral más común');
  }

  // La vía civil, escrita en el expediente o en el auto admisorio.
  Via? civil(String t) {
    if (hay(t, r'SUMARISIM')) return Via.sumarisimo;
    if (hay(t, r'\bABREVIAD')) return Via.abreviado;
    if (hay(t, r'\bCONOCIMIENTO\b')) return Via.conocimiento;
    if (hay(t, r'UNICO DE EJECUCI|EJECUTIV|EJECUCION DE (GARANTIA|ACTA|LAUDO|RESOLUCI)')) return Via.ejecucion;
    if (hay(t, r'NO CONTENCIOSO')) return Via.noContencioso;
    return null;
  }

  if (materia == 'FAMILIA' || const {'FC', 'FT', 'FP', 'FA'}.contains(esp)) {
    if (hay(asunto, r'VIOLENCIA|MEDIDAS? DE PROTECCION|30364') || esp == 'FT' && !hay(asunto, 'TENENCIA|ALIMENT')) {
      return cierta(Via.violencia);
    }
    if (hay(asunto, r'FILIACION|DECLARACION JUDICIAL DE PATERNIDAD')) return cierta(Via.filiacion);
    if (hay(asunto, 'ALIMENT') && !hay(proceso, 'CONOCIMIENTO|ABREVIADO')) return cierta(Via.alimentos);
    if (civil(proceso) ?? civil(dicho.replaceAll(RegExp(r'CONOCIMIENTO DE(L| LA)? '), ' ')) case final v?) {
      return cierta(v);
    }
    if (hay(proceso, r'\bUNICO\b') || hay(asunto, r'TENENCIA|VISITAS|PATRIA POTESTAD|CUSTODIA')) {
      return cierta(Via.familiaUnico);
    }
    if (hay(asunto, r'CONVENCIONAL|MUTUO (ACUERDO|DISENSO)')) {
      return supuesta(Via.sumarisimo, 'es una separación convencional');
    }
    if (hay(
      asunto,
      r'DIVORCIO|SEPARACION DE CUERPOS|NULIDAD DE MATRIMONIO|IMPUGNACION DE (PATERNIDAD|RECONOCIMIENTO)|UNION DE HECHO',
    )) {
      return supuesta(Via.conocimiento, 'es la vía de esa pretensión');
    }
    if (actos.any((a) => a.tiene(Hecho.medidasProteccion))) return cierta(Via.violencia);
    return supuesta(Via.familiaUnico, 'es la vía habitual en familia');
  }

  if (civil(proceso) case final v?) return cierta(v);
  // «Avoca al conocimiento del proceso» no es la vía de conocimiento.
  final via = RegExp(
    r'(VIA|PROCESO|TRAMITE)( PROCEDIMENTAL)?( DEL?| EN)?( PROCESO)?( DEL?)? (SUMARISIMO|ABREVIADO|CONOCIMIENTO|UNICO DE EJECUCION|EJECUTIVO)',
  ).firstMatch(dicho);
  if (via != null) return cierta(civil(via[6]!)!);
  if (actos.any((a) => a.tiene(Hecho.mandatoEjecutivo) || a.tiene(Hecho.autoFinal))) return cierta(Via.ejecucion);

  if (hay(titulo, r'SUCESION INTESTADA|RECTIFICACION DE PARTIDA|INVENTARIO|COMPROBACION DE TESTAMENTO|ADOPCION')) {
    return supuesta(Via.noContencioso, 'por la materia');
  }
  if (hay(titulo, r'DESALOJO|INTERDICTO|INTERDICCION')) return supuesta(Via.sumarisimo, 'es la vía de esa pretensión');
  if (hay(titulo, r'EJECUCION DE GARANTIA|EJECUCION DE ACTA|PAGARE|LETRA DE CAMBIO')) {
    return supuesta(Via.ejecucion, 'por el título que se cobra');
  }
  if (hay(titulo, r'PRESCRIPCION ADQUISITIVA|TITULO SUPLETORIO|RETRACTO|TERCERIA|RECTIFICACION DE AREA|DESLINDE')) {
    return supuesta(Via.abreviado, 'es la vía de esa pretensión');
  }
  if (materia == 'CIVIL' || materia == 'COMERCIAL' || esp == 'CI' || esp == 'CO') {
    return supuesta(Via.civil, 'falta indicar la vía');
  }
  return supuesta(Via.otra, 'falta indicar el proceso');
}
