import 'package:flutter_quill/flutter_quill.dart'
    show Attribute, BackgroundAttribute, ColorAttribute, FontAttribute, SizeAttribute;
import 'package:material_ui/material_ui.dart';

import '../../../core/tema.dart';
import '../../../data/modelos.dart';
import 'atajos.dart';
import 'controlador.dart';
import 'estilos.dart';

const interlineados = <double>[1, 1.15, 1.5, 2];

/// Colores de la paleta de Word, en el orden en que se muestran.
const _paleta = [
  '#000000', '#404040', '#7F7F7F', '#C00000', '#FF0000', '#FFC000', //
  '#00B050', '#0070C0', '#002060', '#7030A0', '#7B2D35', '#C9A86A',
];
const _resaltados = ['#FFFF00', '#00FF00', '#00FFFF', '#FF00FF', '#D9D9D9', '#FDE4B8'];

/// Barra de herramientas al estilo de la pestaña «Inicio» de Word.
class Cinta extends StatelessWidget {
  const Cinta({
    super.key,
    required this.controller,
    required this.foco,
    required this.fuente,
    required this.tamano,
    required this.interlineado,
    this.onBuscar,
    this.onFecha,
    this.onFirma,
    this.margenes = const {},
    this.regla = false,
    this.onRegla,
    this.onSangrias,
    this.atajos = IdiomaAtajos.espanol,
    this.onAtajos,
  });

  final ControladorEscrito controller;
  final FocusNode foco;
  final String fuente;
  final double tamano;
  final double interlineado;
  final VoidCallback? onBuscar;
  final VoidCallback? onFecha;
  final VoidCallback? onFirma;

  /// Opciones del menú de márgenes.
  final Map<String, VoidCallback> margenes;

  /// La regla está a la vista.
  final bool regla;
  final VoidCallback? onRegla;

  /// Abre las medidas exactas de las sangrías.
  final VoidCallback? onSangrias;

  final IdiomaAtajos atajos;
  final VoidCallback? onAtajos;

  void _hacer(VoidCallback accion) {
    accion();
    foco.requestFocus();
  }

  void _alternar(Attribute<dynamic> a) => _hacer(() => controller.alternar(a));

  void _poner(Attribute<dynamic> a) => _hacer(() => controller.poner(a));

  void _cambiarTexto(String Function(String) f) => _hacer(() => controller.cambiarTexto(f));

