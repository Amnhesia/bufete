import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/consulta.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/campo_documento.dart';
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
  late final _ocupacion = TextEditingController(text: widget.cliente?.ocupacion);
  late final _representante = TextEditingController(text: widget.cliente?.representante);
  late TipoDocumento _tipo = widget.cliente?.tipoDocumento ?? TipoDocumento.dni;
  late String? _estadoCivil = widget.cliente?.estadoCivil;
  late final _notas = TextEditingController(text: widget.cliente?.notas);
  late bool _avisos = widget.cliente?.avisosCorreo ?? true;
  bool _guardando = false;

  @override
  void dispose() {
    for (final c in [_nombre, _documento, _email, _telefono, _domicilio, _ocupacion, _representante, _notas]) {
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
        tipoDocumento: _tipo,
        documento: _documento.text.trim().toUpperCase(),
        email: _email.text.trim(),
        telefono: _telefono.text.trim(),
        domicilio: _domicilio.text.trim(),
        ocupacion: _empresa ? null : _ocupacion.text.trim(),
        estadoCivil: _empresa ? null : _estadoCivil,
        representante: _empresa ? _representante.text.trim() : null,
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

  bool get _empresa => _tipo == TipoDocumento.ruc;

  /// Con DNI solo llega el nombre: ocupación y domicilio se escriben a mano.
  /// Con RUC llegan razón social y domicilio fiscal.
  void _rellenar(Identidad r) {
    _nombre.text = r.nombre;
    if (r.domicilio != null) _domicilio.text = r.domicilio!;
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
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 170,
                child: DropdownButtonFormField<TipoDocumento>(
                  initialValue: _tipo,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Documento'),
                  items: [
                    for (final t in TipoDocumento.values)
                      DropdownMenuItem(value: t, child: Text(t.etiqueta, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => setState(() => _tipo = v!),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CampoDocumento(
                  controller: _documento,
                  tipo: _tipo,
                  etiqueta: 'Número',
                  onEncontrado: _rellenar,
                ),
              ),
            ]),
            const SizedBox(height: 14),
            TextFormField(
              controller: _nombre,
              decoration: InputDecoration(labelText: _empresa ? 'Razón social' : 'Nombres y apellidos'),
              validator: obligatorio,
            ),
            const SizedBox(height: 14),
            if (_empresa)
              TextFormField(
                  controller: _representante,
                  decoration: const InputDecoration(labelText: 'Representante legal'))
            else
              Rejilla(children: [
                TextFormField(
                    controller: _ocupacion, decoration: const InputDecoration(labelText: 'Ocupación')),
                DropdownButtonFormField<String>(
                  initialValue: estadosCiviles.contains(_estadoCivil) ? _estadoCivil : null,
                  decoration: const InputDecoration(labelText: 'Estado civil'),
                  items: [for (final e in estadosCiviles) DropdownMenuItem(value: e, child: Text(e))],
                  onChanged: (v) => setState(() => _estadoCivil = v),
                ),
              ]),
            const SizedBox(height: 14),
            TextFormField(
                controller: _domicilio,
                decoration: InputDecoration(labelText: _empresa ? 'Domicilio fiscal' : 'Domicilio real')),
            const SizedBox(height: 14),
            Rejilla(children: [
              TextFormField(
                  controller: _telefono,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Teléfono')),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Correo electrónico'),
                validator: correoValido,
              ),
            ]),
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
              subtitle: const Text('Recordatorios de audiencias y plazos marcados para el cliente'),
            ),
          ],
        ),
      ),
    );
  }
}
