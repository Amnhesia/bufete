import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config.dart';
import 'data/providers.dart';
import 'data/repositorio.dart';
import 'data/repositorio_demo.dart';
import 'data/repositorio_supabase.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  Intl.defaultLocale = 'es';
  await initializeDateFormatting('es');

  final prefs = await SharedPreferences.getInstance();
  final Repositorio repo;
  if (Config.modoDemo) {
    repo = RepositorioDemo(prefs);
  } else {
    await Supabase.initialize(url: Config.supabaseUrl, publishableKey: Config.supabaseKey);
    repo = RepositorioSupabase(Supabase.instance.client, prefs);
  }

  runApp(ProviderScope(
    retry: reintento,
    overrides: [repoProvider.overrideWithValue(repo), prefsProvider.overrideWithValue(prefs)],
    child: const BufeteApp(),
  ));
}
