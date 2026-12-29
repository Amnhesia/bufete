import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/cej.dart';
import '../../core/complemento.dart';
import '../../core/formato.dart';
import '../../core/identidad_cej.dart';
import '../../core/subida.dart';
import '../../core/tema.dart';
import '../../data/actualizador_cej.dart';
import '../../data/modelos.dart';
import '../../data/novedades.dart';
import '../../data/providers.dart';
import '../../data/puente_cej.dart';
import '../../widgets/comunes.dart';
import '../expedientes/analisis_panel.dart';
import '../expedientes/archivos_actuado.dart';
import '../expedientes/cej_panel.dart';
import 'alta_cej.dart';
import 'complemento.dart';
import 'identidad_cej.dart';

/// Actualiza desde el CEJ los expedientes de la [lista], de uno en uno. Si el
/// navegador no tiene el complemento, primero explica cómo instalarlo. Con
/// [dejarAbierta], la ventana del CEJ no se cierra al terminar.
Future<void> actualizarDesdeCej(
  BuildContext context,
  WidgetRef ref,
  List<Expediente> lista, {
  bool dejarAbierta = false,
}) async {
  if (lista.isEmpty) return;
  final version = ref.read(complementoCejProvider);
  if (version == null || complementoAnticuado(version)) {
    final listo = await instalarComplemento(context, expediente: lista.length == 1 ? lista.first : null);
    if (!listo || !context.mounted) return;
  }
  final otraVez = await showDialog<Expediente>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _Actualizar(lista, dejarAbierta),
  );
  if (otraVez != null && context.mounted) await actualizarDesdeCej(context, ref, [otraVez]);
}

/// Abre el CEJ en blanco para que la persona busque un expediente, y lo guarda
/// con todos sus datos. En el teléfono, sin complemento, solo lo abre.
Future<void> agregarDesdeCej(BuildContext context, WidgetRef ref) async {
  final version = ref.read(complementoCejProvider);
  if (version == null && MediaQuery.sizeOf(context).width < 700) return abrirCejAlCostado(urlCej);
  if (version == null || complementoAnticuado(version, versionAgregar)) {
    final listo = await instalarComplemento(context, minima: versionAgregar);
    if (!listo || !context.mounted) return;
  }
  final r = await showDialog<Object>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const _Actualizar.agregar(),
  );
  if (!context.mounted) return;
  switch (r) {
    case _Otro():
      await agregarDesdeCej(context, ref);
    case final String id:
      context.go('/expedientes/$id');
    case final Expediente e:
      await actualizarDesdeCej(context, ref, [e]);
  }
}

/// La persona quiere agregar otro expediente.
class _Otro {
  const _Otro();
}

/// Abre el CEJ con los datos de [e] ya puestos y lo deja abierto. En el
/// teléfono no hay complementos: se abre sin más.
Future<void> abrirEnCej(BuildContext context, WidgetRef ref, Expediente e) async {
  if (ref.read(complementoCejProvider) == null && MediaQuery.sizeOf(context).width < 700) {
    return abrirCejAlCostado(urlCej);
  }
  await actualizarDesdeCej(context, ref, [e], dejarAbierta: true);
}

/// El que dejó abierta la ventana del CEJ: guarda en su actuado lo que la
/// persona baje ahí, aunque ya haya cerrado el resultado.
ActualizadorCej? _abierto;

const _claveDocumentos = 'bufete.cej.documentos';

/// Expedientes que no tienen «Descargar» en el CEJ, según dijo la persona.
const _claveSinArchivos = 'bufete.cej.sinarchivos';

class _Actualizar extends ConsumerStatefulWidget {
  const _Actualizar(this.lista, this.dejarAbierta) : agrega = false;
  const _Actualizar.agregar() : lista = const [], dejarAbierta = false, agrega = true;

  /// Vacía al agregar uno nuevo.
  final bool agrega;
  final List<Expediente> lista;
  final bool dejarAbierta;

  @override
  ConsumerState<_Actualizar> createState() => _ActualizarState();
}

class _ActualizarState extends ConsumerState<_Actualizar> {
  late final ActualizadorCej _a;
  late final _prefs = ref.read(prefsProvider);
  Set<String> get _sinArchivos => {...?_prefs.getStringList(_claveSinArchivos)};

