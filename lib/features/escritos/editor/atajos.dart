import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/tema.dart';
import '../../../core/ventana.dart' as ventana;
import '../../../widgets/comunes.dart';

/// Lo que se puede pedir con el teclado al redactar.
enum Orden {
  negrita('Negrita', _letra),
  cursiva('Cursiva', _letra),
  subrayado('Subrayado', _letra),
  aumentarLetra('Aumentar el tamaño de letra', _letra),
  disminuirLetra('Disminuir el tamaño de letra', _letra),
  superindice('Superíndice', _letra),
  subindice('Subíndice', _letra),
  rotarMayusculas('Cambiar entre minúsculas, Mayúsculas y MAYÚSCULAS', _letra),
  todoMayusculas('Todo en mayúsculas', _letra),
  limpiarLetra('Quitar el formato de letra', _letra),
  copiarFormato('Copiar el formato', _letra),
  pegarFormato('Pegar el formato', _letra),

  izquierda('Alinear a la izquierda', _parrafo),
  centrar('Centrar', _parrafo),
  derecha('Alinear a la derecha', _parrafo),
  justificar('Justificar', _parrafo),
  tabulador('Tabulador; al principio del párrafo, sangría', _parrafo),
  tabuladorAtras('Quitar la sangría', _parrafo),
  sangrar('Aumentar la sangría', _parrafo),
  quitarSangria('Disminuir la sangría', _parrafo),
  vinetas('Viñetas', _parrafo),
  sencillo('Interlineado sencillo', _parrafo),
  unoYMedio('Interlineado de 1,5 líneas', _parrafo),
  doble('Interlineado doble', _parrafo),
  subirParrafo('Subir el párrafo', _parrafo),
  bajarParrafo('Bajar el párrafo', _parrafo),
  restablecerParrafo('Quitar el formato de párrafo', _parrafo),

  deshacer('Deshacer', _edicion),
  rehacer('Rehacer', _edicion),
  repetir('Repetir la última orden', _edicion),
  pegarTexto('Pegar sin formato, si no se ha copiado un formato', _edicion),
  seleccionarTodo('Seleccionar todo', _edicion),
  buscar('Buscar', _edicion),
  reemplazar('Reemplazar', _edicion),
  parrafoAnterior('Ir al párrafo anterior', _edicion),
  parrafoSiguiente('Ir al párrafo siguiente', _edicion),
  extenderAnterior('Seleccionar hasta el párrafo anterior', _edicion),
  extenderSiguiente('Seleccionar hasta el párrafo siguiente', _edicion),

  guardar('Guardar', _documento),
  imprimir('Descargar el PDF para imprimir', _documento),
  fecha('Insertar la fecha de hoy', _documento),
  buscador('Buscar en todo el despacho', _documento),
  ayuda('Esta lista de atajos', _documento);

  const Orden(this.nombre, this.grupo);

  final String nombre;
  final String grupo;

  static const _letra = 'Letra';
  static const _parrafo = 'Párrafo';
  static const _edicion = 'Edición';
  static const _documento = 'Documento';

  /// Vale también con el cursor en una casilla del formulario.
  bool get delDocumento => grupo == _documento && this != fecha && this != buscador;

  /// Se repite al mantener la tecla pulsada.
  bool get repite => const {
    deshacer, rehacer, repetir, aumentarLetra, disminuirLetra, tabulador, parrafoAnterior, parrafoSiguiente, //
    extenderAnterior, extenderSiguiente, subirParrafo, bajarParrafo,
  }.contains(this);
}

/// Los atajos cambian con el idioma de Word.
enum IdiomaAtajos {
  espanol('Word en español', _espanol),
  ingles('Word en inglés', _ingles);

  const IdiomaAtajos(this.nombre, this._propios);

  final String nombre;
  final Map<Orden, List<String>> _propios;

  static const clave = 'bufete.editor.atajos';
  static IdiomaAtajos desde(String? v) => values.asNameMap()[v] ?? espanol;

