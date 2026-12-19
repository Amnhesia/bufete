import 'package:bufete/core/consulta.dart';
import 'package:bufete/data/modelos.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('dígito verificador del RUC', () {
    expect(rucValido('20131312955'), isTrue);
    expect(rucValido('20131312954'), isFalse);
    expect(validarDocumento(TipoDocumento.ruc, '20131312955'), isNull);
    expect(validarDocumento(TipoDocumento.ruc, '30131312955'), 'RUC no válido');
    expect(validarDocumento(TipoDocumento.dni, '4587963'), 'El DNI tiene 8 dígitos');
    expect(validarDocumento(TipoDocumento.dni, '45879632'), isNull);
  });

  test('DNI con apellidos separados', () {
    final id = interpretarRespuesta(TipoDocumento.dni, '45879632', {
      'success': true,
      'data': {'nombres': 'MARÍA ELENA', 'apellido_paterno': 'TORRES', 'apellido_materno': 'VÍLCHEZ'},
    });
    expect(id.nombre, 'MARÍA ELENA TORRES VÍLCHEZ');
    expect(id.domicilio, isNull);
  });

  test('DNI con nombre completo en camelCase', () {
    final id = interpretarRespuesta(TipoDocumento.dni, '41258963', {
      'result': {'nombreCompleto': 'RAMÍREZ  CHÁVEZ, LUIS ALBERTO'},
    });
    expect(id.nombre, 'RAMÍREZ CHÁVEZ, LUIS ALBERTO');
  });

  test('RUC con domicilio y ubigeo', () {
    final id = interpretarRespuesta(TipoDocumento.ruc, '20601234565', {
      'razonSocial': 'INVERSIONES SANTA ROSA S.A.C.',
      'direccion': 'AV. JAVIER PRADO ESTE 1234',
      'distrito': 'SAN ISIDRO',
      'provincia': 'LIMA',
      'departamento': 'LIMA',
      'estado': 'ACTIVO',
      'condicion': 'HABIDO',
    });
    expect(id.nombre, 'INVERSIONES SANTA ROSA S.A.C.');
    expect(id.domicilio, 'AV. JAVIER PRADO ESTE 1234, SAN ISIDRO, LIMA');
    expect(id.advertencia, isNull);
  });

  test('RUC no habido', () {
    final id = interpretarRespuesta(TipoDocumento.ruc, '20509876542', {
      'data': {'razon_social': 'TRANSPORTES EL RÁPIDO E.I.R.L.', 'estado': 'ACTIVO', 'condicion': 'NO HABIDO'},
    });
    expect(id.advertencia, 'Contribuyente con condición NO HABIDO');
  });

  test('respuesta de error del servicio', () {
    expect(
      () => interpretarRespuesta(TipoDocumento.dni, '00000000', {'success': false, 'message': 'DNI no encontrado'}),
      throwsA(isA<ErrorConsulta>().having((e) => e.mensaje, 'mensaje', 'DNI no encontrado')),
    );
  });

  test('arma la URL con número y token', () {
    const c = ConfigConsulta(
      urlDni: 'https://api.ejemplo.pe/dni/{numero}?token={token}',
      urlRuc: 'https://api.ejemplo.pe/ruc/',
      token: 'abc 123',
    );
    expect(c.uri(TipoDocumento.dni, '45879632').toString(), 'https://api.ejemplo.pe/dni/45879632?token=abc%20123');
    expect(c.uri(TipoDocumento.ruc, '20131312955').toString(), 'https://api.ejemplo.pe/ruc/20131312955');
  });

  test('consulta con el token en la cabecera', () async {
    late http.Request enviada;
    final cliente = MockClient((r) async {
      enviada = r;
      return http.Response('{"nombres":"ROSA","apellidoPaterno":"QUISPE","apellidoMaterno":"MENDOZA"}', 200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });
    const c = ConfigConsulta(urlDni: 'https://api.ejemplo.pe/dni', token: 'secreto');
    final id = await c.consultar(TipoDocumento.dni, '10203040', cliente: cliente);
    expect(enviada.url.toString(), 'https://api.ejemplo.pe/dni/10203040');
    expect(enviada.headers['Authorization'], 'Bearer secreto');
    expect(id.nombre, 'ROSA QUISPE MENDOZA');
  });

  test('token rechazado', () async {
    final cliente = MockClient((_) async => http.Response('', 401));
    const c = ConfigConsulta(urlDni: 'https://api.ejemplo.pe/dni', token: 'x');
    expect(c.consultar(TipoDocumento.dni, '10203040', cliente: cliente),
        throwsA(isA<ErrorConsulta>().having((e) => e.mensaje, 'mensaje', 'El servicio rechaza el token.')));
  });
}
