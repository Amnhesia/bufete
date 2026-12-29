import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/archivos.dart';
import '../core/cej.dart';
import '../core/identidad_cej.dart';
import 'ficha_cej.dart';
import 'lectura_archivos.dart';
import 'modelos.dart';
import 'novedades.dart';
import 'repositorio.dart';

/// Por dónde se habla con el complemento del navegador.
abstract interface class CanalCej {
  Stream<Map<Object?, Object?>> get mensajes;
  void enviar(Map<String, Object?> mensaje);
}

enum FaseCej {
  abriendo,

  /// La persona tiene que escribir el código de la imagen.
  captcha,

  /// El CEJ apagó «Consultar» un momento, como hace después de cada consulta.
  /// El detalle dice qué hacer mientras tanto.
  pausa,

  /// Lleva tanto apagado que quizá haya que recargar la página.
  pausaLarga,

  /// El CEJ pide el documento de quien consulta.
  identidad,

  /// El documento ya está puesto: falta revisarlo y pulsar «Validar».
  identidadLista,
  verificacion,
  sinResultados,

  /// El número exacto no está en la lista de resultados, o se abrió otro.
  elegir,

  /// El CEJ no deja entrar desde esta red (error 403).
  rechazado,
  leyendo,

  /// Se leyó un expediente que no está en la aplicación: falta decir quién es el
  /// cliente para guardarlo. El detalle dice por qué no se pudo guardar.
  nuevo,
  guardando,
  documentos,

  /// No se ve ningún «Descargar»: la persona dice si lo hay y cuál es.
  sinBoton,

  /// La persona cerró la ventana, o algo falló. Se puede reintentar.
  detenido,
  terminado;

  /// Espera algo de la persona en la ventana del CEJ.
  bool get esperaPersona => const {
    captcha,
    pausa,
    pausaLarga,
    identidad,
    identidadLista,
    verificacion,
    sinResultados,
    elegir,
    sinBoton,
  }.contains(this);

  static FaseCej? desde(Object? s) => switch (s) {
    'captcha' => captcha,
    'pausa' => pausa,
    'pausa_larga' => pausaLarga,
    'identidad' => identidad,
    'identidad_lista' => identidadLista,
    'verificacion' => verificacion,
    'sin_resultados' => sinResultados,
    'elegir' => elegir,
    'rechazado' => rechazado,
    'leyendo' => leyendo,
    _ => null,
  };
}

/// Lo que cambió en un expediente.
class CambiosCej {
  CambiosCej(
    this.expediente, {
    this.nuevos = const [],
    this.estado,
    this.especialista,
    this.archivado = false,
    this.novedades = const Novedades(),
  });

  /// Tal como estaba antes de actualizarlo.
  final Expediente expediente;
  final List<MovimientoCej> nuevos;

  /// Situación según el CEJ, si es distinta de la que constaba.
  final String? estado;
  final String? especialista;

  /// El CEJ lo da por archivado o concluido y aquí sigue en curso.
  final bool archivado;

  /// Qué significa lo nuevo y qué se marcó en la agenda.
  Novedades novedades;

  /// Se están leyendo sus archivos, para saber lo que la sumilla no dice.
  bool leyendo = false;

  /// Los archivos que se trajeron, cada uno con su movimiento.
  final List<(MovimientoCej, Archivo)> traidos = [];
  int get documentos => traidos.length;

  /// Cuántos actuados tienen archivo en el CEJ; nulo si no se sabe.
  int? ofrecidos;

  /// Por qué no llegó el archivo de un movimiento.
  final Map<MovimientoCej, String> sinLlegar = {};

  /// Lo que falló sin ser de un movimiento en particular.
  final List<String> avisos = [];

  /// Documentos que no se pudieron traer, con el motivo.
  List<String> get fallidos => [
    for (final MapEntry(:key, :value) in sinLlegar.entries)
      '${nombreDocumentoCej(key, '').replaceFirst(RegExp(r'\.$'), '')}: $value',
    ...avisos,
  ];

