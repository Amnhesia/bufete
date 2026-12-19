import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/campo_fecha.dart';
import '../../widgets/comunes.dart';

Future<void> editarPlazo(BuildContext context, WidgetRef ref,
        {Plazo? plazo, String? expedienteId, DateTime? fecha}) =>
    showDialog<void>(
      context: context,
      builder: (_) => _PlazoForm(plazo, expedienteId, fecha),
    );

void refrescarPlazos(WidgetRef ref) => ref.invalidate(plazosProvider);

class _PlazoForm extends ConsumerStatefulWidget {
  const _PlazoForm(this.plazo, this.expedienteId, this.fecha);

  final Plazo? plazo;
  final String? expedienteId;
  final DateTime? fecha;

  @override
  ConsumerState<_PlazoForm> createState() => _PlazoFormState();
}

class _PlazoFormState extends ConsumerState<_PlazoForm> {
  final _form = GlobalKey<FormState>();
  late final Plazo? p = widget.plazo;
  late final _titulo = TextEditingController(text: p?.titulo);
  late final _lugar = TextEditingController(text: p?.lugar);
  late final _descripcion = TextEditingController(text: p?.descripcion);
  late final _dias = TextEditingController(text: '20');
  late TipoPlazo _tipo = p?.tipo ?? TipoPlazo.vencimiento;
  late String? _expediente = p?.expedienteId ?? widget.expedienteId;
  late String? _responsable = p?.responsableId ?? ref.read(usuarioProvider)?.id;
  late DateTime _fecha = p?.fecha ?? widget.fecha ?? DateTime.now();
  late bool _todoElDia = p?.todoElDia ?? true;
  late TimeOfDay _hora = p == null || p!.todoElDia
      ? const TimeOfDay(hour: 10, minute: 0)
      : TimeOfDay.fromDateTime(p!.fecha);
  late int _aviso = p?.avisoDias ?? ref.read(ajustesProvider).value?.avisoDias ?? 3;
  late bool _avisarCliente = p?.avisarCliente ?? false;

  bool _calcular = false;
  DateTime _notificacion = DateTime.now();
  bool _habiles = true;
  bool _guardando = false;

  @override
  void dispose() {
    for (final c in [_titulo, _lugar, _descripcion, _dias]) {
      c.dispose();
    }
    super.dispose();
  }

