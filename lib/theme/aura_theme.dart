import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

enum AuraAtmosphere {
  dawnLavender,
  royalViolet,
  twilightOrchid,
  midnightAmethyst,
}

extension AuraAtmosphereX on AuraAtmosphere {
  String get label {
    switch (this) {
      case AuraAtmosphere.dawnLavender:
        return 'Dawn Lavender';
      case AuraAtmosphere.royalViolet:
        return 'Royal Violet';
      case AuraAtmosphere.twilightOrchid:
        return 'Twilight Orchid';
      case AuraAtmosphere.midnightAmethyst:
        return 'Midnight Amethyst';
    }
  }

  String get subtitle {
    switch (this) {
      case AuraAtmosphere.dawnLavender:
        return '5 AM – 11 AM · Warm sunrise glow';
      case AuraAtmosphere.royalViolet:
        return '11 AM – 5 PM · Crisp amethyst focus';
      case AuraAtmosphere.twilightOrchid:
        return '5 PM – 9 PM · Radiant orchid dusk';
      case AuraAtmosphere.midnightAmethyst:
        return '9 PM – 5 AM · Deep cosmic calm';
    }
  }

  static AuraAtmosphere fromHour(int hour) {
    if (hour >= 5 && hour < 11) return AuraAtmosphere.dawnLavender;
    if (hour >= 11 && hour < 17) return AuraAtmosphere.royalViolet;
    if (hour >= 17 && hour < 21) return AuraAtmosphere.twilightOrchid;
    return AuraAtmosphere.midnightAmethyst;
  }
}

class AuraPalette extends ThemeExtension<AuraPalette> {
  final Color primaryAccent;
  final Color secondaryAccent;
  final Color warmHighlight;
  final Color cardBackground;
  final Color glassBorder;
  final Color outlookBadge;
  final Color googleBadge;
  final Color localBadge;
  final List<Color> heroGradient;
  final List<Color> subtleSurfaceGradient;

  const AuraPalette({
    required this.primaryAccent,
    required this.secondaryAccent,
    required this.warmHighlight,
    required this.cardBackground,
    required this.glassBorder,
    required this.outlookBadge,
    required this.googleBadge,
    required this.localBadge,
    required this.heroGradient,
    required this.subtleSurfaceGradient,
  });

  @override
  AuraPalette copyWith({
    Color? primaryAccent,
    Color? secondaryAccent,
    Color? warmHighlight,
    Color? cardBackground,
    Color? glassBorder,
    Color? outlookBadge,
    Color? googleBadge,
    Color? localBadge,
    List<Color>? heroGradient,
    List<Color>? subtleSurfaceGradient,
  }) {
    return AuraPalette(
      primaryAccent: primaryAccent ?? this.primaryAccent,
      secondaryAccent: secondaryAccent ?? this.secondaryAccent,
      warmHighlight: warmHighlight ?? this.warmHighlight,
      cardBackground: cardBackground ?? this.cardBackground,
      glassBorder: glassBorder ?? this.glassBorder,
      outlookBadge: outlookBadge ?? this.outlookBadge,
      googleBadge: googleBadge ?? this.googleBadge,
      localBadge: localBadge ?? this.localBadge,
      heroGradient: heroGradient ?? this.heroGradient,
      subtleSurfaceGradient: subtleSurfaceGradient ?? this.subtleSurfaceGradient,
    );
  }

