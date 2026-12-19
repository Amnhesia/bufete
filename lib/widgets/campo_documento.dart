import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/consulta.dart';
import '../core/tema.dart';
import '../data/modelos.dart';
import '../data/providers.dart';

/// Número de DNI o RUC con consulta automática: al completar los dígitos se
/// pregunta al servicio y se devuelven nombre (DNI) o razón social y
/// domicilio fiscal (RUC).
class CampoDocumento extends ConsumerStatefulWidget {
  const CampoDocumento({
    super.key,
    required this.controller,
    required this.tipo,
    required this.onEncontrado,
    this.etiqueta,
    this.foco,
  });

  final TextEditingController controller;
  final FocusNode? foco;
  final TipoDocumento tipo;
  final ValueChanged<Identidad> onEncontrado;
  final String? etiqueta;

  @override
  ConsumerState<CampoDocumento> createState() => _CampoDocumentoState();
}

class _CampoDocumentoState extends ConsumerState<CampoDocumento> {
  bool _buscando = false;
  String? _error;
  String? _ok;
  String? _ultimo;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_cambio);
  }

  @override
  void didUpdateWidget(CampoDocumento old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_cambio);
      widget.controller.addListener(_cambio);
    }
    if (old.tipo != widget.tipo) setState(() => _error = _ok = _ultimo = null);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_cambio);
    super.dispose();
  }

  void _cambio() {
    final n = widget.controller.text.trim();
    final digitos = widget.tipo.digitos;
    if (digitos != null && n.length == digitos && n != _ultimo && validarDocumento(widget.tipo, n) == null) {
      unawaited(_consultar());
    } else if (_ok != null || _error != null) {
      if (n != _ultimo) setState(() => _ok = _error = null);
    }
  }

  Future<void> _consultar() async {
    final n = widget.controller.text.trim();
    final invalido = validarDocumento(widget.tipo, n);
    if (n.isEmpty || invalido != null) {
      setState(() => _error = invalido ?? 'Escribe el número');
      return;
    }
    setState(() {
      _buscando = true;
      _error = _ok = null;
      _ultimo = n;
    });
    try {
      final r = await ref.read(repoProvider).consultarDocumento(widget.tipo, n);
      if (!mounted) return;
      widget.onEncontrado(r);
      setState(() => _ok = r.advertencia ?? r.nombre);
    } on ErrorConsulta catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } on Object {
      if (mounted) setState(() => _error = 'No se pudo consultar el documento.');
    } finally {
      if (mounted) setState(() => _buscando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final consultable = widget.tipo == TipoDocumento.dni || widget.tipo == TipoDocumento.ruc;
    return TextFormField(
      controller: widget.controller,
      focusNode: widget.foco,
      keyboardType: consultable ? TextInputType.number : TextInputType.text,
      inputFormatters: [
        if (consultable) FilteringTextInputFormatter.digitsOnly,
        if (widget.tipo.digitos != null) LengthLimitingTextInputFormatter(widget.tipo.digitos),
      ],
      validator: (v) => validarDocumento(widget.tipo, v ?? ''),
      onFieldSubmitted: consultable ? (_) => _consultar() : null,
      decoration: InputDecoration(
        labelText: widget.etiqueta ?? widget.tipo.etiqueta,
        helperText: _error == null ? _ok : null,
        helperMaxLines: 2,
        helperStyle: TextStyle(color: _ok != null && _ok!.startsWith('Contribuyente con') ? t.aviso : t.ok),
        errorText: _error,
        errorMaxLines: 2,
        suffixIcon: !consultable
            ? null
            : _buscando
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : IconButton(
                    tooltip: widget.tipo == TipoDocumento.dni ? 'Consultar en RENIEC' : 'Consultar en SUNAT',
                    onPressed: _consultar,
                    icon: const Icon(Icons.manage_search, size: 20),
                  ),
      ),
    );
  }
}
