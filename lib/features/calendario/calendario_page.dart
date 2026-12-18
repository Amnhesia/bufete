import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/descarga.dart';
import '../../core/formato.dart';
import '../../core/ics.dart';
import '../../core/tema.dart';
import '../../data/modelos.dart';
import '../../data/providers.dart';
import '../../widgets/comunes.dart';
import 'plazo_form.dart';
import 'plazo_tile.dart';

const _diasSemana = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
const _meses = [
  'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio', 'Julio', 'Agosto',
  'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
];

class CalendarioPage extends ConsumerStatefulWidget {
  const CalendarioPage({super.key});

  @override
  ConsumerState<CalendarioPage> createState() => _CalendarioPageState();
}

class _CalendarioPageState extends ConsumerState<CalendarioPage> {
  late DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _dia = soloDia(DateTime.now());
  bool _soloMios = false;
  bool _verHechos = false;

  void _moverMes(int delta) => setState(() => _mes = DateTime(_mes.year, _mes.month + delta));

  void _hoy() => setState(() {
        final h = DateTime.now();
        _mes = DateTime(h.year, h.month);
        _dia = soloDia(h);
      });

  List<Plazo> _filtrar(List<Plazo> plazos) {
    final yo = ref.read(usuarioProvider)!.id;
    return plazos
        .where((p) => _verHechos || !p.completado)
        .where((p) => !_soloMios || p.responsableId == yo)
        .toList();
  }

  void _exportar(List<Plazo> plazos) {
    final pendientes = plazos.where((p) => !p.completado);
    descargarTexto(
      'agenda.ics',
      exportarIcs(pendientes, expedientes: ref.read(expedientesPorIdProvider)),
      'text/calendar',
    );
  }

  @override
  Widget build(BuildContext context) {
    final ancho = MediaQuery.sizeOf(context).width >= 1100;
    final todos = ref.watch(plazosProvider).value ?? const <Plazo>[];
    final plazos = _filtrar(todos);
    final porDia = <DateTime, List<Plazo>>{};
    for (final p in plazos) {
      porDia.putIfAbsent(soloDia(p.fecha), () => []).add(p);
    }
    final vencidos = plazos.where((p) => p.vencido()).toList();

    final mes = Seccion(
      titulo: '${_meses[_mes.month - 1]} ${_mes.year}',
      relleno: false,
      accion: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
            tooltip: 'Mes anterior', onPressed: () => _moverMes(-1), icon: const Icon(Icons.chevron_left)),
        TextButton(onPressed: _hoy, child: const Text('Hoy')),
        IconButton(
            tooltip: 'Mes siguiente', onPressed: () => _moverMes(1), icon: const Icon(Icons.chevron_right)),
      ]),
      child: _Mes(
        mes: _mes,
        seleccionado: _dia,
        porDia: porDia,
        onDia: (d) => setState(() => _dia = d),
        onCrear: (d) => editarPlazo(context, ref, fecha: d),
      ),
    );

    final delDia = porDia[_dia] ?? const <Plazo>[];
    final agenda = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Seccion(
        titulo: fechaLarga(_dia),
        relleno: false,
        accion: IconButton(
          tooltip: 'Añadir en este día',
          onPressed: () => editarPlazo(context, ref, fecha: _dia),
          icon: const Icon(Icons.add, size: 20),
        ),
        child: _AvisoInhabil(
          dia: _dia,
          child: delDia.isEmpty
              ? const Vacio('Día libre.', icono: Icons.wb_sunny_outlined)
              : Column(children: [
                  for (final (i, p) in delDia.indexed) ...[
                    if (i > 0) const Divider(indent: 12, endIndent: 12),
                    PlazoTile(p),
                  ],
                ]),
        ),
      ),
      if (vencidos.isNotEmpty) ...[
        const SizedBox(height: 20),
        Seccion(
          titulo: 'Vencidos sin marcar como hechos',
          relleno: false,
          child: Column(children: [
            for (final (i, p) in vencidos.indexed) ...[
              if (i > 0) const Divider(indent: 12, endIndent: 12),
              PlazoTile(p),
            ],
          ]),
        ),
      ],
    ]);

    return Pagina(ancho: 1400, children: [
      Cabecera('Agenda y plazos', acciones: [
        FilterChip(
            label: const Text('Solo míos'),
            selected: _soloMios,
            onSelected: (v) => setState(() => _soloMios = v)),
        FilterChip(
            label: const Text('Mostrar cumplidos'),
            selected: _verHechos,
            onSelected: (v) => setState(() => _verHechos = v)),
        OutlinedButton.icon(
          onPressed: () => _exportar(plazos),
          icon: const Icon(Icons.ios_share, size: 18),
          label: const Text('Exportar .ics'),
        ),
        FilledButton.icon(
          onPressed: () => editarPlazo(context, ref, fecha: _dia),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Nuevo plazo'),
        ),
      ]),
      const _Leyenda(),
      const SizedBox(height: 14),
      if (ancho)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 5, child: mes),
          const SizedBox(width: 20),
          Expanded(flex: 3, child: agenda),
        ])
      else ...[mes, const SizedBox(height: 20), agenda],
    ]);
  }
}

class _AvisoInhabil extends ConsumerWidget {
  const _AvisoInhabil({required this.dia, required this.child});

