import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analisis/analisis.dart';
import '../../core/analisis/vias.dart' show detectarVia;
import '../../core/cej.dart';
import '../../core/plantillas.dart';
import '../../data/modelos.dart';
import '../../data/novedades.dart';
import '../../data/providers.dart';
import '../../widgets/campo_fecha.dart';
import '../../widgets/comunes.dart';
import '../clientes/cliente_form.dart';

/// Abre el formulario. Si es un expediente nuevo, al guardarlo navega a su ficha.
Future<void> editarExpediente(BuildContext context, WidgetRef ref,
    {Expediente? expediente, String? clienteId}) async {
  final nuevo = await showDialog<Expediente>(
    context: context,
    builder: (_) => _ExpedienteForm(expediente, clienteId),
  );
  if (nuevo != null && expediente == null && context.mounted) {
    context.go('/expedientes/${nuevo.id}');
  }
}

/// Siguiente referencia libre del año: 2026/001, 2026/002…
String siguienteReferencia(Iterable<Expediente> existentes, [DateTime? hoy]) {
  final anio = (hoy ?? DateTime.now()).year;
  var max = 0;
  for (final e in existentes) {
    final partes = e.referencia.split(RegExp('[-/]'));
    if (partes.length == 2 && partes[0] == '$anio') {
      final n = int.tryParse(partes[1]) ?? 0;
      if (n > max) max = n;
    }
  }
  return '$anio-${(max + 1).toString().padLeft(3, '0')}';
}

class _ExpedienteForm extends ConsumerStatefulWidget {
  const _ExpedienteForm(this.expediente, this.clienteId);

  final Expediente? expediente;
  final String? clienteId;

  @override
  ConsumerState<_ExpedienteForm> createState() => _ExpedienteFormState();
}