  @override
  AuraPalette lerp(ThemeExtension<AuraPalette>? other, double t) {
    if (other is! AuraPalette) return this;
    return AuraPalette(
      primaryAccent: Color.lerp(primaryAccent, other.primaryAccent, t)!,
      secondaryAccent: Color.lerp(secondaryAccent, other.secondaryAccent, t)!,
      warmHighlight: Color.lerp(warmHighlight, other.warmHighlight, t)!,
      cardBackground: Color.lerp(cardBackground, other.cardBackground, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      outlookBadge: Color.lerp(outlookBadge, other.outlookBadge, t)!,
      googleBadge: Color.lerp(googleBadge, other.googleBadge, t)!,
      localBadge: Color.lerp(localBadge, other.localBadge, t)!,
      heroGradient: [
        Color.lerp(heroGradient[0], other.heroGradient[0], t)!,
        Color.lerp(heroGradient[1], other.heroGradient[1], t)!,
        Color.lerp(heroGradient[2], other.heroGradient[2], t)!,
      ],
      subtleSurfaceGradient: [
        Color.lerp(subtleSurfaceGradient[0], other.subtleSurfaceGradient[0], t)!,
        Color.lerp(subtleSurfaceGradient[1], other.subtleSurfaceGradient[1], t)!,
      ],
    );
  }
}

class AuraTheme {
  static AuraPalette paletteFor(AuraAtmosphere atmosphere, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    switch (atmosphere) {
      case AuraAtmosphere.dawnLavender:
        return AuraPalette(
          primaryAccent: const Color(0xFF7C3AED),
          secondaryAccent: const Color(0xFFC084FC),
          warmHighlight: const Color(0xFFF59E0B),
          cardBackground: isDark ? const Color(0xFF1A122E) : Colors.white,
          glassBorder: isDark
              ? const Color(0xFF4C1D95).withValues(alpha: 0.45)
              : const Color(0xFFDDD6FE),
          outlookBadge: const Color(0xFF3B82F6),
          googleBadge: const Color(0xFF10B981),
          localBadge: const Color(0xFF9333EA),
          heroGradient: const [
            Color(0xFF4C1D95),
            Color(0xFF7C3AED),
            Color(0xFFC084FC),
          ],
          subtleSurfaceGradient: isDark
              ? const [Color(0xFF140D26), Color(0xFF1F1438)]
              : const [Color(0xFFFAF7FF), Color(0xFFF1E8FF)],
        );
      case AuraAtmosphere.royalViolet:
        return AuraPalette(
          primaryAccent: const Color(0xFF6D28D9),
          secondaryAccent: const Color(0xFFA855F7),
          warmHighlight: const Color(0xFF38BDF8),
          cardBackground: isDark ? const Color(0xFF18112B) : Colors.white,
          glassBorder: isDark
              ? const Color(0xFF5B21B6).withValues(alpha: 0.45)
              : const Color(0xFFE9D5FF),
          outlookBadge: const Color(0xFF2563EB),
          googleBadge: const Color(0xFF059669),
          localBadge: const Color(0xFF7C3AED),
          heroGradient: const [
            Color(0xFF3B0764),
            Color(0xFF6D28D9),
            Color(0xFFA855F7),
          ],
          subtleSurfaceGradient: isDark
              ? const [Color(0xFF120B24), Color(0xFF1D1236)]
              : const [Color(0xFFF8F5FF), Color(0xFFEDE4FF)],
        );
      case AuraAtmosphere.twilightOrchid:
        return AuraPalette(
          primaryAccent: const Color(0xFF9333EA),
          secondaryAccent: const Color(0xFFE879F9),
          warmHighlight: const Color(0xFFFB7185),
          cardBackground: isDark ? const Color(0xFF1E112E) : Colors.white,
          glassBorder: isDark
              ? const Color(0xFF701A75).withValues(alpha: 0.5)
              : const Color(0xFFF5D0FE),
          outlookBadge: const Color(0xFF60A5FA),
          googleBadge: const Color(0xFF34D399),
          localBadge: const Color(0xFFC026D3),
          heroGradient: const [
            Color(0xFF4A044E),
            Color(0xFF86198F),
            Color(0xFFD946EF),
          ],
          subtleSurfaceGradient: isDark
              ? const [Color(0xFF170B26), Color(0xFF251238)]
              : const [Color(0xFFFDF7FF), Color(0xFFF7E5FF)],
        );
      case AuraAtmosphere.midnightAmethyst:
        return AuraPalette(
          primaryAccent: const Color(0xFF8B5CF6),
          secondaryAccent: const Color(0xFF6366F1),
          warmHighlight: const Color(0xFFFBBF24),
          cardBackground: isDark ? const Color(0xFF141026) : Colors.white,
          glassBorder: isDark
              ? const Color(0xFF4338CA).withValues(alpha: 0.45)
              : const Color(0xFFE0E7FF),
          outlookBadge: const Color(0xFF38BDF8),
          googleBadge: const Color(0xFF34D399),
          localBadge: const Color(0xFF8B5CF6),
          heroGradient: const [
            Color(0xFF1E1B4B),
            Color(0xFF4338CA),
            Color(0xFF7C3AED),
          ],
          subtleSurfaceGradient: isDark
              ? const [Color(0xFF0D0A1A), Color(0xFF171130)]
              : const [Color(0xFFF6F5FF), Color(0xFFECE9FE)],
        );
    }
  }