  final DateTime dia;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final habil = ref.watch(calendarioProcesalProvider).esHabil(dia);
    if (habil) return child;
    final t = Tonos.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        color: t.papel,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text('Día inhábil a efectos procesales', style: TextStyle(fontSize: 12.5, color: t.tenue)),
      ),
      child,
    ]);
  }
}

class _Leyenda extends StatelessWidget {
  const _Leyenda();

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    return Wrap(spacing: 18, runSpacing: 6, children: [
      for (final tp in TipoPlazo.values)
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: colorTipo(context, tp), borderRadius: BorderRadius.circular(2)),
          ),
          const SizedBox(width: 6),
          Text(tp.etiqueta, style: TextStyle(fontSize: 12.5, color: t.tenue)),
        ]),
      Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: t.papel, border: Border.all(color: t.linea)),
        ),
        const SizedBox(width: 6),
        Text('Inhábil', style: TextStyle(fontSize: 12.5, color: t.tenue)),
      ]),
    ]);
  }
}

class _Mes extends ConsumerWidget {
  const _Mes({
    required this.mes,
    required this.seleccionado,
    required this.porDia,
    required this.onDia,
    required this.onCrear,
  });

  final DateTime mes;
  final DateTime seleccionado;
  final Map<DateTime, List<Plazo>> porDia;
  final ValueChanged<DateTime> onDia;
  final ValueChanged<DateTime> onCrear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Tonos.of(context);
    final cal = ref.watch(calendarioProcesalProvider);
    final primero = DateTime(mes.year, mes.month, 1);
    final inicio = primero.subtract(Duration(days: primero.weekday - 1));
    final diasMes = DateTime(mes.year, mes.month + 1, 0).day;
    final semanas = ((primero.weekday - 1 + diasMes) / 7).ceil();
    final hoy = soloDia(DateTime.now());
    final compacto = MediaQuery.sizeOf(context).width < 700;

    return Column(children: [
      Row(children: [
        for (final d in _diasSemana)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(d,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: t.tenue)),
            ),
          ),
      ]),
      const Divider(),
      for (var s = 0; s < semanas; s++)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var d = 0; d < 7; d++)
              Expanded(
                child: Builder(builder: (context) {
                  final dia = DateTime(inicio.year, inicio.month, inicio.day + s * 7 + d);
                  return _Celda(
                    dia: dia,
                    delMes: dia.month == mes.month,
                    hoy: dia == hoy,
                    seleccionado: dia == seleccionado,
                    habil: cal.esHabil(dia),
                    plazos: porDia[dia] ?? const [],
                    compacto: compacto,
                    onTap: () => onDia(dia),
                    onDoble: () => onCrear(dia),
                  );
                }),
              ),
          ]),
        ),
    ]);
  }
}

class _Celda extends StatelessWidget {
  const _Celda({
    required this.dia,
    required this.delMes,
    required this.hoy,
    required this.seleccionado,
    required this.habil,
    required this.plazos,
    required this.compacto,
    required this.onTap,
    required this.onDoble,
  });

  final DateTime dia;
  final bool delMes;
  final bool hoy;
  final bool seleccionado;
  final bool habil;
  final List<Plazo> plazos;
  final bool compacto;
  final VoidCallback onTap;
  final VoidCallback onDoble;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final esquema = Theme.of(context).colorScheme;
    final maxVisibles = compacto ? 0 : 3;

    return InkWell(
      onTap: onTap,
      onDoubleTap: onDoble,
      child: Container(
        constraints: BoxConstraints(minHeight: compacto ? 52 : 96),
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: seleccionado
              ? esquema.primary.withValues(alpha: .06)
              : habil
                  ? null
                  : t.papel,
          border: Border(
            right: BorderSide(color: t.linea),
            bottom: BorderSide(color: t.linea),
          ),
        ),
        child: Opacity(
          opacity: delMes ? 1 : .4,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: hoy
                  ? BoxDecoration(color: esquema.primary, borderRadius: BorderRadius.circular(10))
                  : null,
              child: Text('${dia.day}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: hoy || seleccionado ? FontWeight.w700 : FontWeight.w500,
                    color: hoy ? esquema.onPrimary : (habil ? null : t.tenue),
                  )),
            ),
            const SizedBox(height: 4),
            if (compacto && plazos.isNotEmpty)
              Wrap(spacing: 3, runSpacing: 3, children: [
                for (final p in plazos.take(4))
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: p.vencido() ? t.alerta : colorTipo(context, p.tipo),
                      shape: BoxShape.circle,
                    ),
                  ),
              ]),
            for (final p in plazos.take(maxVisibles))
              Container(
                margin: const EdgeInsets.only(bottom: 3),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: colorTipo(context, p.tipo).withValues(alpha: p.completado ? .05 : .12),
                  borderRadius: BorderRadius.circular(3),
                  border: p.vencido() ? Border.all(color: t.alerta) : null,
                ),
                child: Text(
                  p.todoElDia ? p.titulo : '${hora(p.fecha)} ${p.titulo}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: colorTipo(context, p.tipo),
                    decoration: p.completado ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
            if (!compacto && plazos.length > maxVisibles)
              Text('+${plazos.length - maxVisibles} más', style: TextStyle(fontSize: 11, color: t.tenue)),
          ]),
        ),
      ),
    );
  }
}
