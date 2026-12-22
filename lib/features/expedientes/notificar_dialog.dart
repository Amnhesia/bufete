import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';

/// Redactar y enviar un correo al cliente desde el expediente.
Future<void> notificarCliente(BuildContext context, Expediente e, Cliente c, {String? asunto, String? mensaje}) =>
    showDialog<void>(context: context, builder: (_) => _Notificar(e, c, asunto: asunto, mensaje: mensaje));

class _Notificar extends ConsumerStatefulWidget {
  const _Notificar(this.expediente, this.cliente, {this.asunto, this.mensaje});

  final Expediente expediente;
  final Cliente cliente;

  /// Texto propuesto; si falta, un saludo con el hueco para escribir.
  final String? asunto;
  final String? mensaje;

  @override
  ConsumerState<_Notificar> createState() => _NotificarState();
}

class _NotificarState extends ConsumerState<_Notificar> {
  final _form = GlobalKey<FormState>();
  late final _asunto = TextEditingController(
      text: widget.asunto ?? 'Su asunto ${widget.expediente.referencia}: novedades');
  late final _cuerpo = TextEditingController(text: _plantilla());
  bool _enviando = false;

  String _plantilla() {
    final yo = ref.read(usuarioProvider);
    final saludo = widget.cliente.nombre.contains(',') ? 'Estimados señores' : 'Estimado/a ${widget.cliente.nombre.split(' ').first}';
    return '$saludo:\n\n'
        '${widget.mensaje ?? 'Le escribimos en relación con el asunto «${widget.expediente.titulo}».\n\n'}'
        '\n\n'
        'Quedamos a su disposición para cualquier aclaración.\n\n'
        'Un saludo,\n${yo?.nombre ?? ''}';
  }

  @override
  void dispose() {
    _asunto.dispose();
    _cuerpo.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _enviando = true);
    final ok = await intentar(
      context,
      () => ref.read(repoProvider).enviarCorreo(
            destinatario: widget.cliente.email!,
            asunto: _asunto.text.trim(),
            cuerpo: _cuerpo.text.trim(),
            expedienteId: widget.expediente.id,
          ),
      hecho: 'Correo enviado a ${widget.cliente.email}',
    );
    if (!mounted) return;
    setState(() => _enviando = false);
    if (ok) {
      ref.invalidate(notificacionesProvider);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DialogoFormulario(
      titulo: 'Escribir al cliente',
      textoGuardar: 'Enviar',
      guardando: _enviando,
      onGuardar: _enviar,
      ancho: 620,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Para: ${widget.cliente.nombre} <${widget.cliente.email}>',
                style: TextStyle(color: Tonos.of(context).tenue)),
            const SizedBox(height: 14),
            TextFormField(
              controller: _asunto,
              decoration: const InputDecoration(labelText: 'Asunto'),
              validator: obligatorio,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _cuerpo,
              minLines: 10,
              maxLines: 20,
              decoration: const InputDecoration(labelText: 'Mensaje', alignLabelWithHint: true),
              validator: obligatorio,
            ),
          ],
        ),
      ),
    );
  }
}
