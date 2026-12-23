import 'dart:io';

import 'package:bufete/core/plazos_legales.dart';
import 'package:bufete/data/plantillas_base.dart';
import 'package:flutter_test/flutter_test.dart';

/// El motor cita plazos por su identificador y modelos por su nombre: una
/// errata no falla al compilar, solo deja al abogado sin fecha o sin modelo.
void main() {
  final motor = File('lib/core/analisis/analisis.dart').readAsStringSync();

  test('todos los plazos que usa el motor existen en la tabla', () {
    final ids = {for (final p in plazosLegales) p.id};
    final usados = RegExp(r"'((?:cpc|nlpt|cna|fam|ncpp|pca|ncpc|lpag|ct|coactiva)-?[a-z-]*)'")
        .allMatches(motor)
        .map((m) => m[1]!)
        .toSet();
    expect(usados.length, greaterThan(40));
    final sueltos = {
      for (final u in usados)
        // Los que acaban en guion se completan con el acto.
        if (u.endsWith('-') ? !ids.any((i) => i.startsWith(u)) : !ids.contains(u)) u,
    };
    expect(sueltos, isEmpty);
  });

  test('todos los modelos que propone existen', () {
    final nombres = {for (final p in plantillasBase) p['nombre']};
    final usados = {
      for (final linea in RegExp('plantilla: ([^\n]+)').allMatches(motor))
        for (final m in RegExp("'([A-Z][^']+)'").allMatches(linea[1]!)) m[1]!,
    };
    expect(usados.length, greaterThan(5));
    expect(usados.difference(nombres), isEmpty);
  });
}