  /// Los que el navegador dejó en la carpeta de descargas, por el nombre con el
  /// que quedaron: falta que la persona los elija.
  final Map<String, (Actuacion, MovimientoCej)> enComputadora = {};

  /// Archivos que siguen en el CEJ: no cabían en esta vez o se dejaron.
  final Set<MovimientoCej> porTraer = {};
  int get sinTraer => porTraer.length;

  /// Recuadros del CEJ que no se entendieron: sus movimientos no constan.
  int sinLeer = 0;

  /// La persona desmarcó traer los archivos.
  bool sinPedir = false;

  /// No se vio ningún «Descargar» y nadie confirmó que no lo haya.
  bool sinBoton = false;

  /// Cómo está hecha la página del CEJ, sin datos del expediente: sirve para
  /// corregir el complemento si no reconoce algo.
  String? informe;

  /// Hay archivos que la persona tendría que bajar por su cuenta.
  bool get aMano => fallidos.isNotEmpty;

  void _llego(MovimientoCej m) {
    sinLlegar.remove(m);
    porTraer.remove(m);
  }

  bool get sinNovedades => nuevos.isEmpty && estado == null && especialista == null && documentos == 0;
}

/// Extensión según el contenido: el CEJ no siempre dice qué archivo entrega.
/// Si no se reconoce, o es un ZIP (como los .docx y .xlsx), vale la del
/// [nombre] que le puso el CEJ, si se admite.
String? extensionPorContenido(Uint8List b, [String nombre = '']) {
  final suya = tipoMime(nombre) == null ? null : extensionDe(nombre);
  bool empieza(List<int> firma) =>
      b.length >= firma.length && [for (var i = 0; i < firma.length; i++) b[i] == firma[i]].every((x) => x);
  // Un PDF puede traer algo delante.
  if (latin1.decode(b.length > 1024 ? Uint8List.sublistView(b, 0, 1024) : b).contains('%PDF-')) return 'pdf';
  if (empieza(const [0x50, 0x4B, 0x03, 0x04])) return suya ?? 'docx';
  if (empieza(const [0xD0, 0xCF, 0x11, 0xE0])) return suya == 'xls' ? 'xls' : 'doc';
  if (empieza(const [0x7B, 0x5C, 0x72, 0x74, 0x66])) return 'rtf';
  if (empieza(const [0xFF, 0xD8, 0xFF])) return 'jpg';
  if (empieza(const [0x89, 0x50, 0x4E, 0x47])) return 'png';
  return b.isEmpty ? null : suya;
}

/// Actualiza desde el CEJ uno o varios expedientes, de uno en uno.
///
/// Por cada uno, el complemento abre el CEJ con el número puesto, la persona
/// escribe el captcha y la página entrega el detalle. Aquí se registra lo
/// nuevo, se pone en cada actuado el archivo que le falte y se pasa al
/// siguiente.
///
/// Con [ActualizadorCej.agregar] no hay expediente todavía: el CEJ se abre en
/// blanco, la persona busca el que quiera y, al abrir su detalle, se ofrece su
/// [ficha] para guardarlo.
class ActualizadorCej extends ChangeNotifier {
  ActualizadorCej({
    required this.canal,
    required this.repo,
    required List<Expediente> cola,
    required this.parteDe,
    this.autorId,
    this.identidad,
    this.conDocumentos = true,
    this.dejarAbierta = false,
    this.alGuardar,
    this.sinArchivos,
    this.alConfirmarSinArchivos,
  }) : assert(cola.isNotEmpty),
       agrega = false,
       cola = [...cola];

  ActualizadorCej.agregar({
    required this.canal,
    required this.repo,
    this.autorId,
    this.identidad,
    this.conDocumentos = true,
    this.alGuardar,
    this.alConfirmarSinArchivos,
  }) : agrega = true,
       cola = [],
       dejarAbierta = false,
       sinArchivos = null,
       parteDe = _sinParte;

  static String _sinParte(Expediente e) => e.cejParte ?? '';

