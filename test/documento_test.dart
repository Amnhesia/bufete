import 'package:bufete/core/documento.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const marcado = '''>>Sumilla: **Me apersono**
^^**SEÑOR JUEZ DEL [juzgado]**
Que, por medio del presente, ++dentro del plazo de ley++, cumplo con lo ordenado.
- Primer anexo
<<Lima, 18 de diciembre de 2026''';

  test('interpreta alineación, viñetas y estilos', () {
    final p = desdeMarcado(marcado);
    expect(p, hasLength(5));
    expect(p[0].alineacion, Alineacion.derecha);
    expect(p[0].tramos.last.estilo.negrita, isTrue);
    expect(p[0].tramos.last.texto, 'Me apersono');
    expect(p[1].alineacion, Alineacion.centro);
    expect(p[1].tramos.last.pendiente, 'juzgado');
    expect(p[1].tramos.last.estilo.negrita, isTrue);
    expect(p[2].alineacion, Alineacion.justificado);
    expect(p[2].tramos[1].estilo.subrayado, isTrue);
    expect(p[3].lista, 'bullet');
    expect(p[3].texto, 'Primer anexo');
    expect(p[4].alineacion, Alineacion.izquierda);
  });

  test('ida y vuelta por Delta sin perder formato', () {
    final original = desdeMarcado(marcado);
    final ops = aDelta(original);
    expect(ops.first, {'insert': 'Sumilla: '});
    expect(ops.where((o) => o['attributes']?['background'] == fondoPendiente), hasLength(1));
    final vuelta = desdeDelta(ops);
    expect(vuelta.map((p) => p.texto), original.map((p) => p.texto));
    expect(vuelta.map((p) => p.alineacion), original.map((p) => p.alineacion));
    expect(vuelta.map((p) => p.lista), original.map((p) => p.lista));
    expect(vuelta[1].tramos.last.pendiente, 'juzgado');
    expect(textoPlano(vuelta), textoPlano(original));
  });

  test('atributos de Quill: fuente, tamaño, color, sangría e interlineado', () {
    final p = desdeDelta([
      {'insert': 'Texto', 'attributes': {'font': 'Times New Roman', 'size': '14', 'color': '#1f3864', 'italic': true}},
      {'insert': '\n', 'attributes': {'align': 'justify', 'indent': 2, 'line-height': 1.5}},
      {'insert': 'Uno\nDos\n'},
    ]);
    expect(p, hasLength(3));
    final e = p[0].tramos.single.estilo;
    expect([e.fuente, e.tamano, e.color, e.cursiva], ['Times New Roman', 14.0, '#1f3864', true]);
    expect(p[0].sangria, 2);
    expect(p[0].interlineado, 1.5);
    expect(p[0].alineacion, Alineacion.justificado);
    expect(p[1].texto, 'Uno');
    expect(p[2].texto, 'Dos');
  });
}
