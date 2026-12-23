import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/membrete_docx.dart';
import '../../../widgets/comunes.dart';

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
