import 'package:bufete/core/datos_plantilla.dart';
import 'package:bufete/core/plantillas.dart';
import 'package:bufete/data/modelos.dart';
import 'package:bufete/features/escritos/contexto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

final _hoy = DateTime(2026, 12, 22, 15, 30);

Expediente _expediente({String? autos = '04127-2026-0-1801-JR-CI-05'}) => Expediente(
  id: 'e1',
  referencia: '2026-031',
  titulo: 'Obligación de dar suma de dinero',
  clienteId: 'c1',
  materia: 'Civil',
  apertura: DateTime(2026, 2, 3),
  estado: EstadoExpediente.tramite,
  autos: autos,
  organo: '5.° Juzgado Especializado en lo Civil de Lima',
  especialista: 'Patricia Rojas Medina',
  procedimiento: 'Proceso único de ejecución',
  contraparte: 'Constructora Los Andes S.A.C.',
  responsableId: 'u1',
  honorarios: 3500,
  cejEstado: 'EN TRÁMITE',
);

const _cliente = Cliente(
  id: 'c1',
  nombre: 'María Elena Torres Vílchez',
  tipoDocumento: TipoDocumento.dni,
  documento: '45879632',
  email: 'mtorres@correo.pe',
  telefono: '987654321',
  domicilio: 'Jr. Huallaga 345, Cercado de Lima',
  ocupacion: 'Docente',
  estadoCivil: 'Soltera',
  representante: 'Jorge Luis Salas Paredes',
);

const _abogado = Usuario(
  id: 'u1',
  nombre: 'Rosa Quispe Mendoza',
  email: 'rquispe@estudio.pe',
  colegiado: 'CAL 45872',
  casilla: '58741',
);

const _ajustes = Ajustes(despacho: 'Quispe & Huamán Abogados', domicilioProcesal: 'Av. Arequipa 1250, Lince');

final _plazos = [
  // Ya pasó: no cuenta.
  Plazo(
    id: 'p0',
    titulo: 'Audiencia anterior',
    fecha: DateTime(2026, 12, 1, 9),
    tipo: TipoPlazo.audiencia,
    expedienteId: 'e1',
    todoElDia: false,
  ),
  // De otro expediente.
  Plazo(
    id: 'p1',
    titulo: 'Audiencia ajena',
    fecha: DateTime(2026, 12, 28, 9),
    tipo: TipoPlazo.audiencia,
    expedienteId: 'e9',
    todoElDia: false,
  ),
  // Cumplida.
  Plazo(
    id: 'p2',
    titulo: 'Audiencia cumplida',
    fecha: DateTime(2026, 12, 29, 9),
    tipo: TipoPlazo.audiencia,
    expedienteId: 'e1',
    todoElDia: false,
    completado: true,
  ),
  Plazo(
    id: 'p3',
    titulo: 'Audiencia única',
    fecha: DateTime(2027, 1, 20, 10, 30),
    tipo: TipoPlazo.audiencia,
    expedienteId: 'e1',
    todoElDia: false,
    lugar: 'Sala 4, sede Alzamora Valdez',
  ),
  Plazo(
    id: 'p4',
    titulo: 'Audiencia de pruebas',
    fecha: DateTime(2027, 1, 15, 9, 45),
    tipo: TipoPlazo.audiencia,
    expedienteId: 'e1',
    todoElDia: false,
    lugar: 'Sala de audiencias 3',
  ),
  Plazo(id: 'p5', titulo: 'Presentar pericia', fecha: DateTime(2027, 1, 4), expedienteId: 'e1'),
  Plazo(id: 'p6', titulo: 'Absolver excepciones', fecha: DateTime(2026, 12, 28), expedienteId: 'e1'),
];