  /// Combinaciones de una orden; la primera es la que se enseña en los botones.
  List<String> de(Orden o) => _propios[o] ?? _comunes[o] ?? const [];

  static const _espanol = {
    // Chrome no deja usar Ctrl+N ni Ctrl+T en una pestaña: llevan otra.
    Orden.negrita: ['Ctrl+N', 'Ctrl+Alt+N'],
    Orden.cursiva: ['Ctrl+K', 'Ctrl+I'],
    Orden.subrayado: ['Ctrl+S', 'Ctrl+U'],
    Orden.izquierda: ['Ctrl+Q'],
    Orden.centrar: ['Ctrl+T', 'Ctrl+Alt+T'],
    Orden.derecha: ['Ctrl+D'],
    Orden.restablecerParrafo: ['Ctrl+O'],
    Orden.seleccionarTodo: ['Ctrl+E', 'Ctrl+A'],
    Orden.buscar: ['Ctrl+B', 'Ctrl+F'],
    Orden.reemplazar: ['Ctrl+L', 'Ctrl+H'],
    Orden.guardar: ['Ctrl+G'],
    Orden.fecha: ['Alt+Mayús+F'],
  };

  static const _ingles = {
    Orden.negrita: ['Ctrl+B'],
    Orden.cursiva: ['Ctrl+I'],
    Orden.subrayado: ['Ctrl+U'],
    Orden.izquierda: ['Ctrl+L'],
    Orden.centrar: ['Ctrl+E'],
    Orden.derecha: ['Ctrl+R'],
    Orden.restablecerParrafo: ['Ctrl+Q'],
    Orden.seleccionarTodo: ['Ctrl+A'],
    Orden.buscar: ['Ctrl+F'],
    Orden.reemplazar: ['Ctrl+H'],
    Orden.guardar: ['Ctrl+S'],
    Orden.fecha: ['Alt+Mayús+D'],
    Orden.buscador: ['Ctrl+K'],
  };

  static const _comunes = {
    Orden.aumentarLetra: ['Ctrl+>', 'Ctrl+]'],
    Orden.disminuirLetra: ['Ctrl+<', 'Ctrl+['],
    Orden.superindice: ['Ctrl+Mayús++'],
    Orden.subindice: ['Ctrl+Mayús+-'],
    Orden.rotarMayusculas: ['Mayús+F3'],
    Orden.todoMayusculas: ['Ctrl+Mayús+A'],
    Orden.limpiarLetra: ['Ctrl+Espacio'],
    Orden.copiarFormato: ['Ctrl+Mayús+C', 'Ctrl+Alt+C'],
    Orden.pegarFormato: ['Ctrl+Mayús+V', 'Ctrl+Alt+V'],
    Orden.pegarTexto: ['Ctrl+Mayús+V'],
    Orden.justificar: ['Ctrl+J'],
    Orden.tabulador: ['Tab'],
    Orden.tabuladorAtras: ['Mayús+Tab'],
    Orden.sangrar: ['Ctrl+M'],
    Orden.quitarSangria: ['Ctrl+Mayús+M'],
    Orden.vinetas: ['Ctrl+Mayús+L'],
    Orden.sencillo: ['Ctrl+1'],
    Orden.unoYMedio: ['Ctrl+5'],
    Orden.doble: ['Ctrl+2'],
    Orden.subirParrafo: ['Alt+Mayús+↑'],
    Orden.bajarParrafo: ['Alt+Mayús+↓'],
    Orden.deshacer: ['Ctrl+Z'],
    Orden.rehacer: ['Ctrl+Y', 'Ctrl+Mayús+Z'],
    Orden.repetir: ['F4'],
    Orden.parrafoAnterior: ['Ctrl+↑'],
    Orden.parrafoSiguiente: ['Ctrl+↓'],
    Orden.extenderAnterior: ['Ctrl+Mayús+↑'],
    Orden.extenderSiguiente: ['Ctrl+Mayús+↓'],
    Orden.imprimir: ['Ctrl+P'],
    Orden.ayuda: ['F1'],
  };
}