  /// Archivos que se traen como mucho de una vez: al actualizar un solo
  /// expediente y, por cada uno, al actualizar varios. Los demás siguen
  /// anotados como pendientes y se piden la próxima vez.
  static const maximoDocumentos = 60, maximoEnCola = 15;

  /// Si fallan tantos seguidos, el CEJ dejó de entregarlos: no se insiste.
  static const _fallosSeguidos = 3;

  final CanalCej canal;
  final Repositorio repo;

  /// Se busca un expediente para agregarlo; la [cola] está vacía hasta que se
  /// guarda.
  final bool agrega;
  final List<Expediente> cola;

  /// El que se leyó y aún no está en la aplicación.
  FichaCej? ficha;

  /// El que se iba a agregar ya estaba: se actualizó.
  bool yaEstaba = false;

  /// El detalle leído, mientras se decide si se guarda.
  Map<Object?, Object?>? _sinGuardar;

  /// Con qué se rellena la casilla «Parte» del CEJ.
  final String Function(Expediente e) parteDe;
  final String? autorId;

  /// Documento de quien consulta, si lo guardó en este navegador.
  final IdentidadCej? Function()? identidad;

  /// Avisa de que un expediente quedó guardado.
  final void Function(Expediente e)? alGuardar;

  /// La persona ya dijo que ese expediente no tiene «Descargar» en el CEJ.
  final bool Function(Expediente e)? sinArchivos;
  final void Function(Expediente e)? alConfirmarSinArchivos;

  /// Traer también los archivos que falten en los actuados.
  bool conDocumentos;

  /// Al terminar, la ventana del CEJ se queda abierta para mirarla.
  final bool dejarAbierta;

  /// Cómo está hecha la página del expediente actual.
  String? get informe => _cambios?.informe;

  int get maximo => cola.length <= 1 ? maximoDocumentos : maximoEnCola;

  @visibleForTesting
  String? get idConsulta => _id;

  int _indice = 0;
  int get indice => _indice;
  Expediente get actual => cola[_indice];

  FaseCej _fase = FaseCej.abriendo;
  FaseCej get fase => _fase;

  /// Explicación de la fase: por qué se detuvo, qué casilla falta…
  String? detalle;

  int documentosPedidos = 0;
  int get documentosTraidos => documentosPedidos - _pedidos.length;
  final resultados = <CambiosCej>[];

  StreamSubscription<Object?>? _escucha, _lecturas;
  String? _id;
  bool _cerrado = false;
  Future<void> _trabajo = Future.value();
  Timer? _espera;
  CambiosCej? _cambios;
  DetalleCej? _leido;
  Map<int, (Actuacion, MovimientoCej)> _pedidos = {};

  /// Los que faltan, pedidos o no, por la posición de su recuadro.
  Map<int, (Actuacion, MovimientoCej)> _faltan = {};
  int _seguidos = 0;

  /// La persona cerró la ventana del CEJ.
  bool _cerrada = false;
  bool get ventanaCerrada => _cerrada;

  /// Al terminar, la ventana del CEJ sigue ahí, en el detalle del expediente:
  /// lo que la persona baje en ella se guarda igual en su actuado.
  bool sigueAbierta = false;

  void iniciar() {
    _escucha ??= canal.mensajes.listen((m) {
      // De uno en uno: un documento puede llegar mientras se guarda otro.
      _trabajo = _trabajo.then((_) => _recibir(m));
    });
    _lecturas ??= lecturasHechas.listen((l) {
      final (de, id, n) = l;
      final c = {...resultados, ?_cambios}.where((c) => c.expediente.id == id).lastOrNull;
      if (c == null || !identical(de, repo)) return;
      c.novedades = c.novedades.mas(n);
      if (!_cerrado) notifyListeners();
    });
    _consultar();
  }

  /// Vuelve a abrir el expediente actual.
  void reintentar() => _consultar();

  /// Pasa al siguiente. Si el actual ya se leyó, solo se dejan los archivos
  /// que faltan.
  void saltar() => _cambios == null ? _siguiente() : _terminarActual();

