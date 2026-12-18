import 'package:material_ui/material_ui.dart';

/// Colores fuera del esquema de Material que usa la aplicación.
@immutable
class Tonos extends ThemeExtension<Tonos> {
  const Tonos({
    required this.papel,
    required this.linea,
    required this.tenue,
    required this.ok,
    required this.aviso,
    required this.alerta,
    required this.barra,
    required this.barraTexto,
  });

  final Color papel;
  final Color linea;
  final Color tenue;
  final Color ok;
  final Color aviso;
  final Color alerta;
  final Color barra;
  final Color barraTexto;

  static Tonos of(BuildContext context) => Theme.of(context).extension<Tonos>()!;

  @override
  Tonos copyWith() => this;

  @override
  Tonos lerp(Tonos? other, double t) => t < .5 ? this : other ?? this;
}

const _granate = Color(0xFF7B2D35);
const _tinta = Color(0xFF1E2530);

const _claro = Tonos(
  papel: Color(0xFFF6F4EF),
  linea: Color(0xFFE3DFD6),
  tenue: Color(0xFF6B6F78),
  ok: Color(0xFF2F6B4F),
  aviso: Color(0xFFA86400),
  alerta: Color(0xFFB3261E),
  barra: _tinta,
  barraTexto: Color(0xFFC9CDD4),
);

const _oscuro = Tonos(
  papel: Color(0xFF14181E),
  linea: Color(0xFF2C333D),
  tenue: Color(0xFF9AA0AA),
  ok: Color(0xFF6FBF97),
  aviso: Color(0xFFE0A04A),
  alerta: Color(0xFFF2857D),
  barra: Color(0xFF0E1115),
  barraTexto: Color(0xFFB4BAC4),
);

ThemeData tema(Brightness brillo) {
  final oscuro = brillo == Brightness.dark;
  final t = oscuro ? _oscuro : _claro;
  final esquema = ColorScheme.fromSeed(
    seedColor: _granate,
    brightness: brillo,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  ).copyWith(
    primary: oscuro ? const Color(0xFFE3A1A7) : _granate,
    surface: oscuro ? const Color(0xFF1B2028) : Colors.white,
    surfaceContainerLowest: t.papel,
    outlineVariant: t.linea,
    error: t.alerta,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: esquema,
    fontFamily: 'PublicSans',
    scaffoldBackgroundColor: t.papel,
    visualDensity: VisualDensity.compact,
    extensions: [t],
  );

  const serif = TextStyle(fontFamily: 'SourceSerif', fontWeight: FontWeight.w600);
  final texto = base.textTheme.copyWith(
    displaySmall: base.textTheme.displaySmall?.merge(serif),
    headlineMedium: base.textTheme.headlineMedium?.merge(serif).copyWith(fontSize: 28),
    headlineSmall: base.textTheme.headlineSmall?.merge(serif).copyWith(fontSize: 22),
    titleLarge: base.textTheme.titleLarge?.merge(serif).copyWith(fontSize: 19),
    titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    labelSmall: base.textTheme.labelSmall?.copyWith(letterSpacing: .6),
  );

  final radio = BorderRadius.circular(6);
  final borde = OutlineInputBorder(borderRadius: radio, borderSide: BorderSide(color: t.linea));

  return base.copyWith(
    textTheme: texto,
    dividerTheme: DividerThemeData(color: t.linea, space: 1, thickness: 1),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: esquema.surface,
      shape: RoundedRectangleBorder(borderRadius: radio, side: BorderSide(color: t.linea)),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: t.papel,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleTextStyle: texto.titleLarge?.copyWith(color: esquema.onSurface),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      filled: true,
      fillColor: esquema.surface,
      border: borde,
      enabledBorder: borde,
      focusedBorder: borde.copyWith(borderSide: BorderSide(color: esquema.primary, width: 1.4)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: radio),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: radio),
        side: BorderSide(color: t.linea),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: radio)),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: RoundedRectangleBorder(borderRadius: radio, side: BorderSide(color: t.linea)),
      side: BorderSide(color: t.linea),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: esquema.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating, width: 420),
    tooltipTheme: const TooltipThemeData(waitDuration: Duration(milliseconds: 400)),
    listTileTheme: const ListTileThemeData(dense: true, minVerticalPadding: 10),
  );
}
