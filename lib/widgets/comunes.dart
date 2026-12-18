import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formato.dart';
import '../core/tema.dart';
import '../data/repositorio.dart';

/// Cabecera de página: título, subtítulo opcional y acciones a la derecha.
class Cabecera extends StatelessWidget {
  const Cabecera(this.titulo, {super.key, this.subtitulo, this.acciones = const []});

  final String titulo;
  final String? subtitulo;
  final List<Widget> acciones;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 4, 0, 20),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.end,
        runSpacing: 12,
        spacing: 12,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(titulo, style: tt.headlineMedium),
              if (subtitulo != null) ...[
                const SizedBox(height: 4),
                Text(subtitulo!, style: tt.bodyMedium?.copyWith(color: Tonos.of(context).tenue)),
              ],
            ],
          ),
          if (acciones.isNotEmpty) Wrap(spacing: 8, runSpacing: 8, children: acciones),
        ],
      ),
    );
  }
}

/// Contenedor con ancho máximo y márgenes de página.
class Pagina extends StatelessWidget {
  const Pagina({super.key, required this.children, this.ancho = 1200});

  final List<Widget> children;
  final double ancho;

  @override
  Widget build(BuildContext context) {
    final estrecho = MediaQuery.sizeOf(context).width < 700;
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: estrecho ? 16 : 32, vertical: estrecho ? 16 : 28),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: ancho),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    );
  }
}

class Seccion extends StatelessWidget {
  const Seccion({super.key, required this.titulo, required this.child, this.accion, this.relleno = true});

  final String titulo;
  final Widget child;
  final Widget? accion;
  final bool relleno;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(titulo.toUpperCase(),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Tonos.of(context).tenue, fontWeight: FontWeight.w700)),
                ),
                ?accion,
                if (accion == null) const SizedBox(height: 36),
              ],
            ),
          ),
          const Divider(),
          if (relleno) Padding(padding: const EdgeInsets.all(16), child: child) else child,
        ],
      ),
    );
  }
}

class Vacio extends StatelessWidget {
  const Vacio(this.texto, {super.key, this.icono = Icons.inbox_outlined, this.accion});

  final String texto;
  final IconData icono;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final tenue = Tonos.of(context).tenue;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
      child: Column(
        children: [
          Icon(icono, size: 28, color: tenue),
          const SizedBox(height: 10),
          Text(texto, textAlign: TextAlign.center, style: TextStyle(color: tenue)),
          if (accion != null) ...[const SizedBox(height: 14), accion!],
        ],
      ),
    );
  }
}

/// Etiqueta de color para estados y tipos.
class Etiqueta extends StatelessWidget {
  const Etiqueta(this.texto, {super.key, required this.color});

  final String texto;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(texto,
          style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600, height: 1.2)),
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar(this.nombre, {super.key, this.radio = 14});

  final String nombre;
  final double radio;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radio,
      backgroundColor: esquema.primaryContainer,
      child: Text(iniciales(nombre),
          style: TextStyle(
              fontSize: radio * .72, fontWeight: FontWeight.w700, color: esquema.onPrimaryContainer)),
    );
  }
}

/// Muestra un `AsyncValue` con carga y error uniformes.
class Asincrono<V> extends StatelessWidget {
  const Asincrono(this.valor, {super.key, required this.builder});

  final AsyncValue<V> valor;
  final Widget Function(V datos) builder;

  @override
  Widget build(BuildContext context) {
    return switch (valor) {
      AsyncValue(:final value?, hasValue: true) => builder(value),
      AsyncError(:final error) => Vacio('No se han podido cargar los datos.\n$error',
          icono: Icons.cloud_off_outlined),
      _ => const Padding(
          padding: EdgeInsets.all(48),
          child: Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))),
        ),
    };
  }
}

/// Fila de dato con rótulo, para fichas.
class Dato extends StatelessWidget {
  const Dato(this.rotulo, this.valor, {super.key});

  final String rotulo;
  final String? valor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rotulo, style: TextStyle(fontSize: 12, color: Tonos.of(context).tenue)),
          const SizedBox(height: 2),
          SelectableText(valor ?? '—'),
        ],
      ),
    );
  }
}

void aviso(BuildContext context, String texto, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(texto),
      backgroundColor: error ? Tonos.of(context).alerta : null,
    ));
}

Future<bool> confirmar(BuildContext context, String titulo, String texto,
    {String accion = 'Eliminar'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(titulo),
      content: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: Text(texto)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Tonos.of(c).alerta),
          onPressed: () => Navigator.pop(c, true),
          child: Text(accion),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Ejecuta una operación y muestra el error si falla. Devuelve si fue bien.
Future<bool> intentar(BuildContext context, Future<void> Function() op, {String? hecho}) async {
  try {
    await op();
    if (hecho != null && context.mounted) aviso(context, hecho);
    return true;
  } on ErrorDatos catch (e) {
    if (context.mounted) aviso(context, e.mensaje, error: true);
  } catch (e) {
    if (context.mounted) aviso(context, 'Algo ha fallado: $e', error: true);
  }
  return false;
}

/// Diálogo estándar para formularios.
class DialogoFormulario extends StatelessWidget {
  const DialogoFormulario({
    super.key,
    required this.titulo,
    required this.child,
    required this.onGuardar,
    this.guardando = false,
    this.ancho = 560,
    this.textoGuardar = 'Guardar',
  });

  final String titulo;
  final Widget child;
  final VoidCallback onGuardar;
  final bool guardando;
  final double ancho;
  final String textoGuardar;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: ancho, maxHeight: MediaQuery.sizeOf(context).height * .9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 12, 12),
              child: Row(children: [
                Expanded(child: Text(titulo, style: Theme.of(context).textTheme.titleLarge)),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: 'Cerrar',
                ),
              ]),
            ),
            const Divider(),
            Flexible(
              child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: child),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: guardando ? null : onGuardar,
                    child: guardando
                        ? const SizedBox.square(
                            dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(textoGuardar),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Dos campos por fila en pantallas anchas, uno en estrechas.
class Rejilla extends StatelessWidget {
  const Rejilla({super.key, required this.children, this.columnas = 2});

  final List<Widget> children;
  final int columnas;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final n = c.maxWidth < 460 ? 1 : columnas;
      final ancho = (c.maxWidth - (n - 1) * 14) / n;
      return Wrap(
        spacing: 14,
        runSpacing: 14,
        children: [for (final w in children) SizedBox(width: ancho, child: w)],
      );
    });
  }
}

String? obligatorio(String? v) => (v == null || v.trim().isEmpty) ? 'Obligatorio' : null;

String? correoValido(String? v) {
  if (v == null || v.trim().isEmpty) return null;
  return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim()) ? null : 'Correo no válido';
}