  /// La persona confirma que el expediente no tiene «Descargar» en el CEJ: no
  /// se le pregunta más.
  void noTieneArchivos() {
    _trabajo = _trabajo.then((_) => _fase == FaseCej.sinBoton ? _confirmarSinArchivos() : null);
  }

  Future<void> _confirmarSinArchivos() {
    alConfirmarSinArchivos?.call(actual);
    return _pedirArchivos(const {});
  }

  /// Escribe el documento guardado en la ventana del CEJ que lo pide.
  void ponerIdentidad() {
    if (identidad?.call() case final d?) canal.enviar({'tipo': 'identidad', 'id': _id, 'datos': d.toMap()});
  }

  /// Trae al frente la ventana del CEJ.
  void mostrarVentana() => canal.enviar({'tipo': 'mostrar', 'id': _id});

  @override
  void dispose() {
    _cerrado = true;
    _escucha?.cancel();
    _lecturas?.cancel();
    _espera?.cancel();
    if (_id != null && !sigueAbierta) canal.enviar({'tipo': 'cerrar', 'id': _id});
    super.dispose();
  }

  void _pasar(FaseCej fase, [String? detalle]) {
    if (_cerrado) return;
    _espera?.cancel();
    _fase = fase;
    this.detalle = detalle;
    notifyListeners();
  }

  void _consultar() {
    _cambios = null;
    _leido = null;
    _pedidos = {};
    _faltan = {};
    documentosPedidos = 0;
    _seguidos = 0;
    _cerrada = false;
    ficha = null;
    _sinGuardar = null;
    if (cola.isEmpty) {
      _id = repo.nuevoId();
      _pasar(FaseCej.abriendo);
      _avisarSiTarda();
      return canal.enviar({'tipo': 'consultar', 'id': _id, 'libre': true});
    }
    final n = NumeroCej.leer(actual.autos);
    if (n == null) {
      _id = null;
      return _pasar(FaseCej.detenido, 'El expediente no tiene un número del CEJ válido.');
    }
    final id = _id = repo.nuevoId();
    _pasar(FaseCej.abriendo);
    _avisarSiTarda();
    canal.enviar({
      'tipo': 'consultar',
      'id': id,
      'numero': {
        'expediente': n.numero,
        'anio': n.anio,
        'incidente': n.incidente,
        'distrito': n.distrito,
        'organo': n.organo,
        'especialidad': n.especialidad,
        'juzgado': n.juzgado,
      },
      'parte': parteDe(actual),
    });
  }

  void _avisarSiTarda() => _espera = Timer(const Duration(seconds: 15), () {
    _pasar(FaseCej.abriendo, 'El CEJ está tardando. Si no ves su ventana, recarga esta página y prueba otra vez.');
  });

  /// Guarda el expediente de la [ficha] con lo que devuelva [crear] y sigue como
  /// con cualquier otro: movimientos, agenda y archivos.
  void guardarNuevo(Future<Expediente> Function() crear) {
    _trabajo = _trabajo.then((_) async {
      final m = _sinGuardar;
      if (_fase != FaseCej.nuevo || m == null) return;
      final id = _id;
      _pasar(FaseCej.guardando);
      try {
        final e = await crear();
        cola.add(e);
        alGuardar?.call(e);
      } on ErrorDatos catch (e) {
        return _pasar(FaseCej.nuevo, e.mensaje);
      } catch (e) {
        return _pasar(FaseCej.nuevo, 'No se pudo guardar: $e');
      }
      if (_cerrado || id != _id) return;
      try {
        await _registrar(m);
      } catch (e) {
        _pasar(FaseCej.detenido, e is ErrorDatos ? e.mensaje : 'El expediente se guardó, pero no sus movimientos: $e');
      }
    });
  }

  void _siguiente() {
    if (_cerrado) return;
    if (_indice + 1 < cola.length) {
      _indice++;
      return _consultar();
    }
    if (!sigueAbierta) {
      canal.enviar({'tipo': 'cerrar', 'id': _id});
      _id = null;
    }
    _pasar(FaseCej.terminado);
  }

