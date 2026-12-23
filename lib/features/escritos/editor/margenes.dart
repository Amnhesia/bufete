import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/membrete_docx.dart';
import '../../../core/tema.dart';
import '../../../widgets/comunes.dart';
import 'controlador.dart';

/// Deja cada margen dentro de lo que admite la hoja.
Margenes ajustarMargenes(HojaDocx hoja, Margenes m) {
  var r = m;
  for (final b in Borde.values) {
    final (minimo, maximo) = hoja.limites(b, actuales: r);
    r = r.con(b, r.de(b).clamp(minimo, maximo));
  }
  return r;
}

double? leerCm(String? texto) {
  final v = double.tryParse((texto ?? '').trim().replaceAll(',', '.'));
  return v == null ? null : v * puntosPorCm;
}

/// Pide los cuatro márgenes en centímetros. Null si se cancela.
Future<Margenes?> pedirMargenes(BuildContext context, HojaDocx hoja, Margenes actuales) =>
    showDialog<Margenes>(context: context, builder: (_) => _MargenesForm(hoja, actuales));

class _MargenesForm extends StatefulWidget {
  const _MargenesForm(this.hoja, this.actuales);

  final HojaDocx hoja;
  final Margenes actuales;

  @override
  State<_MargenesForm> createState() => _MargenesFormState();
}

class _MargenesFormState extends State<_MargenesForm> {
  final _form = GlobalKey<FormState>();
  late final _campos = {for (final b in Borde.values) b: TextEditingController(text: numeroCm(widget.actuales.de(b)))};

  @override
  void dispose() {
    for (final c in _campos.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// Un campo sin tocar conserva su medida exacta.
  Margenes get _escritos {
    var m = widget.actuales;
    _campos.forEach((b, c) {
      final v = leerCm(c.text);
      if (v != null && c.text.trim() != numeroCm(widget.actuales.de(b))) m = m.con(b, v);
    });
    return m;
  }

  String? _validar(Borde b, String? texto) {
    if (leerCm(texto) == null) return 'Escribe una medida';
    final m = _escritos;
    final (minimo, maximo) = widget.hoja.limites(b, actuales: m);
    if (m.de(b) < minimo - .2) return 'Mínimo ${numeroCm(minimo)} cm';
    // Si entre los dos no dejan sitio, se señala el que se cambió.
    bool tocado(Borde x) => m.de(x) != widget.actuales.de(x);
    if (m.de(b) > maximo + .2 && (tocado(b) || !tocado(b.opuesto))) return 'No deja sitio para el texto';
    return null;
  }

  void _aceptar() {
    if (_form.currentState!.validate()) Navigator.pop(context, ajustarMargenes(widget.hoja, _escritos));
  }

  @override
  Widget build(BuildContext context) {
    return DialogoFormulario(
      titulo: 'Márgenes',
      ancho: 440,
      textoGuardar: 'Aplicar',
      onGuardar: _aceptar,
      child: Form(
        key: _form,
        child: Rejilla(
          children: [
            for (final b in Borde.values)
              TextFormField(
                controller: _campos[b],
                autofocus: b == Borde.superior,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'))],
                decoration: InputDecoration(labelText: b.etiqueta, suffixText: 'cm'),
                validator: (v) => _validar(b, v),
                onFieldSubmitted: (_) => _aceptar(),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pide las sangrías de los párrafos seleccionados. Null si se cancela; una
/// medida a null se deja como está.
Future<({double? izquierda, double? derecha, double? primera})?> pedirSangrias(
  BuildContext context,
  MedidasParrafo actuales,
  double anchoTexto,
) => showDialog(context: context, builder: (_) => _SangriasForm(actuales, anchoTexto));

class _SangriasForm extends StatefulWidget {
  const _SangriasForm(this.actuales, this.anchoTexto);

  final MedidasParrafo actuales;
  final double anchoTexto;

  @override
  State<_SangriasForm> createState() => _SangriasFormState();
}

class _SangriasFormState extends State<_SangriasForm> {
  final _form = GlobalKey<FormState>();
  late final _izquierda = _campo(widget.actuales.izquierda);
  late final _derecha = _campo(widget.actuales.derecha);
  late final _primera = _campo(widget.actuales.primera);

  // Si los párrafos no miden lo mismo, la casilla vacía los deja como están.
  TextEditingController _campo(double v) => TextEditingController(text: widget.actuales.distintas ? '' : numeroCm(v));

  @override
  void dispose() {
    _izquierda.dispose();
    _derecha.dispose();
    _primera.dispose();
    super.dispose();
  }

  double? _medida(TextEditingController c, double actual) {
    final t = c.text.trim();
    if (t.isEmpty) return null;
    return t == numeroCm(actual) && !widget.actuales.distintas ? actual : leerCm(t);
  }

  String? _validar(String? texto) {
    if ((texto ?? '').trim().isEmpty) return widget.actuales.distintas ? null : 'Escribe una medida';
    if (leerCm(texto) == null) return 'Escribe una medida';
    final suma = [_izquierda, _derecha, _primera].fold(0.0, (s, c) => s + (leerCm(c.text) ?? 0));
    return suma > widget.anchoTexto - 2 * puntosPorCm ? 'No queda sitio para el texto' : null;
  }

  void _aceptar() {
    if (!_form.currentState!.validate()) return;
    final a = widget.actuales;
    Navigator.pop(context, (
      izquierda: _medida(_izquierda, a.izquierda),
      derecha: _medida(_derecha, a.derecha),
      primera: a.lista ? null : _medida(_primera, a.primera),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final a = widget.actuales;
    return DialogoFormulario(
      titulo: 'Sangrías',
      ancho: 440,
      textoGuardar: 'Aplicar',
      onGuardar: _aceptar,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              a.parrafos > 1
                  ? 'Se aplica a los ${a.parrafos} párrafos seleccionados.'
                        '${a.distintas ? ' Ahora no miden lo mismo: lo que dejes vacío no cambia.' : ''}'
                  : 'Se aplica solo a este párrafo.',
              style: TextStyle(color: Tonos.of(context).tenue),
            ),
            const SizedBox(height: 14),
            for (final (nombre, c) in [
              ('Izquierda', _izquierda),
              ('Derecha', _derecha),
              if (!a.lista) ('Primera línea', _primera),
            ]) ...[
              TextFormField(
                controller: c,
                autofocus: c == _izquierda,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'))],
                decoration: InputDecoration(labelText: nombre, suffixText: 'cm'),
                validator: _validar,
                onFieldSubmitted: (_) => _aceptar(),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}
