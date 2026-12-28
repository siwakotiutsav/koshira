import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

/// Clean Appearance Studio inspired by siwakotiutsav.com.np.
/// Offers Classic (Light), Dark, and Follow System theme modes while retaining
/// the chosen color palette, plus live swatch preview cards showing primary,
/// accent, background, and text contrast before applying.
class AppearanceStudioCard extends StatefulWidget {
  const AppearanceStudioCard({super.key});

  @override
  State<AppearanceStudioCard> createState() => _AppearanceStudioCardState();
}

class _AppearanceStudioCardState extends State<AppearanceStudioCard> {
  AuraAtmosphere? _previewPalette;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final activeBrightness = switch (provider.themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    final selectedPalette = _previewPalette ?? provider.activeAtmosphere;
    final previewTokens = AuraTheme.paletteFor(selectedPalette, activeBrightness);
    final hasPendingChange = _previewPalette != null &&
        (_previewPalette != provider.activeAtmosphere ||
            provider.dynamicAtmosphere);

    return Card(
      key: const ValueKey('appearance_studio_card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.palette_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Theme Mode & Color Palettes',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        'Inspired by siwakotiutsav.com.np · Light, Dark & System follow',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Mode Selector: Classic (Light), Dark, Follow System
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ThemeMode>(
                key: const ValueKey('theme_mode_segmented'),
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_rounded, size: 17),
                    label: Text('Classic'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_rounded, size: 17),
                    label: Text('Dark'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto_rounded, size: 17),
                    label: Text('System'),
                  ),
                ],
                selected: {provider.themeMode},
                onSelectionChanged: (s) => provider.setThemeMode(s.first),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              provider.themeMode == ThemeMode.system
                  ? 'Following device light/dark mode while keeping your ${provider.activeAtmosphere.label} palette.'
                  : (provider.themeMode == ThemeMode.light
                      ? 'Classic light surface with ${provider.activeAtmosphere.label} accents.'
                      : 'High-contrast dark surface with ${provider.activeAtmosphere.label} accents.'),
              style: Theme.of(context).textTheme.bodySmall,
            ),

            const SizedBox(height: 16),

            // Live Contrast & Palette Preview Strip (shown before applying)
            Container(
              key: const ValueKey('appearance_live_preview'),
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: previewTokens.scaffoldBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: previewTokens.primaryAccent.withValues(alpha: 0.45),
                  width: 1.4,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: previewTokens.primaryAccent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          selectedPalette.label,
                          style: TextStyle(
                            color: previewTokens.onPrimaryAccent,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          selectedPalette.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: previewTokens.textMuted,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: previewTokens.cardBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: previewTokens.glassBorder),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Aa · Sample Heading Contrast',
                                style: TextStyle(
                                  color: previewTokens.textStrong,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Primary, accent, surface & body readability preview',
                                style: TextStyle(
                                  color: previewTokens.textMuted,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _SwatchDot(
                          color: previewTokens.primaryAccent,
                          label: 'Pri',
                        ),
                        const SizedBox(width: 6),
                        _SwatchDot(
                          color: previewTokens.secondaryAccent,
                          label: 'Acc',
                        ),
                        const SizedBox(width: 6),
                        _SwatchDot(
                          color: previewTokens.scaffoldBackground,
                          borderColor: previewTokens.glassBorder,
                          label: 'Bg',
                        ),
                      ],
                    ),
                  ),
                  if (hasPendingChange) ...[
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () =>
                              setState(() => _previewPalette = null),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          key: const ValueKey('apply_palette_btn'),
                          style: FilledButton.styleFrom(
                            backgroundColor: previewTokens.primaryAccent,
                            foregroundColor: previewTokens.onPrimaryAccent,
                          ),
                          onPressed: () async {
                            final chosen = _previewPalette!;
                            await provider.setManualAtmosphere(chosen);
                            if (mounted) {
                              setState(() => _previewPalette = null);
                            }
                          },
                          icon: const Icon(Icons.check_rounded, size: 17),
                          label: Text('Apply ${selectedPalette.label}'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Curated Swatch Preview Cards Grid
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 680
                    ? 5
                    : (constraints.maxWidth >= 420 ? 3 : 2);
                const spacing = 10.0;
                final cardWidth =
                    (constraints.maxWidth - spacing * (cols - 1)) / cols;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: AuraAtmosphereX.curatedPalettes.map((palette) {
                    final tokens = AuraTheme.paletteFor(
                      palette,
                      activeBrightness,
                    );
                    final isApplied = provider.activeAtmosphere == palette &&
                        !provider.dynamicAtmosphere;
                    final isPreviewing = _previewPalette == palette;
                    return SizedBox(
                      width: cardWidth,
                      child: _PaletteSwatchCard(
                        key: ValueKey('palette_card_${palette.name}'),
                        palette: palette,
                        tokens: tokens,
                        isApplied: isApplied,
                        isPreviewing: isPreviewing,
                        onTap: () => setState(() {
                          _previewPalette = palette;
                        }),
                      ),
                    );
                  }).toList(),
                );
              },
            ),

            const Divider(height: 24),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: provider.useFahrenheit,
              onChanged: provider.setUseFahrenheit,
              title: const Text('Use Fahrenheit (°F)'),
              subtitle: Text(
                provider.useFahrenheit
                    ? 'Showing weather & morning briefing in °F'
                    : 'Showing weather & morning briefing in °C',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaletteSwatchCard extends StatelessWidget {
  final AuraAtmosphere palette;
  final AuraPalette tokens;
  final bool isApplied;
  final bool isPreviewing;
  final VoidCallback onTap;

  const _PaletteSwatchCard({
    super.key,
    required this.palette,
    required this.tokens,
    required this.isApplied,
    required this.isPreviewing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final highlighted = isPreviewing || isApplied;
    return Material(
      color: tokens.scaffoldBackground,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: highlighted ? tokens.primaryAccent : tokens.glassBorder,
              width: highlighted ? 2.0 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Swatch strip: Primary + Accent + Surface
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Container(
                      height: 22,
                      decoration: BoxDecoration(
                        color: tokens.primaryAccent,
                        borderRadius: const BorderRadius.horizontal(
                          left: Radius.circular(7),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Container(
                      height: 22,
                      color: tokens.secondaryAccent,
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Container(
                      height: 22,
                      decoration: BoxDecoration(
                        color: tokens.cardBackground,
                        borderRadius: const BorderRadius.horizontal(
                          right: Radius.circular(7),
                        ),
                        border: Border.all(color: tokens.glassBorder),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        'Aa',
                        style: TextStyle(
                          color: tokens.textStrong,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      palette.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: tokens.textStrong,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                  if (isApplied)
                    Icon(
                      Icons.check_circle_rounded,
                      size: 15,
                      color: tokens.primaryAccent,
                    )
                  else if (isPreviewing)
                    Icon(
                      Icons.visibility_rounded,
                      size: 15,
                      color: tokens.primaryAccent,
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                palette.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tokens.textMuted,
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SwatchDot extends StatelessWidget {
  final Color color;
  final Color? borderColor;
  final String label;

  const _SwatchDot({
    required this.color,
    this.borderColor,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: borderColor ?? Colors.white.withValues(alpha: 0.35),
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
