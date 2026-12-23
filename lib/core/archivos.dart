/// Tipos de archivo que se pueden guardar en un expediente.
library;

/// Tamaño máximo por archivo: 25 MB.
const limiteArchivo = 25 * 1024 * 1024;

const _tipos = {
  'pdf': 'application/pdf',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
  'gif': 'image/gif',
  'doc': 'application/msword',
  'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  'odt': 'application/vnd.oasis.opendocument.text',
  'rtf': 'application/rtf',
  'xls': 'application/vnd.ms-excel',
  'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'ods': 'application/vnd.oasis.opendocument.spreadsheet',
  'txt': 'text/plain',
};

/// Extensiones aceptadas, para el selector de archivos.
final extensionesAceptadas = _tipos.keys.map((e) => '.$e').join(',');

String extensionDe(String nombre) {
  final i = nombre.lastIndexOf('.');
  return i < 0 || i == nombre.length - 1 ? '' : nombre.substring(i + 1).toLowerCase();
}

/// Tipo MIME según la extensión; null si no se admite.
String? tipoMime(String nombre) => _tipos[extensionDe(nombre)];

enum Vista { pdf, imagen, word, texto, ninguna }

Vista vistaDe(String nombre) => switch (extensionDe(nombre)) {
      'pdf' => Vista.pdf,
      'jpg' || 'jpeg' || 'png' || 'webp' || 'gif' => Vista.imagen,
      'docx' || 'doc' || 'rtf' => Vista.word,
      'txt' => Vista.texto,
      _ => Vista.ninguna,
    };

/// «820 KB», «1.4 MB».
String tamanoLegible(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  final mb = bytes / (1024 * 1024);
  return '${mb < 10 ? mb.toStringAsFixed(1) : mb.round()} MB';
}

/// Nombre sin caracteres que den problemas al descargar o en una ruta.
String nombreLimpio(String nombre) {
  final limpio = nombre
      .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '_')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (limpio.isEmpty || limpio.startsWith('.')) return 'archivo$limpio';
  return limpio.length > 150 ? limpio.substring(limpio.length - 150) : limpio;
}

/// Comprueba si se puede subir. Devuelve el motivo si no.
String? validarArchivo(String nombre, int bytes) {
  if (tipoMime(nombre) == null) {
    final ext = extensionDe(nombre);
    return '«$nombre»: ${ext.isEmpty ? 'sin extensión' : 'el tipo .$ext'} no se admite. '
        'Sube PDF, Word, Excel, imágenes o texto.';
  }
  if (bytes == 0) return '«$nombre» está vacío.';
  if (bytes > limiteArchivo) return '«$nombre» pesa ${tamanoLegible(bytes)}; el máximo es 25 MB.';
  return null;
}