  Future<void> _recibir(Map<Object?, Object?> m) async {
    // Lo de una consulta anterior ya no interesa.
    if (_cerrado || _id == null || m['id'] != _id) return;
    try {
      switch (m['tipo']) {
        case 'fase':
          final f = FaseCej.desde(m['fase']);
          if (f == null || _cambios != null) return;
          _pasar(f, m['detalle'] as String?);
          if (f == FaseCej.identidad) ponerIdentidad();
        case 'detalle':
          if (_cambios == null) {
            await _registrar(m);
          } else if (_fase == FaseCej.terminado && _faltan.isNotEmpty) {
            // Volvió al detalle, por ejemplo tras una verificación del CEJ.
            canal.enviar({
              'tipo': 'documentos',
              'id': _id,
              'indices': [..._faltan.keys.take(maximo)],
            });
          }
        case 'documento':
          await _guardarDocumento(m);
        case 'documentos_fin':
          _ponerInforme(m['informe']);
          _terminarActual();
        case 'botones':
          if (_fase == FaseCej.sinBoton) {
            await _pedirArchivos({for (final i in (m['indices'] as List?) ?? const <Object?>[]) (i! as num).toInt()});
          }
        case 'sin_archivos':
          if (_fase == FaseCej.sinBoton) await _confirmarSinArchivos();
        case 'cerrada':
          _cerrada = true;
          if (_fase == FaseCej.terminado) {
            sigueAbierta = false;
            _id = null;
            return notifyListeners();
          }
          // Lo leído ya está guardado: solo faltaban archivos.
          if (_cambios != null) {
            _terminarActual();
          } else if (_fase == FaseCej.nuevo) {
            // Ya está leído: se puede guardar igual, sin los archivos.
            notifyListeners();
          } else {
            _pasar(FaseCej.detenido, 'Se cerró la ventana del CEJ antes de terminar.');
          }
        case 'fallo':
          if (_cambios != null) {
            if (_fase == FaseCej.terminado) return;
            _cambios!.avisos.add('${m['detalle']}');
            _terminarActual();
          } else {
            _pasar(FaseCej.detenido, '${m['detalle']}');
          }
      }
    } on ErrorDatos catch (e) {
      _pasar(FaseCej.detenido, e.mensaje);
    } catch (e) {
      _pasar(FaseCej.detenido, 'No se pudo leer lo que envió el CEJ: $e');
    }
  }

  void _terminarActual() {
    final c = _cambios;
    if (c == null || resultados.contains(c)) return;
    resultados.add(c);
    // Si algo no llegó, sigue abierta para que la persona lo baje ahí mismo.
    sigueAbierta = !_cerrada && (dejarAbierta || cola.length == 1 && c.aMano);
    if (sigueAbierta && _pedidos.isNotEmpty) canal.enviar({'tipo': 'parar', 'id': _id});
    // Sin nada que bajar, el aviso al pie del CEJ pasa a «Listo».
    if (sigueAbierta && documentosPedidos == 0) {
      canal.enviar({'tipo': 'documentos', 'id': _id, 'indices': const <int>[]});
    }
    c.porTraer.addAll([for (final (_, m) in _pedidos.values) m]);
    _pedidos = {};
    unawaited(_leerArchivos(c));
    _siguiente();
  }

  /// Lo que la sumilla no dice se busca en los archivos, mientras se sigue con
  /// el siguiente expediente. Si falla, se leerán al abrir el suyo.
  Future<void> _leerArchivos(CambiosCej c) async {
    c.leyendo = true;
    try {
      if (await leerArchivos(repo, c.expediente.id, autorId: autorId) != null) alGuardar?.call(c.expediente);
    } on Object catch (e) {
      debugPrint('No se pudieron leer los archivos: $e');
    }
    c.leyendo = false;
    if (!_cerrado) notifyListeners();
  }

