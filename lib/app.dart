import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/tema.dart';
import 'data/providers.dart';
import 'features/ajustes/ajustes_page.dart';
import 'features/auth/login_page.dart';
import 'features/calendario/calendario_page.dart';
import 'features/caso/caso_page.dart';
import 'features/cej/cej_page.dart';
import 'features/clientes/cliente_page.dart';
import 'features/clientes/clientes_page.dart';
import 'features/escritos/escritos_page.dart';
import 'features/escritos/nuevo_escrito_page.dart' deferred as redactor;
import 'features/escritos/plantilla_page.dart';
import 'features/expedientes/expediente_page.dart';
import 'features/expedientes/expedientes_page.dart';
import 'features/horas/horas_page.dart';
import 'features/inicio/inicio_page.dart';
import 'features/shell/shell.dart';
import 'features/usuarios/usuarios_page.dart';
import 'widgets/diferida.dart';

final modoOscuroProvider = NotifierProvider<ModoOscuro, ThemeMode>(ModoOscuro.new);

class ModoOscuro extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.light;

  void alternar() => state = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
}

final routerProvider = Provider<GoRouter>((ref) {
  final repo = ref.watch(repoProvider);

  NoTransitionPage<void> sin(Widget child) => NoTransitionPage(child: child);

  return GoRouter(
    refreshListenable: repo.sesion,
    redirect: (context, state) {
      // La consulta del cliente es pública: la protege la clave del enlace.
      if (state.matchedLocation.startsWith('/caso/')) return null;
      final usuario = repo.sesion.value;
      final enLogin = state.matchedLocation == '/entrar';
      if (usuario == null) return enLogin ? null : '/entrar';
      if (enLogin) return '/';
      if (state.matchedLocation.startsWith('/usuarios') && !usuario.esAdmin) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/entrar', builder: (_, _) => const LoginPage()),
      GoRoute(path: '/caso/:token', builder: (_, s) => CasoPage(token: s.pathParameters['token']!)),
      ShellRoute(
        builder: (_, state, child) => Shell(ubicacion: state.matchedLocation, child: child),
        routes: [
          GoRoute(path: '/', pageBuilder: (_, _) => sin(const InicioPage())),
          GoRoute(
            path: '/expedientes',
            pageBuilder: (_, _) => sin(const ExpedientesPage()),
            routes: [
              GoRoute(
                path: ':id',
                pageBuilder: (_, s) =>
                    sin(ExpedientePage(id: s.pathParameters['id']!, ver: s.uri.queryParameters['ver'])),
              ),
            ],
          ),
          GoRoute(
            path: '/clientes',
            pageBuilder: (_, _) => sin(const ClientesPage()),
            routes: [
              GoRoute(
                path: ':id',
                pageBuilder: (_, s) => sin(ClientePage(id: s.pathParameters['id']!)),
              ),
            ],
          ),
          GoRoute(path: '/calendario', pageBuilder: (_, _) => sin(const CalendarioPage())),
          GoRoute(path: '/cej', pageBuilder: (_, _) => sin(const CejPage())),
          GoRoute(
            path: '/escritos',
            pageBuilder: (_, _) => sin(const EscritosPage()),
            routes: [
              GoRoute(
                path: 'nuevo',
                // El editor (y su cinta de opciones) se descarga al abrirlo.
                pageBuilder: (_, s) => sin(Diferida(
                  cargar: redactor.loadLibrary,
                  builder: () => redactor.NuevoEscritoPage(
                    plantillaId: s.uri.queryParameters['plantilla'],
                    expedienteId: s.uri.queryParameters['expediente'],
                    escritoId: s.uri.queryParameters['escrito'],
                  ),
                )),
              ),
              GoRoute(
                path: 'plantillas/:id',
                pageBuilder: (_, s) => sin(PlantillaPage(
                  id: s.pathParameters['id']!,
                  borrador: s.extra is BorradorPlantilla ? s.extra! as BorradorPlantilla : null,
                )),
              ),
            ],
          ),
          GoRoute(path: '/horas', pageBuilder: (_, _) => sin(const HorasPage())),
          GoRoute(path: '/usuarios', pageBuilder: (_, _) => sin(const UsuariosPage())),
          GoRoute(path: '/ajustes', pageBuilder: (_, _) => sin(const AjustesPage())),
        ],
      ),
    ],
  );
});

class BufeteApp extends ConsumerWidget {
  const BufeteApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final despacho = ref.watch(ajustesProvider.select((a) => a.value?.despacho));
    return MaterialApp.router(
      title: despacho ?? 'Bufete',
      debugShowCheckedModeBanner: false,
      theme: tema(Brightness.light),
      darkTheme: tema(Brightness.dark),
      themeMode: ref.watch(modoOscuroProvider),
      routerConfig: ref.watch(routerProvider),
      locale: const Locale('es', 'PE'),
      supportedLocales: const [Locale('es', 'PE')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}