  static final Map<String, ThemeData> _themeCache = {};

  static ThemeData build({
    required Brightness brightness,
    required AuraAtmosphere atmosphere,
    bool useGoogleFonts = true,
  }) {
    final cacheKey = '${brightness.name}_${atmosphere.name}_$useGoogleFonts';
    final cached = _themeCache[cacheKey];
    if (cached != null) return cached;

    final palette = paletteFor(atmosphere, brightness);
    final isDark = brightness == Brightness.dark;

    final colorScheme = ColorScheme.fromSeed(
      seedColor: palette.primaryAccent,
      brightness: brightness,
      primary: palette.primaryAccent,
      secondary: palette.secondaryAccent,
      tertiary: palette.warmHighlight,
      surface: isDark ? const Color(0xFF120C21) : const Color(0xFFF9F6FF),
    );

    final baseTextTheme = isDark
        ? ThemeData.dark().textTheme
        : ThemeData.light().textTheme;

    TextTheme textTheme;
    if (useGoogleFonts) {
      final bodyFont = GoogleFonts.inter().fontFamily;
      final displayFont = GoogleFonts.plusJakartaSans().fontFamily;
      final body = baseTextTheme.apply(fontFamily: bodyFont);
      textTheme = body.copyWith(
        displayLarge: body.displayLarge
            ?.copyWith(fontFamily: displayFont, fontWeight: FontWeight.w800),
        displayMedium: body.displayMedium
            ?.copyWith(fontFamily: displayFont, fontWeight: FontWeight.w800),
        displaySmall: body.displaySmall
            ?.copyWith(fontFamily: displayFont, fontWeight: FontWeight.w700),
        headlineLarge: body.headlineLarge
            ?.copyWith(fontFamily: displayFont, fontWeight: FontWeight.w700),
        headlineMedium: body.headlineMedium
            ?.copyWith(fontFamily: displayFont, fontWeight: FontWeight.w700),
        headlineSmall: body.headlineSmall
            ?.copyWith(fontFamily: displayFont, fontWeight: FontWeight.w700),
        titleLarge: body.titleLarge
            ?.copyWith(fontFamily: displayFont, fontWeight: FontWeight.w700),
        titleMedium: body.titleMedium
            ?.copyWith(fontFamily: displayFont, fontWeight: FontWeight.w600),
      );
    } else {
      textTheme = baseTextTheme.copyWith(
        headlineMedium: baseTextTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
        titleLarge: baseTextTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      );
    }

    final theme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor:
          isDark ? const Color(0xFF0E091A) : const Color(0xFFF8F5FF),
      textTheme: textTheme,
      extensions: [palette],
      cardTheme: CardThemeData(
        color: palette.cardBackground,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: palette.glassBorder, width: 1),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark
            ? const Color(0xFF1F1636)
            : const Color(0xFFF3EEFF),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.glassBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.glassBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: palette.primaryAccent, width: 1.8),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        side: BorderSide(color: palette.glassBorder),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: palette.primaryAccent,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.primaryAccent,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
    _themeCache[cacheKey] = theme;
    return theme;
  }
}

extension AuraContextX on BuildContext {
  AuraPalette get aura => Theme.of(this).extension<AuraPalette>()!;
}
