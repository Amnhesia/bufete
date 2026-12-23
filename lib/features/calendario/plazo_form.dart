import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/plazos_legales.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/campo_fecha.dart';
import '../../widgets/comunes.dart';

/// Con [notificacion] el formulario se abre ya en «calcular desde la
/// notificación», con esa fecha; [titulo] propone la descripción.
Future<void> editarPlazo(BuildContext context, WidgetRef ref,
        {Plazo? plazo, String? expedienteId, DateTime? fecha, DateTime? notificacion, String? titulo}) =>
    showDialog<void>(
      context: context,
      builder: (_) => _PlazoForm(plazo, expedienteId, fecha, notificacion: notificacion, titulo: titulo),
    );

void refrescarPlazos(WidgetRef ref) => ref.invalidate(plazosProvider);

class _PlazoForm extends ConsumerStatefulWidget {
  const _PlazoForm(this.plazo, this.expedienteId, this.fecha, {this.notificacion, this.titulo});

  final Plazo? plazo;
  final String? expedienteId;
  final DateTime? fecha;
  final DateTime? notificacion;
  final String? titulo;

  @override
  ConsumerState<_PlazoForm> createState() => _PlazoFormState();
}

class _PlazoFormState extends ConsumerState<_PlazoForm> {
  final _form = GlobalKey<FormState>();
  late final Plazo? p = widget.plazo;
  late final _titulo = TextEditingController(text: p?.titulo ?? widget.titulo);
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

  late bool _calcular = p == null && widget.notificacion != null;
  late DateTime _notificacion = widget.notificacion ?? DateTime.now();
  Computo _computo = Computo.habiles;
  bool _guardando = false;

  /// Plazo de la tabla legal elegido, si lo hay.
  PlazoLegal? _legal;
  bool _casilla = false;
  bool _todasLasVias = false;

  /// Último título puesto a partir del plazo legal: si el usuario no lo ha
  /// cambiado, se sustituye al elegir otro.
  String? _tituloPropuesto;

