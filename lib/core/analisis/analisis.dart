/// Lectura del expediente completo: en qué etapa está, qué significa cada
/// actuado y qué toca hacer.
///
/// No adivina: aplica reglas sobre lo que dicen las sumillas y los plazos de
/// ley de [plazosLegales]. Lo que no se puede saber por la sumilla (a quién se
/// dirige un mandato, cuándo se notificó, quién firma un escrito) lo dice.
library;

import '../../data/modelos.dart';
import '../cej.dart';
import '../dias_habiles.dart';
import '../formato.dart' as fmt;
import '../plazos_legales.dart';
import 'actos.dart';
import 'deberes.dart';
import 'explicaciones.dart';
import 'lenguaje.dart';
import 'vias.dart';

export 'actos.dart' show ActoLeido, Citacion, ClaseAudiencia, Destino, Hecho, OrigenActo;
export 'deberes.dart';
export 'vias.dart' show Via, ViaLeida;

Analisis analizar(
  Expediente expediente,
  List<Actuacion> actuaciones, {
  required CalendarioProcesal calendario,
  required DateTime hoy,
}) => _Motor(expediente, actuaciones, calendario, hoy).analizar();

/// Lecturas ya hechas: la misma sumilla se vuelve a pedir cada vez que cambia
/// algo en el expediente.
final _leidos = <Record, ActoLeido>{};

ActoLeido _leer(Actuacion a) {
  if (_leidos.length > 3000) _leidos.clear();
  final clave = (a.id, a.fecha, a.texto, a.origen, a.notificado, a.casilla, a.documento, a.extracto);
  return _leidos.putIfAbsent(clave, () => leerActo(a));
}

/// Cierran cualquier deber anterior: el proceso acabó o volvió atrás.
const _fin = {
  Hecho.archivo, Hecho.abandono, Hecho.conciliado, Hecho.desistimiento, Hecho.sobreseido, Hecho.demandaRechazada,
  Hecho.terminacionAnticipada, Hecho.nulidad, Hecho.noFormaliza, //
};

/// Cierran lo que quedaba por hacer en primera instancia antes de sentencia.
const _primeraInstancia = {..._fin, Hecho.sentencia, Hecho.sentenciaVista, Hecho.autoFinal};

const _postulatoria = {
  Hecho.saneado,
  Hecho.proponerPuntos,
  Hecho.puntosFijados,
  Hecho.juzgamientoAnticipado,
  Hecho.enDespacho,
  Hecho.pruebasAdmitidas, //
};

const _contestado = {
  Hecho.contestacionAdmitida,
  Hecho.contestacionInadmisible,
  Hecho.contestacionRechazada,
  Hecho.rebeldia,
  Hecho.excepcionesDeducidas,
  Hecho.reconvencionAdmitida, Hecho.audienciaRealizada, //
  ..._postulatoria,
};

class _Motor {
  _Motor(this.e, this.actuaciones, this.calendario, DateTime hoy) : hoy = fmt.soloDia(hoy), ahora = hoy;

  final Expediente e;
  final List<Actuacion> actuaciones;
  final CalendarioProcesal calendario;
  final DateTime hoy;
  final DateTime ahora;

  late final List<ActoLeido> actos;
  late final ViaLeida viaLeida;
  Via get via => viaLeida.via;
  Posicion? posicion;
  String? deducida;
  final deberes = <Deber>[];
  final _cierres = <String, (Set<ClaseEscrito>, Set<Hecho>)>{};

  /// Actuado que cambia una audiencia → clave de la que deja sin efecto.
  final _sustituye = <String, String>{};

  /// Notas a mano que repiten un actuado del CEJ: su fecha pasó a este.
  final _repetidas = <String>{};
  Etapa etapa = Etapa.inicio;

  /// Lado al que favorece la última sentencia.
  Destino? favorecido;
  final avisos = <String>[];

  /// Los procesos que empiezan en un juzgado de paz letrado acaban en el
  /// especializado: no llegan a casación.
  late final bool _pazLetrado =
      RegExp(r'-JP-', caseSensitive: false).hasMatch(e.autos ?? '') ||
      normalizar(e.organo ?? '').contains('PAZ LETRADO');

  Analisis analizar() {
    actos = _ordenar([for (final a in actuaciones) _leer(a)]);
    viaLeida = detectarVia(e, actos);
    _fundirNotas();
    _posicion();
    for (final (i, a) in actos.indexed) {
      if (a.delOrgano && !_repetidas.contains(a.id)) _reglas(i, a);
      _avanzar(a);
    }
    _cerrar();
    _seguimientos();
    if (archivadoEnCej(e.cejEstado)) {
      etapa = Etapa.concluido;
      avisos.add('El CEJ da este expediente por terminado: ${e.cejEstado}.');
    }
    _inactividad();
    _ordenarDeberes();
    final ultimaDelOrgano = actos.lastIndexWhere((a) => a.delOrgano && !_repetidas.contains(a.id));
    final lecturas = [
      for (final (i, a) in actos.indexed.toList().reversed)
        LecturaActo(
          acto: a,
          titular: titularDe(a),
          repetida: _repetidas.contains(a.id),
          explicacion: _repetidas.contains(a.id)
              ? 'Anota la notificación de un actuado que ya está en el historial.'
              : explicar(a, via, posicion, proveido: i < ultimaDelOrgano),
          deberes: [
            for (final d in deberes)
              if (identical(d.acto, a) || d.acto.id == a.id) d,
          ],
        ),
    ];
    return Analisis(
      via: viaLeida,
      etapa: etapa,
      lecturas: lecturas,
      deberes: deberes,
      espera: queEsperar(etapa, via, actos),
      posicion: posicion,
      posicionDeducida: deducida,
      avisos: avisos,
    );
  }

  // --- Preparación ---

  /// Del más antiguo al más reciente. En el mismo día, primero los escritos
  /// (la resolución suele proveerlos) y luego por número de resolución.
  List<ActoLeido> _ordenar(List<ActoLeido> lista) {
    final con = [for (final (i, a) in lista.indexed) (i, a)];
    con.sort((x, y) {
      final (i, a) = x;
      final (j, b) = y;
      final dia = fmt.soloDia(a.fecha).compareTo(fmt.soloDia(b.fecha));
      if (dia != 0) return dia;
      if (a.manual && b.manual) {
        final hora = a.fecha.compareTo(b.fecha);
        if (hora != 0) return hora;
        // «Notificada la demanda» y «contestamos», anotadas a la vez.
        final orden = (a.delOrgano ? 0 : 1).compareTo(b.delOrgano ? 0 : 1);
        return orden != 0 ? orden : i.compareTo(j);
      }
      final orden = (a.origen == OrigenActo.escrito && !a.manual ? 0 : 1).compareTo(
        b.origen == OrigenActo.escrito && !b.manual ? 0 : 1,
      );
      if (orden != 0) return orden;
      final na = leerNumero(a.resolucion), nb = leerNumero(b.resolucion);
      if (na != null && nb != null && na != nb) return na.compareTo(nb);
      return i.compareTo(j);
    });
    return [for (final (_, a) in con) a];
  }

  /// «Notificada la sentencia», anotada a mano, y la sentencia que trajo el
  /// CEJ son lo mismo: el actuado del CEJ se queda con la fecha.
  void _fundirNotas() {
    for (final (i, n) in actos.indexed) {
      if (!n.manual || !n.delOrgano || (n.hechos.isEmpty && n.resolucion == null)) continue;
      for (var j = actos.length - 1; j >= 0; j--) {
        final c = actos[j];
        if (c.manual || !c.delOrgano) continue;
        final dias = fmt.soloDia(n.fecha).difference(fmt.soloDia(c.fecha)).inDays;
        if (dias < 0 || dias > 60) continue;
        final numero = leerNumero(n.resolucion);
        final mismo = numero != null && leerNumero(c.resolucion) != null
            ? numero == leerNumero(c.resolucion)
            : c.hechos.intersection(n.hechos).difference(const {
                Hecho.presente,
                Hecho.decision,
                Hecho.traslado,
                Hecho.requerimiento,
              }).isNotEmpty;
        if (!mismo) continue;
        _repetidas.add(n.id);
        if (c.notificado == null && n.notificado != null && !n.notificado!.isBefore(fmt.soloDia(c.fecha))) {
          actos[j] = c.conNotificacion(n.notificado!, casilla: n.casilla);
        }
        break;
      }
      assert(identical(actos[i], n));
    }
  }

  void _posicion() {
    posicion = e.posicion;
    if (posicion != null) return;
    if (via.administrativa || via == Via.notarial) {
      posicion = Posicion.actora;
      return;
    }
    final lados = <Posicion, ActoLeido>{};
    for (final a in actos) {
      if (a.propio) {
        final lado = a.autor ?? autorPorClase(a.escritos);
        if (lado == Destino.actora || a.escritos.contains(ClaseEscrito.absolucion) && a.normal.contains('EXCEPCI')) {
          lados.putIfAbsent(Posicion.actora, () => a);
        } else if (lado == Destino.demandada) {
          lados.putIfAbsent(Posicion.demandada, () => a);
        }
      } else if (a.manual &&
          a.tiene(Hecho.demandaAdmitida) &&
          RegExp(r'NOTIFICAD\w+[^.;]{0,25}DEMANDA').hasMatch(a.normal)) {
        lados.putIfAbsent(Posicion.demandada, () => a);
      }
    }
    if (lados.length == 1) {
      posicion = lados.keys.single;
      final a = lados.values.single;
      deducida = '«${a.texto.length > 70 ? '${a.texto.substring(0, 70).trimRight()}…' : a.texto}»';
    }
  }

  // --- Reglas ---

  Destino? _contrario(Destino? d) => switch (d) {
    Destino.actora => Destino.demandada,
    Destino.demandada => Destino.actora,
    _ => null,
  };

  Destino? get _nuestro => switch (posicion) {
    Posicion.actora => Destino.actora,
    Posicion.demandada => Destino.demandada,
    null => null,
  };

  Destino? _autorDe(ActoLeido a) => a.autor == Destino.contraria
      ? _contrario(_nuestro)
      : a.autor ?? autorPorClase(a.escritos) ?? (a.propio ? _nuestro : null);

  /// Quién presentó el último escrito de esas clases antes del actuado [i].
  Destino? _ultimoAutor(int i, [Set<ClaseEscrito>? clases]) {
    for (var j = i - 1; j >= 0; j--) {
      final a = actos[j];
      if (a.origen != OrigenActo.escrito) continue;
      if (clases != null && !a.escritos.any(clases.contains)) continue;
      return _autorDe(a);
    }
    return null;
  }

  Destino? _destino(int i, ActoLeido a, {Destino? habitual, Set<ClaseEscrito>? pide, RegExp? mandato}) {
    final d = mandato == null ? a.destino : a.destinoDe(mandato);
    if (d == Destino.contraria) {
      return habitual ?? _contrario(_ultimoAutor(i, pide));
    }
    return d ?? habitual ?? (pide == null ? null : _contrario(_ultimoAutor(i, pide)));
  }

