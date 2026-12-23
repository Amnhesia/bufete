import 'dart:io';

import 'package:bufete/core/analisis/actos.dart';
import 'package:bufete/data/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

/// Sumillas con la redacción del CEJ (y notas a mano) y la lectura que se dio
/// por buena al revisarlas una a una. Si un cambio en el lector mueve
/// cualquiera de ellas, la prueba dice cuál.
///
/// Para aceptar una lectura nueva, corrige la línea «=>» de
/// `test/datos/actuados.txt`.
void main() {
  final lineas = File('test/datos/actuados.txt')
      .readAsLinesSync()
      .where((l) => l.isNotEmpty && !l.startsWith('#'))
      .toList();

  test('el corpus está completo', () {
    expect(lineas.length.isEven, isTrue);
    expect(lineas.length ~/ 2, greaterThan(290));
  });

  for (var i = 0; i + 1 < lineas.length; i += 2) {
    test(lineas[i], () => expect(_ver(lineas[i]), lineas[i + 1].trim().replaceFirst(RegExp(r'^=>\s*'), '')));
  }
}

String _ver(String linea) {
  final p = linea.split(' | ');
  final nota = p.length == 1;
  final a = leerActo(
    Actuacion(
      id: 'a',
      expedienteId: 'e',
      fecha: DateTime(2026, 12, 10, 12),
      texto: nota ? p.first : 'CEJ · ${p.first} · Res. CINCO — ${p.last}',
      origen: nota ? 'manual' : 'cej',
    ),
  );
  return [
    if (a.origen != OrigenActo.organo) a.origen.name,
    if (a.propio) 'propio',
    if (a.hechos.isNotEmpty) a.hechos.map((h) => h.name).join('+'),
    if (a.escritos.isNotEmpty) a.escritos.map((h) => h.name).join('+'),
    if (a.autor != null) 'autor=${a.autor!.name}',
    if (a.destino != null) 'para=${a.destino!.name}',
    if (a.asunto != null) 'asunto=${a.asunto!.name}',
    if (a.fallo != null) 'fallo=${a.fallo!.name}',
    if (a.terminos.isNotEmpty) '[${a.terminos.join(', ')}]',
    for (final c in a.citaciones)
      '@${c.clase.name} ${c.fecha == null ? 'sin fecha' : c.fecha!.toIso8601String().substring(0, c.conHora ? 16 : 10)}'
          '${c.reprogramada ? ' reprogramada' : ''}${c.reparo != null ? ' con reparo' : ''}',
    if (nota && a.notificado != null) 'notificado=${a.notificado!.toIso8601String().substring(0, 10)}',
  ].join(' ');
}