  @override
  void initState() {
    super.initState();
    _abierto?.dispose();
    _abierto = null;
    final contenedor = ProviderScope.containerOf(context, listen: false);
    final autorId = ref.read(usuarioProvider)?.id;
    final conDocumentos = _prefs.getBool(_claveDocumentos) ?? true;
    IdentidadCej? identidad() => contenedor.read(identidadCejProvider);
    void alGuardar(Expediente e) => refrescarCej(contenedor, e.id);
    void sinArchivos(Expediente e) => _prefs.setStringList(_claveSinArchivos, [..._sinArchivos, e.id]);
    _a = widget.agrega
        ? ActualizadorCej.agregar(
            canal: PuenteCej.instancia,
            repo: ref.read(repoProvider),
            autorId: autorId,
            identidad: identidad,
            conDocumentos: conDocumentos,
            alGuardar: alGuardar,
            alConfirmarSinArchivos: sinArchivos,
          )
        : ActualizadorCej(
            canal: PuenteCej.instancia,
            repo: ref.read(repoProvider),
            cola: widget.lista,
            parteDe: _parte,
            autorId: autorId,
            identidad: identidad,
            conDocumentos: conDocumentos,
            dejarAbierta: widget.dejarAbierta,
            alGuardar: alGuardar,
            // En «Abrir el CEJ» se pregunta siempre: la ventana queda para eso.
            sinArchivos: (e) => !widget.dejarAbierta && _sinArchivos.contains(e.id),
            alConfirmarSinArchivos: sinArchivos,
          );
    _a.iniciar();
  }

  @override
  void dispose() {
    _a.sigueAbierta ? _abierto = _a : _a.dispose();
    super.dispose();
  }

