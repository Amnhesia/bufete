import 'dart:typed_data';

class AlmacenLocal {
  final _datos = <String, Uint8List>{};

  Future<void> guardar(String clave, Uint8List bytes) async => _datos[clave] = Uint8List.fromList(bytes);

  Future<Uint8List?> leer(String clave) async => _datos[clave];

  Future<void> borrar(String clave) async => _datos.remove(clave);

  Future<void> vaciar() async => _datos.clear();
}
