import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';

class UsuariosPage extends ConsumerWidget {
  const UsuariosPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final yo = ref.watch(usuarioProvider)!;

    return Pagina(ancho: 1000, children: [
      Cabecera('Usuarios',
          subtitulo: 'Quién tiene acceso al despacho y con qué permisos.',
          acciones: [
            FilledButton.icon(
              onPressed: () => showDialog<void>(context: context, builder: (_) => const _Invitar()),
              icon: const Icon(Icons.person_add_alt, size: 18),
              label: const Text('Invitar usuario'),
            ),
          ]),
      Card(
        clipBehavior: Clip.antiAlias,
        child: Asincrono(ref.watch(usuariosProvider), builder: (List<Usuario> lista) {
          return Column(children: [
            for (final (i, u) in lista.indexed) ...[
              if (i > 0) const Divider(),
              ListTile(
                leading: Opacity(opacity: u.activo ? 1 : .4, child: Avatar(u.nombre, radio: 17)),
                title: Text(u.nombre,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: u.activo ? null : t.tenue,
                    )),
                subtitle: Text([u.email, if (u.colegiado != null) 'Col. ${u.colegiado}'].join(' · ')),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (!u.activo) ...[Etiqueta('Desactivado', color: t.tenue), const SizedBox(width: 10)],
                  Etiqueta(u.rol.etiqueta,
                      color: u.esAdmin ? Theme.of(context).colorScheme.primary : t.tenue),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: 'Editar',
                    iconSize: 18,
                    onPressed: () => showDialog<void>(
                        context: context, builder: (_) => _EditarUsuario(u, esUnoMismo: u.id == yo.id)),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                ]),
              ),
            ],
          ]);
        }),
      ),
      const SizedBox(height: 20),
      Seccion(
        titulo: 'Permisos por rol',
        child: DefaultTextStyle.merge(
          style: TextStyle(color: t.tenue, height: 1.6, fontSize: 13.5),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Administrador: todo, incluida la gestión de usuarios, los ajustes y el borrado de expedientes.'),
            Text('Abogado: expedientes, clientes, agenda, escritos y plantillas.'),
            Text('Asistente: igual que abogado, pero sin editar plantillas ni ser responsable de asuntos.'),
          ]),
        ),
      ),
    ]);
  }
}

class _Invitar extends ConsumerStatefulWidget {
  const _Invitar();

  @override
  ConsumerState<_Invitar> createState() => _InvitarState();
}

class _InvitarState extends ConsumerState<_Invitar> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _email = TextEditingController();
  Rol _rol = Rol.abogado;
  bool _enviando = false;

  @override
  void dispose() {
    _nombre.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _enviando = true);
    final ok = await intentar(
      context,
      () => ref.read(repoProvider).invitarUsuario(
            nombre: _nombre.text.trim(),
            email: _email.text.trim().toLowerCase(),
            rol: _rol,
          ),
      hecho: 'Invitación enviada a ${_email.text.trim()}',
    );
    if (!mounted) return;
    setState(() => _enviando = false);
    if (ok) {
      ref.invalidate(usuariosProvider);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DialogoFormulario(
      titulo: 'Invitar usuario',
      textoGuardar: 'Enviar invitación',
      guardando: _enviando,
      onGuardar: _enviar,
      ancho: 480,
      child: Form(
        key: _form,
        child: Column(children: [
          TextFormField(
            controller: _nombre,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nombre completo'),
            validator: obligatorio,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
                labelText: 'Correo', helperText: 'Recibirá un enlace para elegir su contraseña'),
            validator: (v) => obligatorio(v) ?? correoValido(v),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<Rol>(
            initialValue: _rol,
            decoration: const InputDecoration(labelText: 'Rol'),
            items: [for (final r in Rol.values) DropdownMenuItem(value: r, child: Text(r.etiqueta))],
            onChanged: (v) => setState(() => _rol = v!),
          ),
        ]),
      ),
    );
  }
}

class _EditarUsuario extends ConsumerStatefulWidget {
  const _EditarUsuario(this.usuario, {required this.esUnoMismo});

  final Usuario usuario;
  final bool esUnoMismo;

  @override
  ConsumerState<_EditarUsuario> createState() => _EditarUsuarioState();
}

class _EditarUsuarioState extends ConsumerState<_EditarUsuario> {
  late final _nombre = TextEditingController(text: widget.usuario.nombre);
  late final _colegiado = TextEditingController(text: widget.usuario.colegiado);
  late Rol _rol = widget.usuario.rol;
  late bool _activo = widget.usuario.activo;
  bool _guardando = false;

  @override
  void dispose() {
    _nombre.dispose();
    _colegiado.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    setState(() => _guardando = true);
    final ok = await intentar(
      context,
      () => ref.read(repoProvider).guardarUsuario(widget.usuario.copyWith(
            nombre: _nombre.text.trim(),
            colegiado: _colegiado.text.trim(),
            rol: _rol,
            activo: _activo,
          )),
    );
    if (!mounted) return;
    setState(() => _guardando = false);
    if (ok) {
      ref.invalidate(usuariosProvider);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DialogoFormulario(
      titulo: widget.usuario.email,
      guardando: _guardando,
      onGuardar: _guardar,
      ancho: 480,
      child: Column(children: [
        TextField(controller: _nombre, decoration: const InputDecoration(labelText: 'Nombre')),
        const SizedBox(height: 14),
        TextField(controller: _colegiado, decoration: const InputDecoration(labelText: 'N.º de colegiado')),
        const SizedBox(height: 14),
        DropdownButtonFormField<Rol>(
          initialValue: _rol,
          decoration: InputDecoration(
            labelText: 'Rol',
            helperText: widget.esUnoMismo ? 'No puedes cambiar tu propio rol' : null,
          ),
          items: [for (final r in Rol.values) DropdownMenuItem(value: r, child: Text(r.etiqueta))],
          onChanged: widget.esUnoMismo ? null : (v) => setState(() => _rol = v!),
        ),
        const SizedBox(height: 6),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _activo,
          onChanged: widget.esUnoMismo ? null : (v) => setState(() => _activo = v),
          title: const Text('Acceso activo'),
          subtitle: const Text('Si lo desactivas no podrá entrar, pero se conserva su historial'),
        ),
      ]),
    );
  }
}
