import 'package:material_ui/material_ui.dart';

import '../../core/datos_plantilla.dart';
import '../../core/tema.dart';
import '../../widgets/comunes.dart';

/// Inserta en el texto [marcador]; si [lineaPropia], en una línea aparte
/// (los bloques que empiezan con `>>` o `^^` solo valen al inicio de línea).
typedef InsertarDato = void Function(String marcador, {bool lineaPropia});

/// Catálogo de datos para las plantillas: los que se rellenan solos, los más
/// frecuentes con un ejemplo de cada uno y textos ya redactados.
class PanelDatos extends StatefulWidget {
  const PanelDatos({super.key, required this.onInsertar});

  final InsertarDato onInsertar;

  @override
  State<PanelDatos> createState() => _PanelDatosState();
}

class _PanelDatosState extends State<PanelDatos> {
  final _buscar = TextEditingController();
  String _rol = 'demandado';

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  /// Los datos de una parte, con el nombre de la parte elegida.
  GrupoDatos _partes(GrupoDatos g) => GrupoDatos(g.titulo, [
    for (final d in g.datos) DatoPlantilla(d.marcador.replaceFirst('demandado_', '${_rol}_'), d.descripcion, d.ejemplo),
  ]);

  List<GrupoDatos> get _deEjemplo => [for (final g in gruposDeEjemplo) g.titulo == 'Partes' ? _partes(g) : g];

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final q = _normal(_buscar.text.trim());
    final total =
        gruposAutomaticos.fold(0, (n, g) => n + g.datos.length) + gruposDeEjemplo.fold(0, (n, g) => n + g.datos.length);

    return Seccion(
      titulo: 'Insertar dato',
      relleno: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: TextField(
              controller: _buscar,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: const Icon(Icons.search, size: 18),
                hintText: 'Buscar entre $total datos',
                suffixIcon: q.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Borrar',
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: () => setState(_buscar.clear),
                      ),
              ),
            ),
          ),
          if (q.isNotEmpty)
            ..._resultados(q, t)
          else ...[
            _Apartado('Se rellenan solos con el expediente'),
            for (final g in gruposAutomaticos) _grupo(g, t),
            _Apartado('Los escribe quien redacta'),
            _partesTile(t),
            for (final g in gruposDeEjemplo)
              if (g.titulo != 'Partes') _grupo(g, t),
            _Apartado('Textos listos'),
            _bloquesTile(t),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _plegable({required String titulo, required String subtitulo, required List<Widget> children}) {
    final t = Tonos.of(context);
    return ExpansionTile(
      title: Text(titulo, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
      subtitle: Text(subtitulo, style: TextStyle(fontSize: 12, color: t.tenue)),
      dense: true,
      visualDensity: VisualDensity.compact,
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: 16),
      childrenPadding: const EdgeInsets.only(bottom: 6),
      children: children,
    );
  }

  Widget _grupo(GrupoDatos g, Tonos t) => _plegable(
    titulo: g.titulo,
    subtitulo: '${g.datos.length} datos',
    children: [for (final d in g.datos) _FilaDato(d, onTap: () => widget.onInsertar(d.texto))],
  );

  Widget _partesTile(Tonos t) {
    final g = _partes(gruposDeEjemplo.firstWhere((g) => g.titulo == 'Partes'));
    return _plegable(
      titulo: 'Partes e intervinientes',
      subtitulo: '${rolesDePartes.length} partes · generales listas',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Los datos de cada parte aparecen juntos al redactar, y el DNI o el RUC se consulta solo.',
                style: TextStyle(fontSize: 12.5, color: t.tenue, height: 1.4),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _rol,
                isDense: true,
                decoration: const InputDecoration(labelText: 'Parte', isDense: true),
                items: [
                  for (final r in rolesDePartes)
                    DropdownMenuItem(value: r, child: Text(r[0].toUpperCase() + r.substring(1))),
                ],
                onChanged: (r) => setState(() => _rol = r!),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => widget.onInsertar(generalesPersona(_rol)),
                      child: const Text('Persona natural'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => widget.onInsertar(generalesEmpresa(_rol)),
                      child: const Text('Empresa'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
        for (final d in g.datos) _FilaDato(d, onTap: () => widget.onInsertar(d.texto)),
      ],
    );
  }

  Widget _bloquesTile(Tonos t) => _plegable(
    titulo: 'Textos con datos',
    subtitulo: '${bloquesDeEjemplo.length} textos: cabecera, saludo, importe, firma…',
    children: [for (final b in bloquesDeEjemplo) _FilaBloque(b, onTap: () => _insertarBloque(b))],
  );

  void _insertarBloque(BloqueDatos b) =>
      widget.onInsertar(b.texto, lineaPropia: b.texto.contains('\n') || b.texto.startsWith(RegExp(r'>>|\^\^|<<')));

  List<Widget> _resultados(String q, Tonos t) {
    bool coincide(Iterable<String> textos) => textos.any((x) => _normal(x).contains(q));
    final filas = <Widget>[
      for (final (grupos, auto) in [(gruposAutomaticos, true), (_deEjemplo, false)])
        for (final g in grupos)
          for (final d in g.datos)
            if (coincide([d.descripcion, d.clave, d.clave.replaceAll('_', ' '), d.ejemplo, g.titulo]))
              _FilaDato(
                d,
                grupo: auto ? '${g.titulo} · automático' : g.titulo,
                onTap: () => widget.onInsertar(d.texto),
              ),
      for (final b in bloquesDeEjemplo)
        if (coincide([b.titulo, b.descripcion, b.texto])) _FilaBloque(b, onTap: () => _insertarBloque(b)),
    ];
    if (filas.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Text(
            'Ningún dato coincide. Puedes escribir el tuyo entre llaves, por ejemplo {{nombre_del_dato}}.',
            style: TextStyle(fontSize: 13, color: t.tenue),
          ),
        ),
      ];
    }
    return [...filas, const SizedBox(height: 8)];
  }
}

