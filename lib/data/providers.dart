import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/analisis/analisis.dart';
import '../core/dias_habiles.dart';
import 'lectura_archivos.dart';
import 'modelos.dart';
import 'novedades.dart';
import 'repositorio.dart';

/// Se sobrescribe en `main` con la implementación que toque.
final repoProvider = Provider<Repositorio>((ref) => throw UnimplementedError());

/// Cuándo volver a intentar una consulta que falló.
///
/// Un [ErrorDatos] es la respuesta definitiva del servidor (sin permiso,
/// enlace vencido, dato inexistente): repetirla no cambia nada y solo retrasa
/// el mensaje. Lo inesperado, como un corte de red, se reintenta tres veces
/// en poco más de un segundo.
Duration? reintento(int intentos, Object error) {
  if (error is ErrorDatos) return null;
  return ProviderContainer.defaultRetry(intentos, error, maxRetries: 3);
}

final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError());

final usuarioProvider = Provider<Usuario?>((ref) {
  final repo = ref.watch(repoProvider);
  void avisar() => ref.invalidateSelf();
  repo.sesion.addListener(avisar);
  ref.onDispose(() => repo.sesion.removeListener(avisar));
  return repo.sesion.value;
});

final usuariosProvider = FutureProvider((ref) => ref.watch(repoProvider).usuarios());
final clientesProvider = FutureProvider((ref) => ref.watch(repoProvider).clientes());
final expedientesProvider = FutureProvider((ref) => ref.watch(repoProvider).expedientes());
final plazosProvider = FutureProvider((ref) => ref.watch(repoProvider).plazos());
final plantillasProvider = FutureProvider((ref) => ref.watch(repoProvider).plantillas());
final horasProvider = FutureProvider((ref) => ref.watch(repoProvider).horas());
final ajustesProvider = FutureProvider((ref) => ref.watch(repoProvider).ajustes());
final membretesProvider = FutureProvider((ref) => ref.watch(repoProvider).membretes());
final actividadProvider = FutureProvider((ref) => ref.watch(repoProvider).actuacionesRecientes());

final actuacionesProvider = FutureProvider.family<List<Actuacion>, String>(
    (ref, id) => ref.watch(repoProvider).actuaciones(id));
final escritosProvider = FutureProvider.family<List<Escrito>, String?>(
    (ref, id) => ref.watch(repoProvider).escritos(expedienteId: id));
final notificacionesProvider = FutureProvider.family<List<Notificacion>, String?>(
    (ref, id) => ref.watch(repoProvider).notificaciones(expedienteId: id));
final archivosProvider = FutureProvider.family<List<Archivo>, String?>(
    (ref, id) => ref.watch(repoProvider).archivos(expedienteId: id));

/// Los archivos de cada actuado de un expediente; nulo mientras se cargan.
final archivosPorActuadoProvider = Provider.family<Map<String, List<Archivo>>?, String>((ref, id) {
  final todos = ref.watch(archivosProvider(id)).value;
  if (todos == null) return null;
  final r = <String, List<Archivo>>{};
  for (final a in todos) {
    if (a.actuacionId case final acto?) (r[acto] ??= []).add(a);
  }
  return r;
});
final enlacesProvider = FutureProvider.family<List<EnlaceCliente>, String>(
    (ref, id) => ref.watch(repoProvider).enlaces(id));

final clientesPorIdProvider = Provider<Map<String, Cliente>>((ref) => {
      for (final c in ref.watch(clientesProvider).value ?? const <Cliente>[]) c.id: c,
    });

final usuariosPorIdProvider = Provider<Map<String, Usuario>>((ref) => {
      for (final u in ref.watch(usuariosProvider).value ?? const <Usuario>[]) u.id: u,
    });

final expedientesPorIdProvider = Provider<Map<String, Expediente>>((ref) => {
      for (final e in ref.watch(expedientesProvider).value ?? const <Expediente>[]) e.id: e,
    });

final calendarioProcesalProvider = Provider<CalendarioProcesal>((ref) {
  return calendarioDe(ref.watch(ajustesProvider).value ?? const Ajustes());
});

/// Lee los archivos de los actuados cuya sumilla no basta: al abrir el
/// expediente y cada vez que llega uno. Verdadero si se descubrió algo.
final lecturaArchivosProvider = FutureProvider.autoDispose.family<bool, String>((ref, id) async {
  // El contenedor sigue vivo aunque se salga del expediente a medias.
  final c = ref.container;
  final repo = ref.watch(repoProvider);
  final autor = ref.watch(usuarioProvider)?.id;
  try {
    final archivos = await ref.watch(archivosProvider(id).future);
    if (!archivos.any((a) => a.actuacionId != null)) return false;
    if (await leerArchivos(repo, id, autorId: autor) == null) return false;
  } on Object catch (e) {
    // Solo falta una ayuda: se intentará al volver a abrirlo.
    debugPrint('No se pudieron leer los archivos: $e');
    return false;
  }
  c
    ..invalidate(actuacionesProvider(id))
    ..invalidate(actividadProvider)
    ..invalidate(plazosProvider);
  return true;
});

/// Lectura del expediente: qué dice cada actuado y qué toca hacer. Nula
/// mientras se cargan.
final analisisProvider = Provider.family<Analisis?, String>((ref, id) {
  final e = ref.watch(expedientesPorIdProvider)[id];
  final actos = ref.watch(actuacionesProvider(id)).value;
  if (e == null || actos == null) return null;
  return analizar(e, actos, calendario: ref.watch(calendarioProcesalProvider), hoy: DateTime.now());
});