  Future<void> _registrar(Map<Object?, Object?> m) async {
    final id = _id;
    final d = leerDetalleCej(
      cabecera: m['cabecera'] as String? ?? '',
      pagina: m['pagina'] as String? ?? '',
      bloques: [
        for (final b
            in (m['movimientos'] as List?)?.whereType<Map<Object?, Object?>>() ?? const <Map<Object?, Object?>>[])
          (texto: b['texto'] as String? ?? '', documento: b['documento'] == true),
      ],
    );
    final l = d.lectura;

    // Nada se guarda sin comprobar que es el mismo expediente.
    final leido = NumeroCej.leer(l.expediente) ?? NumeroCej.leer(m['codigo'] as String?);
    if (leido == null || l.vacia) {
      return _pasar(
        FaseCej.detenido,
        'No se reconoció el detalle del CEJ. Prueba otra vez; si se repite, usa «Pegar movimientos».',
      );
    }
    if (cola.isEmpty) {
      final numero = '$leido';
      final suyo = (await repo.expedientes()).where((x) => '${NumeroCej.leer(x.autos)}' == numero).firstOrNull;
      if (_cerrado || id != _id) return;
      if (suyo == null) {
        final parte = (m['parte'] as String?)?.trim() ?? '';
        _sinGuardar = m;
        ficha = FichaCej(
          leido,
          d,
          partes: leerPartesCej(m['partes'] as String? ?? ''),
          buscado: parte.isEmpty ? null : parte,
        );
        return _pasar(FaseCej.nuevo);
      }
      cola.add(suyo);
      yaEstaba = true;
    }
    final e = actual;
    if ('$leido' != '${NumeroCej.leer(e.autos)}') {
      return _pasar(FaseCej.elegir, 'Se abrió el $leido, que es otro expediente. No se guardó nada.');
    }

    _pasar(FaseCej.guardando);
    final especialista = distintoDelCej(l.especialista, e.especialista);
    final parte = (m['parte'] as String?)?.trim();
    // Que no se vea ningún «Descargar» no quiere decir que no lo haya: puede ser
    // que no se reconozca.
    final hayBoton = (d.conArchivo?.isNotEmpty ?? false) || d.sinLeer.any((b) => b.documento);
    final dudoso = d.conArchivo != null && !hayBoton && !(sinArchivos?.call(e) ?? false);
    final conArchivo = dudoso ? null : d.conArchivo;
    var nuevos = const <MovimientoCej>[];
    final novedades = await conAgenda(repo, e.id, autorId: autorId, () async {
      nuevos = await repo.registrarRevisionCej(
        e,
        movimientos: l.movimientos,
        conArchivo: conArchivo,
        estado: l.situacion,
        especialista: especialista,
        // El nombre que escribió el estudio se respeta; solo se completa si falta.
        organo: e.organo == null ? l.organo : null,
        parte: parte == null || parte.isEmpty ? null : parte,
        autorId: autorId,
      );
    });
    if (_cerrado || id != _id) return;
    _cambios =
        CambiosCej(
            e,
            nuevos: nuevos,
            estado: distintoDelCej(l.situacion, e.cejEstado),
            especialista: especialista,
            archivado: l.archivado && e.activo,
            novedades: novedades,
          )
          ..sinBoton = dudoso
          ..sinLeer = d.sinLeer.length;
    _leido = d;
    _ponerInforme(m['informe']);
    if (dudoso) {
      alGuardar?.call(e);
      // Al actualizar varios no se detiene la cola por esto.
      if (!conDocumentos || cola.length > 1 || _cerrada) return _terminarActual();
      _pasar(FaseCej.sinBoton);
      return canal.enviar({'tipo': 'preguntar_boton', 'id': id});
    }
    await _pedirArchivos();
  }

  /// El informe del complemento, con las etiquetas de los recuadros que no se
  /// entendieron. Sin ningún dato del expediente.
  void _ponerInforme(Object? informe) {
    if (informe is! String) return;
    _cambios?.informe = [
      informe,
      for (final b in _leido?.sinLeer.take(3) ?? const <BloqueCej>[]) '--- Sin leer: ${etiquetasDe(b.texto)}',
    ].join('\n');
  }

