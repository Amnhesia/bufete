import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/consulta.dart';
import '../../core/descarga.dart';
import '../../core/dias_habiles.dart';
import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../data/repositorio_demo.dart';
import '../../widgets/comunes.dart';
import 'copia_excel.dart';

class AjustesPage extends ConsumerWidget {
  const AjustesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yo = ref.watch(usuarioProvider)!;
    final repo = ref.watch(repoProvider);
    return Pagina(ancho: 900, children: [
      const Cabecera('Ajustes'),
      _Perfil(yo, key: ValueKey(yo.id)),
      const SizedBox(height: 20),
      Asincrono(ref.watch(ajustesProvider),
          builder: (Ajustes a) => _Despacho(a, editable: yo.esAdmin, key: ValueKey(a))),
      const SizedBox(height: 20),
      const _Consulta(),
      if (yo.esAdmin) ...[const SizedBox(height: 20), const _Copia()],
      const SizedBox(height: 20),
      const _Historial(),
      if (repo is RepositorioDemo) ...[
        const SizedBox(height: 20),
        Seccion(
          titulo: 'Demostración',
          child: Row(children: [
            const Expanded(child: Text('Vuelve a cargar los datos de ejemplo y descarta tus cambios.')),
            OutlinedButton(
              onPressed: () async {
                if (!await confirmar(context, 'Restablecer datos',
                    'Se perderá todo lo que hayas creado en la demostración.',
                    accion: 'Restablecer')) {
                  return;
                }
                await repo.restablecer();
                ref.invalidate(clientesProvider);
                ref.invalidate(expedientesProvider);
                ref.invalidate(plazosProvider);
                ref.invalidate(plantillasProvider);
                ref.invalidate(horasProvider);
                ref.invalidate(usuariosProvider);
                ref.invalidate(actividadProvider);
                ref.invalidate(escritosProvider);
                ref.invalidate(notificacionesProvider);
                ref.invalidate(archivosProvider);
                ref.invalidate(enlacesProvider);
                ref.invalidate(actuacionesProvider);
                ref.invalidate(ajustesProvider);
                if (context.mounted) aviso(context, 'Datos de ejemplo restablecidos');
              },
              child: const Text('Restablecer'),
            ),
          ]),
        ),
      ],
    ]);
  }
}

class _Perfil extends ConsumerStatefulWidget {
  const _Perfil(this.yo, {super.key});

  final Usuario yo;

  @override
  ConsumerState<_Perfil> createState() => _PerfilState();
}

class _PerfilState extends ConsumerState<_Perfil> {
  late final _nombre = TextEditingController(text: widget.yo.nombre);
  late final _colegiado = TextEditingController(text: widget.yo.colegiado);
  late final _casilla = TextEditingController(text: widget.yo.casilla);
  late bool _avisos = widget.yo.avisosCorreo;

  @override
  void dispose() {
    _nombre.dispose();
    _colegiado.dispose();
    _casilla.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Seccion(
      titulo: 'Tu perfil',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Rejilla(children: [
          TextField(controller: _nombre, decoration: const InputDecoration(labelText: 'Nombre')),
          TextField(
            controller: _colegiado,
            decoration: const InputDecoration(labelText: 'Registro del colegio', hintText: 'CAL 45872'),
          ),
          TextField(
            controller: _casilla,
            decoration: const InputDecoration(labelText: 'Casilla electrónica SINOE', hintText: '84512'),
          ),
        ]),
        const SizedBox(height: 6),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _avisos,
          onChanged: (v) => setState(() => _avisos = v),
          title: const Text('Recibir recordatorios por correo'),
          subtitle: Text('A ${widget.yo.email}, antes de cada plazo del que seas responsable'),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            onPressed: () async {
              await intentar(
                context,
                () => ref.read(repoProvider).guardarUsuario(widget.yo.copyWith(
                      nombre: _nombre.text.trim(),
                      colegiado: _colegiado.text.trim(),
                      casilla: _casilla.text.trim(),
                      avisosCorreo: _avisos,
                    )),
                hecho: 'Perfil actualizado',
              );
              ref.invalidate(usuariosProvider);
            },
            child: const Text('Guardar perfil'),
          ),
        ),
      ]),
    );
  }
}

class _Despacho extends ConsumerStatefulWidget {
  const _Despacho(this.ajustes, {super.key, required this.editable});

  final Ajustes ajustes;
  final bool editable;

  @override
  ConsumerState<_Despacho> createState() => _DespachoState();
}