/// Minúsculas y sin tildes, para buscar «notificacion» o «Notificación».
String _normal(String s) {
  const de = 'áéíóúü';
  const a = 'aeiouu';
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = de.indexOf(c);
    b.write(i < 0 ? c : a[i]);
  }
  return b.toString();
}

class _Apartado extends StatelessWidget {
  const _Apartado(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
    child: Text(
      texto.toUpperCase(),
      style: TextStyle(fontSize: 10.5, letterSpacing: .5, fontWeight: FontWeight.w700, color: Tonos.of(context).tenue),
    ),
  );
}

class _FilaDato extends StatelessWidget {
  const _FilaDato(this.d, {required this.onTap, this.grupo});

  final DatoPlantilla d;
  final String? grupo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    final color = Theme.of(context).colorScheme.primary;
    return Tooltip(
      message: 'Insertar ${d.texto}',
      waitDuration: const Duration(milliseconds: 600),
      child: ListTile(
        dense: true,
        visualDensity: VisualDensity.compact,
        contentPadding: const EdgeInsets.only(left: 16, right: 12),
        title: Text(d.descripcion, style: const TextStyle(fontSize: 13.5)),
        subtitle: Text.rich(
          TextSpan(
            children: [
              if (grupo != null)
                TextSpan(
                  text: '$grupo\n',
                  style: TextStyle(color: t.tenue, fontSize: 11),
                ),
              TextSpan(
                text: d.texto,
                style: TextStyle(color: color, fontSize: 12),
              ),
              TextSpan(
                text: '\nEj.: ${d.ejemplo}',
                style: TextStyle(color: t.tenue, fontSize: 12),
              ),
            ],
          ),
          maxLines: grupo == null ? 2 : 3,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Icon(Icons.add, size: 16, color: t.tenue),
        onTap: onTap,
      ),
    );
  }
}

class _FilaBloque extends StatelessWidget {
  const _FilaBloque(this.b, {required this.onTap});

  final BloqueDatos b;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Tonos.of(context);
    // Vista del texto sin las marcas de formato.
    final vista = b.texto
        .split('\n')
        .map((l) => l.replaceFirst(RegExp(r'^(>>|\^\^|<<)'), '').replaceAll('**', ''))
        .where((l) => l.trim().isNotEmpty)
        .join(' · ');
    return ListTile(
      dense: true,
      visualDensity: VisualDensity.compact,
      contentPadding: const EdgeInsets.only(left: 16, right: 12),
      title: Text(b.titulo, style: const TextStyle(fontSize: 13.5)),
      subtitle: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '${b.descripcion}\n',
              style: TextStyle(color: t.tenue, fontSize: 12),
            ),
            TextSpan(
              text: vista,
              style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 12),
            ),
          ],
        ),
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Icon(Icons.add, size: 16, color: t.tenue),
      onTap: onTap,
    );
  }
}