  /// El plazo que da el texto. Si trae varios, el que coincide con el de ley;
  /// si ninguno coincide, el más corto.
  ///
  /// Con [sobre] se descartan los plazos que la misma resolución da para otra
  /// cosa: «traslado; remita la entidad el expediente en quince días» no
  /// concede quince días para contestar.
  (Termino?, String?) _termino(ActoLeido a, PlazoLegal? ley, {RegExp? sobre}) {
    var t = [
      for (final t in a.terminos)
        if (t.unidad != UnidadPlazo.meses || ley?.computo == Computo.meses) t,
    ];
    if (sobre != null && t.isNotEmpty) {
      final trata = {for (final x in t) x: _trata(a.normal, x, sobre)};
      final propios = t.where((x) => trata[x] ?? false).toList();
      final sinDueno = t.where((x) => trata[x] == null).toList();
      if (propios.isNotEmpty) {
        t = propios;
      } else if (!identical(sobre, _suSubsanacion) && (sinDueno.isNotEmpty || ley != null)) {
        // Al subsanar, el arancel que falta es el propio defecto: su plazo vale.
        t = sinDueno;
      }
    }
    if (t.isEmpty) return (null, null);
    if (t.toSet().length == 1) return (t.first, null);
    if (ley != null) {
      final igual = t.where((t) => t.unidad == UnidadPlazo.dias && t.cantidad == ley.cantidad).firstOrNull;
      if (igual != null) return (igual, null);
    }
    final corto = ([...t]..sort((x, y) => x.dias.compareTo(y.dias))).first;
    return (
      corto,
      'La sumilla trae varios plazos (${t.toSet().join(', ')}): se toma el más corto. Compruébalo en la resolución.',
    );
  }

  static final _suTraslado = RegExp(
    r'CONTEST|TRASLADO|EMPLAZ|ABSOLV|ABSUEL|COMPARE|CONTRADI|FORMUL\w* OPOSICI|OPONG|OPONER',
  );
  static final _suPago = RegExp(r'\b(PAG(AR|UE|O|UEN)|ABON(AR|E|O)|DEPOSIT\w+|CANCEL(AR|E))\b');
  static final _suVista = RegExp(r'TRASLADO|CONOCIMIENTO|\bVISTA\b');
  static final _suSubsanacion = RegExp('SUBSAN|INADMISIB');
  static final _susPuntos = RegExp('PUNTOS|CONTROVERTID');
  static final _suMandato = RegExp(r'\bPAG(AR|UE|O|UEN)\b|CUMPL|CONTRADI|MANDATO|TRASLADO');
  static final _ajeno = RegExp(
    r'\bREMI(T|S)\w+|EXPEDIENTE ADMINISTRATIVO|\bINFORM(E|AR|EN)\b|OFICI(O|AR|ESE)\b|PUBLICACI|PUBLIQU|EDICTO|\bCOPIAS?\b|MULTIDISCIPLINARI|PERIT|PERICI|ARANCEL|'
    r'\bTASAS?\b|ASIGNACION|DEPOSIT|\bPAG(AR|UE|O|UEN)\b|SUBSAN|TACHA|OPOSICI|EXCEPCI|DEFENSAS? PREVIA|RECONVEN|AUDIENCIA|CURADOR|INSCRI|PARTIDA|EXHIB|ADJUNT|DOMICILIO|CASILLA|CONTRACAUTELA',
  );

  /// Si el plazo se da para lo que dice [sobre] (cierto), para otra cosa
  /// (falso) o no se sabe. Decide lo que tiene más cerca en su misma frase.
  static bool? _trata(String s, Termino t, RegExp sobre) {
    final desde = s.lastIndexOf(RegExp('[.;]'), t.posicion) + 1;
    final fin = s.indexOf(RegExp('[.;]'), t.posicion);
    final antes = s.substring(desde, t.posicion);
    final despues = s.substring(t.posicion, fin < 0 ? s.length : fin);
    final para = RegExp(r'^[^,]{0,45}?\b(PARA|A FIN DE)\b([^,]{0,40})').firstMatch(despues)?[2];
    for (final (trozo, elUltimo) in [(para ?? '', false), (antes, true), (despues, false)]) {
      int? donde(RegExp r) {
        final m = r.allMatches(trozo);
        return m.isEmpty ? null : (elUltimo ? m.last : m.first).start;
      }

      final (suyo, otro) = (donde(sobre), donde(_ajeno));
      if (suyo == null && otro == null) continue;
      if (suyo == null || otro == null) return otro == null;
      return elUltimo ? suyo >= otro : suyo <= otro;
    }
    return null;
  }

  /// Anota un deber. El plazo es el que escribe la resolución; a falta de él,
  /// el de ley. Con [manda] rige siempre el de ley: el plazo para apelar no lo
  /// fija el juez.
  void _abrir(
    ActoLeido a,
    String regla,
    Destino? para,
    String titulo, {
    String? ley,
    bool manda = false,
    bool opcional = false,
    TipoPlazo tipo = TipoPlazo.vencimiento,
    String? plantilla,
    String? base,
    List<String> notas = const [],
    Set<ClaseEscrito> escritos = const {},
    Set<Hecho> hechos = const {},
    DateTime? desde,
    bool tarea = false,
    RegExp? sobre,
  }) {
    final legal = plazoLegal(ley);
    final (escrito, ambiguo) = manda || tarea ? (null, null) : _termino(a, legal, sobre: sobre);
    final comoLaLey =
        escrito != null && legal != null && escrito.unidad == UnidadPlazo.dias && escrito.cantidad == legal.cantidad;
    final cantidad = escrito?.dias ?? legal?.cantidad;
    final inicio = desde ?? a.notificado ?? a.fecha;
    DateTime? vence;
    final aviso = <String>[?ambiguo];
    if (!tarea && cantidad != null) {
      vence = computarPlazo(
        calendario,
        inicio,
        cantidad,
        escrito?.computo ?? legal!.computo,
        casilla: desde == null && a.casilla,
        judicial: via.judicial && (legal?.judicial ?? true),
        diasCasilla: via.esContencioso ? 1 : 2,
        traslada: legal?.traslada ?? true,
      ).vencimiento;
      if (escrito != null && legal != null && ambiguo == null && !comoLaLey) {
        aviso.add('La ley fija ${legal.duracion} (${legal.base}), pero manda lo que ordena la resolución.');
      }
    } else if (tarea) {
      vence = calendario.siguienteHabil(DateTime(inicio.year, inicio.month, inicio.day + 1));
    } else {
      aviso.add('La sumilla no dice el plazo: ábrela y anótalo.');
    }
    if (para == null && !tarea) aviso.add('La sumilla no dice a quién se dirige: comprueba que sea para tu parte.');
    if (legal?.nota != null && escrito == null) aviso.add(legal!.nota!);
    _anadir(
      Deber(
        acto: a,
        regla: regla,
        titulo: titulo,
        para: para,
        tipo: tarea ? TipoPlazo.tarea : tipo,
        fuente: tarea
            ? FuentePlazo.propuesta
            : escrito != null
            ? FuentePlazo.resolucion
            : legal != null
            ? FuentePlazo.ley
            : FuentePlazo.sinPlazo,
        motivo: motivoDe(a),
        vence: vence,
        plazo: tarea ? null : escrito?.duracion ?? legal?.duracion,
        base: escrito != null && !comoLaLey ? base : legal?.base ?? base,
        notas: [...aviso, ...notas],
        porConfirmar: !tarea && desde == null && a.notificado == null,
        opcional: opcional,
        plantilla: plantilla,
      ),
      escritos,
      hechos,
    );
  }

  void _anadir(Deber d, Set<ClaseEscrito> escritos, Set<Hecho> hechos) {
    if (d.para == Destino.tercero || deberes.any((x) => x.clave == d.clave)) return;
    final n = _nuestro;
    final propio = switch (d.para) {
      Destino.ambas => true,
      Destino.actora || Destino.demandada when n != null => d.para == n,
      _ => null,
    };
    deberes.add(d.con(propio: propio));
    _cierres[d.clave] = (escritos, hechos);
  }

  /// Plazo para apelar una sentencia en esta vía.
  String? get _apelarSentencia => switch (via) {
    Via.conocimiento => 'cpc-con-apelar',
    Via.abreviado => 'cpc-abr-apelar',
    Via.sumarisimo || Via.civil || Via.otra => 'cpc-sum-apelar',
    Via.ejecucion => 'cpc-eje-apelar',
    Via.noContencioso => 'cpc-apelar-auto',
    Via.laboralOrdinario || Via.laboralAbreviado => 'nlpt-apelar',
    Via.laboralEjecucion => 'nlpt-apelar-auto',
    Via.alimentos || Via.familiaUnico => 'cna-apelar',
    Via.filiacion => 'fam-filiacion-apelar',
    Via.violencia => 'fam-proteccion',
    Via.penal => 'ncpp-apelar-sentencia',
    Via.penalInmediato => 'ncpp-apelar-inmediato',
    Via.contencioso => 'pca-apelar',
    Via.contenciosoUrgente => 'pca-urg-apelar',
    Via.amparo => 'ncpc-apelar',
    Via.habeasCorpus => 'ncpc-apelar-hc',
    Via.administrativo => 'lpag-recurso',
    Via.tributario => 'ct-apelacion',
    Via.conciliacion || Via.notarial => null,
  };

  String get _apelarAuto => switch (via) {
    Via.laboralOrdinario || Via.laboralAbreviado || Via.laboralEjecucion => 'nlpt-apelar-auto',
    Via.alimentos || Via.familiaUnico => 'cna-apelar',
    Via.penal || Via.penalInmediato => 'ncpp-apelar-auto',
    Via.amparo => 'ncpc-apelar',
    Via.habeasCorpus => 'ncpc-apelar-hc',
    Via.violencia => 'fam-proteccion',
    _ => 'cpc-apelar-auto',
  };

  static const _recurrido = {
    Hecho.apelacionConcedida,
    Hecho.recursoDenegado,
    Hecho.consentida,
    Hecho.elevado,
    Hecho.bajada,
    Hecho.sentenciaVista,
    Hecho.autoVista, //
    Hecho.casacionConcedida, Hecho.agravioConcedido, Hecho.archivo,
  };

  void _apelarUnAuto(
    ActoLeido a,
    String regla,
    Destino? para,
    String que, {
    bool opcional = false,
    List<String> notas = const [],
    String? ley,
  }) => _abrir(
    a,
    regla,
    para,
    que,
    ley: ley ?? _apelarAuto,
    manda: true,
    opcional: opcional,
    notas: notas,
    plantilla: 'Recurso de apelación',
    escritos: const {ClaseEscrito.apelacion},
    hechos: {..._recurrido, ..._fin}, //
  );

  void _reglas(int i, ActoLeido a) {
    // Lo que resuelve la sala ya no se apela.
    if (a.tiene(Hecho.autoVista)) return;
    for (final (k, c) in a.citaciones.indexed) {
      _citar(a, c, k);
    }
    if (via.administrativa) return _reglasAdministrativas(i, a);
    if (a.tiene(Hecho.viaAgotada)) return _viaAgotada(a);
    if (via.esPenal) _reglasPenales(i, a);
    _reglasPostulatorias(i, a);
    _reglasPrueba(i, a);
    _reglasSentencia(i, a);
    _reglasEjecucion(i, a);
    _reglasComunes(i, a);
  }