class _DespachoState extends ConsumerState<_Despacho> {
  late final _nombre = TextEditingController(text: widget.ajustes.despacho);
  late final _ciudad = TextEditingController(text: widget.ajustes.ciudad);
  late final _domicilio = TextEditingController(text: widget.ajustes.domicilioProcesal);
  late bool _diaDelJuez = widget.ajustes.diaDelJuez;
  late String _fuente = widget.ajustes.fuente;
  late double _tamano = widget.ajustes.tamano;
  late final List<DateTime> _festivos = [...widget.ajustes.festivos]..sort();
  late int _aviso = widget.ajustes.avisoDias;
  late bool _resumen = widget.ajustes.resumenSemanal;
  late int _cej = widget.ajustes.cejDias;
  late bool _agendaAuto = widget.ajustes.agendaAuto;

  @override
  void dispose() {
    _nombre.dispose();
    _ciudad.dispose();
    _domicilio.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    await intentar(
      context,
      () => ref.read(repoProvider).guardarAjustes(Ajustes(
            despacho: _nombre.text.trim(),
            ciudad: _ciudad.text.trim(),
            domicilioProcesal: _domicilio.text.trim(),
            diaDelJuez: _diaDelJuez,
            festivos: _festivos,
            avisoDias: _aviso,
            resumenSemanal: _resumen,
            fuente: _fuente,
            tamano: _tamano,
            membreteId: widget.ajustes.membreteId,
            cejDias: _cej,
            agendaAuto: _agendaAuto,
          )),
      hecho: 'Ajustes guardados',
    );
    ref.invalidate(ajustesProvider);
  }