  String _parte(Expediente e) {
    if (e.cejParte case final p?) return p;
    final cliente = ref.read(clientesPorIdProvider)[e.clienteId];
    return parteCej(cliente?.nombre ?? e.contraparte ?? '', empresa: cliente?.esEmpresa ?? false);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _a,
      builder: (context, _) {
        final terminado = _a.fase == FaseCej.terminado;
        final varios = widget.lista.length > 1;
        // Mientras se guarda, el formulario sigue ahí por si algo falla.
        final alta = _a.ficha != null && _a.cola.isEmpty && const {FaseCej.nuevo, FaseCej.guardando}.contains(_a.fase)
            ? GlobalObjectKey<AltaCejState>(_a.ficha!)
            : null;
        return PopScope(
          canPop: terminado,
          child: Dialog(
            // A la izquierda: la ventana del CEJ se abre a la derecha.
            alignment: Alignment.centerLeft,
            insetPadding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: terminado ? 760 : 540,
                maxHeight: MediaQuery.sizeOf(context).height * .9,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 20, 24, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            terminado
                                ? 'Resultado del CEJ'
                                : widget.agrega
                                ? 'Agregar desde el CEJ'
                                : widget.dejarAbierta
                                ? 'Abrir el CEJ'
                                : 'Actualizar desde el CEJ',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        if (varios && !terminado) Text('${_a.indice + 1} de ${widget.lista.length}'),
                      ],
                    ),
                  ),
                  const Divider(),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      child: terminado
                          ? _Resultado(_a, total: _a.cola.length)
                          : alta != null
                          ? AltaCej(_a, key: alta)
                          : _enCurso(context),
                    ),
                  ),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: terminado
                          ? [
                              if (widget.agrega && _a.resultados.isNotEmpty) ...[
                                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
                                const SizedBox(width: 8),
                                OutlinedButton(
                                  onPressed: () => Navigator.pop(context, const _Otro()),
                                  child: const Text('Agregar otro'),
                                ),
                                const SizedBox(width: 8),
                                FilledButton(
                                  onPressed: () => Navigator.pop(context, _a.resultados.first.expediente.id),
                                  child: const Text('Ver el expediente'),
                                ),
                              ] else
                                FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
                            ]
                          : alta != null
                          ? [
                              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
                              const SizedBox(width: 8),
                              FilledButton(
                                onPressed: _a.fase == FaseCej.nuevo ? () => alta.currentState?.guardar() : null,
                                child: Text(_a.fase == FaseCej.nuevo ? 'Guardar expediente' : 'Guardando…'),
                              ),
                            ]
                          : _a.fase == FaseCej.documentos
                          // Los movimientos ya están guardados: no hay nada que cancelar.
                          ? [OutlinedButton(onPressed: _a.saltar, child: const Text('Dejar los que faltan'))]
                          : _a.fase == FaseCej.sinBoton
                          ? [
                              TextButton(onPressed: _a.saltar, child: const Text('Ahora no')),
                              const SizedBox(width: 8),
                              OutlinedButton(onPressed: _a.noTieneArchivos, child: const Text('No tiene archivos')),
                            ]
                          : [
                              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
                              if (varios) ...[
                                const SizedBox(width: 8),
                                OutlinedButton(onPressed: _a.saltar, child: const Text('Saltar este')),
                              ],
                            ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _enCurso(BuildContext context) {
    final t = Tonos.of(context);
    final e = _a.cola.isEmpty ? null : _a.actual;
    final parte = e == null ? '' : _parte(e);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (e == null)
          const Text('Busca el expediente en la ventana del CEJ, como siempre. Al abrir su detalle se guarda con todo.')
        else ...[
          Text('${e.referencia} · ${e.titulo}', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text([e.autos!, if (parte.isNotEmpty) 'parte: $parte'].join('  ·  '), style: TextStyle(color: t.tenue)),
        ],
        const SizedBox(height: 18),
        _Estado(_a),
        const SizedBox(height: 14),
        CheckboxListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _a.conDocumentos,
          onChanged: (v) {
            ref.read(prefsProvider).setBool(_claveDocumentos, v!);
            setState(() => _a.conDocumentos = v);
          },
          title: const Text('Traer también los archivos que falten'),
          subtitle: Text(
            'Cada uno queda en su actuado, también en los que ya estaban registrados. '
            'Hasta ${_a.maximo} por expediente cada vez.',
          ),
        ),
        if (_a.resultados.isNotEmpty) ...[
          const Divider(height: 28),
          for (final c in _a.resultados)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(Icons.check, size: 16, color: t.ok),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('${c.expediente.referencia}: ${resumenCej(c)}', style: const TextStyle(fontSize: 13)),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// Qué está pasando y qué tiene que hacer la persona.
class _Estado extends StatelessWidget {
  const _Estado(this.a);

  final ActualizadorCej a;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final (IconData? icono, String titulo, String? texto) = switch (a.fase) {
      FaseCej.abriendo => (null, 'Abriendo el CEJ…', a.detalle),
      FaseCej.captcha when a.cola.isEmpty => (
        Icons.search,
        'Busca el expediente en el CEJ',
        'Pon su número, o los filtros, la parte y el código de la imagen, y pulsa «Consultar». Los datos de tu documento '
            'se ponen solos cuando los pida.',
      ),
      FaseCej.captcha => (
        Icons.keyboard_outlined,
        'Escribe el código de la imagen',
        a.detalle == null
            ? 'El número ya está puesto en la ventana del CEJ. Escribe el código y pulsa «Consultar»: lo demás se hace solo.'
            : 'En la ventana del CEJ completa también: ${a.detalle}. Luego pulsa «Consultar».',
      ),
      FaseCej.pausa => (Icons.hourglass_top, 'El CEJ está en pausa', a.detalle),
      FaseCej.pausaLarga => (
        Icons.hourglass_top,
        'El CEJ sigue en pausa',
        'Lleva más de 2 minutos con «Consultar» apagado. Puedes seguir esperando, o reintentar y escribir un código nuevo.',
      ),
      FaseCej.identidad => (
        Icons.badge_outlined,
        'El CEJ pide validar tu identidad',
        'Guarda tus datos una vez y se pondrán solos cuando los pida, o complétalos en su ventana.',
      ),
      FaseCej.identidadLista => (
        Icons.badge_outlined,
        a.detalle == null ? 'Tus datos ya están puestos' : 'Falta un dato de tu identidad',
        a.detalle == null
            ? 'Revísalos en la ventana del CEJ y pulsa «Validar».'
            : 'Completa en la ventana del CEJ: ${a.detalle}. Si lo agregas en «Cambiar mis datos», no tendrás que '
                  'escribirlo otra vez.',
      ),
      FaseCej.verificacion => (
        Icons.shield_outlined,
        'El CEJ pide una verificación',
        'Complétala en su ventana, o espera a que termine de cargar.',
      ),
      FaseCej.sinResultados => (
        Icons.search_off,
        'El CEJ no encontró el expediente',
        'Revisa en su ventana la casilla «Parte»: los dos apellidos o la razón social de cualquiera de las partes. '
            'La que funcione queda guardada para la próxima vez.',
      ),
      FaseCej.elegir when a.cola.isEmpty => (
        Icons.list_alt,
        'Elige el expediente en la lista',
        'Abre en la ventana del CEJ el que quieras agregar.',
      ),
      FaseCej.elegir => (
        Icons.list_alt,
        a.detalle == null ? 'Elige el expediente en la lista' : 'Ese no es el expediente',
        a.detalle ?? 'El número exacto no aparece entre los resultados. Abre en su ventana el que corresponda.',
      ),
      FaseCej.rechazado => (
        Icons.block,
        'El CEJ rechazó la conexión',
        'Suele pasar con una VPN activa o después de muchas consultas seguidas. Espera unos minutos y reintenta.',
      ),
      FaseCej.leyendo => (null, 'Leyendo el expediente…', null),
      FaseCej.nuevo => (Icons.person_search_outlined, '¿Quién es tu cliente?', a.detalle),
      FaseCej.guardando => (null, 'Guardando los movimientos…', null),
      FaseCej.documentos => (null, 'Trayendo los archivos…', _avance()),
      FaseCej.sinBoton => (
        Icons.ads_click,
        '¿Este expediente tiene «Descargar» en el CEJ?',
        'Los movimientos ya están guardados, pero no se ve ningún botón para bajar archivos. Si tú lo ves en la '
            'ventana del CEJ, pulsa abajo «Sí, mostrar cuál es» y después el botón: llegarán todos a sus actuados y la '
            'próxima vez se hará solo.',
      ),
      FaseCej.detenido => (Icons.error_outline, 'No se completó', a.detalle),
      FaseCej.terminado => (Icons.check, 'Listo', null),
    };
    final color = a.fase == FaseCej.detenido || a.fase == FaseCej.rechazado
        ? t.alerta
        : a.fase.esperaPersona
        ? t.aviso
        : t.tenue;
    final reintentar = const {
      FaseCej.detenido,
      FaseCej.rechazado,
      FaseCej.elegir,
      FaseCej.sinResultados,
      FaseCej.pausaLarga,
    }.contains(a.fase);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox.square(
            dimension: 24,
            child: icono == null
                ? const Padding(padding: EdgeInsets.all(3), child: CircularProgressIndicator(strokeWidth: 2))
                : Icon(icono, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                if (texto != null) ...[const SizedBox(height: 4), Text(texto)],
                if (reintentar || a.fase.esperaPersona) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (a.fase == FaseCej.identidad || a.fase == FaseCej.identidadLista)
                        OutlinedButton.icon(
                          onPressed: () async {
                            if (await editarIdentidadCej(context)) a.ponerIdentidad();
                          },
                          icon: const Icon(Icons.badge_outlined, size: 18),
                          label: Text(a.fase == FaseCej.identidad ? 'Guardar mis datos' : 'Cambiar mis datos'),
                        ),
                      if (a.fase.esperaPersona)
                        OutlinedButton.icon(
                          onPressed: a.mostrarVentana,
                          icon: const Icon(Icons.open_in_new, size: 18),
                          label: const Text('Ver la ventana del CEJ'),
                        ),
                      if (a.fase == FaseCej.sinBoton) _CopiarInforme(a.informe),
                      if (reintentar)
                        OutlinedButton.icon(
                          onPressed: a.reintentar,
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Reintentar'),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _avance() =>
      '${a.documentosTraidos} de ${a.documentosPedidos}. No cierres la ventana del CEJ hasta que termine.';
}

class _Resultado extends StatelessWidget {
  const _Resultado(this.a, {required this.total});

  final ActualizadorCej a;
  final int total;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final lista = a.resultados;
    // Primero los que traen algo.
    final orden = [...lista.where((c) => !c.sinNovedades), ...lista.where((c) => c.sinNovedades)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (lista.isEmpty) const Text('No se actualizó ningún expediente.'),
        if (a.agrega && lista.isNotEmpty) ...[
          Text(
            a.yaEstaba
                ? 'Este expediente ya estaba en la aplicación: se actualizó con lo que trae el CEJ.'
                : 'Expediente guardado.',
            style: TextStyle(color: a.yaEstaba ? t.aviso : t.ok, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
        ],
        if (a.sigueAbierta) ...[
          if (lista.any((c) => c.aMano))
            _Pendiente(
              titulo: 'Falta que pulses «Descargar» en el CEJ',
              texto:
                  'En la ventana del CEJ, los movimientos que faltan tienen su botón marcado en amarillo. Púlsalos y '
                  'cada archivo llegará solo a su actuado.',
              boton: OutlinedButton.icon(
                onPressed: a.mostrarVentana,
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('Ver la ventana del CEJ'),
              ),
            )
          else
            Text(
              'La ventana del CEJ sigue abierta en este expediente. Lo que bajes ahí con «Descargar» quedará en su '
              'actuado.',
              style: TextStyle(color: t.tenue),
            ),
          const SizedBox(height: 14),
        ],
        for (final (i, c) in orden.indexed) ...[if (i > 0) const Divider(height: 32), _Cambios(c, a)],
        if (lista.isNotEmpty && lista.length < total) ...[
          const Divider(height: 32),
          Text(
            total - lista.length == 1 ? 'Quedó 1 sin revisar.' : 'Quedaron ${total - lista.length} sin revisar.',
            style: TextStyle(color: t.aviso),
          ),
        ],
      ],
    );
  }
}

/// Lo que le toca hacer a la persona para tener los archivos.
class _Pendiente extends StatelessWidget {
  const _Pendiente({required this.titulo, required this.texto, required this.boton});

  final String titulo;
  final String texto;
  final Widget boton;

  @override
  Widget build(BuildContext context) {
    final color = Tonos.of(context).aviso;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
          const SizedBox(height: 4),
          Text(texto),
          const SizedBox(height: 12),
          boton,
        ],
      ),
    );
  }
}

/// Los archivos que el navegador dejó en la computadora: se eligen todos juntos
/// y cada uno va a su actuado.
class _EnComputadora extends StatefulWidget {
  const _EnComputadora(this.c, this.a);

  final CambiosCej c;
  final ActualizadorCej a;

  @override
  State<_EnComputadora> createState() => _EnComputadoraState();
}

class _EnComputadoraState extends State<_EnComputadora> {
  List<String> _dudas = const [];
  bool _guardando = false;

  Future<void> _elegir() async {
    final elegidos = await elegirArchivos();
    if (elegidos == null || elegidos.isEmpty || !mounted) return;
    setState(() => _guardando = true);
    final dudas = await widget.a.adjuntarDescargados(widget.c, elegidos);
    if (!mounted) return;
    setState(() {
      _guardando = false;
      _dudas = dudas;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final n = widget.c.enComputadora.length;
    if (n == 0 && _dudas.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (n > 0)
            _Pendiente(
              titulo: n == 1 ? '1 archivo está en tu computadora' : '$n archivos están en tu computadora',
              texto:
                  'Están en Descargas › Bufete CEJ › ${widget.c.expediente.autos}. '
                  '${n == 1 ? 'Elígelo ahí e irá' : 'Elígelos ahí, todos juntos, y cada uno irá'} a su actuado.',
              boton: FilledButton.icon(
                onPressed: _guardando ? null : _elegir,
                icon: const Icon(Icons.attach_file, size: 18),
                label: Text(_guardando ? 'Guardando…' : 'Elegir los archivos'),
              ),
            ),
          for (final d in _dudas)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(d, style: TextStyle(color: t.aviso, fontSize: 13)),
            ),
        ],
      ),
    );
  }
}

class _Cambios extends ConsumerWidget {
  const _Cambios(this.c, this.a);

  final CambiosCej c;
  final ActualizadorCej a;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final e = c.expediente;
    final guardado = ref.watch(expedientesPorIdProvider)[e.id];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('${e.referencia} · ${e.titulo}', style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(resumenCej(c), style: TextStyle(color: c.nuevos.isEmpty && c.documentos == 0 ? t.tenue : t.ok)),
        _EnComputadora(c, a),
        if (c.estado != null) _Cambio('Estado', e.cejEstado, c.estado!),
        if (c.especialista != null) _Cambio('Especialista', e.especialista, c.especialista!),
        if (c.archivado && (guardado?.activo ?? false))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Text('El Poder Judicial lo da por terminado.', style: TextStyle(color: t.aviso)),
                TextButton(
                  onPressed: () async {
                    await intentar(
                      context,
                      () => ref
                          .read(repoProvider)
                          .guardarExpediente(guardado!.copyWith(estado: EstadoExpediente.archivado)),
                      hecho: 'Expediente archivado',
                    );
                    ref.invalidate(expedientesProvider);
                  },
                  child: const Text('Archivarlo aquí también'),
                ),
              ],
            ),
          ),
        if (c.nuevos.isNotEmpty) _Lectura(c),
        _ArchivosTraidos(c),
        _Faltantes(c, abierta: a.sigueAbierta),
        const SizedBox(height: 6),
        for (final m in c.nuevos.take(30)) FilaMovimientoCej(m, nuevo: true, expedienteId: e.id),
        if (c.nuevos.length > 30)
          Text('…y ${c.nuevos.length - 30} más en el historial.', style: TextStyle(color: t.tenue)),
      ],
    );
  }
}