  void _reglasPostulatorias(int i, ActoLeido a) {
    if (a.tiene(Hecho.demandaInadmisible)) {
      _abrir(
        a,
        'subsanar-demanda',
        Destino.actora,
        'Subsanar la demanda',
        sobre: _suSubsanacion,
        ley: switch (via) {
          Via.sumarisimo => 'cpc-sum-subsanar',
          Via.laboralOrdinario || Via.laboralAbreviado => 'nlpt-subsanar',
          Via.amparo || Via.habeasCorpus => 'ncpc-subsanar',
          _ => null,
        },
        base: via.civilComun ? 'art. 426 CPC' : null,
        notas: const ['Si no se subsana a tiempo, la demanda se rechaza y se archiva.'],
        plantilla: 'Escrito libre',
        escritos: const {ClaseEscrito.subsanacion, ClaseEscrito.cumple, ClaseEscrito.demanda},
        hechos: const {
          ..._primeraInstancia,
          Hecho.demandaAdmitida,
          Hecho.mandatoEjecutivo,
          Hecho.mandatoEjecucion,
          Hecho.subsanado,
          Hecho.apelacionConcedida,
          ..._contestado,
        }, //
      );
    }
    if (a.tiene(Hecho.demandaRechazada)) {
      _apelarUnAuto(
        a,
        'apelar-rechazo',
        Destino.actora,
        'Apelar el rechazo de la demanda',
        ley: via.laboral ? 'nlpt-apelar-improcedencia' : null,
        notas: const [
          'Si el defecto se puede corregir, también cabe volver a demandar, cuidando la prescripción y la caducidad.',
        ], //
      );
    }
    if (a.tiene(Hecho.demandaAdmitida)) _contestar(a);
    if (a.tiene(Hecho.mandatoEjecutivo) || a.tiene(Hecho.mandatoEjecucion)) {
      final judicial =
          a.tiene(Hecho.mandatoEjecucion) ||
          RegExp('TITULO (EJECUTIVO )?JUDICIAL|EJECUCION DE (RESOLUCION|SENTENCIA)').hasMatch(a.normal);
      _abrir(
        a,
        'contradecir',
        Destino.demandada,
        judicial ? 'Cumplir el mandato de ejecución o contradecirlo' : 'Pagar o contradecir el mandato ejecutivo',
        ley: judicial ? 'cpc-eje-contradecir-judicial' : 'cpc-eje-contradecir',
        sobre: _suMandato,
        plantilla: 'Escrito libre',
        notas: const ['Si no se contradice, se ordena llevar adelante la ejecución.'],
        escritos: const {ClaseEscrito.contradiccion, ClaseEscrito.pago, ClaseEscrito.oposicion},
        hechos: const {
          ..._primeraInstancia,
          Hecho.liquidacion,
          Hecho.tasacion,
          Hecho.remateConvocado,
          Hecho.adjudicado,
        }, //
      );
    }
    if (a.tiene(Hecho.contestacionInadmisible)) {
      _abrir(
        a,
        'subsanar-contestacion',
        Destino.demandada,
        'Subsanar la contestación de la demanda',
        notas: const ['Si no se subsana, la contestación se rechaza y sigue la rebeldía.'],
        plantilla: 'Escrito libre',
        escritos: const {ClaseEscrito.subsanacion, ClaseEscrito.cumple, ClaseEscrito.contestacion},
        hechos: const {
          ..._primeraInstancia,
          Hecho.contestacionAdmitida,
          Hecho.contestacionRechazada,
          Hecho.rebeldia,
          Hecho.subsanado,
          ..._postulatoria,
        }, //
      );
    }
    if (a.tiene(Hecho.contestacionRechazada)) {
      _apelarUnAuto(a, 'apelar-contestacion', Destino.demandada, 'Apelar el rechazo de la contestación');
    }
    if (a.tiene(Hecho.contestacionAdmitida) &&
        (via == Via.conocimiento || via == Via.abreviado) &&
        a.asunto != Asunto.demanda) {
      _abrir(
        a,
        'hechos-nuevos',
        Destino.actora,
        'Ofrecer pruebas sobre los hechos nuevos de la contestación',
        ley: via == Via.conocimiento ? 'cpc-con-hechos-nuevos' : 'cpc-abr-hechos-nuevos',
        manda: true,
        opcional: true,
        notas: const ['Solo si la contestación invoca hechos que la demanda no menciona.'],
        escritos: const {ClaseEscrito.pruebas},
        hechos: const {..._primeraInstancia, ..._postulatoria}, //
      );
    }
    if (a.tiene(Hecho.reconvencionAdmitida)) {
      _abrir(
        a,
        'contestar-reconvencion',
        Destino.actora,
        'Contestar la reconvención',
        ley: switch (via) {
          Via.conocimiento => 'cpc-con-reconvencion',
          Via.abreviado => 'cpc-abr-reconvencion',
          _ => null,
        },
        plantilla: 'Contestación de demanda',
        escritos: const {ClaseEscrito.reconvencion, ClaseEscrito.absolucion},
        hechos: const {..._primeraInstancia, Hecho.rebeldia, ..._postulatoria}, //
      );
    }
    if (a.tiene(Hecho.excepcionesDeducidas)) {
      final enAudiencia = via.laboral || via == Via.sumarisimo || via == Via.alimentos || via == Via.familiaUnico;
      if (a.terminos.isNotEmpty || !enAudiencia) {
        _abrir(
          a,
          'absolver-excepciones',
          _destino(i, a, habitual: Destino.actora) ?? Destino.actora,
          'Absolver las excepciones',
          ley: switch (via) {
            Via.conocimiento => 'cpc-con-absolver-excepciones',
            Via.abreviado => 'cpc-abr-absolver-excepciones',
            _ => null,
          },
          plantilla: 'Absuelvo traslado',
          escritos: const {ClaseEscrito.absolucion},
          hechos: const {
            ..._primeraInstancia,
            Hecho.excepcionInfundada,
            Hecho.excepcionFundada,
            Hecho.subsanado,
            ..._postulatoria,
          }, //
        );
      }
    }
    if (a.tiene(Hecho.excepcionInfundada)) {
      _apelarUnAuto(
        a,
        'apelar-excepcion',
        Destino.demandada,
        'Apelar el auto que desestima la excepción',
        opcional: true,
      );
    }
    if (a.tiene(Hecho.excepcionFundada)) {
      _apelarUnAuto(
        a,
        'apelar-excepcion',
        Destino.actora,
        'Apelar el auto que ampara la excepción',
        notas: const [
          'Si la excepción solo suspende el proceso (art. 451 CPC), corrige el defecto en el plazo que fije el auto.',
        ], //
      );
    }
    if (a.tiene(Hecho.rebeldia)) {
      _abrir(
        a,
        'apersonarse',
        Destino.demandada,
        'Apersonarse al proceso',
        tarea: true,
        base: 'art. 462 CPC',
        notas: const ['El rebelde puede incorporarse en cualquier momento, en el estado en que esté el proceso.'],
        plantilla: 'Apersonamiento con domicilio procesal y casilla electrónica',
        escritos: ClaseEscrito.values.toSet(),
        hechos: const {..._primeraInstancia}, //
      );
    }
    if (a.tiene(Hecho.notificacionFallida)) {
      _abrir(
        a,
        'domicilio',
        _destino(i, a, habitual: Destino.actora) ?? Destino.actora,
        'Señalar un nuevo domicilio para notificar',
        tarea: a.terminos.isEmpty,
        base: 'art. 435 CPC',
        notas: const ['Si se ignora el domicilio, cabe pedir la notificación por edictos.'],
        plantilla: 'Escrito libre',
        escritos: const {ClaseEscrito.cumple, ClaseEscrito.apersonamiento, ClaseEscrito.subsanacion},
        hechos: const {..._primeraInstancia, Hecho.edictos, ..._contestado, Hecho.demandaAdmitida, Hecho.subsanado}, //
      );
    }
    if (a.tiene(Hecho.edictos) && !a.tiene(Hecho.notificacionFallida)) {
      _abrir(
        a,
        'edictos',
        Destino.actora,
        'Gestionar la publicación de los edictos',
        tarea: true,
        base: 'art. 168 CPC',
        notas: const ['Se publican tres días hábiles. Presenta las constancias al juzgado.'],
        escritos: const {ClaseEscrito.cumple, ClaseEscrito.pruebas, ClaseEscrito.pago},
        hechos: const {..._primeraInstancia, ..._contestado}, //
      );
    }
    if (a.tiene(Hecho.incompetencia)) {
      _apelarUnAuto(
        a,
        'apelar-competencia',
        Destino.actora,
        'Apelar el auto de incompetencia o seguir la remisión del expediente',
        opcional: true, //
      );
    }
  }

  void _contestar(ActoLeido a) {
    const cierran = {..._primeraInstancia, ..._contestado, Hecho.audienciaFrustrada, Hecho.autoVista, Hecho.sinAcuerdo};
    final audiencia = a.citacion?.fecha;
    switch (via) {
      case Via.habeasCorpus || Via.violencia || Via.conciliacion || Via.notarial || Via.laboralEjecucion:
        return;
      case Via.penal || Via.penalInmediato || Via.administrativo || Via.tributario:
        return;
      case Via.laboralOrdinario:
        // Se contesta por escrito en la propia audiencia de conciliación.
        _anadir(
          Deber(
            acto: a,
            regla: 'contestar',
            titulo: 'Tener lista la contestación para la audiencia de conciliación',
            para: Destino.demandada,
            tipo: TipoPlazo.vencimiento,
            fuente: audiencia == null ? FuentePlazo.sinPlazo : FuentePlazo.citacion,
            motivo: motivoDe(a),
            vence: audiencia == null ? null : fmt.soloDia(audiencia),
            base: 'art. 43 Ley 29497',
            notas: [
              'En el ordinario laboral la contestación se entrega en la audiencia de conciliación. Quien no asiste queda en rebeldía.',
              if (audiencia == null) 'Falta la fecha de la audiencia.',
            ],
            plantilla: 'Contestación de demanda',
          ),
          const {ClaseEscrito.contestacion},
          cierran,
        );
        return;
      case Via.filiacion:
        _abrir(
          a,
          'contestar',
          Destino.demandada,
          'Oponerse a la declaración de paternidad',
          ley: 'fam-filiacion-oposicion',
          sobre: _suTraslado,
          notas: const ['Si no hay oposición, el mandato se convierte en declaración judicial de paternidad.'],
          escritos: const {ClaseEscrito.oposicion, ClaseEscrito.contestacion},
          hechos: cierran, //
        );
        return;
      case Via.noContencioso:
        _abrir(
          a,
          'contestar',
          Destino.demandada,
          'Contradecir la solicitud, si te afecta',
          ley: 'cpc-nc-contradecir',
          sobre: _suTraslado,
          opcional: true,
          escritos: const {ClaseEscrito.contradiccion, ClaseEscrito.contestacion},
          hechos: cierran, //
        );
        return;
      default:
    }
    final ley = switch (via) {
      Via.conocimiento => 'cpc-con-contestar',
      Via.abreviado => 'cpc-abr-contestar',
      Via.sumarisimo || Via.civil || Via.otra => 'cpc-sum-contestar',
      Via.ejecucion => 'cpc-eje-contradecir',
      Via.laboralAbreviado => 'nlpt-abr-contestar',
      Via.alimentos || Via.familiaUnico => 'cna-contestar',
      Via.contencioso => 'pca-contestar',
      Via.contenciosoUrgente => 'pca-urg-contestar',
      Via.amparo => 'ncpc-contestar',
      _ => null,
    };
    final sinVia = (via == Via.civil || via == Via.otra) && _termino(a, plazoLegal(ley), sobre: _suTraslado).$1 == null;
    _abrir(
      a,
      'contestar',
      Destino.demandada,
      'Contestar la demanda',
      ley: ley,
      sobre: _suTraslado,
      plantilla: 'Contestación de demanda',
      notas: [
        if (sinVia) 'No se sabe la vía: se usa el plazo más corto. Indica el tipo de proceso en el expediente.',
        if (via.civilComun || via == Via.contencioso) 'Si no se contesta, se declara la rebeldía (art. 458 CPC).',
      ],
      escritos: const {ClaseEscrito.contestacion, ClaseEscrito.contradiccion},
      hechos: cierran, //
    );
    if (sinVia) return;
    final (excepciones, tachas) = switch (via) {
      Via.conocimiento => ('cpc-con-excepciones', 'cpc-con-tachas'),
      Via.abreviado => ('cpc-abr-excepciones', 'cpc-abr-tachas'),
      Via.contencioso => ('pca-excepciones', 'pca-tachas'),
      _ => (null, null),
    };
    if (excepciones == null) return;
    _abrir(
      a,
      'excepciones',
      Destino.demandada,
      'Proponer excepciones o defensas previas, si las hay',
      ley: excepciones,
      manda: true,
      opcional: true,
      escritos: const {ClaseEscrito.excepciones},
      hechos: cierran, //
    );
    _abrir(
      a,
      'tachas',
      Destino.demandada,
      'Interponer tachas u oposiciones a las pruebas, si corresponde',
      ley: tachas,
      manda: true,
      opcional: true,
      escritos: const {ClaseEscrito.tacha},
      hechos: cierran, //
    );
  }