  Future<void> _anadirFestivo() async {
    final d = await showDatePicker(
      context: context,
      helpText: 'Feriado regional o día no laborable',
      firstDate: DateTime(DateTime.now().year - 1),
      lastDate: DateTime(DateTime.now().year + 3),
    );
    if (d != null && !_festivos.contains(d)) setState(() => _festivos..add(d)..sort());
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final e = widget.editable;
    final anio = DateTime.now().year;
    final nacionales = feriadosNacionales(anio).toList()..sort();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Seccion(
        titulo: 'Estudio',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Rejilla(children: [
            TextField(
                controller: _nombre,
                enabled: e,
                decoration: const InputDecoration(labelText: 'Nombre del estudio')),
            TextField(
                controller: _ciudad,
                enabled: e,
                decoration:
                    const InputDecoration(labelText: 'Ciudad', helperText: 'Para el lugar y fecha de los escritos')),
          ]),
          const SizedBox(height: 14),
          TextField(
            controller: _domicilio,
            enabled: e,
            decoration: const InputDecoration(
              labelText: 'Domicilio procesal',
              helperText: 'Se propone al apersonarse. Ej.: Av. Abancay 210, of. 504, Cercado de Lima',
            ),
          ),
        ]),
      ),
      const SizedBox(height: 20),
      Seccion(
        titulo: 'Documentos',
        child: Rejilla(children: [
          DropdownButtonFormField<String>(
            initialValue: fuentesDocumento.contains(_fuente) ? _fuente : 'Arial',
            decoration: const InputDecoration(labelText: 'Fuente de los escritos'),
            items: [for (final f in fuentesDocumento) DropdownMenuItem(value: f, child: Text(f))],
            onChanged: e ? (v) => setState(() => _fuente = v!) : null,
          ),
          DropdownButtonFormField<double>(
            initialValue: _tamano,
            decoration: const InputDecoration(labelText: 'Tamaño'),
            items: [
              for (final t in const [10.0, 11.0, 12.0, 13.0, 14.0])
                DropdownMenuItem(value: t, child: Text('${t.toInt()} pt')),
            ],
            onChanged: e ? (v) => setState(() => _tamano = v!) : null,
          ),
        ]),
      ),
      const SizedBox(height: 20),
      Seccion(
        titulo: 'Calendario procesal',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
            'Sábados, domingos y feriados nacionales son siempre inhábiles. '
            'Añade los feriados regionales y los días no laborables que declare el Gobierno o tu Corte Superior.',
            style: TextStyle(color: t.tenue, fontSize: 13.5),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _diaDelJuez,
            onChanged: e ? (v) => setState(() => _diaDelJuez = v) : null,
            title: const Text('4 de agosto, Día del Juez, inhábil'),
          ),
          const SizedBox(height: 8),
          Text('Feriados nacionales $anio', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(nacionales.map((d) => '${d.day} ${mesCorto(d)}').join(' · '),
              style: TextStyle(color: t.tenue, fontSize: 13)),
          const SizedBox(height: 16),
          Row(children: [
            const Expanded(
                child: Text('Feriados regionales y días no laborables', style: TextStyle(fontWeight: FontWeight.w600))),
            if (e)
              TextButton.icon(
                onPressed: _anadirFestivo,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Añadir'),
              ),
          ]),
          const SizedBox(height: 6),
          if (_festivos.isEmpty)
            Text('Ninguno.', style: TextStyle(color: t.tenue, fontSize: 13))
          else
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final f in _festivos)
                InputChip(
                  label: Text(fecha(f)),
                  onDeleted: e ? () => setState(() => _festivos.remove(f)) : null,
                ),
            ]),
        ]),
      ),
      const SizedBox(height: 20),
      Seccion(
        titulo: 'Agenda',
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _agendaAuto,
          onChanged: e ? (v) => setState(() => _agendaAuto = v) : null,
          title: const Text('Marcar solos los plazos de los actuados nuevos'),
          subtitle: const Text('Al actualizar desde el CEJ o anotar una notificación, las audiencias y los plazos '
              'del cliente pasan a la agenda. Apagado, solo se proponen en el expediente'),
        ),
      ),
      const SizedBox(height: 20),
      Seccion(
        titulo: 'Recordatorios por correo',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          DropdownButtonFormField<int>(
            initialValue: _aviso,
            decoration: const InputDecoration(
                labelText: 'Antelación por defecto en plazos nuevos',
                helperText: 'Además, siempre se avisa el mismo día del vencimiento'),
            items: [
              for (final d in const [1, 2, 3, 5, 7, 10])
                DropdownMenuItem(value: d, child: Text(d == 1 ? '1 día' : '$d días')),
            ],
            onChanged: e ? (v) => setState(() => _aviso = v!) : null,
          ),
          const SizedBox(height: 6),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _resumen,
            onChanged: e ? (v) => setState(() => _resumen = v) : null,
            title: const Text('Agenda semanal'),
            subtitle: const Text('Cada lunes, un correo a cada abogado con sus plazos de la semana '
                'y los expedientes que toca revisar en el CEJ'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<int>(
            initialValue: const [0, 3, 7, 15, 30].contains(_cej) ? _cej : 7,
            decoration: const InputDecoration(
                labelText: 'Revisar en el CEJ los expedientes judiciales',
                helperText: 'Los que lleven más tiempo sin revisar aparecen en el inicio'),
            items: const [
              DropdownMenuItem(value: 3, child: Text('Cada 3 días')),
              DropdownMenuItem(value: 7, child: Text('Cada semana')),
              DropdownMenuItem(value: 15, child: Text('Cada 15 días')),
              DropdownMenuItem(value: 30, child: Text('Cada mes')),
              DropdownMenuItem(value: 0, child: Text('No recordar')),
            ],
            onChanged: e ? (v) => setState(() => _cej = v!) : null,
          ),
        ]),
      ),
      if (e) ...[
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(onPressed: _guardar, child: const Text('Guardar ajustes del estudio')),
        ),
      ],
    ]);
  }
}

class _Historial extends ConsumerWidget {
  const _Historial();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    return Seccion(
      titulo: 'Correos enviados',
      relleno: false,
      child: Asincrono(ref.watch(notificacionesProvider(null)), builder: (List<Notificacion> lista) {
        if (lista.isEmpty) return const Vacio('Todavía no se ha enviado ningún correo.');
        return Column(children: [
          for (final n in lista.take(30))
            ListTile(
              leading: Icon(
                n.estado == 'error' ? Icons.error_outline : Icons.mail_outline,
                size: 18,
                color: n.estado == 'error' ? t.alerta : t.tenue,
              ),
              title: Text(n.asunto, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text('${n.destinatario} · ${fechaCorta(n.enviada)} ${hora(n.enviada)}'),
              trailing: n.estado == 'simulada' ? Etiqueta('Simulado', color: t.tenue) : null,
            ),
        ]);
      }),
    );
  }
}

/// Conexión con el servicio de consulta de DNI y RUC. Se guarda en este
/// navegador: el token no se sube a la base de datos.
class _Consulta extends ConsumerStatefulWidget {
  const _Consulta();

  @override
  ConsumerState<_Consulta> createState() => _ConsultaState();
}

class _ConsultaState extends ConsumerState<_Consulta> {
  late final _actual = ConfigConsulta.leer(ref.read(prefsProvider));
  late final _dni = TextEditingController(text: _actual.urlDni);
  late final _ruc = TextEditingController(text: _actual.urlRuc);
  late final _token = TextEditingController(text: _actual.token);
  final _prueba = TextEditingController();
  bool _verToken = false;
  bool _probando = false;
  String? _resultado;