/// Los archivos que acaban de llegar, para abrirlos aquí mismo, o por qué no
/// llegó ninguno.
class _ArchivosTraidos extends ConsumerWidget {
  const _ArchivosTraidos(this.c);

  final CambiosCej c;

  static const _maximo = 10;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final nota = TextStyle(fontSize: 13, color: t.tenue);
    if (c.traidos.isEmpty) {
      final texto = switch (c.ofrecidos) {
        0 when c.sinLeer == 0 => 'Este expediente no tiene archivos para descargar en el CEJ.',
        final n? when c.sinTraer == 0 && c.fallidos.isEmpty && c.enComputadora.isEmpty =>
          n == 1
              ? 'El único archivo que ofrece el CEJ ya estaba en su actuado.'
              : 'Los $n archivos que ofrece el CEJ ya estaban en sus actuados.',
        _ => null,
      };
      if (texto == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(texto, style: nota),
            if (c.ofrecidos == 0)
              TextButton(
                onPressed: () {
                  final prefs = ref.read(prefsProvider);
                  prefs.setStringList(_claveSinArchivos, [
                    ...?prefs.getStringList(_claveSinArchivos)?.where((id) => id != c.expediente.id),
                  ]);
                  // Se vuelve a consultar, y esta vez se pregunta cuál es el botón.
                  Navigator.pop(context, c.expediente);
                },
                child: const Text('Sí tiene: volver a mirar'),
              ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Archivos traídos', style: TextStyle(fontWeight: FontWeight.w600)),
          for (final (m, a) in c.traidos.take(_maximo))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    [
                      fechaCorta(m.fecha),
                      m.acto,
                      if (m.resolucion != null) 'Res. ${m.resolucion}',
                    ].nonNulls.join(' · '),
                    style: const TextStyle(fontSize: 13),
                  ),
                  BotonVerArchivo(a),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Text(
            c.traidos.length > _maximo
                ? '…y ${c.traidos.length - _maximo} más. Están en el historial del expediente, en «Con archivo».'
                : 'Quedan en el historial del expediente, en «Con archivo».',
            style: nota,
          ),
        ],
      ),
    );
  }
}

