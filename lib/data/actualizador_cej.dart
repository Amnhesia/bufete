import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/archivos.dart';
import '../core/cej.dart';
import '../core/identidad_cej.dart';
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

  /// Los archivos que se trajeron, cada uno con su movimiento.
  final List<(MovimientoCej, Archivo)> traidos = [];
  int get documentos => traidos.length;

  /// Cuántos actuados tienen archivo en el CEJ; nulo si no se sabe.
  int? ofrecidos;

  /// Documentos que no se pudieron traer, con el motivo.
  final List<String> fallidos = [];

  /// Archivos que siguen en el CEJ: no cabían en esta vez o se dejaron.
  int sinTraer = 0;

  /// La persona desmarcó traer los archivos.
  bool sinPedir = false;

  /// No se vio ningún «Descargar» y nadie confirmó que no lo haya.
  bool sinBoton = false;

  /// Cómo está hecha la página del CEJ, sin datos del expediente: sirve para
  /// corregir el complemento si no reconoce algo.
  String? informe;

  /// Hay archivos que la persona tendría que bajar por su cuenta.
  bool get aMano => fallidos.isNotEmpty;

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
class ActualizadorCej extends ChangeNotifier {
  ActualizadorCej({
    required this.canal,
    required this.repo,
    required this.cola,
    required this.parteDe,
    this.autorId,
    this.identidad,
    this.conDocumentos = true,
    this.dejarAbierta = false,
    this.alGuardar,
    this.sinArchivos,
    this.alConfirmarSinArchivos,
  }) : assert(cola.isNotEmpty);

  /// Archivos que se traen como mucho de una vez: al actualizar un solo
  /// expediente y, por cada uno, al actualizar varios. Los demás siguen
  /// anotados como pendientes y se piden la próxima vez.
  static const maximoDocumentos = 60, maximoEnCola = 15;

  /// Si fallan tantos seguidos, el CEJ dejó de entregarlos: no se insiste.
  static const _fallosSeguidos = 3;

  final CanalCej canal;
  final Repositorio repo;
  final List<Expediente> cola;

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

  int get maximo => cola.length == 1 ? maximoDocumentos : maximoEnCola;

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

  StreamSubscription<Object?>? _escucha;
  String? _id;
  bool _cerrado = false;
  Future<void> _trabajo = Future.value();
  Timer? _espera;
  CambiosCej? _cambios;
  DetalleCej? _leido;
  Map<int, (Actuacion, MovimientoCej)> _pedidos = {};
  int _seguidos = 0;

  /// La persona cerró la ventana del CEJ.
  bool _cerrada = false;

  /// Al terminar, la ventana del CEJ sigue ahí, en el detalle del expediente.
  bool sigueAbierta = false;