  @override
  void dispose() {
    for (final c in [_dni, _ruc, _token, _prueba]) {
      c.dispose();
    }
    super.dispose();
  }

  ConfigConsulta get _config =>
      ConfigConsulta(urlDni: _dni.text.trim(), urlRuc: _ruc.text.trim(), token: _token.text.trim());

  Future<void> _guardar() async {
    await _config.guardar(ref.read(prefsProvider));
    if (mounted) aviso(context, 'Conexión guardada en este navegador');
  }

  Future<void> _probar() async {
    final n = _prueba.text.trim();
    final tipo = n.length == 11 ? TipoDocumento.ruc : TipoDocumento.dni;
    setState(() {
      _probando = true;
      _resultado = null;
    });
    try {
      final r = await _config.consultar(tipo, n);
      _resultado = [r.nombre, r.domicilio, r.advertencia].nonNulls.join(' · ');
    } on ErrorConsulta catch (e) {
      _resultado = e.mensaje;
    }
    if (mounted) setState(() => _probando = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    return Seccion(
      titulo: 'Consulta DNI y RUC (RomSystems)',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          'Al escribir un DNI se completan los nombres; con un RUC, la razón social y el domicilio fiscal. '
          'En las direcciones, {numero} se sustituye por el documento y {token} por el token; si no pones '
          '{token}, se envía como «Authorization: Bearer». Se guarda solo en este navegador.'
          '${Config.modoDemo ? '' : ' Si lo dejas vacío, se usa la función del servidor.'}',
          style: TextStyle(color: t.tenue, fontSize: 13.5),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _dni,
          decoration: const InputDecoration(
              labelText: 'Dirección de consulta de DNI', hintText: 'https://…/dni/{numero}'),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _ruc,
          decoration: const InputDecoration(
              labelText: 'Dirección de consulta de RUC', hintText: 'https://…/ruc/{numero}'),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _token,
          obscureText: !_verToken,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: 'Token',
            suffixIcon: IconButton(
              tooltip: _verToken ? 'Ocultar' : 'Mostrar',
              onPressed: () => setState(() => _verToken = !_verToken),
              icon: Icon(_verToken ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 220,
            child: TextField(
              controller: _prueba,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Probar con un DNI o RUC', isDense: true),
              onSubmitted: (_) => _probar(),
            ),
          ),
          OutlinedButton(onPressed: _probando ? null : _probar, child: const Text('Probar')),
          FilledButton(onPressed: _guardar, child: const Text('Guardar conexión')),
        ]),
        if (_probando || _resultado != null) ...[
          const SizedBox(height: 10),
          _probando
              ? const LinearProgressIndicator(minHeight: 2)
              : Text(_resultado!, style: TextStyle(fontSize: 13.5, color: t.tenue)),
        ],
      ]),
    );
  }
}

/// Descarga de todos los datos en un Excel (solo administradores).
class _Copia extends ConsumerStatefulWidget {
  const _Copia();

  @override
  ConsumerState<_Copia> createState() => _CopiaState();
}

class _CopiaState extends ConsumerState<_Copia> {
  bool _generando = false;

  Future<void> _descargar() async {
    setState(() => _generando = true);
    final ahora = DateTime.now();
    await intentar(context, () async {
      final datos = await DatosCopia.leer(ref.read(repoProvider));
      String dos(int n) => n.toString().padLeft(2, '0');
      descargar(
        'copia-${ahora.year}-${dos(ahora.month)}-${dos(ahora.day)}.xlsx',
        copiaExcel(datos, fecha: ahora),
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
    });
    if (mounted) setState(() => _generando = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    return Seccion(
      titulo: 'Copia de seguridad',
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Todos los datos en un Excel, una hoja por apartado: expedientes, clientes, agenda, '
                'actuaciones, horas, escritos, plantillas, archivos, usuarios y correos enviados.'),
            const SizedBox(height: 4),
            Text('Los documentos subidos no van dentro: la hoja «Archivos» los lista. Guarda la copia en un lugar '
                'seguro, contiene datos personales de tus clientes.',
                style: TextStyle(color: t.tenue, fontSize: 13)),
          ]),
        ),
        const SizedBox(width: 16),
        FilledButton.tonalIcon(
          onPressed: _generando ? null : _descargar,
          icon: _generando
              ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.download_outlined, size: 18),
          label: const Text('Descargar Excel'),
        ),
      ]),
    );
  }
}