  /// Nombre del botón con su atajo, si tiene.
  String _con(String nombre, Orden o) {
    final a = atajoVisible(atajos, o);
    return a == null ? nombre : '$nombre ($a)';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final a = controller.getSelectionStyle().attributes;
        bool activo(Attribute<dynamic> x) => a[x.key]?.value == x.value;
        final fuenteActual = a['font']?.value as String? ?? fuente;
        final tamActual = double.tryParse('${a['size']?.value ?? ''}') ?? tamano;
        final alin = a['align']?.value as String? ?? 'left';
        final lista = a['list']?.value as String?;
        final lh = (a['line-height']?.value as num?)?.toDouble() ?? interlineado;
        final color = a['color']?.value as String?;
        final fondo = a['background']?.value as String?;

        String n(double v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';
        void ponerTamano(double v) => _poner(SizeAttribute(n(v)));

        final t = Tonos.of(context);
        return ExcludeFocus(
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border.all(color: t.linea),
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 2),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.start,
              children: [
                _Grupo('Deshacer', [
                  [
                    _Boton(Icons.undo, _con('Deshacer', Orden.deshacer),
                        controller.hasUndo ? () => _hacer(controller.undo) : null),
                    _Boton(Icons.redo, _con('Rehacer', Orden.rehacer),
                        controller.hasRedo ? () => _hacer(controller.redo) : null),
                  ],
                  [
                    _Boton(Icons.search, _con('Buscar y reemplazar', Orden.buscar), onBuscar),
                    _Menu(
                      icono: Icons.text_fields,
                      tooltip: _con('Cambiar mayúsculas y minúsculas', Orden.rotarMayusculas),
                      opciones: {
                        'MAYÚSCULAS': () => _cambiarTexto((s) => s.toUpperCase()),
                        'minúsculas': () => _cambiarTexto((s) => s.toLowerCase()),
                        'Tipo oración.': () => _cambiarTexto(tipoOracion),
                        'Poner En Mayúsculas Cada Palabra': () => _cambiarTexto(cadaPalabra),
                      },
                    ),
                  ],
                ]),
                _Grupo('Fuente', [
                  [
                    _Selector(
                      ancho: 156,
                      texto: fuenteActual,
                      tooltip: 'Fuente',
                      opciones: [
                        for (final f in fuentesDocumento)
                          (f, Text(f, style: TextStyle(fontFamily: familia(f), fontSize: 14)),
                              () => _poner(FontAttribute(f))),
                      ],
                    ),
                    const SizedBox(width: 4),
                    _Selector(
                      ancho: 58,
                      texto: n(tamActual),
                      tooltip: 'Tamaño de fuente',
                      opciones: [for (final s in tamanosFuente) (n(s), Text(n(s)), () => ponerTamano(s))],
                    ),
                    _Boton(Icons.text_increase, _con('Aumentar tamaño', Orden.aumentarLetra),
                        () => _hacer(() => controller.escalarLetra(1, tamano))),
                    _Boton(Icons.text_decrease, _con('Disminuir tamaño', Orden.disminuirLetra),
                        () => _hacer(() => controller.escalarLetra(-1, tamano))),
                  ],
                  [
                    _Boton(Icons.format_bold, _con('Negrita', Orden.negrita), () => _alternar(Attribute.bold),
                        activo: activo(Attribute.bold)),
                    _Boton(Icons.format_italic, _con('Cursiva', Orden.cursiva), () => _alternar(Attribute.italic),
                        activo: activo(Attribute.italic)),
                    _Boton(Icons.format_underlined, _con('Subrayado', Orden.subrayado), () => _alternar(Attribute.underline),
                        activo: activo(Attribute.underline)),
                    _Boton(Icons.format_strikethrough, 'Tachado', () => _alternar(Attribute.strikeThrough),
                        activo: activo(Attribute.strikeThrough)),
                    _Boton(Icons.subscript, _con('Subíndice', Orden.subindice), () => _alternar(Attribute.subscript),
                        activo: activo(Attribute.subscript)),
                    _Boton(Icons.superscript, _con('Superíndice', Orden.superindice), () => _alternar(Attribute.superscript),
                        activo: activo(Attribute.superscript)),
                    _Color(
                      icono: Icons.format_color_text,
                      tooltip: 'Color de fuente',
                      actual: color ?? '#000000',
                      colores: _paleta,
                      automatico: 'Automático',
                      onColor: (c) => _poner(c == null ? Attribute.clone(Attribute.color, null) : ColorAttribute(c)),
                    ),
                    _Color(
                      icono: Icons.border_color,
                      tooltip: 'Color de resaltado',
                      actual: fondo ?? '#FFFF00',
                      colores: _resaltados,
                      automatico: 'Sin color',
                      onColor: (c) =>
                          _poner(c == null ? Attribute.clone(Attribute.background, null) : BackgroundAttribute(c)),
                    ),
                    _Boton(Icons.format_clear, _con('Borrar formato', Orden.limpiarLetra),
                        () => _hacer(controller.limpiarLetra)),
                  ],
                ]),
                _Grupo('Párrafo', [
                  [
                    _Boton(Icons.format_list_bulleted, _con('Viñetas', Orden.vinetas), () => _hacer(() => controller.alternarLista('bullet')),
                        activo: lista == 'bullet'),
                    _Boton(Icons.format_list_numbered, 'Numeración', () => _hacer(() => controller.alternarLista('ordered')),
                        activo: lista == 'ordered'),
                    _Boton(Icons.format_indent_decrease, _con('Disminuir sangría', Orden.quitarSangria),
                        () => _hacer(() => controller.sangrar(-1))),
                    _Boton(Icons.format_indent_increase, _con('Aumentar sangría', Orden.sangrar),
                        () => _hacer(() => controller.sangrar(1))),
                    _Menu(
                      icono: Icons.format_line_spacing,
                      tooltip: 'Interlineado y sangrías',
                      opciones: {
                        for (final v in interlineados)
                          '${(v == lh) ? '✓ ' : '   '}${n(v).replaceAll('.', ',')}':
                              () => _hacer(() => controller.interlinear(v)),
                        '   Sangrías…': ?onSangrias,
                      },
                    ),
                  ],
                  [
                    _Boton(Icons.format_align_left, _con('Alinear a la izquierda', Orden.izquierda),
                        () => _hacer(() => controller.alinear('left')), activo: alin == 'left'),
                    _Boton(Icons.format_align_center, _con('Centrar', Orden.centrar),
                        () => _hacer(() => controller.alinear('center')),
                        activo: alin == 'center'),
                    _Boton(Icons.format_align_right, _con('Alinear a la derecha', Orden.derecha),
                        () => _hacer(() => controller.alinear('right')),
                        activo: alin == 'right'),
                    _Boton(Icons.format_align_justify, _con('Justificar', Orden.justificar),
                        () => _hacer(() => controller.alinear('justify')), activo: alin == 'justify'),
                  ],
                ]),
                if (margenes.isNotEmpty)
                  _Grupo('Página', [
                    [_Menu(icono: Icons.crop_portrait, tooltip: 'Márgenes', opciones: margenes)],
                    [_Boton(Icons.straighten, regla ? 'Ocultar la regla' : 'Mostrar la regla', onRegla, activo: regla)],
                  ]),
                _Grupo('Insertar', [
                  [
                    _Boton(Icons.event_outlined, _con('Fecha de hoy', Orden.fecha), onFecha == null ? null : () => _hacer(onFecha!)),
                    _Boton(Icons.draw_outlined, 'Bloque de firma', onFirma == null ? null : () => _hacer(onFirma!)),
                  ],
                  [if (onAtajos != null) _Boton(Icons.keyboard_outlined, _con('Atajos de teclado', Orden.ayuda), onAtajos)],
                ], ultimo: true),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Grupo extends StatelessWidget {
  const _Grupo(this.titulo, this.filas, {this.ultimo = false});

  final String titulo;
  final List<List<Widget>> filas;
  final bool ultimo;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      margin: const EdgeInsets.only(bottom: 4),
      decoration: BoxDecoration(border: ultimo ? null : Border(right: BorderSide(color: t.linea))),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final f in filas) SizedBox(height: 32, child: Row(mainAxisSize: MainAxisSize.min, children: f)),
        const SizedBox(height: 2),
        Text(titulo, style: TextStyle(fontSize: 10.5, color: t.tenue, letterSpacing: .2)),
      ]),
    );
  }
}

