import 'package:material_ui/material_ui.dart';

import '../core/formato.dart';

class CampoFecha extends StatelessWidget {
  const CampoFecha({
    super.key,
    required this.etiqueta,
    required this.valor,
    required this.onCambio,
    this.ayuda,
  });

  final String etiqueta;
  final DateTime? valor;
  final ValueChanged<DateTime> onCambio;
  final String? ayuda;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () async {
        final d = await showDatePicker(
          context: context,
          initialDate: valor ?? DateTime.now(),
          firstDate: DateTime(2000),
          lastDate: DateTime(2100),
        );
        if (d != null) onCambio(d);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: etiqueta,
          helperText: ayuda,
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(valor == null ? '' : fechaCorta(valor!)),
      ),
    );
  }
}

class CampoHora extends StatelessWidget {
  const CampoHora({super.key, required this.valor, required this.onCambio});

  final TimeOfDay valor;
  final ValueChanged<TimeOfDay> onCambio;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () async {
        final h = await showTimePicker(context: context, initialTime: valor);
        if (h != null) onCambio(h);
      },
      child: InputDecorator(
        decoration: const InputDecoration(
          labelText: 'Hora',
          suffixIcon: Icon(Icons.schedule, size: 18),
        ),
        child: Text(
            '${valor.hour.toString().padLeft(2, '0')}:${valor.minute.toString().padLeft(2, '0')}'),
      ),
    );
  }
}