  void _reglasPrueba(int i, ActoLeido a) {
    if (a.tiene(Hecho.proponerPuntos) ||
        (a.tiene(Hecho.saneado) &&
            !a.alguno(const {
              Hecho.puntosFijados,
              Hecho.juzgamientoAnticipado,
              Hecho.audienciaCitada,
              Hecho.audienciaRealizada,
              Hecho.sentencia,
            }) &&
            (via == Via.conocimiento || via == Via.abreviado || via == Via.civil))) {
      _abrir(
        a,
        'puntos',
        Destino.ambas,
        'Proponer los puntos controvertidos',
        ley: 'cpc-puntos',
        sobre: _susPuntos,
        plantilla: 'Escrito libre',
        escritos: const {ClaseEscrito.puntos},
        hechos: const {
          ..._primeraInstancia,
          Hecho.puntosFijados,
          Hecho.juzgamientoAnticipado,
          Hecho.audienciaCitada,
          Hecho.audienciaRealizada,
          Hecho.pruebasAdmitidas,
          Hecho.enDespacho,
        }, //
      );
    }
    final trasPruebas =
        a.tiene(Hecho.audienciaRealizada) &&
        a.normal.contains('PRUEBAS') &&
        (via == Via.conocimiento || via == Via.abreviado);
    if (trasPruebas || a.tiene(Hecho.alegatos)) {
      _abrir(
        a,
        'alegatos',
        Destino.ambas,
        'Presentar alegatos',
        ley: via.civilComun ? 'cpc-alegatos' : null,
        manda: trasPruebas && !a.tiene(Hecho.alegatos),
        desde: trasPruebas ? a.fecha : null,
        plantilla: 'Escrito libre',
        escritos: const {ClaseEscrito.alegatos},
        hechos: _primeraInstancia, //
      );
    }
    if (a.tiene(Hecho.pericia)) {
      _abrir(
        a,
        'pericia',
        _destino(i, a, habitual: Destino.ambas),
        'Observar el informe pericial, si corresponde',
        ley: a.asunto == Asunto.pericia && via.civilComun ? 'cpc-pericia' : null,
        escritos: const {ClaseEscrito.observacion, ClaseEscrito.absolucion},
        hechos: const {..._primeraInstancia, Hecho.enDespacho, Hecho.subsanado}, //
      );
    }
    if (a.tiene(Hecho.audienciaFrustrada) && !a.tiene(Hecho.audienciaCitada)) {
      _abrir(
        a,
        'nueva-fecha',
        Destino.ambas,
        'Pedir nueva fecha para la audiencia',
        tarea: true,
        opcional: !(via.laboral && a.normal.contains('JUZGAMIENTO')),
        notas: [
          if (via.laboral) 'Si ninguna de las partes fue a la audiencia de juzgamiento, el proceso concluye cuando nadie pide nueva fecha en treinta días naturales.',
          if (via.civilComun) 'Si ninguna de las partes concurre a la audiencia de pruebas, el juez da por concluido el proceso (art. 203 CPC).',
        ],
        plantilla: 'Solicito reprogramación de audiencia',
        escritos: const {ClaseEscrito.reprogramacion, ClaseEscrito.impulso},
        hechos: const {..._primeraInstancia, Hecho.audienciaCitada, Hecho.audienciaRealizada, Hecho.enDespacho}, //
      );
    }
  }

  /// A quién perjudica lo resuelto.
  Destino? _perdedor(ActoLeido a) => switch (a.fallo) {
    Fallo.fundada || Fallo.condena => Destino.demandada,
    Fallo.infundada || Fallo.improcedente || Fallo.absuelve => Destino.actora,
    Fallo.fundadaEnParte || Fallo.confirmaEnParte => Destino.ambas,
    Fallo.confirma => _contrario(favorecido),
    Fallo.revoca => favorecido,
    Fallo.anula || null => null,
  };

  void _reglasSentencia(int i, ActoLeido a) {
    // Contra lo que resuelve el Tribunal Constitucional no hay apelación.
    final ultima = via.constitucional && (etapa == Etapa.casacion || a.normal.contains('TRIBUNAL CONSTITUCIONAL'));
    if (a.tiene(Hecho.sentencia) && !ultima) {
      final pierde = _perdedor(a);
      final legal = _apelarSentencia;
      if (legal != null) {
        _abrir(
          a,
          'apelar-sentencia',
          pierde,
          pierde == null ? 'Apelar la sentencia, si es desfavorable' : 'Apelar la sentencia',
          ley: legal,
          manda: true,
          plantilla: 'Recurso de apelación',
          notas: [
            if (via == Via.civil || via == Via.otra)
              'No se sabe la vía: se usa el plazo más corto. Indica el tipo de proceso en el expediente.',
            if (pierde == Destino.ambas) 'Se ampara solo en parte: cada lado puede apelar lo que le perjudica.',
            if (via.esPenal) 'Si se leyó en audiencia, el recurso se interpone en ese acto o te reservas la decisión (art. 401 NCPP), y el plazo corre desde la lectura.',
            if (via == Via.alimentos) 'La apelación no suspende el pago de la pensión fijada.',
          ],
          escritos: const {ClaseEscrito.apelacion},
          hechos: _recurrido, //
        );
      }
    }
    if (a.tiene(Hecho.autoFinal)) {
      final contra = RegExp(r'\bFUNDADA?[^.;]{0,30}CONTRADICCI').hasMatch(a.normal) && !a.normal.contains('INFUNDADA')
          ? Destino.actora
          : Destino.demandada;
      _apelarUnAuto(a, 'apelar-auto-final', contra, 'Apelar el auto que resuelve la ejecución', ley: 'cpc-eje-apelar');
    }
    if (a.tiene(Hecho.sentenciaVista) && a.fallo != Fallo.anula) _recursoExtraordinario(a, _perdedor(a));
    if (a.tiene(Hecho.recursoDenegado)) _queja(i, a);
    if (a.tiene(Hecho.apelacionConcedida) && a.efectoSuspensivo == false && via.civilComun) {
      _abrir(
        a,
        'adhesion',
        _contrario(_ultimoAutor(i, const {ClaseEscrito.apelacion})),
        'Adherirse a la apelación, si algo te perjudica',
        ley: 'cpc-adhesion',
        manda: true,
        opcional: true,
        escritos: const {ClaseEscrito.apelacion},
        hechos: const {..._fin, Hecho.elevado, Hecho.sentenciaVista, Hecho.autoVista, Hecho.bajada}, //
      );
    }
    if (a.tiene(Hecho.consentida) || (a.tiene(Hecho.bajada) && etapa == Etapa.sentenciaVista)) {
      if (!via.esPenal && favorecido != null && !a.tiene(Hecho.archivo)) {
        _abrir(
          a,
          'ejecutar',
          favorecido,
          'Pedir la ejecución de lo resuelto',
          tarea: true,
          opcional: true,
          plantilla: 'Escrito libre',
          escritos: const {ClaseEscrito.ejecucion, ClaseEscrito.liquidacion},
          hechos: const {
            ..._fin,
            Hecho.requerimientoPago,
            Hecho.liquidacion,
            Hecho.liquidacionAprobada,
            Hecho.mandatoEjecucion,
            Hecho.requerimiento,
            Hecho.remateConvocado,
          }, //
        );
      }
    }
  }

  void _recursoExtraordinario(ActoLeido a, Destino? pierde) {
    const cierran = {
      ..._fin,
      Hecho.casacionConcedida,
      Hecho.agravioConcedido,
      Hecho.recursoDenegado,
      Hecho.consentida,
      Hecho.bajada,
      Hecho.requerimientoPago,
      Hecho.requerimiento,
      Hecho.liquidacion,
    };
    if (via.constitucional) {
      // Solo procede contra la denegatoria: lo interpone quien demanda.
      if (pierde == Destino.demandada) return;
      _abrir(
        a,
        'agravio',
        Destino.actora,
        'Interponer recurso de agravio constitucional${pierde == null ? ', si se denegó la demanda' : ''}',
        ley: 'ncpc-rac',
        manda: true,
        escritos: const {ClaseEscrito.agravio},
        hechos: cierran, //
      );
      return;
    }
    if (_pazLetrado || via == Via.conciliacion || via == Via.notarial || via == Via.violencia) return;
    _abrir(
      a,
      'casacion',
      pierde,
      'Interponer recurso de casación${pierde == null ? ', si es desfavorable' : ''}',
      ley: via.laboral
          ? 'nlpt-casacion'
          : via.esPenal
          ? 'ncpp-casacion'
          : 'cpc-casacion',
      manda: true,
      notas: [
        if (via.esPenal)
          'Solo procede en los casos del art. 427 NCPP o por la vía excepcional: comprueba los requisitos.'
        else
          'Solo procede contra lo resuelto por una sala superior y si se cumplen los requisitos de cuantía y materia: compruébalos antes.',
      ],
      escritos: const {ClaseEscrito.casacion},
      hechos: cierran, //
    );
  }

  void _queja(int i, ActoLeido a) {
    // Infundado: ya lo resolvió el superior. La queja es contra quien no lo
    // deja pasar.
    if (RegExp(r'INFUNDAD\w+[^.;]{0,45}(APELACION|CASACION|RECURSO|QUEJA|AGRAVIO|REPOSICION)').hasMatch(a.normal)) {
      return;
    }
    if (RegExp(r'\b(QUEJA|REPOSICION|RECONSIDERACION|CONCESORIO|CONCESION|QUE CONCED\w+|MAL CONCEDIDO)\b')
        .hasMatch(a.normal)) {
      return;
    }
    // La Corte Suprema o el Tribunal Constitucional ya lo calificaron.
    if (etapa == Etapa.casacion || RegExp('CALIFICATORI|SUPREM').hasMatch(a.normal)) return;
    const recursos = {ClaseEscrito.apelacion, ClaseEscrito.casacion, ClaseEscrito.agravio};
    final recurrente =
        _ultimoAutor(i, recursos) ??
        (deberes.where((d) => const {'apelar-sentencia', 'casacion', 'agravio'}.contains(d.regla)).lastOrNull?.para);
    final (ley, notas) = switch (via) {
      Via.penal || Via.penalInmediato => ('ncpp-queja', const <String>[]),
      Via.amparo || Via.habeasCorpus => ('ncpc-queja', const <String>[]),
      _ => ('cpc-queja', const <String>[]),
    };
    _abrir(
      a,
      'queja',
      recurrente,
      'Interponer queja por la denegatoria del recurso',
      ley: ley,
      manda: true,
      notas: notas,
      escritos: const {ClaseEscrito.queja},
      hechos: const {
        ..._fin,
        Hecho.apelacionConcedida,
        Hecho.casacionConcedida,
        Hecho.agravioConcedido,
        Hecho.consentida,
        Hecho.sentenciaVista,
        Hecho.bajada,
      }, //
    );
  }

