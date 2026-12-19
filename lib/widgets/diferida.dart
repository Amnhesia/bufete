import 'package:material_ui/material_ui.dart';

/// Muestra una página de una biblioteca diferida cuando termina de descargarse.
class Diferida extends StatefulWidget {
  const Diferida({super.key, required this.cargar, required this.builder});

  final Future<void> Function() cargar;
  final Widget Function() builder;

  @override
  State<Diferida> createState() => _DiferidaState();
}

class _DiferidaState extends State<Diferida> {
  /// Cada biblioteca se descarga una sola vez por sesión.
  static final _cargas = <Future<void> Function(), Future<void>>{};

  late Future<void> _carga = _cargas.putIfAbsent(widget.cargar, widget.cargar);

  void _reintentar() => setState(() {
        _cargas.remove(widget.cargar);
        _carga = _cargas.putIfAbsent(widget.cargar, widget.cargar);
      });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _carga,
      builder: (context, s) {
        if (s.connectionState == ConnectionState.done && !s.hasError) return widget.builder();
        if (s.hasError) {
          return Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('No se pudo cargar esta sección. Revisa la conexión.'),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _reintentar, child: const Text('Reintentar')),
            ]),
          );
        }
        return const Center(child: CircularProgressIndicator(strokeWidth: 2));
      },
    );
  }
}
