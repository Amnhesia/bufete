import 'dart:typed_data';

import '../../core/analisis/analisis.dart' show nombrePosicion;
import '../../core/analisis/vias.dart';
import '../../core/xlsx.dart';
import '../../data/modelos.dart';
import '../../data/repositorio.dart';

/// Todo lo que se guarda en la copia de seguridad.
class DatosCopia {
  const DatosCopia({
    this.ajustes = const Ajustes(),
    this.usuarios = const [],
    this.clientes = const [],
    this.expedientes = const [],
    this.plazos = const [],
    this.actuaciones = const [],
    this.horas = const [],
    this.escritos = const [],
    this.plantillas = const [],
    this.archivos = const [],
    this.notificaciones = const [],
  });

  final Ajustes ajustes;
  final List<Usuario> usuarios;
  final List<Cliente> clientes;
  final List<Expediente> expedientes;
  final List<Plazo> plazos;
  final List<Actuacion> actuaciones;
  final List<RegistroHoras> horas;
  final List<Escrito> escritos;
  final List<Plantilla> plantillas;
  final List<Archivo> archivos;
  final List<Notificacion> notificaciones;

  static Future<DatosCopia> leer(Repositorio repo) async {
    // Una tras otra: con muchos datos es mejor no saturar la conexión.
    return DatosCopia(
      ajustes: await repo.ajustes(),
      usuarios: await repo.usuarios(),
      clientes: await repo.clientes(),
      expedientes: await repo.expedientes(),
      plazos: await repo.plazos(),
      actuaciones: await repo.actuacionesRecientes(),
      horas: await repo.horas(),
      escritos: await repo.escritos(),
      plantillas: await repo.plantillas(),
      archivos: await repo.archivos(),
      notificaciones: await repo.notificaciones(),
    );
  }
}

