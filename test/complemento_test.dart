import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:bufete/core/complemento.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('páginas en las que actúa', () {
    expect(patronAplicacion(Uri.parse('https://amnhesia.github.io/bufete/')), 'https://amnhesia.github.io/bufete/*');
    expect(patronAplicacion(Uri.parse('https://estudio.pe/')), 'https://estudio.pe/*');
    expect(patronAplicacion(Uri.parse('https://estudio.pe')), 'https://estudio.pe/*');
    expect(patronAplicacion(Uri.parse('http://localhost:8080/')), 'http://localhost:8080/*');
  });

  test('el ZIP lleva todos los archivos y la dirección de la aplicación', () async {
    final zip = ZipDecoder().decodeBytes(
      await armarComplemento(Uri.parse('https://estudio.pe/app/'), (ruta) => File(ruta).readAsBytes()),
    );
    expect({for (final f in zip.files) f.name}, {for (final n in archivosComplemento) 'bufete-cej/$n'});
    final texto = utf8.decode(zip.files.firstWhere((f) => f.name.endsWith('manifest.json')).content as List<int>);
    expect(texto, isNot(contains('__APLICACION__')));
    final manifiesto = jsonDecode(texto) as Map<String, dynamic>;
    expect(manifiesto['version'], versionComplemento);
    expect(manifiesto['host_permissions'], ['https://*.pj.gob.pe/*', 'http://*.pj.gob.pe/*', 'https://estudio.pe/app/*']);
    // Todo lo que nombra el manifiesto va dentro.
    final nombrados = [
      manifiesto['background']['service_worker'],
      for (final g in manifiesto['content_scripts'] as List) ...g['js'] as List,
      ...(manifiesto['icons'] as Map).values,
    ];
    expect(archivosComplemento, containsAll(nombrados));
  });

  test('versión anticuada', () {
    expect(complementoAnticuado(versionComplemento), isFalse);
    expect(complementoAnticuado(versionMinima), isFalse);
    expect(complementoAnticuado('1.3.0'), isTrue);
    // Con la anterior se sigue actualizando, pero no se agregan nuevos.
    expect([for (final v in ['1.5.0', versionComplemento]) complementoAnticuado(v, versionAgregar)], [true, false]);
    expect(complementoAnticuado('0.9.9'), isTrue);
    expect(complementoAnticuado('99.0'), isFalse);
    expect([for (final v in [null, '1.2.0', versionComplemento]) abreExtensiones(v)], [false, false, true]);
  });
}
