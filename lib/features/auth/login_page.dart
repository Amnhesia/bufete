import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config.dart';
import '../../core/tema.dart';
import '../../data/providers.dart';
import '../../data/repositorio.dart';
import '../../data/repositorio_demo.dart';
import '../../widgets/comunes.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _clave = TextEditingController();
  bool _cargando = false;
  bool _verClave = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _clave.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      await ref.read(repoProvider).iniciarSesion(_email.text.trim(), _clave.text);
    } on ErrorDatos catch (e) {
      setState(() => _error = e.mensaje);
    } catch (_) {
      setState(() => _error = 'No hay conexión con el servidor. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _recuperar() async {
    final email = _email.text.trim();
    if (email.isEmpty || correoValido(email) != null) {
      setState(() => _error = 'Escribe tu correo para enviarte el enlace.');
      return;
    }
    await intentar(context, () => ref.read(repoProvider).recuperarClave(email),
        hecho: 'Si el correo existe, recibirás un enlace para cambiar la contraseña.');
  }

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final ancho = MediaQuery.sizeOf(context).width >= 900;

    final formulario = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Form(
            key: _form,
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Acceso', style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 6),
                  Text('Entra con la cuenta que te ha dado el estudio.',
                      style: TextStyle(color: t.tenue)),
                  const SizedBox(height: 28),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(labelText: 'Correo'),
                    validator: (v) => obligatorio(v) ?? correoValido(v),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _clave,
                    obscureText: !_verClave,
                    autofillHints: const [AutofillHints.password],
                    onFieldSubmitted: (_) => _entrar(),
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      suffixIcon: IconButton(
                        tooltip: _verClave ? 'Ocultar' : 'Mostrar',
                        icon: Icon(_verClave ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                            size: 20),
                        onPressed: () => setState(() => _verClave = !_verClave),
                      ),
                    ),
                    validator: obligatorio,
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(_error!, style: TextStyle(color: t.alerta)),
                  ],
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: _cargando ? null : _entrar,
                    child: _cargando
                        ? const SizedBox.square(
                            dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Entrar'),
                  ),
                  const SizedBox(height: 6),
                  TextButton(onPressed: _recuperar, child: const Text('He olvidado la contraseña')),
                  if (Config.modoDemo) ...[
                    const SizedBox(height: 22),
                    _CuentasDemo(onElegir: (email) {
                      _email.text = email;
                      _clave.text = RepositorioDemo.claveDemo;
                      _entrar();
                    }),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return Scaffold(
      body: Row(
        children: [
          if (ancho)
            Expanded(
              child: Container(
                color: t.barra,
                padding: const EdgeInsets.all(56),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('§',
                        style: TextStyle(
                            fontFamily: 'SourceSerif', fontSize: 40, color: Color(0xFFE6C9CC))),
                    const Spacer(),
                    const Text(
                      'Los plazos no esperan.\nQue tampoco te pillen por sorpresa.',
                      style: TextStyle(
                        fontFamily: 'SourceSerif',
                        fontWeight: FontWeight.w600,
                        fontSize: 32,
                        height: 1.25,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'Expedientes, agenda procesal y escritos del estudio en un mismo sitio.',
                      style: TextStyle(color: t.barraTexto, fontSize: 15),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(child: formulario),
        ],
      ),
    );
  }
}

class _CuentasDemo extends StatelessWidget {
  const _CuentasDemo({required this.onElegir});

  final ValueChanged<String> onElegir;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    const cuentas = [
      ('rosa@estudio-demo.pe', 'Rosa Quispe', 'Administradora'),
      ('carlos@estudio-demo.pe', 'Carlos Huamán', 'Abogado'),
      ('milagros@estudio-demo.pe', 'Milagros Paredes', 'Asistente'),
    ];
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: t.linea),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: Text('Cuentas de prueba (contraseña «demo»)',
                style: TextStyle(fontSize: 12, color: t.tenue)),
          ),
          for (final (email, nombre, rol) in cuentas)
            ListTile(
              leading: Avatar(nombre),
              title: Text(nombre),
              subtitle: Text(rol),
              trailing: const Icon(Icons.arrow_forward, size: 16),
              onTap: () => onElegir(email),
            ),
        ],
      ),
    );
  }
}
