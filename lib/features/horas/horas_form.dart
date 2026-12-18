import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/campo_fecha.dart';
import '../../widgets/comunes.dart';

Future<void> registrarHoras(BuildContext context, {String? expedienteId, RegistroHoras? registro}) =>
    showDialog<void>(context: context, builder: (_) => _HorasForm(expedienteId, registro));

class _HorasForm extends ConsumerStatefulWidget {
  const _HorasForm(this.expedienteId, this.registro);

  final String? expedienteId;
  final RegistroHoras? registro;

  @override
  ConsumerState<_HorasForm> createState() => _HorasFormState();
}

class _HorasFormState extends ConsumerState<_HorasForm> {
  final _form = GlobalKey<FormState>();
  late final r = widget.registro;
  late final _horas = TextEditingController(text: r == null ? '' : '${r!.minutos ~/ 60}');
  late final _minutos = TextEditingController(text: r == null ? '' : '${r!.minutos % 60}');
  late final _concepto = TextEditingController(text: r?.concepto);
  late String? _expediente = r?.expedienteId ?? widget.expedienteId;
  late DateTime _fecha = r?.fecha ?? DateTime.now();
  late bool _facturable = r?.facturable ?? true;
  bool _guardando = false;

  @override
  void dispose() {
    _horas.dispose();
    _minutos.dispose();
    _concepto.dispose();
    super.dispose();
  }

  int get _total => (int.tryParse(_horas.text) ?? 0) * 60 + (int.tryParse(_minutos.text) ?? 0);

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _guardando = true);
    final repo = ref.read(repoProvider);
    final ok = await intentar(context, () => repo.guardarHoras(RegistroHoras(
          id: r?.id ?? repo.nuevoId(),
          expedienteId: _expediente!,
          fecha: _fecha,
          minutos: _total,
          concepto: _concepto.text.trim(),
          usuarioId: r?.usuarioId ?? ref.read(usuarioProvider)?.id,
          facturable: _facturable,
        )));
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok) {
      ref.invalidate(horasProvider);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final expedientes = (ref.watch(expedientesProvider).value ?? const <Expediente>[])
        .where((e) => e.activo || e.id == _expediente)
        .toList();
    final digitos = [FilteringTextInputFormatter.digitsOnly];

    return DialogoFormulario(
      titulo: r == null ? 'Registrar tiempo' : 'Editar registro',
      guardando: _guardando,
      onGuardar: _guardar,
      ancho: 520,
      child: Form(
        key: _form,
        child: Column(children: [
          if (widget.expedienteId == null) ...[
            DropdownButtonFormField<String>(
              initialValue: _expediente,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Expediente'),
              items: [
                for (final e in expedientes)
                  DropdownMenuItem(
                      value: e.id,
                      child: Text('${e.referencia} · ${e.titulo}', overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _expediente = v),
              validator: (v) => v == null ? 'Elige un expediente' : null,
            ),
            const SizedBox(height: 14),
          ],
          TextFormField(
            controller: _concepto,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Concepto', hintText: 'Redacción de recurso…'),
            validator: obligatorio,
          ),
          const SizedBox(height: 14),
          Rejilla(columnas: 3, children: [
            CampoFecha(etiqueta: 'Fecha', valor: _fecha, onCambio: (d) => setState(() => _fecha = d)),
            TextFormField(
              controller: _horas,
              keyboardType: TextInputType.number,
              inputFormatters: digitos,
              decoration: const InputDecoration(labelText: 'Horas', suffixText: 'h'),
            ),
            TextFormField(
              controller: _minutos,
              keyboardType: TextInputType.number,
              inputFormatters: digitos,
              decoration: const InputDecoration(labelText: 'Minutos', suffixText: 'min'),
              validator: (_) => _total <= 0 ? 'Indica el tiempo' : null,
            ),
          ]),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _facturable,
            onChanged: (v) => setState(() => _facturable = v),
            title: const Text('Facturable'),
          ),
        ]),
      ),
    );
  }
}