  /// Pide los archivos que falten en los actuados, no solo los de lo nuevo:
  /// también los que quedaron pendientes otras veces. [indices] son los
  /// recuadros con botón, si los dijo la persona.
  Future<void> _pedirArchivos([Set<int>? indices]) async {
    final id = _id;
    final cambios = _cambios!;
    final e = cambios.expediente;
    final d = indices == null ? _leido! : _leido!.conBotonEn(indices);
    final conArchivo = d.conArchivo;
    cambios
      ..ofrecidos = conArchivo?.length
      ..sinBoton = false;
    var faltan = const <(Actuacion, MovimientoCej)>[];
    try {
      if (conArchivo != null) faltan = await repo.archivosPorTraer(e.id, d.lectura.movimientos, conArchivo);
    } on ErrorDatos catch (error) {
      cambios.avisos.add(error.mensaje);
    }
    if (_cerrado || id != _id) return;
    final pedidos = {for (final f in faltan) d.documentoDe(f.$2)!: f};
    _faltan = {...pedidos};
    alGuardar?.call(e);
    if (!conDocumentos || faltan.isEmpty || _cerrada) {
      cambios
        ..porTraer.addAll([for (final (_, m) in faltan) m])
        ..sinPedir = faltan.isNotEmpty && !_cerrada;
      return _terminarActual();
    }
    // El botón que pulsó la persona va primero: si ese funciona, los demás también.
    final orden = {...?indices?.where(pedidos.containsKey), ...pedidos.keys}.take(maximo);
    _pedidos = {for (final i in orden) i: pedidos[i]!};
    cambios.porTraer.addAll([
      for (final MapEntry(:key, :value) in pedidos.entries)
        if (!_pedidos.containsKey(key)) value.$2,
    ]);
    documentosPedidos = _pedidos.length;
    _pasar(FaseCej.documentos);
    canal.enviar({
      'tipo': 'documentos',
      'id': _id,
      'indices': [..._pedidos.keys],
    });
  }

  /// El actuado del recuadro [indice], si le falta su archivo. La persona puede
  /// bajar uno que no se había pedido, o cuyo botón no se reconoció.
  Future<(Actuacion, MovimientoCej)?> _actuadoDe(int indice) async {
    if (_faltan[indice] case final f?) return f;
    final leido = _leido;
    if (leido == null) return null;
    if (!leido.origen.containsValue(indice)) throw const ErrorDatos('no se entendió ese movimiento del CEJ');
    final d = leido.conBotonEn({...leido.conDocumento, indice});
    final faltan = await repo.archivosPorTraer(
      _cambios!.expediente.id,
      d.lectura.movimientos,
      d.conArchivo ?? const {},
    );
    return faltan.where((f) => d.documentoDe(f.$2) == indice).firstOrNull;
  }

  Future<void> _guardarDocumento(Map<Object?, Object?> m) async {
    final cambios = _cambios;
    final indice = (m['indice'] as num?)?.toInt();
    if (cambios == null || indice == null) return;
    final id = _id;
    final esperado = _pedidos.remove(indice);
    // Para que lo cuente en la ventana del CEJ.
    void contestar([Map<String, Object?> r = const {}]) =>
        canal.enviar({'tipo': 'guardado', 'id': id, 'indice': indice, 'ok': r['error'] == null, ...r});

    final (Actuacion, MovimientoCej)? pedido;
    try {
      pedido = esperado ?? await _actuadoDe(indice);
    } on ErrorDatos catch (e) {
      return contestar({'error': e.mensaje});
    }
    if (pedido == null) return contestar({'ya': true});
    final (acto, mov) = pedido;
    try {
      if (m['disco'] case final String nombre) {
        cambios.enComputadora[_claveNombre(nombre)] = pedido;
        cambios._llego(mov);
        _seguidos = 0;
        contestar();
      } else {
        final datos = m['datos'] as String?;
        if (datos == null) throw ErrorDatos('${m['error'] ?? 'el CEJ no entregó el archivo'}');
        await _ponerEnActuado(cambios, pedido, base64Decode(datos), m['nombre'] as String? ?? '');
        _faltan.remove(indice);
        _seguidos = 0;
        contestar();
      }
    } catch (e) {
      final motivo = e is ErrorDatos ? e.mensaje : 'no se pudo guardar';
      if (m['error'] == null) contestar({'error': motivo});
      _seguidos++;
      cambios
        ..porTraer.remove(mov)
        ..sinLlegar[mov] = motivo;
      await repo.marcarArchivoCej(acto.id, ArchivoEnCej.fallido).catchError((Object _) {});
      alGuardar?.call(cambios.expediente);
      if (_seguidos >= _fallosSeguidos && _pedidos.isNotEmpty) {
        cambios.avisos.add('Fallaron $_seguidos seguidos y no se pidieron más.');
        return _terminarActual();
      }
    }
    // Pudo dejarse mientras se guardaba este, o bajarlo la persona después.
    if (resultados.contains(cambios)) {
      if (!_cerrado) notifyListeners();
      if (m['datos'] != null) unawaited(_leerArchivos(cambios));
    } else {
      _pasar(FaseCej.documentos);
    }
  }