  void _reglasEjecucion(int i, ActoLeido a) {
    // Lo que manda pagar una sentencia se exige cuando queda firme.
    if (a.tiene(Hecho.requerimientoPago) && !a.tiene(Hecho.sentencia)) {
      _abrir(
        a,
        'pagar',
        _destino(i, a, habitual: Destino.demandada, mandato: _suPago) == Destino.actora && a.asunto == null
            ? Destino.actora
            : Destino.demandada,
        'Pagar lo requerido',
        sobre: _suMandato,
        notas: [
          if (a.apercibimiento != null) 'Apercibimiento: ${enOracion(a.apercibimiento!)}.',
          if (via == Via.alimentos)
            'Si no se paga, pueden remitirse copias al fiscal por omisión a la asistencia familiar (art. 566-A CPC).',
        ],
        escritos: const {ClaseEscrito.pago, ClaseEscrito.cumple},
        hechos: const {
          Hecho.archivo,
          Hecho.conciliado,
          Hecho.nulidad,
          Hecho.subsanado,
          Hecho.remateConvocado,
          Hecho.adjudicado,
        }, //
      );
    }
    if (a.tiene(Hecho.liquidacion)) {
      _abrir(
        a,
        'observar-liquidacion',
        _destino(i, a, habitual: via == Via.alimentos ? Destino.demandada : Destino.ambas, mandato: _suVista),
        'Observar la liquidación, si hay errores',
        ley: via.laboral
            ? 'nlpt-liquidacion'
            : via == Via.alimentos
            ? 'fam-devengados'
            : 'cpc-eje-liquidacion',
        plantilla: 'Absuelvo traslado',
        escritos: const {ClaseEscrito.observacion, ClaseEscrito.absolucion},
        hechos: const {
          Hecho.archivo,
          Hecho.conciliado,
          Hecho.nulidad,
          Hecho.liquidacionAprobada,
          Hecho.requerimientoPago,
          Hecho.subsanado,
        }, //
      );
    }
    if (a.tiene(Hecho.liquidacionAprobada)) {
      _apelarUnAuto(
        a,
        'apelar-liquidacion',
        Destino.ambas,
        'Apelar la aprobación de la liquidación, si te perjudica',
        opcional: true,
      );
    }
    if (a.tiene(Hecho.tasacion)) {
      _abrir(
        a,
        'tasacion',
        _destino(i, a, habitual: Destino.ambas),
        'Observar la tasación, si corresponde',
        ley: 'cpc-eje-tasacion',
        plantilla: 'Absuelvo traslado',
        escritos: const {ClaseEscrito.observacion, ClaseEscrito.absolucion},
        hechos: const {
          Hecho.archivo,
          Hecho.conciliado,
          Hecho.nulidad,
          Hecho.remateConvocado,
          Hecho.adjudicado,
          Hecho.subsanado,
        }, //
      );
    }
    if (a.tiene(Hecho.remateDesierto) && !a.tiene(Hecho.remateConvocado)) {
      final tercera =
          a.normal.contains('TERCERA') || actos.take(i + 1).where((x) => x.tiene(Hecho.remateDesierto)).length >= 3;
      _abrir(
        a,
        'tras-remate',
        Destino.actora,
        tercera ? 'Pedir la adjudicación directa del bien' : 'Pedir nueva convocatoria a remate',
        ley: tercera ? 'cpc-eje-adjudicacion' : null,
        manda: tercera,
        tarea: !tercera,
        desde: tercera ? a.fecha : null,
        escritos: const {ClaseEscrito.impulso, ClaseEscrito.ejecucion},
        hechos: const {Hecho.archivo, Hecho.conciliado, Hecho.nulidad, Hecho.remateConvocado, Hecho.adjudicado}, //
      );
    }
    if (a.tiene(Hecho.adjudicado)) {
      _abrir(
        a,
        'nulidad-remate',
        Destino.demandada,
        'Pedir la nulidad del remate, si hubo defectos de forma',
        ley: 'cpc-eje-nulidad-remate',
        manda: true,
        opcional: true,
        desde: a.fecha,
        escritos: const {ClaseEscrito.nulidad},
        hechos: const {Hecho.archivo, Hecho.nulidad}, //
      );
    }
  }

  void _reglasComunes(int i, ActoLeido a) {
    if (a.tiene(Hecho.deposito)) {
      _abrir(
        a,
        'deposito',
        Destino.actora,
        'Coordinar el cobro del depósito judicial',
        tarea: true,
        opcional: true,
        escritos: const {ClaseEscrito.pago, ClaseEscrito.ejecucion},
        hechos: const {Hecho.archivo}, //
      );
    }
    if (a.tiene(Hecho.cautelarConcedida)) {
      if (RegExp(r'ASIGNACION ANTICIPADA').hasMatch(a.normal) || via.constitucional) {
        _apelarUnAuto(
          a,
          'oponerse-cautelar',
          Destino.demandada,
          'Apelar la medida, si es excesiva o indebida',
          opcional: true,
        );
      } else {
        _abrir(
          a,
          'oponerse-cautelar',
          Destino.demandada,
          'Oponerse a la medida cautelar',
          ley: 'cpc-oposicion-cautelar',
          manda: true,
          escritos: const {ClaseEscrito.oposicion, ClaseEscrito.apelacion},
          hechos: const {..._fin, Hecho.cautelarDenegada, Hecho.apelacionConcedida}, //
        );
      }
      if (RegExp(r'FUERA DE(L)? PROCESO|ANTES DE(L)? (INICIO|PROCESO|LA DEMANDA)').hasMatch(a.normal)) {
        _abrir(
          a,
          'demandar',
          Destino.actora,
          'Presentar la demanda para que la medida no caduque',
          ley: 'cpc-demanda-cautelar',
          manda: true,
          escritos: const {ClaseEscrito.demanda},
          hechos: const {
            ..._primeraInstancia,
            Hecho.demandaAdmitida,
            Hecho.demandaInadmisible,
            Hecho.mandatoEjecutivo,
          }, //
        );
      }
    }
    if (a.tiene(Hecho.cautelarDenegada)) {
      _apelarUnAuto(a, 'apelar-cautelar', Destino.actora, 'Apelar el rechazo de la medida cautelar');
    }
    if (a.tiene(Hecho.medidasProteccion)) {
      const cierran = {
        Hecho.archivo,
        Hecho.nulidad,
        Hecho.apelacionConcedida,
        Hecho.elevado,
        Hecho.autoVista,
        Hecho.consentida,
      };
      _abrir(
        a,
        'apelar-proteccion',
        Destino.demandada,
        'Apelar las medidas de protección, si corresponde',
        ley: 'fam-proteccion',
        manda: true,
        notas: const ['Las medidas se cumplen desde ya, aunque se apelen: incumplirlas trae responsabilidad penal.'],
        plantilla: 'Recurso de apelación',
        escritos: const {ClaseEscrito.apelacion},
        hechos: cierran, //
      );
      _abrir(
        a,
        'ampliar-proteccion',
        Destino.actora,
        'Apelar si las medidas de protección no bastan',
        ley: 'fam-proteccion',
        manda: true,
        opcional: true,
        plantilla: 'Recurso de apelación',
        escritos: const {ClaseEscrito.apelacion},
        hechos: cierran, //
      );
    }
    if (a.tiene(Hecho.abandono)) {
      _apelarUnAuto(a, 'apelar-abandono', Destino.actora, 'Apelar el auto que declara el abandono');
    }
    if (a.alguno(const {Hecho.nulidad, Hecho.nulidadParcial}) && !a.tiene(Hecho.excepcionFundada)) {
      _apelarUnAuto(a, 'apelar-nulidad', Destino.ambas, 'Apelar la nulidad, si te perjudica', opcional: true);
    }
    if (a.tiene(Hecho.escritoInadmisible)) {
      final recurso = RegExp('APELACION|CASACION|RECURSO|AGRAVIO').hasMatch(a.normal);
      _abrir(
        a,
        'subsanar-escrito',
        a.destino == Destino.contraria ? null : a.destino ?? _ultimoAutor(i),
        recurso ? 'Subsanar el recurso observado' : 'Subsanar el escrito observado',
        plantilla: 'Escrito libre',
        notas: const ['Si no se subsana a tiempo, se tiene por no presentado.'],
        escritos: const {ClaseEscrito.subsanacion, ClaseEscrito.cumple, ClaseEscrito.pago},
        hechos: const {
          ..._fin,
          Hecho.subsanado,
          Hecho.recursoDenegado,
          Hecho.apelacionConcedida,
          Hecho.casacionConcedida,
          Hecho.cautelarConcedida,
          Hecho.cautelarDenegada,
          Hecho.reconvencionAdmitida,
        }, //
      );
    }
    if (a.tiene(Hecho.traslado)) _traslado(i, a);
    if (a.tiene(Hecho.requerimiento)) {
      _abrir(
        a,
        'cumplir',
        a.destino == Destino.contraria
            ? _contrario(_ultimoAutor(i))
            : a.destino ??
                  (RegExp('APELANTE|IMPUGNANTE').hasMatch(a.normal)
                      ? _ultimoAutor(i, const {ClaseEscrito.apelacion})
                      // «El recurrente» es quien presentó lo que se provee, no
                      // siempre la demandante.
                      : a.normal.contains('RECURRENTE')
                      ? _ultimoAutor(i)
                      : null),
        'Cumplir lo que ordena ${a.nombre}',
        notas: [if (a.apercibimiento != null) 'Apercibimiento: ${enOracion(a.apercibimiento!)}.'],
        plantilla: 'Escrito libre',
        escritos: const {
          ClaseEscrito.cumple,
          ClaseEscrito.subsanacion,
          ClaseEscrito.pruebas,
          ClaseEscrito.pago,
          ClaseEscrito.absolucion,
        },
        hechos: const {..._primeraInstancia, Hecho.subsanado}, //
      );
    }
    if (a.tiene(Hecho.plazoAmpliado)) {
      _abrir(
        a,
        'plazo-ampliado',
        a.destino == Destino.contraria ? null : a.destino ?? _ultimoAutor(i),
        'Cumplir dentro del plazo ampliado',
        plantilla: 'Escrito libre',
        escritos: ClaseEscrito.values.toSet().difference(const {
          ClaseEscrito.apersonamiento,
          ClaseEscrito.copias,
          ClaseEscrito.otro,
        }),
        hechos: const {..._primeraInstancia, Hecho.subsanado}, //
      );
    }
    if (a.tiene(Hecho.pedidoDenegado) && !RegExp('SOBRESEI|PRISION|FORMALIZA').hasMatch(a.normal)) {
      _impugnarDenegatoria(i, a);
    }
  }

  void _impugnarDenegatoria(int i, ActoLeido a) {
    final auto = a.normal.startsWith('AUTO');
    final quien = _ultimoAutor(i);
    if (auto) {
      _apelarUnAuto(a, 'impugnar', quien, 'Apelar la denegatoria, si era tu pedido', opcional: true);
    } else {
      _abrir(
        a,
        'impugnar',
        quien,
        'Pedir la reposición del decreto, si era tu pedido',
        ley: via.esPenal ? 'ncpp-reposicion' : 'cpc-reposicion',
        manda: true,
        opcional: true,
        escritos: const {ClaseEscrito.reposicion, ClaseEscrito.apelacion},
        hechos: _primeraInstancia, //
      );
    }
  }