  @override
  void dispose() {
    for (final c in [_titulo, _lugar, _descripcion, _dias]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _casillaAplicable => _legal?.judicial ?? true;

  Computado? get _calculada {
    final n = int.tryParse(_dias.text);
    final maximo = _computo == Computo.meses ? 36 : 400;
    if (n == null || n <= 0 || n > maximo) return null;
    return computarPlazo(
      ref.read(calendarioProcesalProvider),
      _notificacion,
      n,
      _computo,
      casilla: _casilla && _casillaAplicable,
      judicial: _legal?.judicial ?? true,
      traslada: _legal?.traslada ?? true,
      // En el contencioso administrativo surte efecto al día siguiente.
      diasCasilla: _legal?.area == AreaPlazo.contencioso ? 1 : 2,
    );
  }

  void _elegirLegal(String? id) {
    final legal = plazoLegal(id);
    setState(() {
      _legal = legal;
      if (legal == null) return;
      _dias.text = '${legal.cantidad}';
      _computo = legal.computo;
      final actual = _titulo.text.trim();
      if (actual.isEmpty || actual == _tituloPropuesto) {
        _titulo.text = legal.acto;
        _tituloPropuesto = legal.acto;
      }
    });
  }

  /// Nota que queda en el plazo para saber de dónde sale la fecha.
  String _nota(Computado c) {
    final n = _dias.text;
    final duracion = _legal?.duracion ??
        switch (_computo) {
          Computo.meses => n == '1' ? '1 mes' : '$n meses',
          Computo.naturales => '$n días naturales',
          Computo.habiles => '$n días hábiles',
        };
    final b = StringBuffer('Plazo: $duracion');
    if (_legal != null) b.write(' (${_legal!.base})');
    b.write('. ');
    if (_casilla && _casillaAplicable) {
      b.write('Ingresó a la casilla electrónica el ${fechaCorta(_notificacion)} '
          'y surtió efecto el ${fechaCorta(c.efecto)}.');
    } else {
      b.write('Notificado el ${fechaCorta(_notificacion)}.');
    }
    return b.toString();
  }

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    final calculo = _calcular ? _calculada : null;
    var dia = _calcular ? calculo?.vencimiento : _fecha;
    if (dia == null) return;
    var descripcion = _descripcion.text.trim();
    if (calculo != null) {
      final nota = _nota(calculo);
      if (!descripcion.contains(nota)) descripcion = descripcion.isEmpty ? nota : '$nota\n$descripcion';
    }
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
          descripcion: descripcion,
          completado: p?.completado ?? false,
          avisoDias: _aviso,
          avisarCliente: _avisarCliente && _expediente != null,
          clave: p?.clave,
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
    final expediente = expedientes.where((e) => e.id == _expediente).firstOrNull;
    final sugeridas = areasSugeridas(expediente);
    final areas = <AreaPlazo>[
      ...(_todasLasVias || sugeridas.isEmpty ? AreaPlazo.values : sugeridas),
      // El plazo ya elegido sigue en la lista aunque cambie el expediente.
      if (_legal != null && !_todasLasVias && sugeridas.isNotEmpty && !sugeridas.contains(_legal!.area))
        _legal!.area,
    ];
    final cabecera = Theme.of(context).textTheme.labelSmall?.copyWith(color: t.tenue, fontWeight: FontWeight.w700);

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
              DropdownButtonFormField<String>(
                key: ValueKey(areas.length),
                initialValue: _legal?.id ?? '',
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: 'Plazo legal',
                  helperText: _legal == null
                      ? 'Elige lo que se notificó y se propone el plazo que fija la ley'
                      : '${_legal!.duracion} · ${_legal!.base}',
                  helperMaxLines: 2,
                ),
                items: [
                  const DropdownMenuItem(value: '', child: Text('Otro: indico yo los días')),
                  for (final area in areas) ...[
                    DropdownMenuItem(
                      enabled: false,
                      value: 'area:${area.name}',
                      child: Text(area.etiqueta.toUpperCase(), style: cabecera),
                    ),
                    for (final pl in plazosLegales.where((pl) => pl.area == area))
                      DropdownMenuItem(
                        value: pl.id,
                        child: Text('${pl.acto} · ${pl.duracion}', overflow: TextOverflow.ellipsis),
                      ),
                  ],
                ],
                onChanged: _elegirLegal,
              ),
              if (sugeridas.isNotEmpty && !_todasLasVias)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => setState(() => _todasLasVias = true),
                    child: const Text('Ver los plazos de otras vías'),
                  ),
                ),
              const SizedBox(height: 12),
              Rejilla(columnas: 3, children: [
                CampoFecha(
                  etiqueta: _casilla && _casillaAplicable ? 'Ingresó a la casilla el' : 'Notificado el',
                  valor: _notificacion,
                  onCambio: (d) => setState(() => _notificacion = d),
                ),
                TextFormField(
                  controller: _dias,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                      labelText: 'Plazo', suffixText: _computo == Computo.meses ? 'meses' : 'días'),
                  onChanged: (_) => setState(() {
                    // Si se cambia el número, deja de ser el plazo legal tal cual.
                    if (_legal != null && _dias.text != '${_legal!.cantidad}') _legal = null;
                  }),
                ),
                DropdownButtonFormField<Computo>(
                  key: ValueKey(_computo),
                  initialValue: _computo,
                  decoration: const InputDecoration(labelText: 'Cómputo'),
                  items: [
                    for (final c in Computo.values) DropdownMenuItem(value: c, child: Text(c.etiqueta)),
                  ],
                  onChanged: (v) => setState(() {
                    _computo = v!;
                    if (_legal != null && _legal!.computo != v) _legal = null;
                  }),
                ),
              ]),
              if (_casillaAplicable)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: _casilla,
                  onChanged: (v) => setState(() => _casilla = v!),
                  title: const Text('Notificada por casilla electrónica (SINOE)'),
                  subtitle: Text(_legal?.area == AreaPlazo.contencioso
                      ? 'En lo contencioso administrativo surte efecto el día hábil siguiente al ingreso '
                          'y el plazo corre desde el día siguiente'
                      : 'Surte efecto el segundo día hábil siguiente al ingreso y el plazo '
                          'corre desde el día siguiente (art. 155-C LOPJ)'),
                ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.papel,
                  border: Border.all(color: t.linea),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: calculada == null
                    ? Text(
                        _computo == Computo.meses
                            ? 'Indica un número de meses válido (de 1 a 36).'
                            : 'Indica un número de días válido (de 1 a 400).',
                        style: TextStyle(color: t.alerta))
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        if (_casilla && _casillaAplicable)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text('Surte efecto el ${fechaLarga(calculada.efecto)}',
                                style: TextStyle(color: t.tenue)),
                          ),
                        Text.rich(TextSpan(children: [
                          const TextSpan(text: 'Último día: '),
                          TextSpan(
                              text: fechaLarga(calculada.vencimiento),
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          TextSpan(
                              text: '  (${relativo(calculada.vencimiento)})',
                              style: TextStyle(color: t.tenue)),
                        ])),
                        if (_legal?.nota != null) ...[
                          const SizedBox(height: 6),
                          Text(_legal!.nota!, style: TextStyle(color: t.tenue, fontSize: 13)),
                        ],
                        const SizedBox(height: 6),
                        Text('Comprueba siempre el plazo que indique la resolución notificada.',
                            style: TextStyle(color: t.tenue, fontSize: 12)),
                      ]),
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
