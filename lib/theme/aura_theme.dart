import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// Curated color palettes inspired by siwakotiutsav.com.np (Classic, Imperial,
/// Prism, Nebula, Forest, Ember, Arctic, Amber, Aurora, Sakura) plus Koshira's
/// legacy time-of-day purple atmospheres for backward compatibility.
enum AuraAtmosphere {
  classic,
  imperial,
  prism,
  nebula,
  forest,
  ember,
  arctic,
  amber,
  aurora,
  sakura,
  // Legacy dynamic-purple atmospheres preserved for existing persisted prefs
  dawnLavender,
  royalViolet,
  twilightOrchid,
  midnightAmethyst,
}

extension AuraAtmosphereX on AuraAtmosphere {
  /// Primary 10 curated palettes inspired by siwakotiutsav.com.np,
  /// displayed with live swatch preview cards in Settings -> Appearance.
  static const List<AuraAtmosphere> curatedPalettes = [
    AuraAtmosphere.classic,
    AuraAtmosphere.imperial,
    AuraAtmosphere.prism,
    AuraAtmosphere.nebula,
    AuraAtmosphere.forest,
    AuraAtmosphere.ember,
    AuraAtmosphere.arctic,
    AuraAtmosphere.amber,
    AuraAtmosphere.aurora,
    AuraAtmosphere.sakura,
  ];