  void _traslado(int i, ActoLeido a) {
    final asunto = a.asunto ?? Asunto.otro;
    final (ley, habitual, pide) = switch (asunto) {
      Asunto.demanda => (null, a.tiene(Hecho.parteNueva) ? null : Destino.demandada, null),
      Asunto.excepciones => (null, Destino.actora, null),
      Asunto.reconvencion => (null, Destino.actora, null),
      Asunto.tacha => (
        switch (via) {
          Via.conocimiento => 'cpc-con-absolver-tachas',
          Via.abreviado => 'cpc-abr-absolver-tachas',
          _ => null,
        },
        null,
        const {ClaseEscrito.tacha, ClaseEscrito.oposicion},
      ),
      Asunto.nulidad => (via.esPenal || via.constitucional ? null : 'cpc-nulidad', null, const {ClaseEscrito.nulidad}),
      Asunto.apelacion => (
        via.esPenal
            ? 'ncpp-absolver-apelacion'
            : via == Via.conocimiento || via == Via.abreviado
            ? 'cpc-absolver-apelacion'
            : null,
        null,
        const {ClaseEscrito.apelacion},
      ),
      Asunto.contradiccion => ('cpc-eje-absolver', Destino.actora, null),
      Asunto.costas => ('cpc-costas', null, const {ClaseEscrito.liquidacion}),
      Asunto.desistimiento => ('cpc-desistimiento', Destino.demandada, null),
      Asunto.reposicion => (null, null, const {ClaseEscrito.reposicion}),
      Asunto.oposicion => (null, null, const {ClaseEscrito.oposicion}),
      Asunto.actorCivil => ('ncpp-actor-civil', Destino.demandada, null),
      Asunto.abandono => (null, Destino.actora, null),
      _ => (null, null, null),
    };
    _abrir(
      a,
      'absolver',
      _destino(i, a, habitual: habitual, pide: pide, mandato: _suVista),
      a.tiene(Hecho.parteNueva) && asunto == Asunto.demanda
          ? 'Contestar la demanda, si se incorpora a tu cliente'
          : asunto == Asunto.otro
          ? 'Absolver el traslado'
          : 'Absolver el traslado ${conPreposicion('de', asunto.nombre)}',
      ley: ley,
      sobre: _suTraslado,
      plantilla: 'Absuelvo traslado',
      escritos: const {ClaseEscrito.absolucion, ClaseEscrito.cumple, ClaseEscrito.oposicion},
      hechos: const {
        ..._primeraInstancia,
        Hecho.subsanado,
        Hecho.enDespacho,
        Hecho.pedidoDenegado,
        Hecho.pedidoConcedido,
        Hecho.recursoDenegado,
        Hecho.autoVista,
        Hecho.actorCivil,
      }.difference(asunto == Asunto.apelacion ? const {Hecho.sentencia} : const {}), //
    );
  }

  void _reglasPenales(int i, ActoLeido a) {
    if (a.tiene(Hecho.noFormaliza)) {
      _abrir(
        a,
        'elevacion',
        Destino.actora,
        'Pedir la elevación de los actuados al fiscal superior',
        ley: 'ncpp-elevacion',
        manda: true,
        plantilla: 'Escrito libre',
        escritos: const {ClaseEscrito.elevacion, ClaseEscrito.queja},
        hechos: const {Hecho.elevado, Hecho.preliminares, Hecho.formalizacion}, //
      );
    }
    if (a.tiene(Hecho.formalizacion)) {
      final meses = a.terminos.where((t) => t.unidad == UnidadPlazo.meses).firstOrNull;
      const cierran = {
        ..._fin,
        Hecho.investigacionConcluida,
        Hecho.prorrogaInvestigacion,
        Hecho.acusacion,
        Hecho.sobreseimientoPedido,
        Hecho.enjuiciamiento,
        Hecho.sentencia,
        Hecho.procesoInmediato,
      };
      final fin = meses != null
          ? calendario.vencimientoMeses(a.fecha, meses.cantidad)
          : calendario.vencimiento(a.fecha, 120, habiles: false);
      for (final (regla, para, titulo, notas) in [
        (
          'actor-civil',
          Destino.actora,
          'Constituirse en actor civil',
          const ['Solo se admite antes de que concluya la investigación preparatoria (art. 101 NCPP).'],
        ),
        (
          'control-plazo',
          Destino.demandada,
          'Fin del plazo de la investigación: pedir el control de plazo si sigue abierta',
          const ['Se puede pedir al juez que dé por concluida la investigación (art. 343 NCPP).'],
        ),
      ]) {
        _anadir(
          Deber(
            acto: a,
            regla: regla,
            titulo: titulo,
            para: para,
            tipo: TipoPlazo.vencimiento,
            fuente: meses != null ? FuentePlazo.resolucion : FuentePlazo.ley,
            motivo: motivoDe(a),
            vence: fin,
            plazo: meses?.duracion ?? '120 días naturales',
            base: 'art. 342 NCPP',
            notas: [...notas, if (meses == null) 'En las investigaciones complejas el plazo es de ocho meses.'],
            opcional: true,
            plantilla: regla == 'actor-civil' ? 'Constitución en actor civil' : 'Escrito libre',
          ),
          regla == 'actor-civil' ? const {ClaseEscrito.actorCivil} : const {},
          {...cierran, if (regla == 'actor-civil') Hecho.actorCivil},
        );
      }
    }
    if (a.tiene(Hecho.acusacion)) {
      const cierran = {..._fin, Hecho.enjuiciamiento, Hecho.sentencia, Hecho.audienciaCitada, Hecho.audienciaRealizada};
      _abrir(
        a,
        'acusacion',
        Destino.demandada,
        'Absolver el traslado de la acusación',
        ley: 'ncpp-acusacion',
        notas: const [
          'Es el momento de observar la acusación, deducir medios de defensa, pedir el sobreseimiento y ofrecer pruebas para el juicio (art. 350 NCPP).',
        ],
        plantilla: 'Absuelvo traslado',
        escritos: const {
          ClaseEscrito.absolucion,
          ClaseEscrito.observacion,
          ClaseEscrito.excepciones,
          ClaseEscrito.pruebas,
        },
        hechos: cierran, //
      );
      _abrir(
        a,
        'acusacion-civil',
        Destino.actora,
        'Objetar la reparación civil u ofrecer pruebas sobre ella',
        ley: 'ncpp-acusacion',
        opcional: true,
        escritos: const {ClaseEscrito.absolucion, ClaseEscrito.observacion, ClaseEscrito.pruebas},
        hechos: cierran, //
      );
    }
    if (a.tiene(Hecho.sobreseimientoPedido)) {
      _abrir(
        a,
        'oponer-sobreseimiento',
        Destino.actora,
        'Oponerse al sobreseimiento',
        ley: 'ncpp-sobreseimiento',
        plantilla: 'Absuelvo traslado',
        escritos: const {ClaseEscrito.oposicion, ClaseEscrito.absolucion},
        hechos: const {
          ..._fin,
          Hecho.audienciaCitada,
          Hecho.audienciaRealizada,
          Hecho.acusacion,
          Hecho.enjuiciamiento,
        }, //
      );
    }
    if (a.tiene(Hecho.sobreseido)) {
      _apelarUnAuto(a, 'apelar-sobreseimiento', Destino.actora, 'Apelar el sobreseimiento');
    }
    if (a.tiene(Hecho.prisionPreventiva)) {
      _apelarUnAuto(a, 'apelar-prision', Destino.demandada, 'Apelar la prisión preventiva', ley: 'ncpp-prision');
    }
    if (a.tiene(Hecho.ceseDenegado)) {
      _apelarUnAuto(
        a,
        'apelar-cese',
        Destino.demandada,
        'Apelar la denegatoria del cese de prisión',
        ley: 'ncpp-prision',
      );
    }
    if (a.tiene(Hecho.detencion)) {
      _abrir(
        a,
        'detencion',
        Destino.demandada,
        'Asistir al cliente: hay una orden de detención',
        tarea: true,
        hechos: const {..._fin, Hecho.prisionPreventiva, Hecho.prisionDenegada, Hecho.sentencia, Hecho.libertad}, //
      );
    }
    if (a.tiene(Hecho.penaRevocada)) {
      _apelarUnAuto(a, 'apelar-revocatoria', Destino.demandada, 'Apelar la revocatoria');
    }
    if (a.tiene(Hecho.contumacia)) {
      _abrir(
        a,
        'contumacia',
        Destino.demandada,
        'Poner a derecho al cliente y pedir que se levante la orden de captura',
        tarea: true,
        base: 'art. 79 NCPP',
        plantilla: 'Escrito libre',
        hechos: const {..._fin, Hecho.sentencia, Hecho.audienciaRealizada, Hecho.libertad}, //
      );
    }
    if (a.tiene(Hecho.actorCivil)) {
      _apelarUnAuto(
        a,
        'apelar-actor-civil',
        Destino.demandada,
        'Apelar la constitución en actor civil',
        opcional: true,
      );
    }
  }

  void _viaAgotada(ActoLeido a) => _abrir(
    a,
    'contencioso',
    Destino.actora,
    'Interponer la demanda contencioso administrativa',
    ley: 'pca-demanda',
    manda: true,
    notas: const ['Es un plazo de caducidad: no se suspende ni se interrumpe.'],
    plantilla: 'Escrito libre',
    escritos: const {ClaseEscrito.demanda},
    hechos: const {
      Hecho.demandaAdmitida,
      Hecho.demandaInadmisible,
      Hecho.demandaRechazada,
      Hecho.contestacionAdmitida,
      Hecho.sentencia,
    }, //
  );

  /// Ante la administración, el cliente es siempre el administrado.
  void _reglasAdministrativas(int i, ActoLeido a) {
    final s = a.normal;
    if (a.tiene(Hecho.coactiva)) {
      if (a.tiene(Hecho.audienciaCitada) || RegExp(r'SUSPEN(DE|DER|DIDA|SION)|LEVANT\w+|CONCLU\w+').hasMatch(s)) return;
      _abrir(
        a,
        'coactiva',
        Destino.actora,
        'Pagar o pedir la suspensión de la ejecución coactiva',
        ley: 'coactiva',
        manda: true,
        escritos: const {
          ClaseEscrito.pago,
          ClaseEscrito.reconsideracion,
          ClaseEscrito.reclamacion,
          ClaseEscrito.demanda,
          ClaseEscrito.reprogramacion,
        },
        hechos: const {Hecho.archivo, Hecho.suspendido}, //
      );
      return;
    }
    final adverso = RegExp(
      r'\b(INFUNDAD|IMPROCEDENTE|INADMISIBLE|DESESTIM|DENEG|DENIEG|CONFIRM|RECHAZ|SANCION|MULTA|IMPON|NO HA LUGAR|DETERMINACION|ORDEN DE PAGO|PERDIDA|DESTITU|CESE|CLAUSUR|REVOC|NULIDAD)',
    ).hasMatch(s);
    final fundado = RegExp(r'\bFUNDAD[AO]').hasMatch(s) && !RegExp(r'EN PARTE|PARCIAL|INFUNDAD').hasMatch(s);
    final apelacion = RegExp(r'APELACI|TRIBUNAL|SEGUNDA INSTANCIA').hasMatch(s);
    if (a.tiene(Hecho.viaAgotada) ||
        (adverso && !fundado && apelacion && !RegExp(r'(CONCED|ELEV|ADMIT)\w*').hasMatch(s))) {
      return _viaAgotada(a);
    }
    if (a.terminos.isNotEmpty && !RegExp(r'RECONSIDERACI|RECURSO|IMPUGN|RECLAMACI|SANCIONAR|IMPONE').hasMatch(s) ||
        RegExp(r'DESCARGO|IMPUTACION DE CARGOS|INICI\w+[^.;]{0,30}PROCEDIMIENTO').hasMatch(s) ||
        a.tiene(Hecho.requerimiento)) {
      final descargos = RegExp(r'DESCARGO|IMPUTACION DE CARGOS|SANCIONADOR').hasMatch(s);
      _abrir(
        a,
        'cumplir',
        Destino.actora,
        descargos ? 'Presentar los descargos' : 'Cumplir lo requerido por la entidad',
        plantilla: 'Escrito libre',
        escritos: const {
          ClaseEscrito.cumple,
          ClaseEscrito.subsanacion,
          ClaseEscrito.absolucion,
          ClaseEscrito.pruebas,
          ClaseEscrito.pago,
          ClaseEscrito.otro,
        },
        hechos: const {Hecho.archivo, Hecho.viaAgotada, Hecho.pedidoDenegado, Hecho.nulidad}, //
      );
      return;
    }
    if (!adverso || fundado) {
      if (!fundado &&
          !a.alguno(const {
            Hecho.archivo,
            Hecho.audienciaCitada,
            Hecho.presente,
            Hecho.decision,
            Hecho.pedidoConcedido,
            Hecho.elevado,
          }) &&
          RegExp(r'RESOLUCION|\bACTO\b').hasMatch(s)) {
        _recursoAdministrativo(a, s, opcional: true);
      }
      return;
    }
    _recursoAdministrativo(a, s);
  }

