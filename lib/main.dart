// Koshira (formerly AuraDay) — Copyright (C) 2026 Utsav Siwakoti
// Licensed under the GNU General Public License v3.0 (GPL-3.0). See LICENSE.

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'config/app_config.dart';
import 'screens/home_shell.dart';
import 'screens/product_tour_screen.dart';
import 'screens/welcome_sign_in_screen.dart';
import 'state/aura_provider.dart';
import 'theme/aura_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AuraDayApp());
}

class AuraDayApp extends StatefulWidget {
  final bool useGoogleFonts;
  final bool fetchLiveWeather;
  final bool skipWelcome;
  final bool skipTour;

  const AuraDayApp({
    super.key,
    this.useGoogleFonts = true,
    this.fetchLiveWeather = true,
    this.skipWelcome = false,
    this.skipTour = false,
  });

  @override
  State<AuraDayApp> createState() => _AuraDayAppState();
}

class _AuraDayAppState extends State<AuraDayApp> with WidgetsBindingObserver {
  late final AuraProvider _provider;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _provider = AuraProvider()
      ..initialize(
        fetchLiveWeather: widget.fetchLiveWeather,
        skipWelcome: widget.skipWelcome,
        skipTour: widget.skipTour,
      );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _provider.handleAppLifecycleState(state);
  }

  @override
  void didHaveMemoryPressure() {
    _provider.handleMemoryPressure();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Selector<
          AuraProvider,
          ({
            ThemeMode themeMode,
            AuraAtmosphere atmosphere,
            bool isLoaded,
            bool hasCompletedProductTour,
            bool hasCompletedWelcome,
          })>(
        selector: (_, p) => (
          themeMode: p.themeMode,
          atmosphere: p.activeAtmosphere,
          isLoaded: p.isLoaded,
          hasCompletedProductTour: p.hasCompletedProductTour,
          hasCompletedWelcome: p.hasCompletedWelcome,
        ),
        builder: (context, slice, _) {
          return MaterialApp(
            title: '${AppConfig.appName} — ${AppConfig.appTagline}',
            debugShowCheckedModeBanner: false,
            themeMode: slice.themeMode,
            theme: AuraTheme.build(
              brightness: Brightness.light,
              atmosphere: slice.atmosphere,
              useGoogleFonts: widget.useGoogleFonts,
            ),
            darkTheme: AuraTheme.build(
              brightness: Brightness.dark,
              atmosphere: slice.atmosphere,
              useGoogleFonts: widget.useGoogleFonts,
            ),
            home: !slice.isLoaded
                ? const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  )
                : !slice.hasCompletedProductTour
                    ? const ProductTourScreen()
                    : (!slice.hasCompletedWelcome
                        ? const WelcomeSignInScreen()
                        : const HomeShell()),
          );
        },
      ),
    );
  }
}