class _Boton extends StatelessWidget {
  const _Boton(this.icono, this.tooltip, this.onPressed, {this.activo = false});

  final IconData icono;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool activo;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 400),
      child: Padding(
        padding: const EdgeInsets.all(1),
        child: Material(
          color: activo ? esquema.primary.withValues(alpha: .13) : Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
            side: activo ? BorderSide(color: esquema.primary.withValues(alpha: .45)) : BorderSide.none,
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(4),
            onTap: onPressed,
            child: SizedBox(
              width: 30,
              height: 28,
              child: Icon(icono,
                  size: 19,
                  semanticLabel: tooltip,
                  color: onPressed == null ? esquema.onSurface.withValues(alpha: .3) : esquema.onSurface),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cuadro desplegable de la cinta (fuente, tamaño).
class _Selector extends StatelessWidget {
  const _Selector({required this.ancho, required this.texto, required this.tooltip, required this.opciones});

  final double ancho;
  final String texto;
  final String tooltip;
  final List<(String, Widget, VoidCallback)> opciones;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    return MenuAnchor(
      menuChildren: [
        for (final (_, w, f) in opciones) MenuItemButton(onPressed: f, child: w),
      ],
      builder: (context, menu, _) => Tooltip(
        message: tooltip,
        waitDuration: const Duration(milliseconds: 400),
        child: InkWell(
          onTap: () => menu.isOpen ? menu.close() : menu.open(),
          borderRadius: BorderRadius.circular(4),
          child: Container(
            width: ancho,
            height: 26,
            padding: const EdgeInsets.only(left: 7, right: 2),
            decoration: BoxDecoration(
              border: Border.all(color: t.linea),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Row(children: [
              Expanded(
                child: Text(texto, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
              ),
              const Icon(Icons.arrow_drop_down, size: 18),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu({required this.icono, required this.tooltip, required this.opciones});

  final IconData icono;
  final String tooltip;
  final Map<String, VoidCallback> opciones;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: [
        for (final e in opciones.entries) MenuItemButton(onPressed: e.value, child: Text(e.key)),
      ],
      builder: (context, menu, _) =>
          _Boton(icono, tooltip, () => menu.isOpen ? menu.close() : menu.open(), activo: menu.isOpen),
    );
  }
}

class _Color extends StatelessWidget {
  const _Color({
    required this.icono,
    required this.tooltip,
    required this.actual,
    required this.colores,
    required this.automatico,
    required this.onColor,
  });

  final IconData icono;
  final String tooltip;
  final String actual;
  final List<String> colores;
  final String automatico;
  final ValueChanged<String?> onColor;

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(onPressed: () => onColor(null), child: Text(automatico)),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
          child: SizedBox(
            width: 6 * 26,
            child: Wrap(children: [
              for (final c in colores)
                Tooltip(
                  message: c,
                  child: InkWell(
                    onTap: () => onColor(c),
                    child: Container(
                      width: 22,
                      height: 22,
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: colorHex(c),
                        border: Border.all(color: const Color(0x33000000)),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      ],
      builder: (context, menu, _) => Stack(alignment: Alignment.bottomCenter, children: [
        _Boton(icono, tooltip, () => menu.isOpen ? menu.close() : menu.open()),
        IgnorePointer(
          child: Container(
            width: 18,
            height: 3.5,
            margin: const EdgeInsets.only(bottom: 4),
            color: colorHex(actual),
          ),
        ),
      ]),
    );
  }
}
