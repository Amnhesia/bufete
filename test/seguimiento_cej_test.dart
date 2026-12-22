import 'package:bufete/data/modelos.dart';
import 'package:bufete/data/seguimiento_cej.dart';
import 'package:flutter_test/flutter_test.dart';

final _hoy = DateTime(2026, 12, 22);

Expediente _exp(
  String ref, {
  String? autos = '00123-2026-0-1801-JR-CI-05',
  String? organo = '5.° Juzgado Civil de Lima',
  int? revisadoHace,
  EstadoExpediente estado = EstadoExpediente.tramite,
}) =>
    Expediente(
      id: ref,
      referencia: ref,
      titulo: 'Asunto $ref',
      clienteId: 'c',
      materia: 'Civil',
      apertura: DateTime(2026),
      estado: estado,
      autos: autos,
      organo: organo,
      cejRevisado: revisadoHace == null ? null : DateTime(2026, 12, 22 - revisadoHace, 10),
    );

void main() {
  test('cuándo se revisó, en palabras', () {
    expect(revisionCej(_exp('a'), _hoy), 'nunca');
    expect(revisionCej(_exp('a', revisadoHace: 0), _hoy), 'hoy');
    expect(revisionCej(_exp('a', revisadoHace: 1), _hoy), 'ayer');
    expect(revisionCej(_exp('a', revisadoHace: 9), _hoy), 'hace 9 días');
  });

  test('toca revisar al cumplirse el intervalo, no antes', () {
    expect(tocaRevisarCej(_exp('a'), 7, _hoy), isTrue, reason: 'nunca revisado');
    expect(tocaRevisarCej(_exp('a', revisadoHace: 6), 7, _hoy), isFalse);
    expect(tocaRevisarCej(_exp('a', revisadoHace: 7), 7, _hoy), isTrue);
    expect(tocaRevisarCej(_exp('a'), 0, _hoy), isFalse, reason: 'avisos desactivados');
    expect(tocaRevisarCej(_exp('a', estado: EstadoExpediente.archivado), 7, _hoy), isFalse);
    expect(tocaRevisarCej(_exp('a', autos: 'Exp. 45-2026'), 7, _hoy), isFalse);
  });

  test('próxima revisión', () {
    expect(proximaRevisionCej(_exp('a', revisadoHace: 3), 7), DateTime(2026, 12, 26));
    // Cruza el fin de mes y de año.
    expect(proximaRevisionCej(_exp('a', revisadoHace: 0), 15), DateTime(2027, 1, 6));
    expect(proximaRevisionCej(_exp('a'), 7), isNull);
    expect(proximaRevisionCej(_exp('a', revisadoHace: 3), 0), isNull);
  });

  test('reparte y ordena: lo más antiguo primero, lo nunca revisado antes que nada', () {
    final s = repartirCej([
      _exp('r3', revisadoHace: 3),
      _exp('r12', revisadoHace: 12),
      _exp('nunca'),
      _exp('r8', revisadoHace: 8),
      _exp('r1', revisadoHace: 1),
      _exp('archivado', estado: EstadoExpediente.archivado),
      // Sin número: solo cuenta si está ante un juzgado o una sala.
      _exp('sala-sin-numero', autos: null, organo: 'Segunda Sala Civil de Lima'),
      _exp('mal-escrito', autos: '123-2026', organo: '3.° Juzgado de Trabajo'),
      _exp('notaria', autos: null, organo: 'Notaría Ríos Delgado'),
      _exp('conciliacion', autos: null, organo: 'Centro de Conciliación Paz y Concordia'),
    ], 7, _hoy);
    expect(s.pendientes.map((e) => e.referencia), ['nunca', 'r12', 'r8']);
    expect(s.alDia.map((e) => e.referencia), ['r3', 'r1']);
    expect(s.sinNumero.map((e) => e.referencia), ['mal-escrito', 'sala-sin-numero']);
  });

  test('con los avisos desactivados nada queda pendiente', () {
    final s = repartirCej([_exp('nunca'), _exp('r30', revisadoHace: 30)], 0, _hoy);
    expect(s.pendientes, isEmpty);
    expect(s.alDia.map((e) => e.referencia), ['nunca', 'r30']);
  });
}