  void iniciar() {
    _escucha ??= canal.mensajes.listen((m) {
      // De uno en uno: un documento puede llegar mientras se guarda otro.
      _trabajo = _trabajo.then((_) => _recibir(m));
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
    _espera?.cancel();
    if (_id != null) canal.enviar({'tipo': 'cerrar', 'id': _id});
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
    final n = NumeroCej.leer(actual.autos);
    _cambios = null;
    _pedidos = {};
    documentosPedidos = 0;
    _seguidos = 0;
    _cerrada = false;
    if (n == null) {
      _id = null;
      return _pasar(FaseCej.detenido, 'El expediente no tiene un número del CEJ válido.');
    }
    final id = _id = repo.nuevoId();
    _pasar(FaseCej.abriendo);
    _espera = Timer(const Duration(seconds: 15), () {
      _pasar(FaseCej.abriendo, 'El CEJ está tardando. Si no ves su ventana, recarga esta página y prueba otra vez.');
    });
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

  void _siguiente() {
    if (_cerrado) return;
    if (_indice + 1 < cola.length) {
      _indice++;
      return _consultar();
    }
    if (!sigueAbierta) canal.enviar({'tipo': 'cerrar', 'id': _id});
    _id = null;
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
          if (_cambios == null) await _registrar(m);
        case 'documento':
          await _guardarDocumento(m);
        case 'documentos_fin':
          _terminarActual();
        case 'botones':
          if (_fase == FaseCej.sinBoton) {
            await _pedirArchivos({for (final i in (m['indices'] as List?) ?? const <Object?>[]) (i! as num).toInt()});
          }
        case 'sin_archivos':
          if (_fase == FaseCej.sinBoton) await _confirmarSinArchivos();
        case 'cerrada':
          _cerrada = true;
          // Lo leído ya está guardado: solo faltaban archivos.
          if (_cambios != null) {
            _terminarActual();
          } else {
            _pasar(FaseCej.detenido, 'Se cerró la ventana del CEJ antes de terminar.');
          }
        case 'fallo':
          if (_cambios != null) {
            _cambios!.fallidos.add('${m['detalle']}');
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
    c.sinTraer += _pedidos.length;
    _pedidos = {};
    _siguiente();
  }

  Future<void> _registrar(Map<Object?, Object?> m) async {
    final id = _id;
    final e = actual;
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
    if ('$leido' != '${NumeroCej.leer(e.autos)}') {
      return _pasar(FaseCej.elegir, 'Se abrió el $leido, que es otro expediente. No se guardó nada.');
    }

    _pasar(FaseCej.guardando);
    final especialista = distintoDelCej(l.especialista, e.especialista);
    final parte = (m['parte'] as String?)?.trim();
    // Que no se vea ningún «Descargar» no quiere decir que no lo haya: puede ser
    // que no se reconozca.
    final dudoso = (d.conArchivo?.isEmpty ?? false) && !(sinArchivos?.call(e) ?? false);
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
          ..informe = m['informe'] as String?;
    _leido = d;
    if (dudoso) {
      alGuardar?.call(e);
      // Al actualizar varios no se detiene la cola por esto.
      if (!conDocumentos || cola.length > 1) return _terminarActual();
      _pasar(FaseCej.sinBoton);
      return canal.enviar({'tipo': 'preguntar_boton', 'id': id});
    }
    await _pedirArchivos();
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
      cambios.fallidos.add(error.mensaje);
    }
    if (_cerrado || id != _id) return;
    alGuardar?.call(e);
    if (!conDocumentos || faltan.isEmpty) {
      cambios
        ..sinTraer = faltan.length
        ..sinPedir = faltan.isNotEmpty;
      return _terminarActual();
    }
    final pedidos = {for (final f in faltan) d.documentoDe(f.$2)!: f};
    // El botón que pulsó la persona va primero: si ese funciona, los demás también.
    final orden = {...?indices?.where(pedidos.containsKey), ...pedidos.keys}.take(maximo);
    _pedidos = {for (final i in orden) i: pedidos[i]!};
    cambios.sinTraer = faltan.length - _pedidos.length;
    documentosPedidos = _pedidos.length;
    _pasar(FaseCej.documentos);
    canal.enviar({
      'tipo': 'documentos',
      'id': _id,
      'indices': [..._pedidos.keys],
    });
  }

  Future<void> _guardarDocumento(Map<Object?, Object?> m) async {
    final cambios = _cambios;
    final pedido = _pedidos.remove((m['indice'] as num?)?.toInt());
    if (cambios == null || pedido == null) return;
    final (acto, mov) = pedido;
    try {
      final datos = m['datos'] as String?;
      if (datos == null) throw ErrorDatos('${m['error'] ?? 'el CEJ no entregó el archivo'}');
      final bytes = base64Decode(datos);
      final ext = extensionPorContenido(bytes, m['nombre'] as String? ?? '');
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
      cambios.traidos.add((mov, archivo));
      _seguidos = 0;
      // Si esto falla, la próxima vez se ve que el actuado ya tiene su archivo.
      await repo.marcarArchivoCej(acto.id, ArchivoEnCej.traido).catchError((Object _) {});
      alGuardar?.call(cambios.expediente);
    } catch (e) {
      _seguidos++;
      cambios.fallidos.add(
        '${nombreDocumentoCej(mov, '').replaceFirst(RegExp(r'\.$'), '')}: '
        '${e is ErrorDatos ? e.mensaje : 'no se pudo guardar'}',
      );
      await repo.marcarArchivoCej(acto.id, ArchivoEnCej.fallido).catchError((Object _) {});
      alGuardar?.call(cambios.expediente);
      if (_seguidos >= _fallosSeguidos && _pedidos.isNotEmpty) {
        cambios.fallidos.add('Fallaron $_seguidos seguidos y no se pidieron más.');
        return _terminarActual();
      }
    }
    // Pudo dejarse mientras se guardaba este.
    if (resultados.contains(cambios)) {
      if (!_cerrado) notifyListeners();
    } else {
      _pasar(FaseCej.documentos);
    }
  }
}

/// Una frase con lo que cambió: «3 movimientos nuevos · 2 archivos».
String resumenCej(CambiosCej c) => [
  switch (c.nuevos.length) {
    0 => 'Sin movimientos nuevos',
    1 => '1 movimiento nuevo',
    final n => '$n movimientos nuevos',
  },
  if (c.documentos > 0) c.documentos == 1 ? '1 archivo' : '${c.documentos} archivos',
].join(' · ');
