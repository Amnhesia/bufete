import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/identidad_cej.dart';
import '../../core/tema.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';

/// Documento con el que el usuario actual se identifica en el CEJ, si lo guardó.
final identidadCejProvider = NotifierProvider<IdentidadCejGuardada, IdentidadCej?>(IdentidadCejGuardada.new);

class IdentidadCejGuardada extends Notifier<IdentidadCej?> {
  String? get _usuario => ref.read(usuarioProvider)?.id;

  @override
  IdentidadCej? build() {
    final id = ref.watch(usuarioProvider.select((u) => u?.id));
    return id == null ? null : IdentidadCej.leer(ref.watch(prefsProvider), id);
  }

  Future<void> guardar(IdentidadCej d) async {
    if (_usuario case final id?) await d.guardar(ref.read(prefsProvider), id);
    state = d;
  }

  Future<void> borrar() async {
    if (_usuario case final id?) await IdentidadCej.borrar(ref.read(prefsProvider), id);
    state = null;
  }
}

/// Pide los datos que el CEJ exige a quien consulta. Devuelve true si se guardaron.
Future<bool> editarIdentidadCej(BuildContext context) async =>
    await showDialog<bool>(context: context, builder: (_) => const _IdentidadForm()) ?? false;

class _IdentidadForm extends ConsumerStatefulWidget {
  const _IdentidadForm();

  @override
  ConsumerState<_IdentidadForm> createState() => _IdentidadFormState();
}

class _IdentidadFormState extends ConsumerState<_IdentidadForm> {
  final _form = GlobalKey<FormState>();
  late final IdentidadCej? _previa = ref.read(identidadCejProvider);
  late DocumentoCej _tipo = _previa?.tipo ?? DocumentoCej.dni;
  late final _numero = TextEditingController(text: _previa?.numero);
  late final _verificador = TextEditingController(text: _previa?.verificador);
  late final _emision = TextEditingController(text: _previa == null ? null : fechaCorta(_previa.emision));
  late final _nacimiento = TextEditingController(text: _previa == null ? null : fechaCorta(_previa.nacimiento));

  @override
  void dispose() {
    for (final c in [_numero, _verificador, _emision, _nacimiento]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final verificador = _verificador.text.trim().toUpperCase();
    final ok = await intentar(
      context,
      () => ref
          .read(identidadCejProvider.notifier)
          .guardar(
            IdentidadCej(
              tipo: _tipo,
              numero: _numero.text.trim().toUpperCase(),
              verificador: _tipo == DocumentoCej.dni && verificador.isNotEmpty ? verificador : null,
              emision: leerFechaCorta(_emision.text)!,
              nacimiento: leerFechaCorta(_nacimiento.text)!,
            ),
          ),
      hecho: 'Datos guardados en este navegador',
    );
    if (ok && mounted) Navigator.pop(context, true);
  }

  Widget _fecha(TextEditingController c, String etiqueta, String? Function(String?) validar) => TextFormField(
    controller: c,
    keyboardType: TextInputType.datetime,
    inputFormatters: const [FormatoFecha()],
    decoration: InputDecoration(labelText: etiqueta, hintText: 'dd/mm/aaaa'),
    validator: validar,
  );

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final dni = _tipo == DocumentoCej.dni;
    return DialogoFormulario(
      titulo: 'Mis datos para el CEJ',
      onGuardar: _guardar,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Son los que el CEJ pide en «Validación de identidad del consultante». Se guardan una vez y se ponen '
              'solos en esa ventana; tú solo pulsas «Validar».',
            ),
            const SizedBox(height: 18),
            Rejilla(
              children: [
                DropdownButtonFormField<DocumentoCej>(
                  initialValue: _tipo,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Tipo de documento'),
                  items: [for (final d in DocumentoCej.values) DropdownMenuItem(value: d, child: Text(d.etiqueta))],
                  onChanged: (v) => setState(() => _tipo = v!),
                ),
                TextFormField(
                  controller: _numero,
                  autofocus: _previa == null,
                  keyboardType: dni ? TextInputType.number : TextInputType.text,
                  inputFormatters: [
                    dni
                        ? FilteringTextInputFormatter.digitsOnly
                        : FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                    LengthLimitingTextInputFormatter(dni ? 8 : 12),
                  ],
                  decoration: const InputDecoration(labelText: 'Número de documento'),
                  validator: (v) => validarNumeroCej(_tipo, v),
                ),
                _fecha(
                  _emision,
                  'Fecha de emisión',
                  (v) => validarFechaPasada(
                    v,
                    despuesDe: leerFechaCorta(_nacimiento.text),
                    motivo: 'Es anterior al nacimiento',
                  ),
                ),
                _fecha(_nacimiento, 'Fecha de nacimiento', validarFechaPasada),
                if (dni)
                  TextFormField(
                    controller: _verificador,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
                      LengthLimitingTextInputFormatter(1),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Código de verificación',
                      helperText: 'Va después del guion. Opcional.',
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lock_outline, size: 18, color: t.tenue),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Se guardan solo en este navegador y para tu usuario: no van a la base de datos del estudio. '
                    'En una computadora compartida, mejor no los guardes.',
                    style: TextStyle(color: t.tenue, fontSize: 13),
                  ),
                ),
              ],
            ),
            if (_previa != null) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () async {
                  await ref.read(identidadCejProvider.notifier).borrar();
                  if (!context.mounted) return;
                  aviso(context, 'Datos borrados de este navegador');
                  Navigator.pop(context, false);
                },
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Borrar mis datos'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