  String get label {
    switch (this) {
      case AuraAtmosphere.classic:
        return 'Classic';
      case AuraAtmosphere.imperial:
        return 'Imperial';
      case AuraAtmosphere.prism:
        return 'Prism';
      case AuraAtmosphere.nebula:
        return 'Nebula';
      case AuraAtmosphere.forest:
        return 'Forest';
      case AuraAtmosphere.ember:
        return 'Ember';
      case AuraAtmosphere.arctic:
        return 'Arctic';
      case AuraAtmosphere.amber:
        return 'Amber';
      case AuraAtmosphere.aurora:
        return 'Aurora';
      case AuraAtmosphere.sakura:
        return 'Sakura';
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
      case AuraAtmosphere.classic:
        return 'Editorial Blue & Crimson';
      case AuraAtmosphere.imperial:
        return 'Royal Purple & Metallic Gold';
      case AuraAtmosphere.prism:
        return 'Crisp Blue & Emerald';
      case AuraAtmosphere.nebula:
        return 'Deep Cyan & Magenta-Rose';
      case AuraAtmosphere.forest:
        return 'Deep Emerald & Warm Copper';
      case AuraAtmosphere.ember:
        return 'Deep Crimson & Burnished Gold';
      case AuraAtmosphere.arctic:
        return 'Steel Blue & Ice Teal';
      case AuraAtmosphere.amber:
        return 'Burnt Amber & Terracotta';
      case AuraAtmosphere.aurora:
        return 'Borealis Teal & Soft Violet';
      case AuraAtmosphere.sakura:
        return 'Dusty Rose & Deep Plum';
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

  static AuraAtmosphere fromName(
    String? name, {
    AuraAtmosphere fallback = AuraAtmosphere.classic,
  }) {
    if (name == null || name.isEmpty) return fallback;
    // Support CSS-style aliases from siwakotiutsav.com.np too
    switch (name) {
      case 'default':
        return AuraAtmosphere.classic;
      case 'emerald':
        return AuraAtmosphere.forest;
      case 'crimson-gold':
      case 'crimsonGold':
        return AuraAtmosphere.ember;
      case 'nordic':
        return AuraAtmosphere.arctic;
      case 'solar':
        return AuraAtmosphere.amber;
      case 'rosewood':
        return AuraAtmosphere.sakura;
    }
    return AuraAtmosphere.values.firstWhere(
      (a) => a.name == name,
      orElse: () => fallback,
    );
  }
}

class AuraPalette extends ThemeExtension<AuraPalette> {
  final Color primaryAccent;
  final Color secondaryAccent;
  final Color warmHighlight;
  final Color scaffoldBackground;
  final Color cardBackground;
  final Color glassBorder;
  final Color textStrong;
  final Color textMuted;
  final Color onPrimaryAccent;
  final Color outlookBadge;
  final Color googleBadge;
  final Color localBadge;
  final List<Color> heroGradient;
  final List<Color> subtleSurfaceGradient;

  const AuraPalette({
    required this.primaryAccent,
    required this.secondaryAccent,
    required this.warmHighlight,
    required this.scaffoldBackground,
    required this.cardBackground,
    required this.glassBorder,
    required this.textStrong,
    required this.textMuted,
    required this.onPrimaryAccent,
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
    Color? scaffoldBackground,
    Color? cardBackground,
    Color? glassBorder,
    Color? textStrong,
    Color? textMuted,
    Color? onPrimaryAccent,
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
      scaffoldBackground: scaffoldBackground ?? this.scaffoldBackground,
      cardBackground: cardBackground ?? this.cardBackground,
      glassBorder: glassBorder ?? this.glassBorder,
      textStrong: textStrong ?? this.textStrong,
      textMuted: textMuted ?? this.textMuted,
      onPrimaryAccent: onPrimaryAccent ?? this.onPrimaryAccent,
      outlookBadge: outlookBadge ?? this.outlookBadge,
      googleBadge: googleBadge ?? this.googleBadge,
      localBadge: localBadge ?? this.localBadge,
      heroGradient: heroGradient ?? this.heroGradient,
      subtleSurfaceGradient:
          subtleSurfaceGradient ?? this.subtleSurfaceGradient,
    );
  }

  @override
  AuraPalette lerp(ThemeExtension<AuraPalette>? other, double t) {
    if (other is! AuraPalette) return this;
    return AuraPalette(
      primaryAccent: Color.lerp(primaryAccent, other.primaryAccent, t)!,
      secondaryAccent: Color.lerp(secondaryAccent, other.secondaryAccent, t)!,
      warmHighlight: Color.lerp(warmHighlight, other.warmHighlight, t)!,
      scaffoldBackground:
          Color.lerp(scaffoldBackground, other.scaffoldBackground, t)!,
      cardBackground: Color.lerp(cardBackground, other.cardBackground, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      textStrong: Color.lerp(textStrong, other.textStrong, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      onPrimaryAccent: Color.lerp(onPrimaryAccent, other.onPrimaryAccent, t)!,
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
  static AuraPalette paletteFor(
    AuraAtmosphere atmosphere,
    Brightness brightness,
  ) {
    final isDark = brightness == Brightness.dark;
    final darkTextStrong = const Color(0xFFF2F5F9);
    final darkTextMuted = const Color(0xFF95A3B4);
    final lightTextStrong = const Color(0xFF1F2933);
    final lightTextMuted = const Color(0xFF6C7A89);

    switch (atmosphere) {
      case AuraAtmosphere.classic:
        return AuraPalette(
          primaryAccent:
              isDark ? const Color(0xFF4D9BFF) : const Color(0xFF0051BA),
          secondaryAccent:
              isDark ? const Color(0xFFFF6B73) : const Color(0xFFE8000D),
          warmHighlight: const Color(0xFFF59E0B),
          scaffoldBackground:
              isDark ? const Color(0xFF121418) : const Color(0xFFFFFFFF),
          cardBackground:
              isDark ? const Color(0xFF1A1D24) : const Color(0xFFF8F9FA),
          glassBorder: isDark
              ? Colors.white.withValues(alpha: 0.13)
              : const Color(0xFFD2D7D9),
          textStrong: isDark ? darkTextStrong : lightTextStrong,
          textMuted: isDark ? darkTextMuted : lightTextMuted,
          onPrimaryAccent: isDark ? const Color(0xFF0E141B) : Colors.white,
          outlookBadge: const Color(0xFF0051BA),
          googleBadge: const Color(0xFF1E8E3E),
          localBadge:
              isDark ? const Color(0xFF4D9BFF) : const Color(0xFF003D8F),
          heroGradient: isDark
              ? const [
                  Color(0xFF0D2345),
                  Color(0xFF0051BA),
                  Color(0xFF2F81F7),
                ]
              : const [
                  Color(0xFF003D8F),
                  Color(0xFF0051BA),
                  Color(0xFF1466D1),
                ],
          subtleSurfaceGradient: isDark
              ? const [Color(0xFF121418), Color(0xFF1A1D24)]
              : const [Color(0xFFFFFFFF), Color(0xFFF8F9FA)],
        );

      case AuraAtmosphere.imperial:
        return AuraPalette(
          primaryAccent:
              isDark ? const Color(0xFFC39BD3) : const Color(0xFF6C3483),
          secondaryAccent:
              isDark ? const Color(0xFFE5C158) : const Color(0xFFD4AF37),
          warmHighlight: const Color(0xFFD4AF37),
          scaffoldBackground:
              isDark ? const Color(0xFF100C16) : const Color(0xFFF7F4FA),
          cardBackground:
              isDark ? const Color(0xFF181222) : const Color(0xFFFFFFFF),
          glassBorder: isDark
              ? const Color(0xFFC39BD3).withValues(alpha: 0.22)
              : const Color(0xFF6C3483).withValues(alpha: 0.18),
          textStrong: isDark ? darkTextStrong : lightTextStrong,
          textMuted: isDark ? darkTextMuted : lightTextMuted,
          onPrimaryAccent: isDark ? const Color(0xFF14101A) : Colors.white,
          outlookBadge: const Color(0xFF3B82F6),
          googleBadge: const Color(0xFF10B981),
          localBadge:
              isDark ? const Color(0xFFC39BD3) : const Color(0xFF6C3483),
          heroGradient: const [
            Color(0xFF3C1A4D),
            Color(0xFF6C3483),
            Color(0xFF9B59B6),
          ],
          subtleSurfaceGradient: isDark
              ? const [Color(0xFF100C16), Color(0xFF181222)]
              : const [Color(0xFFF7F4FA), Color(0xFFEDE4F5)],
        );

      case AuraAtmosphere.prism:
        return AuraPalette(
          primaryAccent:
              isDark ? const Color(0xFF669DF6) : const Color(0xFF1A73E8),
          secondaryAccent:
              isDark ? const Color(0xFF5BB974) : const Color(0xFF1E8E3E),
          warmHighlight: const Color(0xFFF9AB00),
          scaffoldBackground:
              isDark ? const Color(0xFF0E1117) : const Color(0xFFF6F8FB),
          cardBackground:
              isDark ? const Color(0xFF161B24) : const Color(0xFFFFFFFF),
          glassBorder: isDark
              ? Colors.white.withValues(alpha: 0.13)
              : const Color(0xFF1A73E8).withValues(alpha: 0.18),
          textStrong: isDark ? darkTextStrong : lightTextStrong,
          textMuted: isDark ? darkTextMuted : lightTextMuted,
          onPrimaryAccent: isDark ? const Color(0xFF0E141B) : Colors.white,
          outlookBadge: const Color(0xFF1A73E8),
          googleBadge: const Color(0xFF1E8E3E),
          localBadge: const Color(0xFFD93025),
          heroGradient: const [
            Color(0xFF174EA6),
            Color(0xFF1A73E8),
            Color(0xFF1E8E3E),
          ],
          subtleSurfaceGradient: isDark
              ? const [Color(0xFF0E1117), Color(0xFF161B24)]
              : const [Color(0xFFF6F8FB), Color(0xFFEAF1FB)],
        );

      case AuraAtmosphere.nebula:
        return AuraPalette(
          primaryAccent:
              isDark ? const Color(0xFF26C6E8) : const Color(0xFF007A99),
          secondaryAccent:
              isDark ? const Color(0xFFE879F9) : const Color(0xFFE040FB),
          warmHighlight: const Color(0xFFE040FB),
          scaffoldBackground:
              isDark ? const Color(0xFF091118) : const Color(0xFFF3F9FB),
          cardBackground:
              isDark ? const Color(0xFF111D28) : const Color(0xFFFFFFFF),
          glassBorder: isDark
              ? const Color(0xFF26C6E8).withValues(alpha: 0.22)
              : const Color(0xFF007A99).withValues(alpha: 0.18),
          textStrong: isDark ? darkTextStrong : lightTextStrong,
          textMuted: isDark ? darkTextMuted : lightTextMuted,
          onPrimaryAccent: isDark ? const Color(0xFF08131A) : Colors.white,
          outlookBadge: const Color(0xFF0096B8),
          googleBadge: const Color(0xFF10B981),
          localBadge: const Color(0xFFB81AD6),
          heroGradient: const [
            Color(0xFF00485C),
            Color(0xFF007A99),
            Color(0xFF8E24AA),
          ],
          subtleSurfaceGradient: isDark
              ? const [Color(0xFF091118), Color(0xFF111D28)]
              : const [Color(0xFFF3F9FB), Color(0xFFE4F3F7)],
        );

      case AuraAtmosphere.forest:
        return AuraPalette(
          primaryAccent:
              isDark ? const Color(0xFF34D399) : const Color(0xFF0D6E52),
          secondaryAccent:
              isDark ? const Color(0xFFDFA074) : const Color(0xFFC87D4B),
          warmHighlight: const Color(0xFFC87D4B),
          scaffoldBackground:
              isDark ? const Color(0xFF0B1410) : const Color(0xFFF4F8F6),
          cardBackground:
              isDark ? const Color(0xFF12201A) : const Color(0xFFFFFFFF),
          glassBorder: isDark
              ? const Color(0xFF34D399).withValues(alpha: 0.20)
              : const Color(0xFF0D6E52).withValues(alpha: 0.18),
          textStrong: isDark ? darkTextStrong : lightTextStrong,
          textMuted: isDark ? darkTextMuted : lightTextMuted,
          onPrimaryAccent: isDark ? const Color(0xFF081A14) : Colors.white,
          outlookBadge: const Color(0xFF2563EB),
          googleBadge: const Color(0xFF0D6E52),
          localBadge: const Color(0xFFA66033),
          heroGradient: const [
            Color(0xFF073D2D),
            Color(0xFF0D6E52),
            Color(0xFF1E9B74),
          ],
          subtleSurfaceGradient: isDark
              ? const [Color(0xFF0B1410), Color(0xFF12201A)]
              : const [Color(0xFFF4F8F6), Color(0xFFE6F1EC)],
        );

      case AuraAtmosphere.ember:
        return AuraPalette(
          primaryAccent:
              isDark ? const Color(0xFFF06A86) : const Color(0xFFA61C3C),
          secondaryAccent:
              isDark ? const Color(0xFFECC04C) : const Color(0xFFD4A017),
          warmHighlight: const Color(0xFFD4A017),
          scaffoldBackground:
              isDark ? const Color(0xFF160D0F) : const Color(0xFFFAF5F4),
          cardBackground:
              isDark ? const Color(0xFF221417) : const Color(0xFFFFFFFF),
          glassBorder: isDark
              ? const Color(0xFFF06A86).withValues(alpha: 0.22)
              : const Color(0xFFA61C3C).withValues(alpha: 0.18),
          textStrong: isDark ? darkTextStrong : lightTextStrong,
          textMuted: isDark ? darkTextMuted : lightTextMuted,
          onPrimaryAccent: isDark ? const Color(0xFF1A0C10) : Colors.white,
          outlookBadge: const Color(0xFF3B82F6),
          googleBadge: const Color(0xFF10B981),
          localBadge: const Color(0xFFA61C3C),
          heroGradient: const [
            Color(0xFF6B1026),
            Color(0xFFA61C3C),
            Color(0xFFC27C1A),
          ],
          subtleSurfaceGradient: isDark
              ? const [Color(0xFF160D0F), Color(0xFF221417)]
              : const [Color(0xFFFAF5F4), Color(0xFFF3E6E4)],
        );

      case AuraAtmosphere.arctic:
        return AuraPalette(
          primaryAccent:
              isDark ? const Color(0xFF7CC2E8) : const Color(0xFF3B6E8C),
          secondaryAccent:
              isDark ? const Color(0xFF9BD1F0) : const Color(0xFF5FA8D3),
          warmHighlight: const Color(0xFF38BDF8),
          scaffoldBackground:
              isDark ? const Color(0xFF0D1318) : const Color(0xFFF4F7FA),
          cardBackground:
              isDark ? const Color(0xFF151F28) : const Color(0xFFFFFFFF),
          glassBorder: isDark
              ? const Color(0xFF7CC2E8).withValues(alpha: 0.22)
              : const Color(0xFF3B6E8C).withValues(alpha: 0.18),
          textStrong: isDark ? darkTextStrong : lightTextStrong,
          textMuted: isDark ? darkTextMuted : lightTextMuted,
          onPrimaryAccent: isDark ? const Color(0xFF0A141C) : Colors.white,
          outlookBadge: const Color(0xFF2D6E94),
          googleBadge: const Color(0xFF10B981),
          localBadge: const Color(0xFF3B6E8C),
          heroGradient: const [
            Color(0xFF1D3B4D),
            Color(0xFF3B6E8C),
            Color(0xFF5FA8D3),
          ],
          subtleSurfaceGradient: isDark
              ? const [Color(0xFF0D1318), Color(0xFF151F28)]
              : const [Color(0xFFF4F7FA), Color(0xFFE6EFF6)],
        );

      case AuraAtmosphere.amber:
        return AuraPalette(
          primaryAccent:
              isDark ? const Color(0xFFF59E0B) : const Color(0xFFB45309),
          secondaryAccent:
              isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
          warmHighlight: const Color(0xFFEA580C),
          scaffoldBackground:
              isDark ? const Color(0xFF14100B) : const Color(0xFFFBF7F2),
          cardBackground:
              isDark ? const Color(0xFF201A12) : const Color(0xFFFFFFFF),
          glassBorder: isDark
              ? const Color(0xFFF59E0B).withValues(alpha: 0.22)
              : const Color(0xFFB45309).withValues(alpha: 0.18),
          textStrong: isDark ? darkTextStrong : lightTextStrong,
          textMuted: isDark ? darkTextMuted : lightTextMuted,
          onPrimaryAccent: isDark ? const Color(0xFF1A1207) : Colors.white,
          outlookBadge: const Color(0xFF2563EB),
          googleBadge: const Color(0xFF059669),
          localBadge: const Color(0xFFB45309),
          heroGradient: const [
            Color(0xFF78350F),
            Color(0xFFB45309),
            Color(0xFFD97706),
          ],
          subtleSurfaceGradient: isDark
              ? const [Color(0xFF14100B), Color(0xFF201A12)]
              : const [Color(0xFFFBF7F2), Color(0xFFF5EBDD)],
        );

      case AuraAtmosphere.aurora:
        return AuraPalette(
          primaryAccent:
              isDark ? const Color(0xFF2DD4BF) : const Color(0xFF007F72),
          secondaryAccent:
              isDark ? const Color(0xFFA78BFA) : const Color(0xFF7B61FF),
          warmHighlight: const Color(0xFF7B61FF),
          scaffoldBackground:
              isDark ? const Color(0xFF0A1314) : const Color(0xFFF2F9F8),
          cardBackground:
              isDark ? const Color(0xFF122022) : const Color(0xFFFFFFFF),
          glassBorder: isDark
              ? const Color(0xFF2DD4BF).withValues(alpha: 0.22)
              : const Color(0xFF007F72).withValues(alpha: 0.18),
          textStrong: isDark ? darkTextStrong : lightTextStrong,
          textMuted: isDark ? darkTextMuted : lightTextMuted,
          onPrimaryAccent: isDark ? const Color(0xFF061817) : Colors.white,
          outlookBadge: const Color(0xFF3B82F6),
          googleBadge: const Color(0xFF00A896),
          localBadge: const Color(0xFF5E43E8),
          heroGradient: const [
            Color(0xFF004D46),
            Color(0xFF007F72),
            Color(0xFF5E43E8),
          ],
          subtleSurfaceGradient: isDark
              ? const [Color(0xFF0A1314), Color(0xFF122022)]
              : const [Color(0xFFF2F9F8), Color(0xFFE4F2F0)],
        );

      case AuraAtmosphere.sakura:
        return AuraPalette(
          primaryAccent:
              isDark ? const Color(0xFFEB82A2) : const Color(0xFFA6385B),
          secondaryAccent:
              isDark ? const Color(0xFFC990BA) : const Color(0xFF5E3552),
          warmHighlight: const Color(0xFFC04A6E),
          scaffoldBackground:
              isDark ? const Color(0xFF150E12) : const Color(0xFFFAF4F6),
          cardBackground:
              isDark ? const Color(0xFF21161C) : const Color(0xFFFFFFFF),
          glassBorder: isDark
              ? const Color(0xFFEB82A2).withValues(alpha: 0.22)
              : const Color(0xFFA6385B).withValues(alpha: 0.18),
          textStrong: isDark ? darkTextStrong : lightTextStrong,
          textMuted: isDark ? darkTextMuted : lightTextMuted,
          onPrimaryAccent: isDark ? const Color(0xFF1A0D13) : Colors.white,
          outlookBadge: const Color(0xFF3B82F6),
          googleBadge: const Color(0xFF10B981),
          localBadge: const Color(0xFFA6385B),
          heroGradient: const [
            Color(0xFF5E2540),
            Color(0xFFA6385B),
            Color(0xFFC04A6E),
          ],
          subtleSurfaceGradient: isDark
              ? const [Color(0xFF150E12), Color(0xFF21161C)]
              : const [Color(0xFFFAF4F6), Color(0xFFF4E6EB)],
        );

      // Legacy Koshira purple atmospheres
      case AuraAtmosphere.dawnLavender:
        return AuraPalette(
          primaryAccent: const Color(0xFF7C3AED),
          secondaryAccent: const Color(0xFFC084FC),
          warmHighlight: const Color(0xFFF59E0B),
          scaffoldBackground:
              isDark ? const Color(0xFF0E091A) : const Color(0xFFF8F5FF),
          cardBackground: isDark ? const Color(0xFF1A122E) : Colors.white,
          glassBorder: isDark
              ? const Color(0xFF4C1D95).withValues(alpha: 0.45)
              : const Color(0xFFDDD6FE),
          textStrong: isDark ? darkTextStrong : lightTextStrong,
          textMuted: isDark ? darkTextMuted : lightTextMuted,
          onPrimaryAccent: Colors.white,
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
          scaffoldBackground:
              isDark ? const Color(0xFF0D0819) : const Color(0xFFF8F5FF),
          cardBackground: isDark ? const Color(0xFF18112B) : Colors.white,
          glassBorder: isDark
              ? const Color(0xFF5B21B6).withValues(alpha: 0.45)
              : const Color(0xFFE9D5FF),
          textStrong: isDark ? darkTextStrong : lightTextStrong,
          textMuted: isDark ? darkTextMuted : lightTextMuted,
          onPrimaryAccent: Colors.white,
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
          scaffoldBackground:
              isDark ? const Color(0xFF11081C) : const Color(0xFFFDF7FF),
          cardBackground: isDark ? const Color(0xFF1E112E) : Colors.white,
          glassBorder: isDark
              ? const Color(0xFF701A75).withValues(alpha: 0.5)
              : const Color(0xFFF5D0FE),
          textStrong: isDark ? darkTextStrong : lightTextStrong,
          textMuted: isDark ? darkTextMuted : lightTextMuted,
          onPrimaryAccent: Colors.white,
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
          scaffoldBackground:
              isDark ? const Color(0xFF0A0817) : const Color(0xFFF6F5FF),
          cardBackground: isDark ? const Color(0xFF141026) : Colors.white,
          glassBorder: isDark
              ? const Color(0xFF4338CA).withValues(alpha: 0.45)
              : const Color(0xFFE0E7FF),
          textStrong: isDark ? darkTextStrong : lightTextStrong,
          textMuted: isDark ? darkTextMuted : lightTextMuted,
          onPrimaryAccent: Colors.white,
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
      onPrimary: palette.onPrimaryAccent,
      secondary: palette.secondaryAccent,
      tertiary: palette.warmHighlight,
      surface: palette.cardBackground,
    );

    final baseTextTheme = isDark
        ? ThemeData.dark().textTheme
        : ThemeData.light().textTheme;

    TextTheme textTheme;
    if (useGoogleFonts) {
      final bodyFont = GoogleFonts.inter().fontFamily;
      final displayFont = GoogleFonts.plusJakartaSans().fontFamily;
      final body = baseTextTheme.apply(
        fontFamily: bodyFont,
        bodyColor: palette.textStrong,
        displayColor: palette.textStrong,
      );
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
        bodySmall: body.bodySmall?.copyWith(color: palette.textMuted),
      );
    } else {
      textTheme = baseTextTheme.apply(
        bodyColor: palette.textStrong,
        displayColor: palette.textStrong,
      ).copyWith(
        headlineMedium: baseTextTheme.headlineMedium
            ?.copyWith(fontWeight: FontWeight.w700, color: palette.textStrong),
        titleLarge: baseTextTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.w700, color: palette.textStrong),
        bodySmall: baseTextTheme.bodySmall?.copyWith(color: palette.textMuted),
      );
    }

    final inputFill = isDark
        ? Color.alphaBlend(
            palette.primaryAccent.withValues(alpha: 0.08),
            palette.cardBackground,
          )
        : Color.alphaBlend(
            palette.primaryAccent.withValues(alpha: 0.05),
            palette.scaffoldBackground,
          );

    final theme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: palette.scaffoldBackground,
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
        fillColor: inputFill,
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
        foregroundColor: palette.onPrimaryAccent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: palette.primaryAccent,
          foregroundColor: palette.onPrimaryAccent,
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
  AuraPalette get aura =>
      Theme.of(this).extension<AuraPalette>() ??
      AuraTheme.paletteFor(
        AuraAtmosphere.classic,
        Theme.of(this).brightness,
      );
}
