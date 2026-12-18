import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/dias_habiles.dart';
import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../data/repositorio_demo.dart';
import '../../widgets/comunes.dart';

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
  late bool _avisos = widget.yo.avisosCorreo;

  @override
  void dispose() {
    _nombre.dispose();
    _colegiado.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Seccion(
      titulo: 'Tu perfil',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Rejilla(children: [
          TextField(controller: _nombre, decoration: const InputDecoration(labelText: 'Nombre')),
          TextField(controller: _colegiado, decoration: const InputDecoration(labelText: 'N.º de colegiado')),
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
  late bool _agosto = widget.ajustes.agostoInhabil;
  late bool _navidad = widget.ajustes.navidadInhabil;
  late final List<DateTime> _festivos = [...widget.ajustes.festivos]..sort();
  late int _aviso = widget.ajustes.avisoDias;
  late bool _resumen = widget.ajustes.resumenSemanal;

  @override
  void dispose() {
    _nombre.dispose();
    _ciudad.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    await intentar(
      context,
      () => ref.read(repoProvider).guardarAjustes(Ajustes(
            despacho: _nombre.text.trim(),
            ciudad: _ciudad.text.trim(),
            agostoInhabil: _agosto,
            navidadInhabil: _navidad,
            festivos: _festivos,
            avisoDias: _aviso,
            resumenSemanal: _resumen,
          )),
      hecho: 'Ajustes guardados',
    );
    ref.invalidate(ajustesProvider);
  }

  Future<void> _anadirFestivo() async {
    final d = await showDatePicker(
      context: context,
      helpText: 'Festivo autonómico o local',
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
    final nacionales = festivosNacionales(anio).toList()..sort();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Seccion(
        titulo: 'Despacho',
        child: Rejilla(children: [
          TextField(
              controller: _nombre, enabled: e, decoration: const InputDecoration(labelText: 'Nombre del despacho')),
          TextField(
              controller: _ciudad,
              enabled: e,
              decoration: const InputDecoration(labelText: 'Ciudad', helperText: 'Se usa en el pie de los escritos')),
        ]),
      ),
      const SizedBox(height: 20),
      Seccion(
        titulo: 'Calendario procesal',
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
            'Sábados, domingos y fiestas nacionales son siempre inhábiles. '
            'Añade aquí los festivos de tu comunidad y de tu partido judicial.',
            style: TextStyle(color: t.tenue, fontSize: 13.5),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _agosto,
            onChanged: e ? (v) => setState(() => _agosto = v) : null,
            title: const Text('Agosto inhábil'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _navidad,
            onChanged: e ? (v) => setState(() => _navidad = v) : null,
            title: const Text('Del 24 de diciembre al 6 de enero inhábiles'),
          ),
          const SizedBox(height: 8),
          Text('Fiestas nacionales $anio', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(nacionales.map((d) => '${d.day} ${mesCorto(d)}').join(' · '),
              style: TextStyle(color: t.tenue, fontSize: 13)),
          const SizedBox(height: 16),
          Row(children: [
            const Expanded(
                child: Text('Festivos autonómicos y locales', style: TextStyle(fontWeight: FontWeight.w600))),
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
            subtitle: const Text('Cada lunes, un correo a cada abogado con sus plazos de la semana'),
          ),
        ]),
      ),
      if (e) ...[
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(onPressed: _guardar, child: const Text('Guardar ajustes del despacho')),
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