  DateTime? get _calculada {
    final n = int.tryParse(_dias.text);
    if (n == null || n <= 0 || n > 400) return null;
    return ref.read(calendarioProcesalProvider).vencimiento(_notificacion, n, habiles: _habiles);
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    var dia = _calcular ? _calculada : _fecha;
    if (dia == null) return;
    if (!_todoElDia) dia = DateTime(dia.year, dia.month, dia.day, _hora.hour, _hora.minute);
    setState(() => _guardando = true);
    final repo = ref.read(repoProvider);
    final ok = await intentar(context, () => repo.guardarPlazo(Plazo(
          id: p?.id ?? repo.nuevoId(),
          titulo: _titulo.text.trim(),
          fecha: _todoElDia ? soloDia(dia!) : dia!,
          tipo: _tipo,
          expedienteId: _expediente,
          responsableId: _responsable,
          todoElDia: _todoElDia,
          lugar: _lugar.text.trim(),
          descripcion: _descripcion.text.trim(),
          completado: p?.completado ?? false,
          avisoDias: _aviso,
          avisarCliente: _avisarCliente && _expediente != null,
        )));
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok) {
      refrescarPlazos(ref);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final expedientes = (ref.watch(expedientesProvider).value ?? const <Expediente>[])
        .where((e) => e.activo || e.id == _expediente)
        .toList();
    final usuarios = (ref.watch(usuariosProvider).value ?? const <Usuario>[])
        .where((u) => u.activo)
        .toList();
    final calculada = _calcular ? _calculada : null;

    return DialogoFormulario(
      titulo: p == null ? 'Nuevo plazo o cita' : 'Editar',
      guardando: _guardando,
      onGuardar: _guardar,
      ancho: 620,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<TipoPlazo>(
              segments: [
                for (final tp in TipoPlazo.values)
                  ButtonSegment(value: tp, label: Text(tp.etiqueta)),
              ],
              selected: {_tipo},
              showSelectedIcon: false,
              onSelectionChanged: (s) => setState(() {
                _tipo = s.first;
                if (_tipo == TipoPlazo.audiencia || _tipo == TipoPlazo.reunion) _todoElDia = false;
              }),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _titulo,
              autofocus: p == null,
              decoration: const InputDecoration(
                  labelText: 'Descripción', hintText: 'p. ej. Contestación a la demanda'),
              validator: obligatorio,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String?>(
              initialValue: _expediente,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Expediente'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Sin expediente')),
                for (final e in expedientes)
                  DropdownMenuItem(
                      value: e.id,
                      child: Text('${e.referencia} · ${e.titulo}', overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _expediente = v),
            ),
            const SizedBox(height: 18),
            if (p == null && _tipo == TipoPlazo.vencimiento) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _calcular,
                onChanged: (v) => setState(() => _calcular = v),
                title: const Text('Calcular desde la notificación'),
                subtitle: const Text('Cómputo en días hábiles según el calendario del estudio'),
              ),
              const SizedBox(height: 8),
            ],
            if (_calcular) ...[
              Rejilla(columnas: 3, children: [
                CampoFecha(
                  etiqueta: 'Notificado el',
                  valor: _notificacion,
                  onCambio: (d) => setState(() => _notificacion = d),
                ),
                TextFormField(
                  controller: _dias,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Plazo', suffixText: 'días'),
                  onChanged: (_) => setState(() {}),
                ),
                DropdownButtonFormField<bool>(
                  initialValue: _habiles,
                  decoration: const InputDecoration(labelText: 'Cómputo'),
                  items: const [
                    DropdownMenuItem(value: true, child: Text('Hábiles')),
                    DropdownMenuItem(value: false, child: Text('Naturales')),
                  ],
                  onChanged: (v) => setState(() => _habiles = v!),
                ),
              ]),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.papel,
                  border: Border.all(color: t.linea),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: calculada == null
                    ? Text('Indica un número de días válido.', style: TextStyle(color: t.alerta))
                    : Text.rich(TextSpan(children: [
                        const TextSpan(text: 'Último día: '),
                        TextSpan(
                            text: fechaLarga(calculada),
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        TextSpan(
                            text: '  (${relativo(calculada)})',
                            style: TextStyle(color: t.tenue)),
                      ])),
              ),
            ] else
              Rejilla(children: [
                CampoFecha(
                    etiqueta: 'Fecha', valor: _fecha, onCambio: (d) => setState(() => _fecha = d)),
                if (_todoElDia)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _todoElDia,
                    onChanged: (v) => setState(() => _todoElDia = v!),
                    title: const Text('Todo el día'),
                  )
                else
                  Row(children: [
                    Expanded(child: CampoHora(valor: _hora, onCambio: (h) => setState(() => _hora = h))),
                    IconButton(
                      tooltip: 'Todo el día',
                      onPressed: () => setState(() => _todoElDia = true),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ]),
              ]),
            if (!_calcular && !ref.read(calendarioProcesalProvider).esHabil(_fecha) &&
                _tipo == TipoPlazo.vencimiento)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Ojo: la fecha elegida es inhábil.',
                    style: TextStyle(color: t.aviso, fontSize: 13)),
              ),
            const SizedBox(height: 14),
            Rejilla(children: [
              DropdownButtonFormField<String>(
                initialValue: usuarios.any((u) => u.id == _responsable) ? _responsable : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Responsable'),
                items: [
                  for (final u in usuarios)
                    DropdownMenuItem(value: u.id, child: Text(u.nombre, overflow: TextOverflow.ellipsis)),
                ],
                onChanged: (v) => setState(() => _responsable = v),
              ),
              TextFormField(controller: _lugar, decoration: const InputDecoration(labelText: 'Lugar')),
            ]),
            const SizedBox(height: 14),
            TextFormField(
              controller: _descripcion,
              minLines: 2,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Notas'),
            ),
            const SizedBox(height: 18),
            Text('AVISOS POR CORREO',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(color: t.tenue)),
            const SizedBox(height: 10),
            Rejilla(children: [
              DropdownButtonFormField<int>(
                initialValue: _aviso,
                decoration: const InputDecoration(labelText: 'Recordar al responsable'),
                items: [
                  for (final d in const [0, 1, 2, 3, 5, 7, 10, 15])
                    DropdownMenuItem(
                      value: d,
                      child: Text(switch (d) {
                        0 => 'Solo el mismo día',
                        1 => 'El día antes',
                        _ => '$d días antes',
                      }),
                    ),
                ],
                onChanged: (v) => setState(() => _aviso = v!),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _avisarCliente && _expediente != null,
                onChanged: _expediente == null ? null : (v) => setState(() => _avisarCliente = v!),
                title: const Text('Avisar también al cliente'),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