  void _recursoAdministrativo(ActoLeido a, String s, {bool opcional = false}) {
    final sufijo = opcional ? ', si es desfavorable' : '';
    const cierran = {Hecho.archivo, Hecho.viaAgotada, Hecho.elevado, Hecho.nulidad};
    if (via == Via.tributario) {
      final yaReclamado = s.contains('RECLAMACI');
      _abrir(
        a,
        yaReclamado ? 'apelar-tributario' : 'reclamar',
        Destino.actora,
        yaReclamado ? 'Apelar ante el Tribunal Fiscal$sufijo' : 'Interponer la reclamación$sufijo',
        ley: yaReclamado ? 'ct-apelacion' : 'ct-reclamacion',
        manda: true,
        opcional: opcional,
        escritos: const {ClaseEscrito.reclamacion, ClaseEscrito.apelacion, ClaseEscrito.reconsideracion},
        hechos: cierran, //
      );
      return;
    }
    final yaReconsiderado = s.contains('RECONSIDERACI');
    _abrir(
      a,
      'recurso-administrativo',
      Destino.actora,
      '${yaReconsiderado ? 'Interponer la apelación administrativa' : 'Interponer reconsideración o apelación administrativa'}$sufijo',
      ley: 'lpag-recurso',
      manda: true,
      opcional: opcional,
      plantilla: yaReconsiderado ? 'Recurso de apelación administrativa' : 'Recurso de reconsideración',
      escritos: const {ClaseEscrito.reconsideracion, ClaseEscrito.apelacion},
      hechos: cierran, //
    );
  }

  void _citar(ActoLeido a, Citacion c, int k) {
    final regla = k == 0 ? 'audiencia' : 'audiencia-${k + 1}';
    const cierran = {..._fin, Hecho.audienciaFrustrada};
    final notas = [?c.reparo, ...notasDeAudiencia(c.clase, via, posicion)];
    if (c.fecha == null) {
      _anadir(
        Deber(
          acto: a,
          regla: regla,
          titulo: 'Averiguar la fecha: ${c.clase.etiqueta.toLowerCase()}',
          para: Destino.ambas,
          tipo: TipoPlazo.tarea,
          fuente: FuentePlazo.propuesta,
          motivo: motivoDe(a),
          vence: calendario.siguienteHabil(DateTime(a.fecha.year, a.fecha.month, a.fecha.day + 1)),
          notas: ['La sumilla cita, pero no trae la fecha: mírala en la resolución y anótala en la agenda.', ...notas],
        ),
        const {},
        const {
          ..._fin,
          Hecho.audienciaFrustrada,
          Hecho.audienciaCitada,
          Hecho.audienciaRealizada,
          Hecho.sentencia,
          Hecho.enDespacho,
        },
      );
      return;
    }
    _anadir(
      Deber(
        acto: a,
        regla: regla,
        titulo: c.clase.etiqueta,
        para: Destino.ambas,
        tipo: TipoPlazo.audiencia,
        fuente: FuentePlazo.citacion,
        motivo: motivoDe(a),
        vence: c.fecha,
        conHora: c.conHora,
        lugar: c.lugar,
        notas: [if (!c.conHora) 'La sumilla no dice la hora: compruébala.', ...notas],
      ),
      const {},
      cierran,
    );
    if (c.clase == ClaseAudiencia.vista) {
      final ley = via.constitucional
          ? 'ncpc-informe-oral'
          : via.civilComun || via.esContencioso || via == Via.ejecucion
          ? 'cpc-informe-oral'
          : null;
      if (ley == null) return;
      _abrir(
        a,
        'informe-oral',
        Destino.ambas,
        'Pedir informe oral para la vista de la causa',
        ley: ley,
        manda: true,
        opcional: true,
        escritos: const {ClaseEscrito.informeOral},
        hechos: const {
          ..._fin,
          Hecho.sentenciaVista,
          Hecho.autoVista,
          Hecho.audienciaRealizada,
          Hecho.audienciaFrustrada,
        }, //
      );
    }
  }

  // --- Etapa ---

  void _avanzar(ActoLeido a) {
    if (a.origen == OrigenActo.nota) return;
    if (a.origen == OrigenActo.escrito) {
      if (etapa == Etapa.inicio && a.escritos.any(const {ClaseEscrito.demanda, ClaseEscrito.contestacion}.contains)) {
        etapa = Etapa.postulatoria;
      }
      if (etapa == Etapa.inicio && a.escritos.contains(ClaseEscrito.denuncia)) {
        etapa = via.esPenal ? Etapa.preliminares : Etapa.tramite;
      }
      return;
    }
    if (a.alguno(const {Hecho.sentencia, Hecho.sentenciaVista, Hecho.autoFinal})) {
      favorecido = switch (a.fallo) {
        Fallo.anula => null,
        _ =>
          a.tiene(Hecho.autoFinal) && !a.tiene(Hecho.sentencia)
              ? (RegExp(r'\bFUNDADA?[^.;]{0,30}CONTRADICCI').hasMatch(a.normal) && !a.normal.contains('INFUNDADA')
                    ? Destino.demandada
                    : Destino.actora)
              : a.fallo == Fallo.confirmaEnParte
              ? favorecido
              : _perdedor(a) == Destino.ambas
              ? Destino.actora
              : _contrario(_perdedor(a)),
      };
    }
    Etapa? nueva;
    void si(Set<Hecho> hs, Etapa e) {
      if (nueva == null && a.alguno(hs)) nueva = e;
    }

    si(const {
      Hecho.abandono,
      Hecho.desistimiento,
      Hecho.sobreseido,
      Hecho.terminacionAnticipada,
      Hecho.noFormaliza,
    }, Etapa.concluido);
    si(const {Hecho.conciliado}, Etapa.concluido);
    if (a.tiene(Hecho.sentencia)) nueva ??= Etapa.sentenciado;
    if (a.tiene(Hecho.archivo)) nueva ??= Etapa.concluido;
    if (a.tiene(Hecho.demandaRechazada)) nueva ??= Etapa.concluido;
    if (a.tiene(Hecho.sentenciaVista)) nueva ??= a.fallo == Fallo.anula ? Etapa.decisoria : Etapa.sentenciaVista;
    si(const {Hecho.casacionConcedida, Hecho.agravioConcedido}, Etapa.casacion);
    if (a.tiene(Hecho.casacionResuelta)) {
      final firme = RegExp(r'\bINFUNDAD|NO CASAR|NO HA(BER|Y) NULIDAD').hasMatch(a.normal);
      if (!firme) favorecido = null;
      nueva ??= firme ? Etapa.ejecucion : Etapa.casacion;
    }
    si(const {Hecho.consultaAprobada, Hecho.supremo}, Etapa.ejecucion);
    if (a.tiene(Hecho.recursoDenegado) &&
        (etapa == Etapa.casacion || etapa == Etapa.sentenciaVista && a.normal.contains('CASACION'))) {
      nueva ??= Etapa.ejecucion;
    }
    si(const {
      Hecho.autoFinal,
      Hecho.ejecucionForzada,
      Hecho.requerimientoPago,
      Hecho.liquidacion,
      Hecho.liquidacionAprobada,
      Hecho.tasacion,
      Hecho.remateConvocado,
      Hecho.remateDesierto,
      Hecho.adjudicado,
    }, Etapa.ejecucion);
    if (a.alguno(const {Hecho.consentida, Hecho.bajada}) &&
        const {Etapa.sentenciado, Etapa.impugnatoria, Etapa.sentenciaVista, Etapa.casacion}.contains(etapa)) {
      nueva ??= Etapa.ejecucion;
    }
    if (a.alguno(const {Hecho.apelacionConcedida, Hecho.elevado}) && etapa == Etapa.sentenciado) {
      nueva ??= Etapa.impugnatoria;
    }
    if (a.citacion?.clase == ClaseAudiencia.vista || a.citacion?.clase == ClaseAudiencia.apelacion) {
      if (etapa.index >= Etapa.sentenciado.index && etapa.index < Etapa.casacion.index) nueva ??= Etapa.impugnatoria;
    }
    // Pasada la sentencia, lo de primera instancia ya no la mueve atrás.
    final decidido = const {
      Etapa.sentenciado,
      Etapa.impugnatoria,
      Etapa.sentenciaVista,
      Etapa.casacion,
      Etapa.ejecucion,
    }.contains(etapa);
    if (nueva == null && (!decidido || a.tiene(Hecho.nulidad))) {
      if (via.esPenal) {
        si(const {Hecho.enjuiciamiento}, Etapa.juicio);
        if (const {ClaseAudiencia.juicio, ClaseAudiencia.lectura}.contains(a.citacion?.clase)) nueva ??= Etapa.juicio;
        si(const {Hecho.acusacion, Hecho.sobreseimientoPedido, Hecho.investigacionConcluida}, Etapa.intermedia);
        if (const {ClaseAudiencia.controlAcusacion, ClaseAudiencia.controlSobreseimiento}.contains(a.citacion?.clase)) {
          nueva ??= Etapa.intermedia;
        }
        si(const {
          Hecho.formalizacion,
          Hecho.prisionPreventiva,
          Hecho.prisionDenegada,
          Hecho.ceseDenegado,
          Hecho.actorCivil,
          Hecho.prorrogaInvestigacion,
          Hecho.instruccion,
        }, Etapa.investigacion);
        si(const {Hecho.preliminares}, Etapa.preliminares);
      } else if (via.administrativa || via == Via.conciliacion || via == Via.notarial) {
        nueva = Etapa.tramite;
      } else {
        si(const {Hecho.enDespacho, Hecho.juzgamientoAnticipado}, Etapa.decisoria);
        si(const {Hecho.audienciaRealizada, Hecho.pruebasAdmitidas, Hecho.pericia}, Etapa.probatoria);
        if (a.citacion?.clase == ClaseAudiencia.pruebas || a.citacion?.clase == ClaseAudiencia.juzgamiento) {
          nueva ??= Etapa.probatoria;
        }
        si(const {Hecho.puntosFijados, Hecho.saneado, Hecho.proponerPuntos}, Etapa.saneamiento);
        si(const {Hecho.medidasProteccion}, Etapa.proteccion);
        si(const {
          Hecho.demandaAdmitida,
          Hecho.demandaInadmisible,
          Hecho.contestacionAdmitida,
          Hecho.rebeldia,
          Hecho.mandatoEjecutivo,
          Hecho.mandatoEjecucion,
          Hecho.excepcionesDeducidas, Hecho.reconvencionAdmitida, Hecho.contestacionInadmisible, //
        }, Etapa.postulatoria);
        // Un dato suelto de la etapa anterior no la hace retroceder.
        if (nueva != null &&
            etapa != Etapa.concluido &&
            !a.tiene(Hecho.nulidad) &&
            nueva!.index < etapa.index &&
            etapa.index <= Etapa.decisoria.index) {
          nueva = null;
        }
      }
    }
    if (nueva == null && etapa == Etapa.inicio && a.hechos.isNotEmpty) nueva = Etapa.tramite;
    if (nueva == null && etapa == Etapa.concluido && a.alguno(const {Hecho.apelacionConcedida})) {
      nueva = Etapa.impugnatoria;
    }
    etapa = nueva ?? etapa;
  }

  // --- Cierre ---

  void _cerrar() {
    for (final (k, d) in deberes.indexed) {
      deberes[k] = _estado(d);
    }
  }