/// Libro de Excel con una hoja por cada tipo de dato.
Uint8List copiaExcel(DatosCopia d, {DateTime? fecha}) {
  final clientes = {for (final c in d.clientes) c.id: c};
  final expedientes = {for (final e in d.expedientes) e.id: e};
  final usuarios = {for (final u in d.usuarios) u.id: u.nombre};
  String? exp(String? id) => id == null ? null : expedientes[id]?.referencia;
  String? usuario(String? id) => id == null ? null : usuarios[id];
  final actos = {for (final a in d.actuaciones) a.id: a.texto};

  const texto = FormatoCelda.texto;
  const largo = FormatoCelda.largo;
  const fechaC = FormatoCelda.fecha;
  const fechaHora = FormatoCelda.fechaHora;
  ColumnaXlsx col(String t, [FormatoCelda f = texto, double? ancho]) => ColumnaXlsx(t, formato: f, ancho: ancho);

  final hojas = [
    HojaXlsx('Expedientes', [
      col('Referencia'), col('Asunto'), col('Cliente'), col('Materia'), col('Estado'), col('N° de expediente'),
      col('Juzgado o entidad'), col('Especialista'), col('Proceso'), col('El cliente es'), col('Parte contraria'),
      col('Responsable'),
      col('Apertura', fechaC), col('Honorarios', FormatoCelda.moneda), col('Revisión CEJ', fechaC),
      col('Estado en el CEJ'), col('Notas', largo, 50),
    ], [
      for (final e in d.expedientes)
        [
          e.referencia, e.titulo, clientes[e.clienteId]?.nombre, e.materia, e.estado.etiqueta, e.autos, e.organo,
          e.especialista, e.procedimiento,
          e.posicion == null ? null : nombrePosicion(detectarVia(e, const []).via, e.posicion!), e.contraparte,
          usuario(e.responsableId), e.apertura, e.honorarios,
          e.cejRevisado?.toLocal(), e.cejEstado, e.notas,
        ],
    ]),
    HojaXlsx('Clientes', [
      col('Nombre o razón social'), col('Documento'), col('Número'), col('Correo'), col('Teléfono'),
      col('Domicilio'), col('Ocupación'), col('Estado civil'), col('Representante'), col('Avisos por correo'),
      col('Expedientes', FormatoCelda.entero), col('Notas', largo, 50),
    ], [
      for (final c in d.clientes)
        [
          c.nombre, c.tipoDocumento.etiqueta, c.documento, c.email, c.telefono, c.domicilio, c.ocupacion,
          c.estadoCivil, c.representante, c.avisosCorreo, d.expedientes.where((e) => e.clienteId == c.id).length,
          c.notas,
        ],
    ]),
    HojaXlsx('Agenda y plazos', [
      col('Fecha', fechaHora), col('Tipo'), col('Asunto'), col('Expediente'), col('Responsable'),
      col('Todo el día'), col('Lugar'), col('Cumplido'), col('Avisar con (días)', FormatoCelda.entero),
      col('Avisar al cliente'), col('Detalle', largo, 60),
    ], [
      for (final p in d.plazos)
        [
          p.fecha, p.tipo.etiqueta, p.titulo, exp(p.expedienteId), usuario(p.responsableId), p.todoElDia, p.lugar,
          p.completado, p.avisoDias, p.avisarCliente, p.descripcion,
        ],
    ]),
    HojaXlsx('Actuaciones', [
      col('Fecha', fechaHora), col('Expediente'), col('Actuación', largo, 80), col('Autor'), col('Origen'),
      col('Notificado', fechaC), col('Visible para el cliente'),
    ], [
      for (final a in d.actuaciones)
        [
          a.fecha, exp(a.expedienteId), a.texto, usuario(a.autorId), a.delCej ? 'CEJ' : 'Manual', a.notificado,
          a.visibleCliente,
        ],
    ]),
    HojaXlsx('Horas', [
      col('Fecha', fechaC), col('Expediente'), col('Concepto', largo, 50), col('Minutos', FormatoCelda.entero),
      col('Horas', FormatoCelda.decimal), col('Facturable'), col('Usuario'),
    ], [
      for (final h in d.horas)
        [h.fecha, exp(h.expedienteId), h.concepto, h.minutos, h.minutos / 60, h.facturable, usuario(h.usuarioId)],
    ]),
    HojaXlsx('Escritos', [
      col('Creado', fechaHora), col('Título'), col('Expediente'), col('Autor'), col('Texto', largo, 80),
    ], [
      for (final e in d.escritos) [e.creado, e.titulo, exp(e.expedienteId), usuario(e.autorId), e.contenido],
    ]),
    HojaXlsx('Plantillas', [
      col('Nombre'), col('Categoría'), col('Para qué sirve'), col('Actualizada', fechaC), col('Texto', largo, 80),
    ], [
      for (final p in d.plantillas) [p.nombre, p.categoria, p.descripcion, p.actualizada?.toLocal(), p.cuerpo],
    ]),
    HojaXlsx('Archivos', [
      col('Expediente'), col('Nombre'), col('Tipo de documento'), col('Fecha del documento', fechaC),
      col('Tamaño (KB)', FormatoCelda.entero), col('Subido', fechaHora), col('Subido por'),
      col('Compartido con el cliente'), col('Notas', largo, 40), col('Actuado', largo, 50),
    ], [
      for (final a in d.archivos)
        [
          exp(a.expedienteId), a.nombre, a.categoria.etiqueta, a.fecha, (a.tamano / 1024).ceil(), a.creado.toLocal(),
          usuario(a.subidoPor), a.compartido, a.notas, actos[a.actuacionId],
        ],
    ]),
    HojaXlsx('Usuarios', [
      col('Nombre'), col('Correo'), col('Rol'), col('Colegiatura'), col('Casilla electrónica'), col('Activo'),
      col('Avisos por correo'),
    ], [
      for (final u in d.usuarios) [u.nombre, u.email, u.rol.etiqueta, u.colegiado, u.casilla, u.activo, u.avisosCorreo],
    ]),
    HojaXlsx('Correos enviados', [
      col('Enviado', fechaHora), col('Destinatario'), col('Asunto'), col('Estado'), col('Expediente'),
    ], [
      for (final n in d.notificaciones) [n.enviada.toLocal(), n.destinatario, n.asunto, n.estado, exp(n.expedienteId)],
    ]),
  ];
  return crearXlsx(hojas, titulo: 'Copia de seguridad — ${d.ajustes.despacho}', fecha: fecha);
}
