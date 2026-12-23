import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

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

  /// La persona cerró la ventana, o algo falló. Se puede reintentar.
  detenido,
  terminado;

  /// Espera algo de la persona en la ventana del CEJ.
  bool get esperaPersona =>
      const {captcha, identidad, identidadLista, verificacion, sinResultados, elegir}.contains(this);

  static FaseCej? desde(Object? s) => switch (s) {
    'captcha' => captcha,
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

  int documentos = 0;

  /// Documentos que no se pudieron traer, con el motivo.
  final List<String> fallidos = [];

  /// Documentos nuevos que quedaron fuera por pasar del máximo.
  int sinTraer = 0;

  bool get sinNovedades => nuevos.isEmpty && estado == null && especialista == null;
}

/// Extensión según el contenido: el CEJ no siempre dice qué archivo entrega.
String? extensionPorContenido(Uint8List b) {
  bool empieza(List<int> firma) =>
      b.length >= firma.length && [for (var i = 0; i < firma.length; i++) b[i] == firma[i]].every((x) => x);
  if (empieza(const [0x25, 0x50, 0x44, 0x46])) return 'pdf';
  if (empieza(const [0x50, 0x4B, 0x03, 0x04])) return 'docx';
  if (empieza(const [0xD0, 0xCF, 0x11, 0xE0])) return 'doc';
  if (empieza(const [0x7B, 0x5C, 0x72, 0x74, 0x66])) return 'rtf';
  if (empieza(const [0xFF, 0xD8, 0xFF])) return 'jpg';
  if (empieza(const [0x89, 0x50, 0x4E, 0x47])) return 'png';
  return null;
}

/// «2026-12-15 Res. TRES AUTO.pdf».
String nombreDocumentoCej(MovimientoCej m, String extension) {
  final res = m.resolucion;
  final nombre = [
    m.fecha.toIso8601String().substring(0, 10),
    if (res != null) res.toLowerCase().startsWith('res') ? res : 'Res. $res',
    m.acto ?? 'Documento',
  ].join(' ');
  return '${nombre.length > 120 ? nombre.substring(0, 120).trimRight() : nombre}.$extension';
}

/// Actualiza desde el CEJ uno o varios expedientes, de uno en uno.
///
/// Por cada uno, el complemento abre el CEJ con el número puesto, la persona
/// escribe el captcha y la página entrega el detalle. Aquí se registra lo
/// nuevo, se guardan sus documentos y se pasa al siguiente.
class ActualizadorCej extends ChangeNotifier {
  ActualizadorCej({
    required this.canal,
    required this.repo,
    required this.cola,
    required this.parteDe,
    this.autorId,
    this.identidad,
    this.conDocumentos = true,
    this.alGuardar,
  }) : assert(cola.isNotEmpty);

  /// Documentos que se traen como mucho por expediente en cada actualización.
  static const maximoDocumentos = 15;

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

  /// Guardar también los archivos de las resoluciones nuevas.
  bool conDocumentos;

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
  Map<int, MovimientoCej> _pedidos = {};

  void iniciar() {
    _escucha ??= canal.mensajes.listen((m) {
      // De uno en uno: un documento puede llegar mientras se guarda otro.
      _trabajo = _trabajo.then((_) => _recibir(m));
    });
    _consultar();
  }

  /// Vuelve a abrir el expediente actual.
  void reintentar() => _consultar();

  /// Pasa al siguiente. Si el actual ya se leyó, solo se dejan sus documentos.
  void saltar() {
    if (_cambios case final c?) {
      if (_pedidos.isNotEmpty) c.fallidos.add('Se dejaron ${_pedidos.length} documentos sin traer.');
      _terminarActual();
    } else {
      _siguiente();
    }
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
    canal.enviar({'tipo': 'cerrar', 'id': _id});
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
        case 'cerrada':
          // Lo leído ya está guardado: solo faltaban documentos.
          if (_cambios case final c?) {
            if (_pedidos.isNotEmpty) c.fallidos.add('Se cerró la ventana antes de traer ${_pedidos.length}.');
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
    var nuevos = const <MovimientoCej>[];
    final novedades = await conAgenda(repo, e.id, autorId: autorId, () async {
      nuevos = await repo.registrarRevisionCej(
        e,
        movimientos: l.movimientos,
        estado: l.situacion,
        especialista: especialista,
        // El nombre que escribió el estudio se respeta; solo se completa si falta.
        organo: e.organo == null ? l.organo : null,
        parte: parte == null || parte.isEmpty ? null : parte,
        autorId: autorId,
      );
    });
    if (_cerrado || id != _id) return;
    final cambios = _cambios = CambiosCej(
      e,
      nuevos: nuevos,
      estado: distintoDelCej(l.situacion, e.cejEstado),
      especialista: especialista,
      archivado: l.archivado && e.activo,
      novedades: novedades,
    );
    alGuardar?.call(e);

    final conArchivo = {
      if (conDocumentos)
        for (final m in nuevos) ?d.documentoDe(m): m,
    };
    if (conArchivo.isEmpty) return _terminarActual();
    _pedidos = Map.fromEntries(conArchivo.entries.take(maximoDocumentos));
    cambios.sinTraer = conArchivo.length - _pedidos.length;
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
    final mov = _pedidos.remove((m['indice'] as num?)?.toInt());
    if (cambios == null || mov == null) return;
    try {
      final datos = m['datos'] as String?;
      if (datos == null) throw ErrorDatos('${m['error'] ?? 'el CEJ no entregó el archivo'}');
      final bytes = base64Decode(datos);
      final ext = extensionPorContenido(bytes);
      if (ext == null) throw const ErrorDatos('el CEJ entregó un archivo de tipo desconocido');
      await repo.subirArchivo(
        expedienteId: cambios.expediente.id,
        nombre: nombreDocumentoCej(mov, ext),
        bytes: bytes,
        categoria: mov.esEscrito ? CategoriaArchivo.escrito : CategoriaArchivo.resolucion,
        fecha: mov.fecha,
        notas: mov.sumilla,
      );
      cambios.documentos++;
      alGuardar?.call(cambios.expediente);
    } catch (e) {
      cambios.fallidos.add(
        '${nombreDocumentoCej(mov, '').replaceFirst(RegExp(r'\.$'), '')}: '
        '${e is ErrorDatos ? e.mensaje : 'no se pudo guardar'}',
      );
    }
    _pasar(FaseCej.documentos);
  }
}

/// Una frase con lo que cambió: «3 movimientos nuevos · 2 documentos».
String resumenCej(CambiosCej c) => [
  switch (c.nuevos.length) {
    0 => 'Sin movimientos nuevos',
    1 => '1 movimiento nuevo',
    final n => '$n movimientos nuevos',
  },
  if (c.documentos > 0) c.documentos == 1 ? '1 documento' : '${c.documentos} documentos',
].join(' · ');
