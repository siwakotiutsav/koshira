import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../services/device_calendar_service.dart';
import '../services/nepali_calendar_service.dart';
import '../services/nepali_festivals_data.dart';
import '../services/os_overlay_bridge.dart';
import '../services/update_service.dart';
import '../state/aura_provider.dart';
import '../theme/aura_theme.dart';
import '../widgets/account_profile_sheet.dart';
import '../widgets/google_setup_dialog.dart';
import 'ai_voice_preferences_screen.dart';
import 'alarm_briefing_screen.dart';
import 'battery_guard_screen.dart';
import 'product_tour_screen.dart';
import 'reminders_screen.dart';
import 'research_detox_screens.dart';
import 'updates_screen.dart';

class SettingsSyncScreen extends StatefulWidget {
  const SettingsSyncScreen({super.key});

  @override
  State<SettingsSyncScreen> createState() => _SettingsSyncScreenState();
}

class _SettingsSyncScreenState extends State<SettingsSyncScreen> {
  late TextEditingController _outlookCtrl;
  late TextEditingController _googleIcsCtrl;
  late TextEditingController _outlookIcsCtrl;
  bool _controllersInit = false;

  @override
  void dispose() {
    if (_controllersInit) {
      _outlookCtrl.dispose();
      _googleIcsCtrl.dispose();
      _outlookIcsCtrl.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AuraProvider>();
    final aura = context.aura;
    final oauth = provider.oauth;

    if (!_controllersInit) {
      _outlookCtrl = TextEditingController(text: oauth.outlookClientId);
      _googleIcsCtrl =
          TextEditingController(text: provider.icsFeedConfig.googleIcsUrl);
      _outlookIcsCtrl =
          TextEditingController(text: provider.icsFeedConfig.outlookIcsUrl);
      _controllersInit = true;
    }

    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 100),
        children: [
          Text(
            'Settings & Preferences',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),

          // Core Feature Preferences (Moved out of Main Navigation to reduce clutter)
          Text(
            'Briefing, Alarms, AI & Notifications',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.wb_sunny_outlined),
                  title: const Text('Morning Briefing & Alarm Settings'),
                  subtitle: Text(
                    'Wake-up ${provider.briefingConfig.formattedWakeUpTime} · '
                    'Briefing ${provider.briefingConfig.formattedBriefingTime} · '
                    '${provider.briefingConfig.daysSummary}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AlarmBriefingScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.auto_awesome_outlined),
                  title: const Text('AI Preferences'),
                  subtitle: Text(
                    '${provider.aiSettings.provider.label} · ${provider.aiSettings.model}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AiPreferencesScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.record_voice_over_outlined),
                  title: const Text('Voice & Speech Settings'),
                  subtitle: Text(
                    '${provider.voicePrefs.activeVoiceSummary} · Auto-stop on minimize',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const VoicePreferencesScreen(),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.shield_outlined),
                  title: const Text('Detox Hard Lock Rules'),
                  subtitle: Text(
                    provider.isDetoxHardLocked
                        ? 'Hard Locked (${provider.detoxHardLockRemainingLabel})'
                        : (provider.detoxMode.allowlistMode
                            ? 'Allowlist Hard Lock · ${provider.detoxMode.allowedApps.length} allowed apps'
                            : 'Blocklist · ${provider.detoxMode.blockedApps.length} apps, ${provider.detoxMode.blockedWebsites.length} sites'),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showConfigureDetoxBlockListDialog(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.battery_saver_outlined),
                  title: const Text('Battery & Background Reliability'),
                  subtitle: const Text(
                    'OEM Battery-Kill Guard (Pixel, Samsung, Xiaomi, OnePlus) for Hard Lock & Wake Word',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const BatteryGuardScreen(),
                    ),
                  ),
                ),
                if (!kIsWeb &&
                    defaultTargetPlatform == TargetPlatform.windows) ...[
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.keyboard_command_key_rounded),
                    title: const Text('Global Quick-Add Hotkey (Ctrl+Shift+K)'),
                    subtitle: const Text(
                      'Opens a floating task capture popup from anywhere without raising the main window',
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: OsOverlayBridge.showWindowsQuickAddPopup,
                      child: const Text('Test'),
                    ),
                  ),
                ],
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.notifications_outlined),
                  title: const Text('Notification & Reminder Preferences'),
                  subtitle: Text(
                    '${provider.activeReminders.length} active reminders · '
                    'Quiet Hours ${provider.quietHours.enabled ? 'On' : 'Off'}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const RemindersScreen(),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Gmail Account & Multi-Device Cloud Sync Card
          Text(
            'Gmail Profile & Multi-Device Cloud Sync',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor:
                            aura.primaryAccent.withValues(alpha: 0.2),
                        backgroundImage:
                            provider.userProfile.photoUrl.isNotEmpty
                                ? NetworkImage(provider.userProfile.photoUrl)
                                : null,
                        child: provider.userProfile.photoUrl.isEmpty
                            ? Text(
                                provider.userProfile.isSignedIn
                                    ? provider.userProfile.initials
                                    : 'G',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: aura.primaryAccent,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              provider.userProfile.isSignedIn
                                  ? provider.userProfile.displayName
                                  : 'Not signed in with Gmail',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              provider.userProfile.isSignedIn
                                  ? provider.userProfile.email
                                  : provider.cloudSyncStatus,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () => showAccountProfileSheet(context),
                        child: Text(
                          provider.userProfile.isSignedIn
                              ? 'Manage'
                              : 'Sign in',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Signs into your Gmail profile, backs up & syncs your tasks, subtasks, lists, alarms, habits, and theme privately in your own Google Drive across Android, iOS, Windows, macOS & Ubuntu.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Purple Theme Studio
          Text(
            'Purple Atmosphere & Appearance',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_rounded),
                        label: Text('Light'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_rounded),
                        label: Text('Dark'),
                      ),
                      ButtonSegment(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_rounded),
                        label: Text('System'),
                      ),
                    ],
                    selected: {provider.themeMode},
                    onSelectionChanged: (s) => provider.setThemeMode(s.first),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: provider.dynamicAtmosphere,
                    onChanged: provider.setDynamicAtmosphere,
                    title: const Text('Dynamic Time-of-Day Purple Theme'),
                    subtitle: Text(
                      'Active now: ${provider.activeAtmosphere.label} (${provider.activeAtmosphere.subtitle})',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: AuraAtmosphere.values.map((atmo) {
                      final isSelected = provider.activeAtmosphere == atmo;
                      final sample = AuraTheme.paletteFor(
                        atmo,
                        Theme.of(context).brightness,
                      );
                      return ChoiceChip(
                        selected: isSelected,
                        avatar: CircleAvatar(
                          backgroundColor: sample.primaryAccent,
                          radius: 8,
                        ),
                        label: Text(atmo.label),
                        onSelected: (_) => provider.setManualAtmosphere(atmo),
                      );
                    }).toList(),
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
          ),

          const SizedBox(height: 20),

          // Zero-Login Native Device Calendar Sync (Android CalendarContract)
          Text(
            'Calendar Sync, Task Integration & Nepali Calendar',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SwitchListTile(
                    key: const ValueKey('show_calendar_events_in_tasks_switch'),
                    contentPadding: EdgeInsets.zero,
                    value: provider.showCalendarEventsInTasks,
                    onChanged: provider.setShowCalendarEventsInTasks,
                    title: const Text('Show calendar events in task list'),
                    subtitle: const Text(
                      'Automatically display Google, Outlook & Phone Calendar events as linked tasks in Koshira Tasks. Disabling keeps all events in Schedule.',
                    ),
                  ),
                  const Divider(height: 20),
                  Row(
                    children: [
                      Icon(Icons.translate_rounded, color: aura.primaryAccent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Nepali Bikram Sambat Calendar (AD / BS)',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: CalendarDisplayMode.values.map((mode) {
                      return ChoiceChip(
                        label: Text(mode.label),
                        selected:
                            provider.nepaliCalendarPrefs.displayMode == mode,
                        onSelected: (_) => provider.updateNepaliCalendarPrefs(
                          provider.nepaliCalendarPrefs
                              .copyWith(displayMode: mode),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: provider.nepaliCalendarPrefs.useNepaliNumerals,
                    onChanged: (v) => provider.updateNepaliCalendarPrefs(
                      provider.nepaliCalendarPrefs
                          .copyWith(useNepaliNumerals: v),
                    ),
                    title: const Text('Use Nepali Numerals (०–९)'),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: provider.nepaliCalendarPrefs.showFestivals,
                    onChanged: (v) => provider.updateNepaliCalendarPrefs(
                      provider.nepaliCalendarPrefs.copyWith(showFestivals: v),
                    ),
                    title: const Text('Show Nepali Festivals & Holidays'),
                    subtitle: Text(
                      '2083 BS dates verified from Nepal Rajpatra · Offline BS ${NepaliCalendarService.minSupportedBsYear}–${NepaliCalendarService.maxSupportedBsYear}',
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      key: const ValueKey('manage_nepali_festival_reminders_btn'),
                      onPressed: () =>
                          _showFestivalRemindersDialog(context, provider),
                      icon: const Icon(Icons.celebration_outlined, size: 18),
                      label: Text(
                        'Optional Festival Reminders (${provider.nepaliCalendarPrefs.enabledFestivalReminderIds.length} active)',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.phone_android_rounded,
                          color: aura.googleBadge),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Device Calendar Sync · Zero Login',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Chip(
                        label: Text(
                          DeviceCalendarService.isSupportedPlatform
                              ? '${provider.deviceCalendarConfig.cachedEventCount} synced'
                              : 'Android Native',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    DeviceCalendarService.isSupportedPlatform
                        ? 'Grant calendar permission once to display Google, Outlook, Exchange, and local calendars already synced on your phone — zero fragile OAuth required.'
                        : 'Native phone calendar sync runs automatically on Android (Google, Outlook, Exchange, local). On desktop, paste your private .ics URLs right below.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (DeviceCalendarService.isSupportedPlatform) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          key: const ValueKey('connect_device_calendars_btn'),
                          onPressed: provider.isSyncingCalendar
                              ? null
                              : () async {
                                  await provider
                                      .requestAndDiscoverDeviceCalendars();
                                },
                          icon: const Icon(Icons.event_available_rounded,
                              size: 18),
                          label: Text(
                            provider.deviceCalendarConfig.discoveredCalendars
                                    .isEmpty
                                ? 'Connect Phone Calendars'
                                : 'Refresh Calendar List',
                          ),
                        ),
                        if (provider.deviceCalendarConfig.enabled)
                          OutlinedButton.icon(
                            onPressed: provider.isSyncingCalendar
                                ? null
                                : () => provider.syncDeviceCalendarsNow(),
                            icon: const Icon(Icons.sync_rounded, size: 18),
                            label: const Text('Sync Now'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      provider.deviceCalendarConfig.lastStatus,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (provider.deviceCalendarConfig.discoveredCalendars
                        .isNotEmpty) ...[
                      const Divider(height: 18),
                      Text(
                        'Select Phone Calendars to Display',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      ...provider.deviceCalendarConfig.discoveredCalendars.map(
                        (cal) {
                          final checked = provider
                              .deviceCalendarConfig.selectedCalendarIds
                              .contains(cal.id);
                          return CheckboxListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            value: checked,
                            secondary: CircleAvatar(
                              radius: 7,
                              backgroundColor: Color(cal.color | 0xFF000000),
                            ),
                            title: Text(cal.name),
                            subtitle: Text(
                              '${cal.providerLabel}${cal.accountName.isNotEmpty ? ' · ${cal.accountName}' : ''}',
                            ),
                            onChanged: (v) =>
                                provider.toggleDeviceCalendarSelection(
                              cal.id,
                              v == true,
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Zero-Login Private .ics Calendar Sync (Desktop & Read-Only Feeds)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.link_rounded, color: aura.primaryAccent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Private .ics Feed URLs · No Login Required',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Chip(
                        label: Text(
                          '${provider.icsFeedConfig.cachedEventCount} cached',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Paste your private .ics (iCal) URL from Google Calendar or Outlook. Imported events are cached locally as Read-Only items; tasks and events you create in Koshira stay 100% Koshira-owned.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey('google_ics_url_field'),
                    controller: _googleIcsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Google Calendar Private .ics URL',
                      hintText:
                          'https://calendar.google.com/calendar/ical/.../basic.ics',
                      helperText:
                          'Google Calendar → Settings → Secret address in iCal format',
                      isDense: true,
                    ),
                    onChanged: (v) =>
                        provider.updateIcsFeeds(googleIcsUrl: v),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const ValueKey('outlook_ics_url_field'),
                    controller: _outlookIcsCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Outlook Calendar Published .ics URL',
                      hintText:
                          'https://outlook.live.com/owa/calendar/.../calendar.ics',
                      helperText:
                          'Outlook → Settings → Shared calendars → Publish a calendar → ICS',
                      isDense: true,
                    ),
                    onChanged: (v) =>
                        provider.updateIcsFeeds(outlookIcsUrl: v),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton.icon(
                        key: const ValueKey('sync_ics_feeds_btn'),
                        onPressed: provider.isSyncingCalendar
                            ? null
                            : () async {
                                final count = await provider.syncIcsFeedsNow();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Synced $count read-only .ics events locally.',
                                      ),
                                    ),
                                  );
                                }
                              },
                        icon: const Icon(Icons.sync_rounded, size: 18),
                        label: Text(
                          provider.isSyncingCalendar
                              ? 'Syncing .ics...'
                              : 'Sync .ics Feeds Now',
                        ),
                      ),
                      Text(
                        provider.icsFeedConfig.lastStatus,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Optional Direct OAuth Integrations
          Text(
            'Optional Direct OAuth Sync',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Google Calendar, Tasks & Drive Sync (One-Click Sign-In)
                  Row(
                    children: [
                      Icon(Icons.event_available_rounded,
                          color: aura.googleBadge),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Google Calendar, Tasks & Drive Sync',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Chip(
                        label: Text(
                          oauth.googleConnected ? 'Connected' : 'Ready',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    oauth.googleConnected
                        ? 'Signed in as ${oauth.googleEmail} · Google Calendar, Tasks & Drive backups stay privately in your Google account.'
                        : 'Sign in with one click to sync your Google Calendar, Google Tasks, and private Google Drive backups. Your data remains strictly in your own Google account.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () =>
                            handleGoogleSignInWithFriendlyPrompt(context),
                        icon: const Icon(Icons.login_rounded, size: 18),
                        label: Text(
                          oauth.googleConnected
                              ? 'Reconnect Google'
                              : 'Sign In with Google',
                        ),
                      ),
                      if (oauth.googleConnected)
                        TextButton(
                          onPressed: () =>
                              provider.disconnectAccount(TaskSource.google),
                          child: const Text('Disconnect'),
                        ),
                    ],
                  ),

                  const Divider(height: 28),

                  // Microsoft Outlook & MS To Do
                  Row(
                    children: [
                      Icon(Icons.mail_outline_rounded,
                          color: aura.outlookBadge),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Microsoft Outlook Calendar & To Do',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Chip(
                        label: Text(
                          oauth.outlookConnected ? 'Connected' : 'Not linked',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _outlookCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Microsoft Entra (Azure) Application Client ID',
                      hintText: '00000000-0000-0000-0000-000000000000',
                      isDense: true,
                    ),
                    onChanged: (v) =>
                        provider.updateOAuthConfig(outlookClientId: v),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      FilledButton.icon(
                        onPressed: oauth.outlookClientId.trim().isEmpty
                            ? null
                            : () async {
                                final ok =
                                    await provider.connectOutlookAccount();
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        ok
                                            ? 'Outlook Calendar & To Do connected!'
                                            : 'Opened Microsoft OAuth flow (check browser)',
                                      ),
                                    ),
                                  );
                                }
                              },
                        icon: const Icon(Icons.login_rounded, size: 18),
                        label: const Text('Sign in with Microsoft'),
                      ),
                      if (oauth.outlookConnected) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () =>
                              provider.disconnectAccount(TaskSource.outlook),
                          child: const Text('Disconnect'),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Privacy guarantee: Koshira connects directly from your device to Google and Microsoft APIs with no intermediary Koshira server.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          // Privacy-First Local-First Architecture & User-Owned Backups
          Text(
            'Privacy-First Local Architecture',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.verified_user_rounded,
                          color: aura.googleBadge),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '100% Local-First · Zero Developer Servers',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'One-Tap Local Snapshot: export or import tasks, Focus/Research reflections, Detox Hard Lock rules & schedules, and voice/wake-word preferences as JSON — zero developer-controlled servers or telemetry.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () {
                          final jsonStr = provider.exportLocalBackupJson();
                          Clipboard.setData(ClipboardData(text: jsonStr));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Local backup JSON copied to clipboard — save it in your preferred storage provider.',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: const Text('Export Local Backup'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () =>
                            _showImportBackupDialog(context, provider),
                        icon: const Icon(Icons.upload_rounded, size: 18),
                        label: const Text('Import Backup'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 20),

          Card(
            child: Column(
              children: [
                ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.asset(
                      Theme.of(context).brightness == Brightness.light
                          ? 'assets/icon/koshira_icon_light.png'
                          : 'assets/icon/koshira_icon.png',
                      width: 44,
                      height: 44,
                    ),
                  ),
                  title: const Text('${AppConfig.appName} v${AppConfig.appVersion}'),
                  subtitle: Text(
                    provider.availableUpdate?.hasUpdate == true
                        ? 'Update available: v${provider.availableUpdate!.latestVersion}'
                        : '${AppConfig.appTagline} · ${provider.updatePrefs.frequency.label}',
                  ),
                  trailing: FilledButton.tonal(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const UpdatesScreen()),
                    ),
                    child: const Text('Updates'),
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const UpdatesScreen()),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: const Text('About Koshira'),
                  subtitle: const Text(
                    '${AppConfig.appTagline} · ${AppConfig.appMotto}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showAboutKoshiraDialog(context),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.verified_user_outlined),
                  title: const Text('Minimal Permissions Policy'),
                  subtitle: const Text(
                    'Only Notifications, Alarms & Calendar (when enabled) — zero full file or broad storage permissions.',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _showMinimalPermissionsDialog(context, provider),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.explore_rounded),
                  title: const Text('Restart Interactive Product Tour'),
                  subtitle: const Text(
                    'Replay the 7-slide guided walkthrough of Koshira features',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ProductTourScreen(isModal: true),
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.auto_fix_high_rounded),
                  title: const Text('Re-run 8-Step Setup Wizard'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: provider.reopenOnboardingWizard,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showFestivalRemindersDialog(
    BuildContext context,
    AuraProvider provider,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Consumer<AuraProvider>(
        builder: (ctx, p, _) {
          final np = p.nepaliCalendarPrefs;
          return AlertDialog(
            title: const Text('Nepali Festival Reminders (Opt-In)'),
            content: SizedBox(
              width: 420,
              height: 420,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Choose specific verified 2083 BS festivals you want Koshira to remind you about (${np.festivalReminderDaysBefore} day(s) before). None are enabled automatically.',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount:
                          NepaliFestivalsDatabase.verified2083Festivals.length,
                      itemBuilder: (_, idx) {
                        final f =
                            NepaliFestivalsDatabase.verified2083Festivals[idx];
                        final on = np.enabledFestivalReminderIds.contains(f.id);
                        return CheckboxListTile(
                          dense: true,
                          value: on,
                          title: Text('${f.name} (${f.nepaliName})'),
                          subtitle: Text(
                            '${f.formattedBsDate(useNepaliNumerals: np.useNepaliNumerals)} · ${f.category.label}',
                          ),
                          onChanged: (_) =>
                              p.toggleNepaliFestivalReminder(f.id),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Done'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showMinimalPermissionsDialog(
    BuildContext context,
    AuraProvider provider,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final perms = provider.permissions;
          return AlertDialog(
            title: const Text('Minimal Permissions Philosophy'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'On first run, Koshira requests only permissions required for productivity features:',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: perms.notificationsEnabled,
                    onChanged: (v) async {
                      await provider.updatePermissions(
                        perms.copyWith(notificationsEnabled: v),
                      );
                      setModalState(() {});
                    },
                    title: const Text('Notifications'),
                    subtitle: const Text(
                      'Task reminders, Meeting alerts & Morning briefings',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: perms.remindersEnabled,
                    onChanged: (v) async {
                      await provider.updatePermissions(
                        perms.copyWith(remindersEnabled: v),
                      );
                      setModalState(() {});
                    },
                    title: const Text('Reminder Scheduling'),
                    subtitle: const Text(
                      'Focus session reminders, habit nudges & due dates',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: perms.alarmsEnabled,
                    onChanged: (v) async {
                      await provider.updatePermissions(
                        perms.copyWith(alarmsEnabled: v),
                      );
                      setModalState(() {});
                    },
                    title: const Text('Alarm Scheduling'),
                    subtitle: const Text(
                      'Wake-up alarm & scheduled Morning Briefing triggers',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: perms.optionalLocationForWeather,
                    onChanged: (v) async {
                      await provider.updatePermissions(
                        perms.copyWith(optionalLocationForWeather: v),
                      );
                      setModalState(() {});
                    },
                    title: const Text('Location for Weather (Optional)'),
                    subtitle: const Text('You can also choose any city manually'),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: perms.microphoneEnabled,
                    onChanged: (v) async {
                      await provider.updatePermissions(
                        perms.copyWith(microphoneEnabled: v),
                      );
                      setModalState(() {});
                    },
                    title: const Text('Microphone (Push-to-Talk Only)'),
                    subtitle: Text(
                      perms.microphoneEnabled
                          ? 'Enabled for on-demand push-to-talk voice commands'
                          : 'Off — never requested automatically; no background wake-word listening',
                    ),
                  ),
                  const Divider(),
                  const Text(
                    'Never requested: Full file system access, broad storage permissions, or background telemetry.',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showAboutKoshiraDialog(BuildContext context) {
    final isLight = Theme.of(context).brightness == Brightness.light;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset(
                isLight
                    ? 'assets/icon/koshira_icon_light.png'
                    : 'assets/icon/koshira_icon.png',
                width: 44,
                height: 44,
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Koshira'),
                  Text(
                    AppConfig.appTagline,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${AppConfig.appMotto} — ${AppConfig.appAltTagline}',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 10),
            Text('Version: v${AppConfig.appVersion}'),
            SizedBox(height: 4),
            Text('License: GNU General Public License v3.0 (GPL-3.0)'),
            SizedBox(height: 4),
            Text('Copyright © 2026 Utsav Siwakoti'),
            SizedBox(height: 8),
            Text(
              'Privacy-first local productivity suite for Windows, Android, iOS, Linux, and macOS.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => launchUrl(
              Uri.parse('https://github.com/${AppConfig.githubRepo}'),
              mode: LaunchMode.externalApplication,
            ),
            child: const Text('GitHub'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _showImportBackupDialog(
    BuildContext context,
    AuraProvider provider,
  ) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Import Local Backup (JSON)'),
        content: TextField(
          controller: ctrl,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: 'Paste exported Koshira backup JSON...',
            alignLabelWithHint: true,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Import & Merge'),
          ),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty && context.mounted) {
      final merged = await provider.importLocalBackupJson(ctrl.text.trim());
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              merged
                  ? 'Local backup imported and merged cleanly!'
                  : 'Invalid backup JSON — please paste an exported Koshira backup.',
            ),
          ),
        );
      }
    }
    ctrl.dispose();
  }
}