/// Combinación pulsada: `Ctrl+Mayús+L`, como se escribe en la lista.
String? combinacion(KeyEvent e, {required bool ctrl, required bool alt, required bool mayus}) {
  final k = e.logicalKey;
  var tecla = switch (k) {
    LogicalKeyboardKey.arrowUp => '↑',
    LogicalKeyboardKey.arrowDown => '↓',
    LogicalKeyboardKey.tab => 'Tab',
    LogicalKeyboardKey.space => 'Espacio',
    _ => k.keyLabel.toUpperCase(),
  };
  if (tecla.isEmpty || tecla.length > 7) return null;
  // Con Mayús cada teclado da un signo: se vuelve al de la tecla.
  if (mayus) {
    switch (tecla) {
      // `=` y `*` son Mayús+0 y Mayús++ en los teclados en español.
      case '_' || '=':
        tecla = '-';
      case '*':
        tecla = '+';
      case '<' || '>' || '[' || ']' || '{' || '}':
        mayus = false;
    }
  }
  return [if (ctrl) 'Ctrl', if (alt) 'Alt', if (mayus) 'Mayús', tecla].join('+');
}

/// Teclas pulsadas ahora mismo. En Mac manda Comando.
String? combinacionPulsada(KeyEvent e) {
  final h = HardwareKeyboard.instance;
  return combinacion(
    e,
    ctrl: _mac ? h.isMetaPressed : h.isControlPressed,
    alt: h.isAltPressed,
    mayus: h.isShiftPressed,
  );
}

bool get _mac => defaultTargetPlatform == TargetPlatform.macOS;

Orden? ordenDe(IdiomaAtajos idioma, String? combinacion) {
  if (combinacion == null) return null;
  for (final o in Orden.values) {
    if (idioma.de(o).contains(combinacion)) return o;
  }
  return null;
}

/// Combinaciones que el editor de la biblioteca usa para cosas que aquí no
/// valen (código, títulos, citas, enlaces, casillas, imágenes). Si Word no las
/// usa, se dejan pasar al navegador.
bool esDeLaBiblioteca(String? combinacion) => const {
  'Ctrl+`', 'Ctrl+Mayús+~', 'Ctrl+Mayús+B', 'Ctrl+K', 'Ctrl+Mayús+C', 'Ctrl+G', 'Ctrl+F', //
  'Ctrl+M', 'Ctrl+Mayús+M', 'Ctrl+Mayús+S', 'Ctrl+Mayús+L', 'Ctrl+Mayús+O', 'Ctrl+B',
  'Ctrl+0', 'Ctrl+1', 'Ctrl+2', 'Ctrl+3', 'Ctrl+4', 'Ctrl+5', 'Ctrl+6',
}.contains(combinacion);

/// Teclas que un navegador no cede en una pestaña.
const _reservadas = {'Ctrl+N', 'Ctrl+T'};

/// El atajo que conviene enseñar en los botones, aquí y ahora.
String? atajoVisible(IdiomaAtajos idioma, Orden o, {bool? ventanaPropia}) {
  final todos = idioma.de(o);
  if (todos.isEmpty) return null;
  final libre = ventanaPropia ?? ventana.enVentanaPropia;
  return escribir(todos.firstWhere((c) => libre || !_reservadas.contains(c), orElse: () => todos.first));
}

/// Como se lee en el teclado de cada uno.
String escribir(String combinacion) {
  final c = switch (combinacion) {
    'Ctrl+>' => 'Ctrl+Mayús+>',
    _ => combinacion,
  };
  return _mac ? c.replaceAll('Ctrl+', '⌘').replaceAll('Alt+', '⌥').replaceAll('Mayús+', '⇧') : c;
}

