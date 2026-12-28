import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../services/weather_service.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';

/// 8-Step Resumable First-Run Setup Wizard across Desktop & Mobile.
class WelcomeSignInScreen extends StatefulWidget {
  const WelcomeSignInScreen({super.key});

  @override
  State<WelcomeSignInScreen> createState() => _WelcomeSignInScreenState();
}

class _WelcomeSignInScreenState extends State<WelcomeSignInScreen> {
  final _cityCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  List<CitySearchResult> _cityResults = [];
  bool _searchingCity = false;
  bool _initialized = false;

  @override
  void dispose() {
    _cityCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  static const int _totalSteps = 9;

  Future<void> _goToStep(AuraProvider provider, int nextStep) async {
    final clamped = nextStep.clamp(0, _totalSteps - 1);
    await provider.updateOnboardingProgress(
      provider.onboardingProgress.copyWith(currentStep: clamped),
    );
  }

  Future<void> _finishSetup(AuraProvider provider) async {
    await provider.updateOnboardingProgress(
      provider.onboardingProgress
          .copyWith(currentStep: _totalSteps - 1, completed: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final progress = provider.onboardingProgress;
    final step = progress.currentStep.clamp(0, _totalSteps - 1);

    if (!_initialized) {
      _cityCtrl.text = provider.weather.city;
      _nameCtrl.text = provider.briefingConfig.greetingName == 'there'
          ? ''
          : provider.briefingConfig.greetingName;
      _initialized = true;
    }

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: aura.heroGradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Material(
                  color: Colors.black.withValues(alpha: 0.34),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(28),
                    side: BorderSide(
                      color: Colors.white.withValues(alpha: 0.24),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Progress Header
                      Row(
                        children: [
                          Text(
                            'Step ${step + 1} of $_totalSteps',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () => _finishSetup(provider),
                            child: const Text(
                              'Skip Setup',
                              style: TextStyle(color: Colors.white70),
                            ),
                          ),
                        ],
                      ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          value: (step + 1) / _totalSteps,
                          minHeight: 6,
                          backgroundColor: Colors.white.withValues(alpha: 0.18),
                          valueColor: const AlwaysStoppedAnimation(Colors.white),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Step Body
                      switch (step) {
                        0 => _buildStep1Welcome(context),
                        1 => _buildStep2Services(context, provider),
                        2 => _buildStep3ConnectAccounts(context, provider),
                        3 => _buildStep4Weather(context, provider),
                        4 => _buildStep5Briefing(context, provider),
                        5 => _buildStep6Voice(context, provider),
                        6 => _buildStep6Notifications(context, provider),
                        7 => _buildStep7Theme(context, provider),
                        _ => _buildStep8Finish(context, provider),
                      },

                      const SizedBox(height: 22),

                      // Navigation Footer
                      Row(
                        children: [
                          if (step > 0)
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: BorderSide(
                                  color: Colors.white.withValues(alpha: 0.4),
                                ),
                              ),
                              onPressed: () => _goToStep(provider, step - 1),
                              icon: const Icon(Icons.arrow_back_rounded, size: 18),
                              label: const Text('Back'),
                            ),
                          const Spacer(),
                          if (step < _totalSteps - 1) ...[
                            TextButton(
                              onPressed: () => _goToStep(provider, step + 1),
                              child: const Text(
                                'Skip',
                                style: TextStyle(color: Colors.white70),
                              ),
                            ),
                            const SizedBox(width: 6),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFF2E1065),
                              ),
                              onPressed: () => _goToStep(provider, step + 1),
                              icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                              label: const Text('Next'),
                            ),
                          ] else
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFF2E1065),
                              ),
                              onPressed: () => _finishSetup(provider),
                              icon: const Icon(Icons.rocket_launch_rounded, size: 18),
                              label: const Text('Finish Setup'),
                            ),
                        ],
                      ),
                    ],
                  ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStep1Welcome(BuildContext context) {
    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Image.asset(
            'assets/icon/koshira_icon.png',
            width: 84,
            height: 84,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Welcome to Koshira',
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .headlineMedium
              ?.copyWith(color: Colors.white),
        ),
        const SizedBox(height: 8),
        Text(
          'Your privacy-first local workspace for unified calendars, Nepali Bikram Sambat dates, smart To-Do Wizards, Morning Briefing notifications, AMOLED Research Mode, and encrypted device sync.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.88),
            height: 1.45,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'You can skip any step or pause and resume later.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.72),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildStep2Services(BuildContext context, AuraProvider provider) {
    final selected = Set<String>.from(provider.onboardingProgress.selectedServices);
    const items = [
      ('google_calendar', 'Google Calendar', Icons.event_available_rounded),
      ('outlook_calendar', 'Outlook Calendar', Icons.mail_outline_rounded),
      ('google_tasks', 'Google Tasks', Icons.task_alt_rounded),
      ('ms_todo', 'Microsoft To Do', Icons.checklist_rounded),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Select Preferred Services',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(color: Colors.white),
        ),
        const SizedBox(height: 6),
        Text(
          'Choose which calendars and task lists you want Koshira to unify.',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.82)),
        ),
        const SizedBox(height: 14),
        ...items.map((item) {
          final isOn = selected.contains(item.$1);
          return CheckboxListTile(
            value: isOn,
            activeColor: Colors.white,
            checkColor: const Color(0xFF2E1065),
            side: const BorderSide(color: Colors.white70),
            secondary: Icon(item.$3, color: Colors.white),
            title: Text(item.$2, style: const TextStyle(color: Colors.white)),
            onChanged: (v) {
              if (v == true) {
                selected.add(item.$1);
              } else {
                selected.remove(item.$1);
              }
              provider.updateOnboardingProgress(
                provider.onboardingProgress.copyWith(
                  selectedServices: selected.toList(),
                ),
              );
            },
          );
        }),
      ],
    );
  }

  Widget _buildStep3ConnectAccounts(
    BuildContext context,
    AuraProvider provider,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Privacy-First Sync (No Login Needed)',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(color: Colors.white),
        ),
        const SizedBox(height: 8),
        Text(
          'Koshira never requires a Google or cloud account. Keep your data 100% local and sync privately across devices anytime in Settings → Sync:',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.88)),
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.wifi_tethering_rounded, color: Colors.white, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '1. Same-Wi-Fi Auto-Sync (Encrypted LAN)',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 4),
              Text(
                'Pair two devices once via QR code or 6-digit PIN. Koshira discovers peers via mDNS and syncs encrypted updates automatically.',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.folder_copy_outlined, color: Colors.white, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '2. OneDrive / Shared Folder Sync File',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 4),
              Text(
                'Point Koshira at a single koshira-sync.json file inside OneDrive or any synced folder for continuous cross-network syncing.',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Calendars sync zero-login via your phone calendar or private Google/Outlook .ics URLs.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildStep4Weather(BuildContext context, AuraProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Configure Weather Location',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(color: Colors.white),
        ),
        const SizedBox(height: 6),
        Text(
          'Current location: ${provider.weather.city}',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.85)),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _cityCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Search city (e.g., Austin, London, Tokyo)',
                  hintStyle: const TextStyle(color: Colors.white60),
                  fillColor: Colors.white.withValues(alpha: 0.14),
                ),
                onSubmitted: (v) => _searchCity(v),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFF2E1065),
              ),
              onPressed: _searchingCity ? null : () => _searchCity(_cityCtrl.text),
              child: const Text('Find'),
            ),
          ],
        ),
        if (_cityResults.isNotEmpty) ...[
          const SizedBox(height: 8),
          ..._cityResults.take(3).map(
                (r) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.location_on_rounded, color: Colors.white),
                  title: Text(
                    r.displayLabel,
                    style: const TextStyle(color: Colors.white),
                  ),
                  onTap: () {
                    provider.refreshWeather(
                      city: r.displayLabel,
                      latitude: r.latitude,
                      longitude: r.longitude,
                    );
                    setState(() {
                      _cityCtrl.text = r.displayLabel;
                      _cityResults = [];
                    });
                  },
                ),
              ),
        ],
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: provider.useFahrenheit,
          activeThumbColor: Colors.white,
          title: const Text('Use Fahrenheit (°F)',
              style: TextStyle(color: Colors.white)),
          onChanged: provider.setUseFahrenheit,
        ),
      ],
    );
  }

  Future<void> _searchCity(String query) async {
    setState(() => _searchingCity = true);
    final found = await WeatherService.searchCities(query);
    if (mounted) {
      setState(() {
        _cityResults = found;
        _searchingCity = false;
      });
    }
  }

  Widget _buildStep5Briefing(BuildContext context, AuraProvider provider) {
    final cfg = provider.briefingConfig;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Configure Morning Briefing',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(color: Colors.white),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _nameCtrl,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            labelText: 'What should Koshira call you?',
            labelStyle: const TextStyle(color: Colors.white70),
            fillColor: Colors.white.withValues(alpha: 0.14),
          ),
          onChanged: (v) => provider.updateBriefingConfig(
            cfg.copyWith(greetingName: v.trim().isEmpty ? 'there' : v.trim()),
          ),
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: cfg.includeWeather,
          activeThumbColor: Colors.white,
          title: const Text('Include today\'s live weather',
              style: TextStyle(color: Colors.white)),
          onChanged: (v) =>
              provider.updateBriefingConfig(cfg.copyWith(includeWeather: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: cfg.includeTodos,
          activeThumbColor: Colors.white,
          title: const Text('Include today\'s to-do list & tasks',
              style: TextStyle(color: Colors.white)),
          onChanged: (v) =>
              provider.updateBriefingConfig(cfg.copyWith(includeTodos: v)),
        ),
        const SizedBox(height: 6),
        Text(
          'Morning Briefing covers only live weather and today\'s tasks (Quiet-Hour & Silent/DND aware).',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.78),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildStep6Notifications(BuildContext context, AuraProvider provider) {
    final quiet = provider.quietHours;
    final perms = provider.permissions;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Productivity Notification Permissions',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(color: Colors.white),
        ),
        const SizedBox(height: 6),
        Text(
          'On first run, Koshira requests only the permissions genuinely needed for productivity alerts — never microphone, full file access, or broad storage.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.84),
            fontSize: 12,
            height: 1.35,
          ),
        ),
        const SizedBox(height: 10),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: perms.notificationsEnabled,
          activeThumbColor: Colors.white,
          title: const Text('Notifications',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          subtitle: Text(
            'Delivers Task reminders, Meeting alerts & Morning briefings',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.76),
              fontSize: 12,
            ),
          ),
          onChanged: (v) => provider.updatePermissions(
            perms.copyWith(notificationsEnabled: v),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: perms.remindersEnabled,
          activeThumbColor: Colors.white,
          title: const Text('Reminder Scheduling',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          subtitle: Text(
            'Schedules Research Mode reminders, habit nudges & due-date alerts',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.76),
              fontSize: 12,
            ),
          ),
          onChanged: (v) => provider.updatePermissions(
            perms.copyWith(remindersEnabled: v),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: perms.alarmsEnabled,
          activeThumbColor: Colors.white,
          title: const Text('Alarm Scheduling',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          subtitle: Text(
            'Powers reliable wake-up & Morning Briefing schedule triggers',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.76),
              fontSize: 12,
            ),
          ),
          onChanged: (v) => provider.updatePermissions(
            perms.copyWith(alarmsEnabled: v),
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: quiet.enabled,
          activeThumbColor: Colors.white,
          title: const Text('Respect Quiet Hours (10 PM – 7 AM)',
              style: TextStyle(color: Colors.white)),
          subtitle: Text(
            'Automatically defers non-urgent reminders until morning.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 12,
            ),
          ),
          onChanged: (v) => provider.updateQuietHours(quiet.copyWith(enabled: v)),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              const Icon(Icons.mic_off_rounded, size: 16, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Microphone is NOT requested now — only if you later enable Voice Activation in Settings.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.88),
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStep6Voice(BuildContext context, AuraProvider provider) {
    final vp = provider.voicePrefs;
    const options = [
      (
        KoshiraVoiceType.deviceVoice,
        'Device Voice (Default)',
        'Uses your device\'s best installed OS/NPU natural voice — lightweight, instant, zero extra download.',
      ),
      (
        KoshiraVoiceType.kokoroFemale,
        'Koshira Studio Female — af_heart',
        'On-demand offline Kokoro AI voice (download ~110 MB in Settings). Instant preloaded playback with zero fallback.',
      ),
      (
        KoshiraVoiceType.kokoroMale,
        'Koshira Studio Male — am_michael',
        'On-demand offline Kokoro AI voice (download ~110 MB in Settings). Instant preloaded playback with zero fallback.',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Choose Assistant Voice',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(color: Colors.white),
        ),
        const SizedBox(height: 8),
        Text(
          'Koshira uses your device\'s natural OS voice by default to keep installers tiny. You can download the 2-voice Kokoro Studio pack on demand anytime in Settings → Voice.',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.86),
            fontSize: 12.5,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        ...options.map((opt) {
          final selected = vp.voiceType == opt.$1;
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: selected
                  ? Colors.white.withValues(alpha: 0.22)
                  : Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? Colors.white
                    : Colors.white.withValues(alpha: 0.24),
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => provider.setVoiceType(opt.$1),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Icon(
                      selected
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            opt.$2,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            opt.$3,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.78),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildStep7Theme(BuildContext context, AuraProvider provider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Choose Your Theme',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(color: Colors.white),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            ChoiceChip(
              label: const Text('Follow System · Classic'),
              selected: provider.themeMode == ThemeMode.system &&
                  provider.activeAtmosphere == AuraAtmosphere.classic,
              onSelected: (_) {
                provider.setThemeMode(ThemeMode.system);
                provider.setManualAtmosphere(AuraAtmosphere.classic);
              },
            ),
            ChoiceChip(
              label: const Text('Classic Light'),
              selected: provider.themeMode == ThemeMode.light &&
                  provider.activeAtmosphere == AuraAtmosphere.classic,
              onSelected: (_) {
                provider.setThemeMode(ThemeMode.light);
                provider.setManualAtmosphere(AuraAtmosphere.classic);
              },
            ),
            ChoiceChip(
              label: const Text('Dark Mode'),
              selected: provider.themeMode == ThemeMode.dark &&
                  provider.activeAtmosphere == AuraAtmosphere.classic,
              onSelected: (_) {
                provider.setThemeMode(ThemeMode.dark);
                provider.setManualAtmosphere(AuraAtmosphere.classic);
              },
            ),
            ChoiceChip(
              label: const Text('Imperial Purple & Gold'),
              selected: provider.activeAtmosphere == AuraAtmosphere.imperial,
              onSelected: (_) {
                provider.setManualAtmosphere(AuraAtmosphere.imperial);
              },
            ),
            ChoiceChip(
              label: const Text('Forest Emerald'),
              selected: provider.activeAtmosphere == AuraAtmosphere.forest,
              onSelected: (_) {
                provider.setManualAtmosphere(AuraAtmosphere.forest);
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStep8Finish(BuildContext context, AuraProvider provider) {
    return Column(
      children: [
        const Icon(Icons.verified_rounded, size: 64, color: Colors.white),
        const SizedBox(height: 14),
        Text(
          'You\'re All Set!',
          style: Theme.of(context)
              .textTheme
              .headlineMedium
              ?.copyWith(color: Colors.white),
        ),
        const SizedBox(height: 8),
        Text(
          'Weather: ${provider.weather.city} · '
          'Voice: ${provider.voicePrefs.activeVoiceSummary} · '
          'Services: ${provider.onboardingProgress.selectedServices.length} selected · '
          'Theme: ${provider.activeAtmosphere.label}',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white.withValues(alpha: 0.88)),
        ),
      ],
    );
  }
}
