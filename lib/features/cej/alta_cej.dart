import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analisis/analisis.dart';
import '../../core/analisis/vias.dart' show detectarVia;
import '../../core/tema.dart';
import '../../data/actualizador_cej.dart';
import '../../data/ficha_cej.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';
import '../expedientes/expediente_form.dart' show siguienteReferencia;

/// Un expediente recién leído del CEJ, con todo puesto: solo falta decir quién
/// es el cliente.
class AltaCej extends ConsumerStatefulWidget {
  const AltaCej(this.a, {super.key});

  final ActualizadorCej a;

  @override
  ConsumerState<AltaCej> createState() => AltaCejState();
}

class AltaCejState extends ConsumerState<AltaCej> {
  final _form = GlobalKey<FormState>();
  late final FichaCej _ficha = widget.a.ficha!;
  late final _titulo = TextEditingController(text: _ficha.titulo);
  late final _nombre = TextEditingController();
  late String _materia = _ficha.materia;

  /// La parte elegida; si no es ninguna, el cliente se elige o se escribe.
  ParteCej? _parte;
  bool _otro = false;
  String? _clienteId;
  Posicion? _posicion;

  /// Si falla lo demás, al reintentar no se crea otra vez.
  Cliente? _creado;

  @override
  void initState() {
    super.initState();
    _otro = _ficha.partes.isEmpty;
    ref.read(clientesProvider.future).then((clientes) {
      if (mounted && _parte == null && !_otro) _elegir(_ficha.sugerida(clientes));
    });
  }

  @override
  void dispose() {
    _titulo.dispose();
    _nombre.dispose();
    super.dispose();
  }

  void _elegir(ParteCej? p) => setState(() {
    _parte = p;
    _otro = p == null && _ficha.partes.isEmpty;
    _posicion = p?.posicion;
  });