class _ExpedienteFormState extends ConsumerState<_ExpedienteForm> {
  final _form = GlobalKey<FormState>();
  late final Expediente? e = widget.expediente;
  late final _referencia = TextEditingController(text: e?.referencia);
  late final _titulo = TextEditingController(text: e?.titulo);
  late final _autos = TextEditingController(text: e?.autos);
  late final _organo = TextEditingController(text: e?.organo);
  late final _especialista = TextEditingController(text: e?.especialista);
  late final _procedimiento = TextEditingController(text: e?.procedimiento);
  late final _contraparte = TextEditingController(text: e?.contraparte);
  late final _honorarios = TextEditingController(text: e?.honorarios?.toStringAsFixed(2).replaceAll('.00', ''));
  late final _cejParte = TextEditingController(text: e?.cejParte);
  late final _notas = TextEditingController(text: e?.notas);
  late String? _clienteId = e?.clienteId ?? widget.clienteId;
  late String _materia = e?.materia ?? materias.first;
  late String? _responsable = e?.responsableId ?? ref.read(usuarioProvider)?.id;
  late EstadoExpediente _estado = e?.estado ?? EstadoExpediente.abierto;
  late Posicion? _posicion = e?.posicion;
  late DateTime _apertura = e?.apertura ?? DateTime.now();
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    if (e == null) {
      ref.read(expedientesProvider.future).then((lista) {
        if (mounted && _referencia.text.isEmpty) _referencia.text = siguienteReferencia(lista);
      });
    }
  }

  @override
  void dispose() {
    for (final c in [
      _referencia, _titulo, _autos, _organo, _especialista, _cejParte, _procedimiento, _contraparte, _honorarios,
      _notas,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// El proceso, según lo escrito hasta ahora: cada parte se llama distinto
  /// en cada uno.
  Via _via() => detectarVia(
        Expediente(
          id: '',
          referencia: '',
          clienteId: '',
          titulo: _titulo.text,
          materia: _materia,
          apertura: _apertura,
          autos: _autos.text,
          organo: _organo.text,
          procedimiento: _procedimiento.text,
        ),
        const [],
      ).via;

  Future<void> _guardar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _guardando = true);
    final repo = ref.read(repoProvider);
    final autor = ref.read(usuarioProvider)?.id;
    Expediente? guardado;
    String? agenda;
    // Lo que se sabe del CEJ se conserva mientras el número sea el mismo.
    final previo = '${NumeroCej.leer(e?.autos)}' == '${NumeroCej.leer(_autos.text)}' ? e : null;
    final parte = _cejParte.text.trim().toUpperCase();
    final ok = await intentar(context, () async {
      final nuevo = Expediente(
        id: e?.id ?? repo.nuevoId(),
        referencia: _referencia.text.trim(),
        titulo: _titulo.text.trim(),
        clienteId: _clienteId!,
        materia: _materia,
        apertura: _apertura,
        estado: _estado,
        autos: _autos.text.trim(),
        organo: _organo.text.trim(),
        especialista: _especialista.text.trim(),
        procedimiento: _procedimiento.text.trim(),
        contraparte: _contraparte.text.trim(),
        responsableId: _responsable,
        honorarios: leerNumero(_honorarios.text)?.toDouble(),
        notas: _notas.text.trim(),
        cejRevisado: previo?.cejRevisado,
        cejEstado: previo?.cejEstado,
        cejParte: parte.isEmpty ? null : parte,
        posicion: _posicion,
      );
      if (e == null) {
        guardado = await repo.guardarExpediente(nuevo);
        return;
      }
      // La parte y el proceso deciden qué plazos son del cliente.
      final n = await conAgenda(repo, nuevo.id, autorId: autor, () async => guardado = await repo.guardarExpediente(nuevo));
      agenda = resumenAgenda(n.agenda);
    });
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok) {
      ref.invalidate(expedientesProvider);
      ref.invalidate(plazosProvider);
      if (agenda != null) aviso(context, agenda!);
      Navigator.pop(context, guardado);
    }
  }

  @override
  Widget build(BuildContext context) {
    final clientes = ref.watch(clientesProvider).value ?? const <Cliente>[];
    final usuarios = (ref.watch(usuariosProvider).value ?? const <Usuario>[])
        .where((u) => u.activo && u.rol != Rol.asistente)
        .toList();

    return DialogoFormulario(
      titulo: e == null ? 'Nuevo expediente' : 'Editar expediente ${e!.referencia}',
      guardando: _guardando,
      onGuardar: _guardar,
      ancho: 680,
      child: Form(
        key: _form,
        child: Column(
          children: [
            Rejilla(columnas: 3, children: [
              TextFormField(
                controller: _referencia,
                decoration: const InputDecoration(labelText: 'Referencia interna'),
                validator: obligatorio,
              ),
              DropdownButtonFormField<String>(
                initialValue: _materia,
                decoration: const InputDecoration(labelText: 'Materia'),
                items: [for (final m in materias) DropdownMenuItem(value: m, child: Text(m))],
                onChanged: (v) => setState(() => _materia = v!),
              ),
              DropdownButtonFormField<EstadoExpediente>(
                initialValue: _estado,
                decoration: const InputDecoration(labelText: 'Estado'),
                items: [
                  for (final s in EstadoExpediente.values)
                    DropdownMenuItem(value: s, child: Text(s.etiqueta)),
                ],
                onChanged: (v) => setState(() => _estado = v!),
              ),
            ]),
            const SizedBox(height: 14),
            TextFormField(
              controller: _titulo,
              autofocus: e == null,
              decoration: const InputDecoration(
                  labelText: 'Materia o pretensión', hintText: 'p. ej. Obligación de dar suma de dinero'),
              validator: obligatorio,
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: ValueKey(clientes.length),
                    initialValue: clientes.any((c) => c.id == _clienteId) ? _clienteId : null,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Cliente'),
                    items: [
                      for (final c in clientes)
                        DropdownMenuItem(value: c.id, child: Text(c.nombre, overflow: TextOverflow.ellipsis)),
                    ],
                    onChanged: (v) => setState(() => _clienteId = v),
                    validator: (v) => v == null ? 'Elige un cliente' : null,
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: IconButton.outlined(
                    tooltip: 'Nuevo cliente',
                    onPressed: () async {
                      final c = await editarCliente(context, ref);
                      if (c != null) setState(() => _clienteId = c.id);
                    },
                    icon: const Icon(Icons.person_add_alt, size: 20),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Rejilla(children: [
              ListenableBuilder(
                listenable: Listenable.merge([_procedimiento, _titulo, _autos, _organo]),
                builder: (context, _) {
                  final via = _via();
                  return DropdownButtonFormField<Posicion?>(
                    initialValue: _posicion,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'El cliente es'),
                    items: [
                      const DropdownMenuItem(child: Text('Sin indicar')),
                      for (final p in Posicion.values) DropdownMenuItem(value: p, child: Text(nombrePosicion(via, p))),
                    ],
                    onChanged: (v) => setState(() => _posicion = v),
                  );
                },
              ),
              TextFormField(
                  controller: _contraparte,
                  decoration: const InputDecoration(labelText: 'Parte contraria')),
            ]),
            const SizedBox(height: 22),
            Rejilla(children: [
              TextFormField(
                  controller: _autos,
                  decoration: const InputDecoration(
                      labelText: 'N° de expediente', hintText: '00412-2026-0-1801-JR-CI-05')),
              TextFormField(
                  controller: _procedimiento,
                  decoration: const InputDecoration(
                      labelText: 'Proceso / vía', hintText: 'Proceso abreviado, sumarísimo…')),
            ]),
            const SizedBox(height: 14),
            Rejilla(children: [
              TextFormField(
                  controller: _organo,
                  decoration: const InputDecoration(
                      labelText: 'Juzgado o entidad',
                      hintText: 'Juzgado, sala, fiscalía, notaría o centro de conciliación')),
              TextFormField(
                  controller: _especialista,
                  decoration: const InputDecoration(labelText: 'Especialista legal')),
            ]),
            // Solo si el número es de los que se consultan en el CEJ.
            ListenableBuilder(
              listenable: _autos,
              builder: (context, _) {
                if (NumeroCej.leer(_autos.text) == null) return const SizedBox.shrink();
                final cliente = clientes.where((c) => c.id == _clienteId).firstOrNull;
                final propuesta = parteCej(cliente?.nombre ?? '', empresa: cliente?.esEmpresa ?? false);
                return Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: TextFormField(
                    controller: _cejParte,
                    maxLength: 80,
                    textCapitalization: TextCapitalization.characters,
                    decoration: InputDecoration(
                      labelText: 'Parte para buscar en el CEJ',
                      hintText: propuesta,
                      helperText: propuesta.isEmpty
                          ? 'Los dos apellidos o la razón social de cualquiera de las partes.'
                          : 'Se pone sola al consultar. Vacía, se usa «$propuesta».',
                      counterText: '',
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 22),
            Rejilla(columnas: 3, children: [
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
              CampoFecha(
                  etiqueta: 'Apertura',
                  valor: _apertura,
                  onCambio: (d) => setState(() => _apertura = d)),
              TextFormField(
                controller: _honorarios,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d.,]'))],
                decoration: const InputDecoration(labelText: 'Honorarios pactados', prefixText: 'S/ '),
              ),
            ]),
            const SizedBox(height: 14),
            TextFormField(
              controller: _notas,
              minLines: 2,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'Notas'),
            ),
          ],
        ),
      ),
    );
  }
}
