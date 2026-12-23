import 'package:bufete/core/documento.dart';
import 'package:bufete/core/docx.dart';
import 'package:bufete/features/escritos/editor/controlador.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';

TextSelection sel(int a, [int? b]) => TextSelection(baseOffset: a, extentOffset: b ?? a);

ControladorEscrito escrito(String marcado) => ControladorEscrito(aDelta(desdeMarcado(marcado)));

extension on ControladorEscrito {
  String get texto => document.toPlainText();
  List<Parrafo> get parrafos => desdeDelta(document.toDelta().toJson());
  void elegir(int a, [int? b]) => updateSelection(sel(a, b), ChangeSource.local);

  /// Como llega del teclado: letra a letra, sobre la selección.
  void teclear(String s) {
    for (final c in s.split('')) {
      final e = selection;
      replaceText(e.start, e.end - e.start, c, sel(e.start + 1));
    }
  }

  void retroceso() {
    final e = selection;
    e.isCollapsed
        ? replaceText(e.start - 1, 1, '', sel(e.start - 1))
        : replaceText(e.start, e.end - e.start, '', sel(e.start));
  }

  void deshacer(int n) {
    for (var i = 0; i < n; i++) {
      undo();
    }
  }
}

void main() {
  group('Deshacer y rehacer', () {
    test('lo escrito se deshace por palabras y vuelve el cursor a su sitio', () {
      final c = ControladorEscrito()..teclear('Señor juez de paz');
      c.undo();
      expect(c.texto, 'Señor juez de \n');
      expect(c.selection, sel(14));
      c.deshacer(2);
      expect(c.texto, 'Señor \n');
      c.undo();
      expect(c.texto, '\n');
      expect(c.hasUndo, isFalse);
      for (var i = 0; i < 4; i++) {
        c.redo();
      }
      expect(c.texto, 'Señor juez de paz\n');
      expect(c.selection, sel(17));
      expect(c.hasRedo, isFalse);
    });

    test('borrar una selección o escribir encima devuelve el texto seleccionado', () {
      final c = escrito('Uno dos tres')..elegir(4, 7);
      c.teclear('XY');
      expect(c.texto, 'Uno XY tres\n');
      c.undo();
      expect(c.texto, 'Uno dos tres\n');
      expect(c.selection, sel(4, 7));
      c.retroceso();
      expect(c.texto, 'Uno  tres\n');
      c.undo();
      expect(c.texto, 'Uno dos tres\n');
      expect(c.selection, sel(4, 7));
    });

    test('varios retrocesos seguidos son un paso', () {
      final c = escrito('Uno dos')..elegir(7);
      for (var i = 0; i < 4; i++) {
        c.retroceso();
      }
      expect(c.texto, 'Uno\n');
      c.undo();
      expect(c.texto, 'Uno dos\n');
      expect(c.hasUndo, isFalse);
    });

    test('mover el cursor corta el paso', () {
      final c = ControladorEscrito()..teclear('ac');
      c
        ..elegir(1)
        ..teclear('b');
      c.undo();
      expect(c.texto, 'ac\n');
      expect(c.selection, sel(1));
    });

    test('la negrita que se pone y se escribe va con lo escrito', () {
      final c = ControladorEscrito()
        ..alternar(Attribute.bold)
        ..teclear('Sí');
      expect(c.parrafos.first.tramos.single.estilo.negrita, isTrue);
      c.undo();
      expect(c.texto, '\n');
      expect(c.hasUndo, isFalse);
    });

    test('quitar todo el formato y reemplazar todo son un paso', () {
      final c = escrito('uno **dos** uno ++uno++');
      final antes = c.document.toDelta();
      c.elegir(0, c.texto.length - 1);
      c.limpiarLetra();
      expect(c.parrafos.first.tramos, hasLength(1));
      c.undo();
      expect(c.document.toDelta(), antes);
      c.sustituir([for (final r in c.buscarTodo('UNO')) (r, 'cuatro')]);
      expect(c.texto, 'cuatro dos cuatro cuatro\n');
      expect(c.parrafos.first.tramos.last.estilo.subrayado, isTrue);
      c.undo();
      expect(c.document.toDelta(), antes);
      expect(c.hasUndo, isFalse);
    });

    test('los márgenes se deshacen en el orden en que se hicieron', () {
      var margen = 1;
      final c = ControladorEscrito()..teclear('a');
      margen = 2;
      c.recordar(() => margen = 1, () => margen = 2);
      c.teclear('b');
      c.undo();
      expect((c.texto, margen), ('a\n', 2));
      c.undo();
      expect((c.texto, margen), ('a\n', 1));
      c.undo();
      expect((c.texto, margen), ('\n', 1));
      c
        ..redo()
        ..redo();
      expect((c.texto, margen), ('a\n', 2));
    });

    test('volver a la plantilla se puede deshacer y lo anterior sigue valiendo', () {
      var aMano = true;
      final c = escrito('Modelo')..elegir(6);
      c.teclear('!');
      c.cargar(aDelta(desdeMarcado('Otro')), deshacer: (deshecho: () => aMano = true, rehecho: () => aMano = false));
      expect(c.texto, 'Otro\n');
      c.undo();
      expect((c.texto, aMano), ('Modelo!\n', true));
      c.undo();
      expect(c.texto, 'Modelo\n');
      expect(c.historial.textoIntacto, isTrue);
      c
        ..redo()
        ..redo();
      expect((c.texto, aMano), ('Otro\n', false));
      c.cargar(aDelta(desdeMarcado('Nuevo')));
      expect(c.hasUndo, isFalse);
    });

    test('deshacer varias medidas de párrafo no deja restos', () {
      final c = escrito('<<Uno\n<<Dos')..elegir(0, 7);
      final antes = c.document.toDelta();
      c.ponerSangrias(izquierda: 50, derecha: 20, primera: 30);
      expect(c.parrafos.map((p) => (p.izquierda, p.derecha, p.primera)), everyElement((50.0, 20.0, 30.0)));
      c.undo();
      expect(c.document.toDelta(), antes);
      expect(c.document.root.children.whereType<Block>(), isEmpty);
      c.redo();
      expect(c.parrafos.last.izquierda, 50);
    });

    test('muchos cambios al azar se deshacen y se rehacen sin perder nada', () {
      final c = escrito('>>Sumilla: algo\n\nPrimero **negrita** y más\n- punto uno\n- punto dos\n^^Firma\nFin');
      final inicio = c.document.toDelta();
      var semilla = 7;
      int azar(int n) => ((semilla = (semilla * 1103515245 + 12345) & 0x7fffffff) >> 8) % n;
      final ordenes = <void Function()>[
        () => c.teclear('ab c'),
        () => c.replaceText(c.selection.start, c.selection.end - c.selection.start, '\n', null),
        () => c.alternar(Attribute.bold),
        () => c.sangrar(1),
        () => c.sangrar(-1),
        () => c.ponerSangrias(primera: 20),
        () => c.ponerSangrias(izquierda: 0, primera: 0),
        () => c.alternarLista('ordered'),
        () => c.alternarLista('bullet'),
        () => c.moverParrafo(1),
        () => c.moverParrafo(-1),
        () => c.alinear('center'),
        () => c.interlinear(2),
        c.restablecerParrafo,
        c.limpiarLetra,
        c.rotarMayusculas,
        c.tabulador,
        () => c.selection.start > 0 ? c.retroceso() : null,
      ];
      for (var i = 0; i < 400; i++) {
        final largo = c.texto.length;
        final a = azar(largo);
        c.elegir(a, i.isEven ? null : (a + azar(12)).clamp(0, largo - 1));
        ordenes[azar(ordenes.length)]();
        expect(c.document.toDelta(), c.document.root.toDelta(), reason: 'orden $i');
      }
      final fin = c.document.toDelta();
      final n = c.historial;
      while (n.hasUndo) {
        c.undo();
      }
      expect(c.document.toDelta(), inicio);
      while (n.hasRedo) {
        c.redo();
      }
      expect(c.document.toDelta(), fin);
    });
  });

  group('Sangrías', () {
    test('solo cambian los párrafos seleccionados', () {
      final c = escrito('Uno\nDos\nTres\nCuatro')..elegir(5, 9);
      c.ponerSangrias(izquierda: 60, derecha: 25);
      expect(c.parrafos.map((p) => p.izquierda), [0, 60, 60, 0]);
      expect(c.parrafos.map((p) => p.derecha), [0, 25, 25, 0]);
      expect(c.parrafos.map((p) => p.alineacion).toSet(), {Alineacion.justificado});
      expect(c.selection, sel(5, 9));
      final m = c.medidas;
      expect((m.izquierda, m.derecha, m.parrafos, m.seleccion, m.distintas), (60, 25, 2, true, false));
      c.elegir(1, 6);
      expect(c.medidas.distintas, isTrue);
    });

    test('una selección que acaba al empezar el párrafo siguiente no lo toca', () {
      final c = escrito('Uno\nDos')..elegir(0, 4);
      c.ponerSangrias(izquierda: 40);
      expect(c.parrafos.map((p) => p.izquierda), [40, 0]);
    });

    test('primera línea: se pone, se hereda al pulsar Intro y se quita con Retroceso', () {
      final c = escrito('Uno')..elegir(3);
      c.ponerSangrias(primera: 28.35);
      expect(c.texto, '\tUno\n');
      expect(c.parrafos.single.primera, 28.35);
      expect(c.parrafos.single.texto, 'Uno');
      expect(c.selection, sel(4));
      c.replaceText(4, 0, '\n', sel(5));
      c.teclear('Dos');
      expect(c.texto, '\tUno\n\tDos\n');
      expect(c.parrafos.last.primera, 28.35);
      c.elegir(6);
      c.retroceso();
      expect(c.parrafos.last.primera, 0);
      c.elegir(0, 8);
      c.ponerSangrias(primera: 0);
      expect(c.texto, 'Uno\nDos\n');
    });

    test('las listas conservan el nivel y no llevan primera línea', () {
      final c = escrito('- Uno\n- Dos\nTres')..elegir(4);
      c.tabulador();
      expect(c.parrafos.map((p) => p.sangria), [0, 1, 0]);
      c.ponerSangrias(izquierda: 50, primera: 20);
      expect((c.parrafos[1].sangria, c.parrafos[1].inicio, c.parrafos[1].primera), (1, 50.0, 0.0));
      expect(c.texto, 'Uno\nDos\nTres\n');
      c.elegir(8);
      c
        ..ponerSangrias(primera: 20)
        ..alternarLista('ordered');
      expect(c.texto, 'Uno\nDos\nTres\n');
      expect(c.parrafos.last.lista, 'ordered');
    });

    test('Intro en un punto vacío sale de la lista; Retroceso quita la viñeta y la sangría', () {
      final c = escrito('- Uno')..elegir(3);
      c.replaceText(3, 0, '\n', sel(4));
      expect(c.parrafos.map((p) => p.lista), ['bullet', 'bullet']);
      c.replaceText(4, 0, '\n', sel(5));
      expect(c.parrafos.map((p) => p.lista), ['bullet', null]);
      expect(c.texto, 'Uno\n\n');
      c
        ..ponerSangrias(izquierda: 36)
        ..retroceso();
      expect(c.parrafos.last.izquierda, 0);
      c
        ..alternarLista('bullet')
        ..retroceso();
      expect(c.parrafos.last.lista, isNull);
      c.retroceso();
      expect(c.texto, 'Uno\n');
    });

    test('Intro seguido deja párrafos vacíos con el mismo formato', () {
      final c = escrito('Uno')..elegir(3);
      for (var i = 0; i < 3; i++) {
        c.replaceText(c.selection.start, 0, '\n', sel(c.selection.start + 1));
      }
      expect(c.texto, 'Uno\n\n\n\n');
      expect(c.parrafos.map((p) => p.alineacion).toSet(), {Alineacion.justificado});
    });

    test('tabulador', () {
      final c = escrito('Uno dos\nTres')..elegir(0);
      c.tabulador();
      expect((c.parrafos.first.primera, c.selection.start), (36.0, 1));
      c.tabulador();
      expect((c.parrafos.first.primera, c.parrafos.first.izquierda), (36.0, 36.0));
      c
        ..tabulador(atras: true)
        ..tabulador(atras: true);
      expect((c.parrafos.first.primera, c.parrafos.first.izquierda), (0.0, 0.0));
      c.elegir(3);
      c.tabulador();
      expect(c.texto, 'Uno\t dos\nTres\n');
      c.elegir(0, 12);
      c.tabulador();
      expect(c.parrafos.map((p) => p.izquierda), [36, 36]);
    });

    test('se guardan, se vuelven a leer y salen en el Word', () {
      final c = escrito('Uno dos')..elegir(0);
      c
        ..ponerSangrias(izquierda: 28.35, derecha: 14.2, primera: 20)
        ..elegir(5, 7);
      c.alternar(Attribute.superscript);
      final otro = ControladorEscrito(c.document.toDelta().toJson());
      expect(otro.document.toDelta(), c.document.toDelta());
      expect(ControladorEscrito(aDelta(c.parrafos)).document.toDelta(), c.document.toDelta());
      final xml = cuerpoDocx(c.parrafos, const FormatoDocx());
      expect(xml, contains('<w:ind w:left="567" w:right="284" w:firstLine="400"/>'));
      expect(xml, contains('<w:vertAlign w:val="superscript"/>'));
      expect(xml, isNot(contains('<w:tab/>')));
    });
  });

  group('Órdenes de Word', () {
    test('mover párrafos arriba y abajo, también el último', () {
      final c = escrito('Uno\n- Dos\n^^Tres')..elegir(9);
      c.moverParrafo(-1);
      expect(c.parrafos.map((p) => (p.texto, p.lista, p.alineacion)), [
        ('Uno', null, Alineacion.justificado),
        ('Tres', null, Alineacion.centro),
        ('Dos', 'bullet', Alineacion.justificado),
      ]);
      expect(c.selection, sel(5));
      c
        ..moverParrafo(-1)
        ..moverParrafo(-1);
      expect(c.texto, 'Tres\nUno\nDos\n');
      c
        ..moverParrafo(1)
        ..moverParrafo(1)
        ..moverParrafo(1);
      expect(c.texto, 'Uno\nDos\nTres\n');
      expect(c.parrafos.last.alineacion, Alineacion.centro);
    });

    test('mayúsculas por turnos, conservando el formato', () {
      final c = escrito('uno **dos** tres')..elegir(0, 7);
      c.rotarMayusculas();
      expect(c.texto, 'Uno Dos tres\n');
      c.rotarMayusculas();
      expect(c.texto, 'UNO DOS tres\n');
      expect(c.parrafos.single.tramos[1].estilo.negrita, isTrue);
      c.rotarMayusculas();
      expect(c.texto, 'uno dos tres\n');
      expect(c.selection, sel(0, 7));
    });

    test('con el cursor dentro de una palabra se cambia la palabra', () {
      final c = escrito('uno dos')..elegir(5);
      c.alternar(Attribute.bold);
      expect(c.parrafos.single.tramos.map((t) => (t.texto, t.estilo.negrita)), [('uno ', false), ('dos', true)]);
      c.alternar(Attribute.bold);
      expect(c.parrafos.single.tramos, hasLength(1));
    });

    test('F4 repite la última orden sobre la nueva selección', () {
      final c = escrito('Uno\nDos')..elegir(0, 3);
      c.alternar(Attribute.bold);
      c.elegir(4, 7);
      c.repetir();
      expect(c.parrafos.map((p) => p.tramos.single.estilo.negrita), [true, true]);
      c.alinear('right');
      c.elegir(0);
      c.repetir();
      expect(c.parrafos.map((p) => p.alineacion).toSet(), {Alineacion.derecha});
    });

    test('copiar y pegar formato', () {
      final c = escrito('**Uno**\nDos\n^^Tres')..elegir(0, 3);
      c.copiarFormato();
      c.elegir(4, 7);
      c.pegarFormato();
      expect(c.parrafos[1].tramos.single.estilo.negrita, isTrue);
      c.elegir(8, 12);
      c.pegarFormato();
      expect((c.parrafos[2].tramos.single.estilo.negrita, c.parrafos[2].alineacion), (true, Alineacion.justificado));
    });

    test('moverse por párrafos', () {
      final c = escrito('Uno\nDos\nTres')..elegir(6);
      c.irAParrafo(-1);
      expect(c.selection, sel(4));
      c.irAParrafo(-1);
      expect(c.selection, sel(0));
      c
        ..irAParrafo(1)
        ..irAParrafo(1, extender: true);
      expect(c.selection, sel(4, 8));
      c
        ..elegir(8)
        ..irAParrafo(1);
      expect(c.selection, sel(12));
    });

    test('un dato de varias líneas conserva el formato del párrafo', () {
      final c = escrito('Antes [hechos] después');
      final r = c.buscarTodo('[hechos]').single;
      c.sustituir([(r, 'uno\ndos')], sinFondo: true);
      expect(c.texto, 'Antes uno\ndos después\n');
      expect(c.parrafos.map((p) => p.alineacion).toSet(), {Alineacion.justificado});
      expect(c.parrafos.expand((p) => p.tramos).map((t) => t.estilo.fondo).nonNulls, isEmpty);
    });

    test('copiar y pegar dentro del escrito conserva el formato', () {
      final c = escrito('**Negro** claro');
      c
        ..elegir(0, 5)
        ..apuntarCopia()
        ..elegir(11)
        ..apuntarPegado()
        ..replaceText(11, 0, 'Negro', sel(16));
      final t = c.parrafos.single.tramos;
      expect(t.map((x) => (x.texto, x.estilo.negrita)), [('Negro', true), (' claro', false), ('Negro', true)]);
      expect(c.selection, sel(16));
      c.undo();
      expect(c.texto, 'Negro claro\n');

      // Lo que viene de otro sitio, o pegado sin formato, entra como texto.
      c
        ..elegir(11)
        ..apuntarPegado()
        ..replaceText(11, 0, 'Otro', sel(15))
        ..replaceText(15, 0, 'Negro', sel(20));
      expect(c.parrafos.single.tramos.last.estilo.negrita, isFalse);
    });

    test('Ctrl+Mayús+V pega el formato solo si fue lo último que se copió', () {
      final c = escrito('**Negro** claro')..elegir(0, 5);
      expect(c.pegaFormato, isFalse);
      c.copiarFormato();
      expect(c.pegaFormato, isTrue);
      c.apuntarCopia();
      expect(c.pegaFormato, isFalse);
      expect(c.hayFormatoCopiado, isTrue);
    });

    test('agrandar la letra sube un escalón a cada trozo', () {
      final c = escrito('uno dos')..elegir(0, 3);
      c
        ..poner(const SizeAttribute('20'))
        ..elegir(0, 7)
        ..escalarLetra(1, 12);
      expect(c.parrafos.single.tramos.map((t) => (t.texto, t.estilo.tamano)), [('uno', 22), (' dos', 13)]);
      c.undo();
      expect(c.parrafos.single.tramos.map((t) => t.estilo.tamano), [20, null]);
    });
  });
}