  /// Guarda el cliente, si es nuevo, y el expediente. Falso si falta algo.
  bool guardar() {
    final elegido = _parte != null || _otro;
    if (!_form.currentState!.validate()) return false;
    if (!elegido) {
      aviso(context, 'Elige quién es tu cliente', error: true);
      return false;
    }
    final contenedor = ProviderScope.containerOf(context, listen: false);
    final repo = ref.read(repoProvider);
    final yo = ref.read(usuarioProvider);
    final parte = _parte;
    final titulo = _titulo.text.trim(), nombre = _nombre.text.trim();
    final materia = _materia, posicion = _posicion;
    final previo = _otro ? _clienteId : null;
    final ficha = _ficha;
    widget.a.guardarNuevo(() async {
      final clientes = await repo.clientes();
      final cliente =
          _creado ??
          (previo != null
              ? clientes.firstWhere((c) => c.id == previo)
              : parte == null
              ? null
              : FichaCej.clienteDe(parte, clientes)) ??
          await repo.guardarCliente(
            Cliente(
              id: repo.nuevoId(),
              nombre: parte?.nombre ?? nombre,
              tipoDocumento: parte?.empresa ?? false ? TipoDocumento.ruc : TipoDocumento.dni,
            ),
          );
      _creado = cliente;
      final e = await repo.guardarExpediente(
        ficha.expediente(
          id: repo.nuevoId(),
          referencia: siguienteReferencia(await repo.expedientes()),
          clienteId: cliente.id,
          hoy: DateTime.now(),
          titulo: titulo,
          materia: materia,
          posicion: posicion,
          responsableId: yo == null || yo.rol == Rol.asistente ? null : yo.id,
        ),
      );
      contenedor.invalidate(clientesProvider);
      return e;
    });
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final f = _ficha;
    final clientes = ref.watch(clientesProvider).value ?? const <Cliente>[];
    final via = detectarVia(
      f.expediente(id: '', referencia: '', clienteId: '', hoy: DateTime.now(), titulo: _titulo.text, materia: _materia),
      const [],
    ).via;
    final tenue = TextStyle(color: t.tenue, fontSize: 13);
    Widget dato(String nombre, String? valor) => valor == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$nombre: ',
                    style: TextStyle(color: t.tenue),
                  ),
                  TextSpan(text: valor),
                ],
              ),
            ),
          );

    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SelectableText('${f.numero}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
          dato('Órgano', f.organo),
          dato('Juez', f.juez),
          dato('Especialista', f.especialista),
          dato('Proceso', f.proceso),
          dato('Estado', f.situacion),
          dato('Movimientos', '${f.movimientos}'),
          if (widget.a.detalle case final error?) ...[
            const SizedBox(height: 12),
            Text('No se guardó: $error', style: TextStyle(color: t.alerta)),
          ],
          const Divider(height: 32),
          const Text('¿Quién es tu cliente?', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
          const SizedBox(height: 4),
          if (f.partes.isEmpty)
            Text('El CEJ no mostró las partes del proceso. Elige a tu cliente o escribe su nombre.', style: tenue)
          else
            RadioGroup<Object>(
              groupValue: _otro ? 'otro' : _parte,
              onChanged: (v) => v is ParteCej
                  ? _elegir(v)
                  : setState(() {
                      _parte = null;
                      _otro = true;
                      _posicion = null;
                    }),
              child: Column(
                children: [
                  for (final p in f.partes)
                    RadioListTile<Object>(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: p,
                      title: Text(p.nombre, style: const TextStyle(fontSize: 14.5)),
                      subtitle: Text(
                        [
                          p.rol[0] + p.rol.substring(1).toLowerCase(),
                          if (FichaCej.clienteDe(p, clientes) != null) 'ya es tu cliente',
                        ].join(' · '),
                        style: tenue,
                      ),
                    ),
                  const RadioListTile<Object>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: 'otro',
                    title: Text('Otra persona', style: TextStyle(fontSize: 14.5)),
                  ),
                ],
              ),
            ),
          if (_otro) ...[
            const SizedBox(height: 10),
            Rejilla(
              children: [
                DropdownButtonFormField<String?>(
                  initialValue: _clienteId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Cliente'),
                  items: [
                    const DropdownMenuItem(child: Text('Cliente nuevo')),
                    for (final c in clientes)
                      DropdownMenuItem(
                        value: c.id,
                        child: Text(c.nombre, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _clienteId = v),
                ),
                if (_clienteId == null)
                  TextFormField(
                    controller: _nombre,
                    decoration: const InputDecoration(labelText: 'Nombre o razón social'),
                    validator: obligatorio,
                  ),
              ],
            ),
          ],
          if (_otro || _parte != null && _parte!.posicion == null) ...[
            const SizedBox(height: 14),
            DropdownButtonFormField<Posicion?>(
              initialValue: _posicion,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'El cliente es',
                helperText: 'De eso depende qué plazos son tuyos y cuáles de la otra parte.',
              ),
              items: [
                const DropdownMenuItem(child: Text('Sin indicar')),
                for (final p in Posicion.values) DropdownMenuItem(value: p, child: Text(nombrePosicion(via, p))),
              ],
              onChanged: (v) => setState(() => _posicion = v),
            ),
          ],
          const SizedBox(height: 18),
          TextFormField(
            controller: _titulo,
            maxLength: 160,
            decoration: const InputDecoration(labelText: 'Materia o pretensión', counterText: ''),
            validator: obligatorio,
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _materia,
            decoration: const InputDecoration(labelText: 'Materia'),
            items: [for (final m in materias) DropdownMenuItem(value: m, child: Text(m))],
            onChanged: (v) => setState(() => _materia = v!),
          ),
          const SizedBox(height: 14),
          Text(
            widget.a.ventanaCerrada
                ? 'Se cerró la ventana del CEJ: se guarda todo menos los archivos. Luego se traen con «Actualizar».'
                : 'Se guarda con el órgano, el especialista, el estado, las partes, los movimientos y sus archivos, y sus '
                      'plazos van a la agenda. El resto se completa en su ficha.',
            style: tenue,
          ),
        ],
      ),
    );
  }
}
