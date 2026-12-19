import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../data/modelos.dart';

/// Datos que devuelve la consulta de un DNI o un RUC.
class Identidad {
  const Identidad({
    required this.tipo,
    required this.numero,
    required this.nombre,
    this.domicilio,
    this.estado,
    this.condicion,
  });

  final TipoDocumento tipo;
  final String numero;

  /// Nombres y apellidos, o razón social.
  final String nombre;

  /// Domicilio fiscal (solo RUC; el del DNI se escribe a mano).
  final String? domicilio;
  final String? estado;
  final String? condicion;

  /// Para avisar de un RUC dado de baja o no habido.
  String? get advertencia {
    final avisos = [
      if (estado != null && estado!.toUpperCase() != 'ACTIVO') 'estado $estado',
      if (condicion != null && condicion!.toUpperCase() != 'HABIDO') 'condición $condicion',
    ];
    return avisos.isEmpty ? null : 'Contribuyente con ${avisos.join(' y ')}';
  }
}

class ErrorConsulta implements Exception {
  const ErrorConsulta(this.mensaje);
  final String mensaje;

  @override
  String toString() => mensaje;
}

String? validarDocumento(TipoDocumento tipo, String numero) {
  final n = numero.trim();
  if (n.isEmpty) return null;
  return switch (tipo) {
    TipoDocumento.dni when !RegExp(r'^\d{8}$').hasMatch(n) => 'El DNI tiene 8 dígitos',
    TipoDocumento.ruc when !RegExp(r'^(10|15|16|17|20)\d{9}$').hasMatch(n) => 'RUC no válido',
    TipoDocumento.ruc when !rucValido(n) => 'El dígito verificador no cuadra',
    _ => null,
  };
}

/// Módulo 11 de SUNAT.
bool rucValido(String ruc) {
  if (!RegExp(r'^\d{11}$').hasMatch(ruc)) return false;
  const pesos = [5, 4, 3, 2, 7, 6, 5, 4, 3, 2];
  var suma = 0;
  for (var i = 0; i < 10; i++) {
    suma += int.parse(ruc[i]) * pesos[i];
  }
  final dv = (11 - suma % 11) % 10;
  return dv == int.parse(ruc[10]);
}

/// Conexión con el servicio de consultas (RomSystems). Se guarda solo en este
/// navegador: el token no viaja a la base de datos ni al repositorio.
class ConfigConsulta {
  const ConfigConsulta({this.urlDni = '', this.urlRuc = '', this.token = ''});

  /// Plantillas de URL. `{numero}` se sustituye por el documento y `{token}`
  /// por el token; si no aparece `{token}`, va en la cabecera Authorization.
  final String urlDni;
  final String urlRuc;
  final String token;

  bool get configurada => urlDni.isNotEmpty || urlRuc.isNotEmpty;

  static const _clave = 'bufete.consulta';

  factory ConfigConsulta.leer(SharedPreferences prefs) {
    final raw = prefs.getString(_clave);
    if (raw == null) return const ConfigConsulta();
    final m = jsonDecode(raw) as Map<String, dynamic>;
    return ConfigConsulta(
      urlDni: m['dni'] as String? ?? '',
      urlRuc: m['ruc'] as String? ?? '',
      token: m['token'] as String? ?? '',
    );
  }

  Future<void> guardar(SharedPreferences prefs) =>
      prefs.setString(_clave, jsonEncode({'dni': urlDni, 'ruc': urlRuc, 'token': token}));

  Uri? uri(TipoDocumento tipo, String numero) {
    final plantilla = (tipo == TipoDocumento.ruc ? urlRuc : urlDni).trim();
    if (plantilla.isEmpty) return null;
    var url = plantilla.contains('{numero}')
        ? plantilla.replaceAll('{numero}', numero)
        : '${plantilla.replaceFirst(RegExp(r'/+$'), '')}/$numero';
    url = url.replaceAll('{token}', Uri.encodeComponent(token));
    return Uri.parse(url);
  }

