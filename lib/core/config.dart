/// Valores inyectados en compilación con `--dart-define`.
///
/// Sin `SUPABASE_URL` la aplicación arranca en modo demostración, con datos
/// locales y envíos de correo simulados.
abstract final class Config {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseKey = String.fromEnvironment('SUPABASE_KEY');

  static bool get modoDemo => supabaseUrl.isEmpty || supabaseKey.isEmpty;
}
