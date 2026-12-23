import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'formato.dart';

enum DocumentoCej {
  dni('DNI'),
  ce('Carné de extranjería');

  const DocumentoCej(this.etiqueta);
  final String etiqueta;
}

/// Documento de quien consulta, que el CEJ pide en «Validación de identidad
/// del consultante». Se guarda solo en este navegador y por usuario: no viaja
/// a la base de datos, ni entra en la copia de Excel.
class IdentidadCej {
  const IdentidadCej({
    required this.tipo,
    required this.numero,
    required this.emision,
    required this.nacimiento,
    this.verificador,
  });

  final DocumentoCej tipo;
  final String numero;

  /// El carácter que va después del guion en el DNI. No siempre se pide.
  final String? verificador;
  final DateTime emision;
  final DateTime nacimiento;

  /// «DNI terminado en 678», para reconocerlo sin mostrarlo entero.
  String get resumen {
    final fin = numero.length > 3 ? numero.substring(numero.length - 3) : numero;
    return '${tipo.etiqueta} terminado en $fin';
  }

  Map<String, Object?> toMap() => {
    'tipo': tipo.name,
    'numero': numero,
    'verificador': verificador,
    'emision': _iso(emision),
    'nacimiento': _iso(nacimiento),
  };

  static String _iso(DateTime d) => d.toIso8601String().substring(0, 10);

  static String _clave(String usuarioId) => 'bufete.cej.identidad.$usuarioId';

  static IdentidadCej? leer(SharedPreferences prefs, String usuarioId) {
    final raw = prefs.getString(_clave(usuarioId));
    if (raw == null) return null;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return IdentidadCej(
        tipo: DocumentoCej.values.byName(m['tipo'] as String),
        numero: m['numero'] as String,
        verificador: m['verificador'] as String?,
        emision: DateTime.parse(m['emision'] as String),
        nacimiento: DateTime.parse(m['nacimiento'] as String),
      );
    } catch (_) {
      // Guardado a medias o de otra forma: se vuelve a pedir.
      return null;
    }
  }

  Future<void> guardar(SharedPreferences prefs, String usuarioId) =>
      prefs.setString(_clave(usuarioId), jsonEncode(toMap()));

  static Future<void> borrar(SharedPreferences prefs, String usuarioId) => prefs.remove(_clave(usuarioId));
}

String? validarNumeroCej(DocumentoCej tipo, String? texto) {
  final n = (texto ?? '').trim();
  if (n.isEmpty) return 'Obligatorio';
  return switch (tipo) {
    DocumentoCej.dni when !RegExp(r'^\d{8}$').hasMatch(n) => 'El DNI tiene 8 dígitos',
    DocumentoCej.ce when !RegExp(r'^[A-Za-z0-9]{6,12}$').hasMatch(n) => 'Carné no válido',
    _ => null,
  };
}

/// Lee «05/03/1990». Null si no es una fecha que exista.
DateTime? leerFechaCorta(String? texto) {
  final m = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch((texto ?? '').trim());
  if (m == null) return null;
  final [dia, mes, anio] = [for (var i = 1; i < 4; i++) int.parse(m[i]!)];
  final d = DateTime(anio, mes, dia);
  return d.day == dia && d.month == mes ? d : null;
}

String? validarFechaPasada(String? texto, {DateTime? despuesDe, String? motivo, DateTime? hoy}) {
  if ((texto ?? '').trim().isEmpty) return 'Obligatorio';
  final d = leerFechaCorta(texto);
  if (d == null || d.year < 1900) return 'Escríbela como dd/mm/aaaa';
  if (d.isAfter(soloDia(hoy ?? DateTime.now()))) return 'Es una fecha futura';
  if (despuesDe != null && !d.isAfter(despuesDe)) return motivo;
  return null;
}

/// Pone las barras de la fecha mientras se escribe.
class FormatoFecha extends TextInputFormatter {
  const FormatoFecha();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue viejo, TextEditingValue nuevo) {
    // Al borrar o corregir en medio no se toca nada más.
    if (nuevo.text.length <= viejo.text.length || nuevo.selection.end != nuevo.text.length) return nuevo;
    final escrito = nuevo.text
        .replaceAll(RegExp(r'[-. ]'), '/')
        .replaceAll(RegExp(r'[^\d/]'), '')
        .replaceFirstMapped(RegExp(r'^(\d)/'), (m) => '0${m[1]}/')
        .replaceFirstMapped(RegExp(r'^(\d\d/)(\d)/'), (m) => '${m[1]}0${m[2]}/');
    final d = escrito.replaceAll('/', '');
    final barra = escrito.endsWith('/') && (d.length == 2 || d.length == 4);
    final texto = [
      d.substring(0, d.length.clamp(0, 2)),
      if (d.length > 2) d.substring(2, d.length.clamp(2, 4)),
      if (d.length > 4) d.substring(4, d.length.clamp(4, 8)),
    ].join('/');
    final completo = barra ? '$texto/' : texto;
    return TextEditingValue(
      text: completo,
      selection: TextSelection.collapsed(offset: completo.length),
    );
  }
}
