import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../widgets/comunes.dart';

class EtiquetaEstado extends StatelessWidget {
  const EtiquetaEstado(this.estado, {super.key});

  final EstadoExpediente estado;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final color = switch (estado) {
      EstadoExpediente.abierto => const Color(0xFF2F5D8A),
      EstadoExpediente.tramite => t.ok,
      EstadoExpediente.suspendido => t.aviso,
      EstadoExpediente.archivado => t.tenue,
    };
    return Etiqueta(estado.etiqueta, color: color);
  }
}