/// Los archivos que no llegaron y por qué.
class _Faltantes extends StatelessWidget {
  const _Faltantes(this.c, {required this.abierta});

  final CambiosCej c;

  /// La ventana del CEJ sigue abierta en este expediente.
  final bool abierta;

  @override
  Widget build(BuildContext context) {
    final lineas = [
      if (c.sinLeer > 0)
        '${c.sinLeer == 1 ? 'No se entendió 1 movimiento' : 'No se entendieron ${c.sinLeer} movimientos'} del CEJ y no '
            'consta aquí. Copia el informe técnico y envíalo para corregirlo; mientras tanto, usa «Pegar movimientos».',
      if (c.sinBoton)
        'No se vio ningún «Descargar» en la página del CEJ. Si lo tiene, actualiza solo este expediente y muéstrale el '
            'botón en la ventana del CEJ.',
      ...c.fallidos,
      if (c.sinTraer > 0)
        '${c.sinTraer == 1 ? 'Quedó 1 archivo' : 'Quedaron ${c.sinTraer} archivos'} por traer. '
            '${c.sinPedir
                ? 'Pulsa «Actualizar» y marca «Traer también los archivos que falten».'
                : abierta && c.aMano
                ? 'Están marcados en la ventana del CEJ.'
                : 'Pulsa «Actualizar» otra vez para seguir.'}',
    ];
    if (lineas.isEmpty) return const SizedBox.shrink();
    final color = Tonos.of(context).aviso;
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            c.sinLeer > 0
                ? 'Quedó algo sin leer'
                : c.aMano
                ? 'Archivos que no llegaron'
                : 'Archivos por traer',
            style: TextStyle(fontWeight: FontWeight.w600, color: color),
          ),
          for (final l in lineas)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(l, style: TextStyle(color: color, fontSize: 13)),
            ),
          if (c.aMano || c.sinBoton || c.sinLeer > 0)
            Align(alignment: Alignment.centerLeft, child: _CopiarInforme(c.informe)),
        ],
      ),
    );
  }
}