/// Lista de atajos. Devuelve el idioma elegido, por si se cambia.
Future<void> verAtajos(
  BuildContext context, {
  required IdiomaAtajos idioma,
  required ValueChanged<IdiomaAtajos> onIdioma,
}) => showDialog<void>(context: context, builder: (_) => _Atajos(idioma, onIdioma));

class _Atajos extends StatefulWidget {
  const _Atajos(this.idioma, this.onIdioma);

  final IdiomaAtajos idioma;
  final ValueChanged<IdiomaAtajos> onIdioma;

  @override
  State<_Atajos> createState() => _AtajosState();
}

class _AtajosState extends State<_Atajos> {
  late var _idioma = widget.idioma;
  late bool _instalable = ventana.sePuedeInstalar;

  Future<void> _instalar() async {
    final hecho = await ventana.instalarAplicacion();
    if (!mounted) return;
    setState(() => _instalable = false);
    if (hecho) aviso(context, 'Instalada. Ábrela desde su icono para usar todos los atajos.');
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final grupos = <String, List<Orden>>{};
    for (final o in Orden.values) {
      if (_idioma.de(o).isNotEmpty) grupos.putIfAbsent(o.grupo, () => []).add(o);
    }
    final conReservadas = !ventana.enVentanaPropia && Orden.values.any((o) => _idioma.de(o).any(_reservadas.contains));
    return AlertDialog(
      title: const Text('Atajos de teclado'),
      content: SizedBox(
        width: 780,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Los mismos que en Word. Elige en qué idioma lo usas, porque las teclas cambian.',
                style: TextStyle(color: t.tenue),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: SegmentedButton<IdiomaAtajos>(
                  showSelectedIcon: false,
                  segments: [for (final i in IdiomaAtajos.values) ButtonSegment(value: i, label: Text(i.nombre))],
                  selected: {_idioma},
                  onSelectionChanged: (s) {
                    setState(() => _idioma = s.first);
                    widget.onIdioma(s.first);
                  },
                ),
              ),
              if (conReservadas) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.aviso.withValues(alpha: .08),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: t.aviso.withValues(alpha: .3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'En una pestaña, el navegador se queda con Ctrl+N y Ctrl+T (abren otra ventana u otra pestaña). '
                        'Usa Ctrl+Alt+N y Ctrl+Alt+T, o instala la web como aplicación y funcionarán los de siempre.'
                        '${_instalable ? '' : ' En Chrome: menú ⋮, «Transmitir, guardar y compartir», «Instalar página como aplicación».'}',
                      ),
                      if (_instalable) ...[
                        const SizedBox(height: 10),
                        FilledButton.tonal(onPressed: _instalar, child: const Text('Instalar como aplicación')),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, c) {
                  final ancho = c.maxWidth >= 640 ? (c.maxWidth - 32) / 2 : c.maxWidth;
                  return Wrap(
                    spacing: 32,
                    children: [
                      for (final g in grupos.entries) SizedBox(width: ancho, child: _grupo(g.key, g.value, t)),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar'))],
    );
  }

  Widget _grupo(String nombre, List<Orden> ordenes, Tonos t) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 4),
        child: Text(
          nombre.toUpperCase(),
          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: t.tenue, letterSpacing: .6),
        ),
      ),
      for (final o in ordenes)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 5),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: t.linea)),
          ),
          child: Row(
            children: [
              Expanded(child: Text(o.nombre, style: const TextStyle(fontSize: 13.5))),
              const SizedBox(width: 8),
              for (final c in _idioma.de(o)) Padding(padding: const EdgeInsets.only(left: 4), child: _Tecla(c)),
            ],
          ),
        ),
    ],
  );
}

class _Tecla extends StatelessWidget {
  const _Tecla(this.combinacion);

  final String combinacion;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: t.papel,
        border: Border.all(color: t.linea),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(escribir(combinacion), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}