  Future<void> _ponerEnActuado(
    CambiosCej cambios,
    (Actuacion, MovimientoCej) pedido,
    Uint8List bytes,
    String nombre,
  ) async {
    final (acto, mov) = pedido;
    final ext = extensionPorContenido(bytes, nombre);
    if (ext == null) throw const ErrorDatos('el CEJ entregó un archivo de tipo desconocido');
    final archivo = await repo.subirArchivo(
      expedienteId: cambios.expediente.id,
      nombre: nombreDocumentoCej(mov, ext),
      bytes: bytes,
      categoria: mov.esEscrito ? CategoriaArchivo.escrito : CategoriaArchivo.resolucion,
      fecha: mov.fecha,
      notas: mov.sumilla,
      actuacionId: acto.id,
    );
    cambios
      ..traidos.add((mov, archivo))
      .._llego(mov);
    // Si esto falla, la próxima vez se ve que el actuado ya tiene su archivo.
    await repo.marcarArchivoCej(acto.id, ArchivoEnCej.traido).catchError((Object _) {});
    alGuardar?.call(cambios.expediente);
  }

  /// Pone en su actuado los [archivos] que la persona eligió de su carpeta de
  /// descargas. Devuelve los que no son de ninguno, o por qué no se guardaron.
  Future<List<String>> adjuntarDescargados(
    CambiosCej cambios,
    List<({String nombre, Uint8List bytes})> archivos,
  ) async {
    final dudas = <String>[];
    for (final a in archivos) {
      final clave = _claveNombre(a.nombre);
      final pedido = cambios.enComputadora[clave];
      if (pedido == null) {
        dudas.add('${a.nombre}: no es de los que se acaban de descargar');
        continue;
      }
      try {
        await _ponerEnActuado(cambios, pedido, a.bytes, a.nombre);
        cambios.enComputadora.remove(clave);
        _faltan.removeWhere((_, f) => f.$1.id == pedido.$1.id);
      } catch (e) {
        dudas.add('${a.nombre}: ${e is ErrorDatos ? e.mensaje : 'no se pudo guardar'}');
      }
    }
    if (!_cerrado) notifyListeners();
    unawaited(_leerArchivos(cambios));
    return dudas;
  }
}

/// El nombre sin extensión ni el « (1)» que añade el navegador al repetirse.
String _claveNombre(String nombre) =>
    nombre.replaceFirst(RegExp(r'\.\w{1,5}$'), '').replaceFirst(RegExp(r'\s*\(\d+\)$'), '').toLowerCase();

/// Una frase con lo que cambió: «3 movimientos nuevos · 2 archivos».
String resumenCej(CambiosCej c) => [
  switch (c.nuevos.length) {
    0 => 'Sin movimientos nuevos',
    1 => '1 movimiento nuevo',
    final n => '$n movimientos nuevos',
  },
  if (c.documentos > 0) c.documentos == 1 ? '1 archivo' : '${c.documentos} archivos',
].join(' · ');
