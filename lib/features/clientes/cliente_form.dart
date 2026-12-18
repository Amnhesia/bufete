import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';

Future<Cliente?> editarCliente(BuildContext context, WidgetRef ref, [Cliente? cliente]) =>
    showDialog<Cliente>(context: context, builder: (_) => _ClienteForm(cliente));

class _ClienteForm extends ConsumerStatefulWidget {
  const _ClienteForm(this.cliente);

  final Cliente? cliente;

  @override
  ConsumerState<_ClienteForm> createState() => _ClienteFormState();
}

class _ClienteFormState extends ConsumerState<_ClienteForm> {
  final _form = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.cliente?.nombre);
  late final _documento = TextEditingController(text: widget.cliente?.documento);
  late final _email = TextEditingController(text: widget.cliente?.email);
  late final _telefono = TextEditingController(text: widget.cliente?.telefono);
  late final _domicilio = TextEditingController(text: widget.cliente?.domicilio);
  late final _notas = TextEditingController(text: widget.cliente?.notas);
  late bool _avisos = widget.cliente?.avisosCorreo ?? true;
  bool _guardando = false;

  @override
  void dispose() {
    for (final c in [_nombre, _documento, _email, _telefono, _domicilio, _notas]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _guardando = true);
    final repo = ref.read(repoProvider);
    Cliente? guardado;
    final ok = await intentar(context, () async {
      guardado = await repo.guardarCliente(Cliente(
        id: widget.cliente?.id ?? repo.nuevoId(),
        nombre: _nombre.text.trim(),
        documento: _documento.text.trim().toUpperCase(),
        email: _email.text.trim(),
        telefono: _telefono.text.trim(),
        domicilio: _domicilio.text.trim(),
        notas: _notas.text.trim(),
        avisosCorreo: _avisos,
      ));
    });
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok) {
      ref.invalidate(clientesProvider);
      Navigator.pop(context, guardado);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DialogoFormulario(
      titulo: widget.cliente == null ? 'Nuevo cliente' : 'Editar cliente',
      guardando: _guardando,
      onGuardar: _guardar,
      child: Form(
        key: _form,
        child: Column(
          children: [
            TextFormField(
              controller: _nombre,
              autofocus: widget.cliente == null,
              decoration: const InputDecoration(labelText: 'Nombre o razón social'),
              validator: obligatorio,
            ),
            const SizedBox(height: 14),
            Rejilla(children: [
              TextFormField(
                  controller: _documento,
                  decoration: const InputDecoration(labelText: 'DNI / NIE / CIF')),
              TextFormField(
                  controller: _telefono,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Teléfono')),
            ]),
            const SizedBox(height: 14),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Correo electrónico'),
              validator: correoValido,
            ),
            const SizedBox(height: 14),
            TextFormField(
                controller: _domicilio, decoration: const InputDecoration(labelText: 'Domicilio')),
            const SizedBox(height: 14),
            TextFormField(
              controller: _notas,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Notas internas'),
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _avisos,
              onChanged: (v) => setState(() => _avisos = v),
              title: const Text('Recibe avisos por correo'),
              subtitle: const Text('Recordatorios de vistas y plazos marcados para el cliente'),
            ),
          ],
        ),
      ),
    );
  }
}