  Future<Identidad> consultar(TipoDocumento tipo, String numero, {http.Client? cliente}) async {
    final destino = uri(tipo, numero);
    if (destino == null) {
      throw ErrorConsulta('Falta la URL de consulta de ${tipo.etiqueta} en Ajustes.');
    }
    final enCabecera = token.isNotEmpty && !(tipo == TipoDocumento.ruc ? urlRuc : urlDni).contains('{token}');
    final http.Response r;
    try {
      r = await (cliente ?? http.Client()).get(destino, headers: {
        'Accept': 'application/json',
        if (enCabecera) 'Authorization': 'Bearer $token',
      }).timeout(const Duration(seconds: 12));
    } on Exception {
      throw const ErrorConsulta(
          'No hay respuesta del servicio. Revisa la URL o, si el navegador la bloquea (CORS), '
          'usa la función del servidor.');
    }
    if (r.statusCode == 401 || r.statusCode == 403) throw const ErrorConsulta('El servicio rechaza el token.');
    if (r.statusCode == 404) throw ErrorConsulta('No se encontró el ${tipo.etiqueta} $numero.');
    if (r.statusCode >= 400) throw ErrorConsulta('El servicio respondió con error ${r.statusCode}.');
    final Object? json;
    try {
      json = jsonDecode(utf8.decode(r.bodyBytes));
    } on FormatException {
      throw const ErrorConsulta('La respuesta del servicio no es JSON.');
    }
    return interpretarRespuesta(tipo, numero, json);
  }
}

String _norm(String k) => k.toLowerCase().replaceAll(RegExp(r'[_\-\s]'), '');

/// Acepta las formas habituales de las APIs peruanas de consulta: datos en la
/// raíz o dentro de `data`/`result`, claves en camelCase o snake_case.
Identidad interpretarRespuesta(TipoDocumento tipo, String numero, Object? json) {
  var datos = json;
  for (var i = 0; i < 3 && datos is Map; i++) {
    final m = datos;
    final fallo = m['success'] == false || m['status'] == false || m['ok'] == false;
    if (fallo) {
      throw ErrorConsulta('${m['message'] ?? m['mensaje'] ?? m['error'] ?? 'Documento no encontrado.'}');
    }
    final anidado = m['data'] ?? m['result'] ?? m['resultado'] ?? m['datos'] ?? m['response'];
    if (anidado is Map) {
      datos = anidado;
    } else if (anidado is List && anidado.isNotEmpty && anidado.first is Map) {
      datos = anidado.first;
    } else {
      break;
    }
  }
  if (datos is! Map) throw const ErrorConsulta('Respuesta del servicio no reconocida.');

  final campos = {for (final e in datos.entries) _norm('${e.key}'): e.value};
  String? v(List<String> claves) {
    for (final c in claves) {
      final x = campos[c];
      if (x != null && '$x'.trim().isNotEmpty && '$x' != '-') return '$x'.trim();
    }
    return null;
  }

  String limpio(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

  if (tipo == TipoDocumento.ruc) {
    final razon = v(['razonsocial', 'nombreorazonsocial', 'nombrerazonsocial', 'razon', 'nombre']);
    if (razon == null) throw ErrorConsulta('No se encontró el RUC $numero.');
    var dir = v(['direccioncompleta', 'domiciliofiscal', 'direccion', 'direccionfiscal', 'domicilio']);
    if (dir != null) {
      for (final parte in [v(['distrito']), v(['provincia']), v(['departamento'])]) {
        if (parte != null && !dir!.toUpperCase().contains(parte.toUpperCase())) dir = '$dir, $parte';
      }
    }
    return Identidad(
      tipo: tipo,
      numero: numero,
      nombre: limpio(razon),
      domicilio: dir == null ? null : limpio(dir),
      estado: v(['estado', 'estadocontribuyente']),
      condicion: v(['condicion', 'condiciondomicilio', 'condiciondecontribuyente']),
    );
  }

  final paterno = v(['apellidopaterno', 'apepaterno', 'paterno', 'primerapellido']);
  final materno = v(['apellidomaterno', 'apematerno', 'materno', 'segundoapellido']);
  final nombres = v(['nombres', 'prenombres', 'nombre']);
  final nombre = paterno != null && nombres != null
      ? '$nombres $paterno ${materno ?? ''}'
      : v(['nombrecompleto', 'nombrescompletos', 'fullname', 'nombres', 'nombre']);
  if (nombre == null) throw ErrorConsulta('No se encontró el DNI $numero.');
  return Identidad(tipo: tipo, numero: numero, nombre: limpio(nombre));
}