/// Copia cómo está hecha la página del CEJ, para quien mantiene el complemento.
class _CopiarInforme extends StatefulWidget {
  const _CopiarInforme(this.informe);

  final String? informe;

  @override
  State<_CopiarInforme> createState() => _CopiarInformeState();
}

class _CopiarInformeState extends State<_CopiarInforme> {
  bool _copiado = false;

  @override
  Widget build(BuildContext context) {
    final texto = widget.informe;
    if (texto == null) return const SizedBox.shrink();
    return Tooltip(
      message: 'Cómo está hecha la página del CEJ, para poder corregir el complemento.\nNo lleva nombres, sumillas ni números.',
      child: TextButton.icon(
        onPressed: () async {
          await Clipboard.setData(ClipboardData(text: texto));
          if (mounted) setState(() => _copiado = true);
        },
        icon: Icon(_copiado ? Icons.check : Icons.copy, size: 16),
        label: Text(_copiado ? 'Informe copiado' : 'Copiar informe técnico'),
      ),
    );
  }
}

/// Qué significa lo nuevo, qué toca hacer y qué se marcó en la agenda.
class _Lectura extends ConsumerWidget {
  const _Lectura(this.c);

  final CambiosCej c;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final e = ref.watch(expedientesPorIdProvider)[c.expediente.id];
    final a = ref.watch(analisisProvider(c.expediente.id));
    final ultimo = a?.ultimo;
    if (e == null || a == null || ultimo == null || !e.activo) return const SizedBox.shrink();
    final agenda = resumenAgenda(c.novedades.agenda);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: t.linea),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${ultimo.titular} · ${a.etapa.etiqueta}', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(ultimo.explicacion, style: const TextStyle(fontSize: 13.5)),
          PasosBreves(e.id),
          if (c.leyendo) ...[
            const SizedBox(height: 8),
            Text('Leyendo sus archivos…', style: TextStyle(fontSize: 13, color: t.tenue)),
          ],
          if (a.posicion == null || a.posicionDeducida != null) ...[const SizedBox(height: 12), PreguntaPosicion(e, a)],
          if (agenda != null || c.novedades.error != null) ...[
            const SizedBox(height: 12),
            Text(
              c.novedades.error ?? '$agenda.',
              style: TextStyle(fontSize: 13, color: c.novedades.error == null ? t.ok : t.alerta),
            ),
          ],
        ],
      ),
    );
  }
}

class _Cambio extends StatelessWidget {
  const _Cambio(this.dato, this.antes, this.ahora);

  final String dato;
  final String? antes;
  final String ahora;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$dato: ',
              style: TextStyle(color: t.tenue),
            ),
            if (antes != null)
              TextSpan(
                text: '$antes → ',
                style: TextStyle(color: t.tenue),
              ),
            TextSpan(
              text: ahora,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