  Deber _estado(Deber d) {
    final i = actos.indexWhere((a) => a.id == d.acto.id);
    final (escritos, hechos) = _cierres[d.clave]!;
    if (d.audiencia && d.tipo == TipoPlazo.audiencia) return _estadoAudiencia(d, i);

    String? quiza;
    for (final a in actos.skip(i + 1)) {
      if (a.origen == OrigenActo.escrito && a.escritos.any(escritos.contains)) {
        final autor = _autorDe(a);
        final suyo = a.propio
            ? d.propio != false
            : autor == null
            ? null
            : d.para == null
            ? null
            : d.para == Destino.ambas
            ? (_nuestro == null ? null : autor == _nuestro)
            : autor == d.para;
        final cual = 'el escrito del ${fmt.fecha(a.fecha)} («${titularDe(a)}»)';
        if (suyo == true) return d.con(estado: EstadoDeber.cumplido, cierre: 'Cumplido con $cual.');
        if (suyo == null) quiza ??= 'Parece cumplido con $cual: la sumilla no dice de quién es, compruébalo.';
      }
      if (a.delOrgano && !_repetidas.contains(a.id) && a.hechos.any(hechos.contains)) {
        return d.con(
          estado: EstadoDeber.superado,
          cierre: 'El proceso siguió: ${titularDe(a).toLowerCase()} (${fmt.fecha(a.fecha)}).',
        );
      }
    }
    // El proceso siguió mucho después: aunque nada lo cierre de forma expresa,
    // ya no es lo que toca.
    final ultimo = actos.lastWhere((a) => a.delOrgano, orElse: () => d.acto);
    final limite = d.vence ?? d.acto.fecha;
    if (ultimo.id != d.acto.id && ultimo.fecha.difference(limite).inDays > 45) {
      return d.con(estado: EstadoDeber.superado, cierre: 'Hay actuados muy posteriores a esa fecha.');
    }
    if (quiza != null) return d.con(estado: EstadoDeber.quizaCumplido, cierre: quiza);
    final vence = d.vence;
    if (vence == null || !vence.isBefore(hoy)) return d;
    if (d.fuente == FuentePlazo.propuesta) return d;
    if (d.porConfirmar) {
      return d.con(
        estado: EstadoDeber.porVerificar,
        cierre:
            'Contado desde la fecha de la resolución venció el ${fmt.fecha(vence)}, pero corre desde la notificación. '
            'Confirma cuándo se notificó.',
      );
    }
    return d.con(estado: EstadoDeber.vencido, cierre: 'No se ve el escrito que lo cumple.');
  }

  Deber _estadoAudiencia(Deber d, int i) {
    final clase = d.acto.citaciones[_indice(d)].clase;
    final cuando = d.vence!;
    for (final a in actos.skip(i + 1)) {
      if (!a.delOrgano || _repetidas.contains(a.id)) continue;
      // Ya se había hecho cuando salió este actuado: no la cambia.
      if (fmt.soloDia(cuando).isBefore(fmt.soloDia(a.fecha))) break;
      final nueva = a.citaciones.where((c) => c.fecha != null && (c.clase == clase || c.reprogramada)).firstOrNull;
      if (nueva != null && clase != ClaseAudiencia.remate) {
        _sustituye[a.id] = d.clave;
        return d.con(
          estado: EstadoDeber.superado,
          cierre: nueva.fecha == cuando
              ? 'La repite ${a.nombre} del ${fmt.fecha(a.fecha)}.'
              : 'Pasó al ${fmt.fecha(nueva.fecha!)}, según ${a.nombre} del ${fmt.fecha(a.fecha)}.',
        );
      }
      if (a.tiene(Hecho.audienciaFrustrada) || a.alguno(_fin)) {
        return d.con(
          estado: EstadoDeber.superado,
          cierre: 'Ya no se realiza: ${titularDe(a).toLowerCase()} (${fmt.fecha(a.fecha)}).',
        );
      }
    }
    final paso = d.conHora ? cuando.isBefore(ahora) : cuando.isBefore(hoy);
    if (!paso) return d;
    return d.con(estado: EstadoDeber.superado, cierre: 'Fue el ${fmt.fecha(cuando)}.');
  }

  int _indice(Deber d) => d.regla == 'audiencia' ? 0 : int.parse(d.regla.substring('audiencia-'.length)) - 1;

  // --- Lo que se sigue de los plazos ajenos y del silencio ---

  void _seguimientos() {
    // La audiencia que sustituye a otra.
    for (final (k, d) in deberes.indexed) {
      if (d.tipo != TipoPlazo.audiencia || !d.audiencia || !d.estado.abierto) continue;
      final previa = _sustituye[d.acto.id];
      if (previa != null) deberes[k] = d.con(reemplaza: previa);
    }

    // Lo que puede pedir quien espera a que venza el plazo del otro.
    for (final d in [...deberes]) {
      if (!d.estado.abierto || d.opcional || d.vence == null || d.fuente == FuentePlazo.citacion) continue;
      if (d.para != Destino.actora && d.para != Destino.demandada) continue;
      final (regla, titulo, base, escritos, hechos) = switch (d.regla) {
        'contestar' when via.civilComun || via.esContencioso || via == Via.alimentos || via == Via.familiaUnico => (
          'rebeldia', 'Pedir que se declare la rebeldía, si no contestó', 'art. 458 CPC',
          const {ClaseEscrito.rebeldia}, const {..._primeraInstancia, ..._contestado}, //
        ),
        'contradecir' => (
          'adelante', 'Pedir que se lleve adelante la ejecución, si no contradijo', 'art. 690-E CPC',
          const {ClaseEscrito.impulso, ClaseEscrito.ejecucion}, const {..._primeraInstancia}, //
        ),
        'apelar-sentencia' when !via.esPenal && !via.administrativa => (
          'consentida', 'Pedir que se declare consentida la sentencia, si no apeló', null,
          const {ClaseEscrito.consentida}, _recurrido, //
        ),
        'pagar' => (
          'apercibimiento', 'Pedir que se haga efectivo el apercibimiento, si no pagó', null,
          const {ClaseEscrito.ejecucion, ClaseEscrito.impulso},
          const {Hecho.archivo, Hecho.conciliado, Hecho.nulidad}, //
        ),
        _ => (null, '', null, const <ClaseEscrito>{}, const <Hecho>{}),
      };
      if (regla == null) continue;
      final v = d.vence!;
      final previo = deberes.length;
      _anadir(
        Deber(
          acto: d.acto,
          regla: regla,
          titulo: titulo,
          para: _contrario(d.para),
          tipo: TipoPlazo.tarea,
          fuente: FuentePlazo.propuesta,
          motivo:
              'El plazo de la otra parte vence el ${fmt.fecha(v)}${d.porConfirmar ? ', contado desde la resolución' : ''}.',
          vence: calendario.siguienteHabil(DateTime(v.year, v.month, v.day + 1)),
          base: base,
          opcional: true,
          porConfirmar: d.porConfirmar,
          plantilla: 'Escrito libre',
        ),
        escritos,
        hechos,
      );
      if (deberes.length > previo) deberes[previo] = _estado(deberes[previo]);
    }
  }

  void _inactividad() {
    if (!via.judicial || etapa == Etapa.concluido || etapa == Etapa.inicio || !e.activo) return;
    final delProceso = actos.where((a) => a.origen != OrigenActo.nota && !_repetidas.contains(a.id)).toList();
    if (delProceso.isEmpty) return;
    final ultimo = delProceso.last;
    final parado = hoy.difference(fmt.soloDia(ultimo.fecha)).inDays;
    // Una audiencia por delante explica la espera.
    if (deberes.any((d) => d.audiencia && d.estado == EstadoDeber.pendiente)) return;

    void sugerir(
      String regla,
      Destino para,
      String titulo,
      String motivo, {
      DateTime? vence,
      bool opcional = true,
      List<String> notas = const [],
      String? base,
    }) {
      _anadir(
        Deber(
          acto: ultimo,
          regla: regla,
          titulo: titulo,
          para: para,
          tipo: TipoPlazo.tarea,
          fuente: FuentePlazo.propuesta,
          motivo: motivo,
          vence: vence ?? calendario.siguienteHabil(hoy),
          base: base,
          opcional: opcional,
          notas: notas,
          plantilla: 'Solicito se expida resolución (impulso procesal)',
        ),
        const {},
        const {},
      );
    }

    // Abandono: cuatro meses sin impulso en primera instancia (arts. 346 y 350 CPC).
    final conAbandono =
        (via.civilComun || via == Via.ejecucion || via == Via.contencioso) &&
        const {Etapa.postulatoria, Etapa.saneamiento, Etapa.probatoria}.contains(etapa);
    if (conAbandono && parado >= 45) {
      final f = ultimo.fecha;
      final fin = DateTime(f.year, f.month + 4, f.day);
      const salvedad = 'No hay abandono si lo pendiente depende del juzgado, ni en los demás casos del art. 350 CPC.';
      final sinMover = 'No hay movimiento desde el ${fmt.fecha(ultimo.fecha)}.';
      if (fin.isAfter(hoy)) {
        sugerir(
          'impulso',
          Destino.actora,
          'Impulsar el proceso antes de que caiga en abandono',
          '$sinMover El abandono se produce a los cuatro meses: el ${fmt.fecha(fin)}.',
          vence: fmt.soloDia(fin),
          opcional: false,
          base: 'art. 346 CPC',
          notas: const [salvedad],
        );
      } else {
        sugerir(
          'impulso',
          Destino.actora,
          'Impulsar el proceso ya: puede estar en abandono',
          '$sinMover Ya pasaron cuatro meses.',
          opcional: false,
          base: 'art. 346 CPC',
          notas: const [salvedad],
        );
        sugerir(
          'abandono',
          Destino.demandada,
          'Pedir que se declare el abandono',
          '$sinMover Ya pasaron cuatro meses.',
          base: 'art. 346 CPC',
          notas: const [salvedad],
        );
      }
      return;
    }

    final espera = switch (via) {
      Via.conocimiento => 50,
      Via.abreviado => 25,
      Via.contencioso => 15,
      _ => null,
    };
    if (etapa == Etapa.decisoria) {
      final desde = actos.lastWhere(
        (a) => a.alguno(const {Hecho.enDespacho, Hecho.juzgamientoAnticipado, Hecho.sentenciaVista}),
        orElse: () => ultimo,
      );
      final habiles = calendario.habilesEntre(desde.fecha, hoy);
      if (habiles > (espera ?? 30)) {
        sugerir(
          'impulso',
          Destino.ambas,
          'Pedir que se expida la sentencia',
          'Está para sentenciar desde el ${fmt.fecha(desde.fecha)} ($habiles días hábiles).',
          notas: [if (espera != null) 'La ley da $espera días hábiles para sentenciar en esta vía.'],
        );
      }
      return;
    }
    if (ultimo.origen == OrigenActo.escrito && parado >= 30) {
      sugerir(
        'impulso',
        Destino.ambas,
        'Pedir que se provea el escrito pendiente',
        'El escrito del ${fmt.fecha(ultimo.fecha)} no tiene respuesta en los actuados.',
        base: 'art. 124 CPC',
      );
    } else if (parado >= 60) {
      sugerir(
        'impulso',
        Destino.ambas,
        'Pedir impulso del proceso',
        'No hay movimiento desde el ${fmt.fecha(ultimo.fecha)}.',
      );
    }
  }

  void _ordenarDeberes() {
    final lejos = DateTime(9999);
    int grupo(Deber d) => !d.estado.abierto
        ? 3
        : d.estado == EstadoDeber.quizaCumplido
        ? 2
        : d.opcional
        ? 1
        : 0;
    final con = [for (final (i, d) in deberes.indexed) (i, d)]
      ..sort((x, y) {
        final g = grupo(x.$2).compareTo(grupo(y.$2));
        if (g != 0) return g;
        // Sin fecha, hay que leerla: va con lo de hoy.
        DateTime dia(Deber d) => d.vence ?? (d.estado.abierto ? hoy : lejos);
        final f = dia(x.$2).compareTo(dia(y.$2));
        return f != 0 ? f : x.$1.compareTo(y.$1);
      });
    deberes
      ..clear()
      ..addAll([for (final (_, d) in con) d]);
  }
}