void main() {
  setUpAll(() => initializeDateFormatting('es'));

  final todos = [
    for (final g in [...gruposAutomaticos, ...gruposDeEjemplo]) ...g.datos,
  ];

  group('catálogo', () {
    test('es amplio y cada dato es un marcador válido con su ejemplo', () {
      expect(camposAutomaticos.length, greaterThanOrEqualTo(45));
      expect(gruposDeEjemplo.fold(0, (n, g) => n + g.datos.length), greaterThanOrEqualTo(100));
      for (final d in todos) {
        final campos = camposDe(d.texto);
        expect(campos, hasLength(1), reason: d.marcador);
        expect(campos.single.clave, d.clave, reason: d.marcador);
        // El tipo escrito existe (un tipo mal escrito se leería como texto).
        final tipo = d.marcador.split(':').elementAtOrNull(1);
        if (tipo != null) expect(TipoCampo.values.map((t) => t.name), contains(tipo), reason: d.marcador);
        expect(d.descripcion.trim(), isNotEmpty);
        expect(d.ejemplo.trim(), isNotEmpty);
      }
    });

    test('sin repetidos', () {
      final marcadores = todos.map((d) => d.marcador).toList();
      expect(marcadores.toSet(), hasLength(marcadores.length));
      // Solo `monto` aparece con dos tipos, a propósito: cifra y letras.
      final claves = <String, int>{};
      for (final d in todos) {
        claves[d.clave] = (claves[d.clave] ?? 0) + 1;
      }
      expect(claves.entries.where((e) => e.value > 1).map((e) => e.key), ['monto']);
    });

    test('los automáticos llevan punto y los de ejemplo no', () {
      for (final g in gruposAutomaticos) {
        for (final d in g.datos) {
          if (d.clave != 'fecha_escrito') expect(d.clave, contains('.'));
        }
      }
      for (final g in gruposDeEjemplo) {
        for (final d in g.datos) {
          expect(d.clave, isNot(contains('.')));
        }
      }
    });

    test('todos los datos automáticos se rellenan cuando hay datos', () {
      final v = valoresAutomaticos(
        expediente: _expediente(),
        cliente: _cliente,
        abogado: _abogado,
        ajustes: _ajustes,
        plazos: _plazos,
        hoy: _hoy,
      );
      expect(camposAutomaticos.keys.where((k) => !v.containsKey(k)), isEmpty);
    });

    test('los textos listos usan datos del catálogo', () {
      for (final b in bloquesDeEjemplo) {
        for (final c in camposDe(b.texto)) {
          expect(datoDelCatalogo(c.clave), isNotNull, reason: '${b.titulo}: ${c.clave}');
        }
      }
    });

    test('las generales de una parte forman un solo grupo y consultan su documento', () {
      for (final rol in rolesDePartes) {
        for (final texto in [generalesPersona(rol), generalesEmpresa(rol)]) {
          final campos = camposDe(texto);
          expect(campos.map((c) => c.grupo).toSet(), {rol}, reason: texto);
          final documento = campos.firstWhere((c) => c.tipo.consultable);
          expect(documento.base, rol);
        }
      }
      expect(rolesDePartes.toSet(), hasLength(rolesDePartes.length));
    });
  });

  group('valores', () {
    test('cliente, expediente, abogado y estudio', () {
      final v = valoresAutomaticos(
        expediente: _expediente(),
        cliente: _cliente,
        abogado: _abogado,
        ajustes: _ajustes,
        hoy: _hoy,
      );
      expect(v['cliente.nombre_mayusculas'], 'MARÍA ELENA TORRES VÍLCHEZ');
      expect(v['cliente.tipo_documento'], 'DNI');
      expect(v['cliente.ocupacion'], 'docente');
      expect(v['cliente.estado_civil'], 'soltera');
      expect(v['expediente.juzgado'], '5.° JUZGADO ESPECIALIZADO EN LO CIVIL DE LIMA');
      expect(v['expediente.organo'], '5.° Juzgado Especializado en lo Civil de Lima');
      expect(v['expediente.corte_superior'], 'Corte Superior de Justicia de Lima');
      expect(v['expediente.distrito_judicial'], 'Lima');
      expect(v['expediente.especialidad'], 'Civil');
      expect(v['expediente.año'], '2026');
      expect(v['expediente.contraparte_mayusculas'], 'CONSTRUCTORA LOS ANDES S.A.C.');
      expect(v['expediente.fecha_inicio'], '3 de febrero de 2026');
      expect(v['expediente.estado'], 'En trámite');
      expect(v['expediente.estado_cej'], 'EN TRÁMITE');
      expect(v['expediente.honorarios'], '3,500.00');
      expect(v['expediente.honorarios_letras'], 'TRES MIL QUINIENTOS Y 00/100 SOLES');
      expect(v['abogado.nombre_mayusculas'], 'ROSA QUISPE MENDOZA');
      expect(v['abogado.email'], 'rquispe@estudio.pe');
      expect(v['fecha_escrito'], '2026-12-22');
      expect(v['fecha.hoy'], '22 de diciembre de 2026');
      expect(v['fecha.hoy_corta'], '22/12/2026');
      expect(v['fecha.lugar_y_fecha'], 'Lima, 22 de diciembre de 2026');
      expect(v['fecha.año'], '2026');
    });

    test('los honorarios también valen con tipo', () {
      final v = valoresAutomaticos(expediente: _expediente(), hoy: _hoy);
      expect(
        rellenar('{{expediente.honorarios:moneda}} / {{expediente.honorarios:letras}}', v),
        '3,500.00 / TRES MIL QUINIENTOS Y 00/100 SOLES',
      );
    });

    test('la corte se nombra según el distrito judicial del número', () {
      String? corte(String autos) => valoresAutomaticos(
        expediente: _expediente(autos: autos),
        hoy: _hoy,
      )['expediente.corte_superior'];
      expect(corte('00123-2026-0-0701-JR-CI-01'), 'Corte Superior de Justicia del Callao');
      expect(corte('00123-2026-0-2501-JR-CI-01'), 'Corte Superior de Justicia del Santa');
      expect(corte('00123-2026-0-3207-JP-FC-02'), 'Corte Superior de Justicia de Lima Este');
      expect(corte('00123-2026-0-1007-JR-CI-01'), 'Corte Superior de Justicia de Cusco');
      expect(corte('00123-2026-0-3401-JR-CI-01'), 'Corte Superior de Justicia de la Selva Central');
      // Distrito desconocido o número mal escrito: mejor nada que un nombre inventado.
      expect(corte('00123-2026-0-9999-JR-CI-01'), isNull);
      expect(
        valoresAutomaticos(
          expediente: _expediente(autos: '3562-2026-JR'),
          hoy: _hoy,
        ).keys,
        isNot(contains('expediente.distrito_judicial')),
      );
    });

    test('la agenda toma lo pendiente más próximo del expediente', () {
      final v = valoresAutomaticos(expediente: _expediente(), plazos: _plazos, hoy: _hoy);
      expect(v['agenda.proxima_audiencia'], '15 de enero de 2027');
      expect(v['agenda.hora_audiencia'], '09:45');
      expect(v['agenda.lugar_audiencia'], 'Sala de audiencias 3');
      expect(v['agenda.proximo_plazo'], 'Absolver excepciones');
      expect(v['agenda.vence_el'], '28 de diciembre de 2026');
    });

    test('sin agenda ni ciudad no se inventa nada', () {
      final v = valoresAutomaticos(
        expediente: _expediente(),
        ajustes: const Ajustes(ciudad: ' '),
        hoy: _hoy,
      );
      expect(v.keys.where((k) => k.startsWith('agenda.')), isEmpty);
      expect(v['fecha.lugar_y_fecha'], '22 de diciembre de 2026');
      final audienciaSinHora = valoresAutomaticos(
        expediente: _expediente(),
        hoy: _hoy,
        plazos: [
          Plazo(
            id: 'a',
            titulo: 'Audiencia',
            fecha: DateTime(2027, 1, 5),
            tipo: TipoPlazo.audiencia,
            expedienteId: 'e1',
          ),
        ],
      );
      expect(audienciaSinHora['agenda.proxima_audiencia'], '5 de enero de 2027');
      expect(audienciaSinHora.keys, isNot(contains('agenda.hora_audiencia')));
    });
  });

  group('formulario', () {
    test('etiquetas con tildes aunque el nombre no las lleve', () {
      expect(const CampoPlantilla('fecha_de_notificacion', TipoCampo.fecha).etiqueta, 'Fecha de notificación');
      expect(const CampoPlantilla('n_de_expediente', TipoCampo.texto).etiqueta, 'N° de expediente');
      expect(const CampoPlantilla('area_en_m2', TipoCampo.texto).etiqueta, 'Área en m²');
      expect(
        const CampoPlantilla('cliente.nombre_mayusculas', TipoCampo.texto).etiqueta,
        'Nombre mayúsculas (cliente)',
      );
      expect(const CampoPlantilla('vendedor_razon_social', TipoCampo.texto).etiquetaCorta, 'Razón social');
      const partida = CampoPlantilla('demandado_partida_electrónica', TipoCampo.texto);
      expect(partida.grupo, 'demandado');
      expect(partida.etiquetaCorta, 'Partida electrónica');
    });

    test('ejemplos para orientar al rellenar', () {
      // La casilla de `monto` es la del importe en cifras.
      expect(ejemploDe('monto'), '12,500.00');
      expect(ejemploDe('fecha_de_audiencia'), '20 de abril de 2027');
      expect(ejemploDe('vendedor_domicilio'), isNotNull);
      expect(ejemploDe('socio_1_nombre'), isNotNull);
      expect(ejemploDe('dato_inventado'), isNull);
    });
  });
}
