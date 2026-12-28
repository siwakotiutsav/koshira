import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:auraday/main.dart';
import 'package:auraday/models/models.dart';
import 'package:auraday/screens/ai_assistant_screen.dart';
import 'package:auraday/screens/battery_guard_screen.dart';
import 'package:auraday/screens/calendar_screen.dart';
import 'package:auraday/screens/focus_fullscreen_screen.dart';
import 'package:auraday/screens/focus_habits_screen.dart';
import 'package:auraday/screens/settings_sync_screen.dart';
import 'package:auraday/screens/todo_wizard_screen.dart';
import 'package:auraday/screens/wake_word_calibration_screen.dart';
import 'package:auraday/screens/welcome_sign_in_screen.dart';
import 'package:auraday/services/calendar_task_sync_engine.dart';
import 'package:auraday/services/device_bridge.dart';
import 'package:auraday/services/device_calendar_service.dart';
import 'package:auraday/services/file_sync_service.dart';
import 'package:auraday/services/gemini_chat_service.dart';
import 'package:auraday/services/google_cloud_sync_service.dart';
import 'package:auraday/services/ics_import_service.dart';
import 'package:auraday/services/kokoro_tts_service.dart';
import 'package:auraday/services/koshira_voice_service.dart';
import 'package:auraday/services/lan_sync_service.dart';
import 'package:auraday/services/local_sync_crypto.dart';
import 'package:auraday/services/local_sync_merger.dart';
import 'package:auraday/services/morning_briefing_service.dart';
import 'package:auraday/services/natural_language_parser.dart';
import 'package:auraday/services/nepali_calendar_service.dart';
import 'package:auraday/services/nepali_festivals_data.dart';
import 'package:auraday/services/os_overlay_bridge.dart';
import 'package:auraday/services/productivity_command_engine.dart';
import 'package:auraday/services/reminder_service.dart';
import 'package:auraday/services/secure_key_storage.dart';
import 'package:auraday/services/speech_manager.dart';
import 'package:auraday/services/update_service.dart';
import 'package:auraday/services/vad_voice_session.dart';
import 'package:auraday/services/weather_service.dart';
import 'package:auraday/services/whisper_stt_service.dart';
import 'package:auraday/state/aura_provider.dart';
import 'package:auraday/theme/aura_theme.dart';
import 'package:auraday/utils/vad_state_machine.dart';
import 'package:auraday/widgets/account_profile_sheet.dart';
import 'package:auraday/widgets/nepali_date_picker_dialog.dart';
import 'package:auraday/widgets/restricted_settings_helper.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('NaturalLanguageParser & Advanced Recurring Tasks', () {
    test('extracts time, date, priority, list tag & daily recurrence', () {
      final base = DateTime(2026, 12, 14, 9, 0);
      final parsed = NaturalLanguageParser.parse(
        'Gym tomorrow 7am !high #Health every day',
        now: base,
      );

      expect(parsed.title, 'Gym');
      expect(parsed.dueDate, DateTime(2026, 12, 15, 7, 0));
      expect(parsed.priority, TaskPriority.high);
      expect(parsed.listTag, 'Health');
      expect(parsed.recurrenceConfig.frequency, RecurrenceFrequency.daily);
    });

    test('parses advanced natural language recurrence expressions', () {
      final base = DateTime(2026, 12, 14, 9, 0);

      final weekday8am = NaturalLanguageParser.parse(
        'Standup every weekday at 8 AM',
        now: base,
      );
      expect(weekday8am.recurrenceConfig.frequency, RecurrenceFrequency.weekdays);
      expect(weekday8am.dueDate?.hour, 8);

      final firstMon = NaturalLanguageParser.parse(
        'Budget review First Monday of every month',
        now: base,
      );
      expect(firstMon.recurrenceConfig.frequency, RecurrenceFrequency.monthly);
      expect(firstMon.recurrenceConfig.nthWeekdayOfMonth, 1);
      expect(firstMon.recurrenceConfig.weekdayOfMonth, DateTime.monday);

      final every2Weeks = NaturalLanguageParser.parse(
        'Water plants Every 2 weeks',
        now: base,
      );
      expect(every2Weeks.recurrenceConfig.frequency, RecurrenceFrequency.custom);
      expect(every2Weeks.recurrenceConfig.interval, 2);
      expect(every2Weeks.recurrenceConfig.customUnit, RecurrenceUnit.weeks);

      final rent = NaturalLanguageParser.parse('Pay rent monthly', now: base);
      expect(rent.title, 'Pay rent');
      expect(rent.recurrenceConfig.frequency, RecurrenceFrequency.monthly);
    });

    test('computes next occurrence & honors occurrence limits', () {
      const weekdayRule = RecurrenceConfig(
        frequency: RecurrenceFrequency.weekdays,
        weekdays: [1, 2, 3, 4, 5],
      );
      final next = weekdayRule.nextOccurrence(DateTime(2026, 12, 18, 8, 0));
      expect(next, DateTime(2026, 12, 21, 8, 0));

      const firstMonRule = RecurrenceConfig(
        frequency: RecurrenceFrequency.monthly,
        nthWeekdayOfMonth: 1,
        weekdayOfMonth: DateTime.monday,
      );
      final nextMon = firstMonRule.nextOccurrence(DateTime(2026, 12, 7, 9, 0));
      expect(nextMon, DateTime(2027, 1, 4, 9, 0));

      const capped = RecurrenceConfig(
        frequency: RecurrenceFrequency.daily,
        endAfterOccurrences: 2,
        completedOccurrences: 1,
      );
      expect(capped.nextOccurrence(DateTime(2026, 12, 14)), isNull);
    });
  });

  group('Morning Briefing (Weather + Tasks Only), Weather & Private .ics Import', () {
    test('composes Morning Briefing covering ONLY live weather and today\'s tasks (zero Focus suggestions)', () {
      final weather = WeatherService.fallbackWeather(city: 'Austin');
      final now = DateTime(2026, 12, 15, 7, 30);
      final events = [
        CalendarEvent(
          id: 'e1',
          title: 'Physics meeting',
          startTime: DateTime(2026, 12, 15, 10, 0),
          endTime: DateTime(2026, 12, 15, 11, 0),
          source: TaskSource.google,
        ),
      ];
      final todos = [
        TodoItem(
          id: 't1',
          title: 'Submit lab grading',
          priority: TaskPriority.high,
          dueDate: DateTime(2026, 12, 15, 12, 0),
          createdAt: now,
        ),
        TodoItem(
          id: 't2',
          title: 'Overdue report',
          priority: TaskPriority.urgent,
          dueDate: DateTime(2026, 12, 13, 12, 0),
          createdAt: now,
        ),
      ];
      final text = MorningBriefingService.buildBriefingText(
        config: const MorningBriefingConfig(
          greetingName: 'Utsav',
          wakeUpHour: 7,
          briefingHour: 7,
          briefingMinute: 15,
          daysOfOperation: [1, 2, 3, 4, 5],
        ),
        weather: weather,
        useFahrenheit: true,
        todayEvents: events,
        todayTodos: [todos.first],
        allTodos: todos,
        activeHabits: const [
          HabitItem(id: 'h1', title: 'Morning walk', iconName: 'walk'),
        ],
        now: now,
      );

      expect(text, contains('Good morning, Utsav.'));
      expect(text, contains('Weather:'));
      expect(text, contains('Today\'s Tasks:'));
      expect(text, contains('Submit lab grading'));
      expect(text, contains('You have 2 pending tasks and 1 overdue task.'));
      // Explicitly NO Focus suggestions or habit/meeting clutter in Morning Briefing
      expect(text, isNot(contains('Focus Session')));
      expect(text, isNot(contains('Habit Reminders')));
    });

    test('parses private .ics feeds as read-only events with stable IDs and normalizes webcal URLs', () {
      expect(
        IcsImportService.normalizeFeedUrl('webcal://calendar.google.com/ical/basic.ics'),
        'https://calendar.google.com/ical/basic.ics',
      );
      const sampleIcs = '''BEGIN:VCALENDAR
BEGIN:VEVENT
UID:alg-101@uni.edu
SUMMARY:Algorithms Lecture
DTSTART:20261215T100000
DTEND:20261215T113000
LOCATION:Hall 101
END:VEVENT
END:VCALENDAR''';
      final parsed1 = IcsImportService.parseIcs(
        sampleIcs,
        source: TaskSource.google,
        feedUrl: 'https://calendar.google.com/ical/basic.ics',
      );
      final parsed2 = IcsImportService.parseIcs(
        sampleIcs,
        source: TaskSource.google,
        feedUrl: 'https://calendar.google.com/ical/basic.ics',
      );
      expect(parsed1.length, 1);
      expect(parsed1.first.title, 'Algorithms Lecture');
      expect(parsed1.first.location, 'Hall 101');
      expect(parsed1.first.startTime, DateTime(2026, 12, 15, 10, 0));
      expect(parsed1.first.isReadOnly, isTrue);
      expect(parsed1.first.isKoshiraOwned, isFalse);
      expect(parsed1.first.id, parsed2.first.id);
    });
  });

  group('v5.0.0 On-Demand 2-Voice Kokoro (Zero Fallback) & Device Voice', () {
    test('ranks natural/enhanced OS voices above legacy voices and enforces exactly 2 Kokoro voices', () {
      final voices = [
        {'name': 'Microsoft Zira Desktop', 'locale': 'en-US'},
        {'name': 'Microsoft Aria Online (Natural)', 'locale': 'en-US'},
        {'name': 'Microsoft David Desktop', 'locale': 'en-US'},
        {'name': 'Microsoft Andrew Online (Natural)', 'locale': 'en-US'},
      ];

      final bestFemale = KoshiraVoiceService.pickBestVoice(
        voices,
        KoshiraVoiceChoice.bestFemale,
      );
      final bestMale = KoshiraVoiceService.pickBestVoice(
        voices,
        KoshiraVoiceChoice.bestMale,
      );

      expect(bestFemale?['name'], 'Microsoft Aria Online (Natural)');
      expect(bestMale?['name'], 'Microsoft Andrew Online (Natural)');
      expect(KoshiraVoiceChoice.values.length, 2);
      expect(
        KoshiraVoiceType.values,
        [
          KoshiraVoiceType.deviceVoice,
          KoshiraVoiceType.kokoroFemale,
          KoshiraVoiceType.kokoroMale,
        ],
      );
      expect(KokoroTtsService.speakerIdFor(KoshiraVoiceType.kokoroFemale), 3);
      expect(KokoroTtsService.speakerIdFor(KoshiraVoiceType.kokoroMale), 16);
    });

    test('enforces ZERO SILENT FALLBACK to Device Voice when Kokoro is selected (uninstalled OR synthesis error) and supports instant preloaded playback', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});

      // SecureKeyStorage sanitization & masking still clean
      const dirtyKey = '  "AIzaSyDemoTestKey9876543210#fragment"  ';
      expect(SecureKeyStorage.sanitizeApiKey(dirtyKey), 'AIzaSyDemoTestKey9876543210');
      expect(SecureKeyStorage.maskApiKey(dirtyKey), '...3210');

      // AiSettings.toJson() never leaks API key in plaintext
      const settingsWithKey = AiSettings(
        provider: AiProviderType.gemini,
        model: 'gemini-2.5-flash',
        geminiApiKey: 'TEST_SECRET_DO_NOT_SERIALIZE',
      );
      expect(settingsWithKey.toJson().containsKey('geminiApiKey'), isFalse);

      // Legacy geminiLiveByok prefs migrate safely to deviceVoice
      final migrated = KoshiraVoiceSettings.fromJson({
        'voiceType': 'geminiLiveByok',
        'voiceChoice': 'bestFemale',
        'speakMorningBriefing': true,
      });
      expect(migrated.voiceType, KoshiraVoiceType.deviceVoice);
      expect(migrated.speakMorningBriefing, isFalse);

      // Isolated temp dir so Kokoro is definitely NOT installed initially
      final tempDir = await Directory.systemTemp.createTemp('koshira_kokoro_test_');
      try {
        final kokoro = KokoroTtsService(baseDirProvider: () async => tempDir.path);
        final mgr = SpeechManager(kokoro: kokoro);

        // 1. Kokoro Female selected when NOT downloaded -> MUST NOT fall back to Device Voice!
        const kokoroFemalePrefs = KoshiraVoiceSettings(
          voiceType: KoshiraVoiceType.kokoroFemale,
        );
        await mgr.play('Good morning from Koshira.', kokoroFemalePrefs);
        expect(mgr.deviceTtsInvokedOnLastSpeech, isFalse);
        expect(mgr.lastError, isNotNull);
        expect(mgr.lastError!.message, contains('not downloaded'));

        // 2. Kokoro synthesis failure -> MUST NOT fall back to Device Voice!
        final kokoroFailing = KokoroTtsService(
          baseDirProvider: () async => tempDir.path,
          testSynthOverride: (_, _, _) async => const KokoroSynthesisResult(
            success: false,
            error: 'Simulated ONNX runtime failure',
          ),
        );
        final mgrFail = SpeechManager(kokoro: kokoroFailing);
        await mgrFail.play('Test zero fallback on error', kokoroFemalePrefs);
        expect(mgrFail.deviceTtsInvokedOnLastSpeech, isFalse);
        expect(mgrFail.lastError, isNotNull);
        expect(mgrFail.lastError!.message, contains('Simulated ONNX runtime failure'));
        expect(mgrFail.lastUsedEngine, contains('Kokoro'));

        // 3. Kokoro succeeds -> speaks strictly via Kokoro (never touches Device TTS)
        final fakeWav = File('${tempDir.path}${Platform.pathSeparator}test_out.wav')
          ..writeAsBytesSync(List<int>.filled(64, 0));
        final kokoroOk = KokoroTtsService(
          baseDirProvider: () async => tempDir.path,
          testSynthOverride: (_, _, _) async => KokoroSynthesisResult(
            success: true,
            wavPath: fakeWav.path,
            synthesisMs: 4,
            fromCache: true,
          ),
        );
        final mgrOk = SpeechManager(kokoro: kokoroOk);
        await mgrOk.play(
          'Instant cached cue',
          const KoshiraVoiceSettings(voiceType: KoshiraVoiceType.kokoroMale),
        );
        expect(mgrOk.deviceTtsInvokedOnLastSpeech, isFalse);
        expect(mgrOk.lastError, isNull);
        expect(mgrOk.lastUsedEngine, contains('am_michael'));

        // 4. Device Voice explicitly selected -> invokes Device Voice cleanly
        await mgrOk.play(
          'Device voice check',
          const KoshiraVoiceSettings(voiceType: KoshiraVoiceType.deviceVoice),
        );
        expect(mgrOk.deviceTtsInvokedOnLastSpeech, isTrue);

        // Queue / pause / cancel controls
        await mgrOk.pause();
        await mgrOk.resume();
        await mgrOk.cancelAll();
        expect(mgrOk.isSpeaking, isFalse);
        expect(mgrOk.queuedCount, 0);
      } finally {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      }
    });
  });

  group('v5.0.0 Focus / Research Actual Elapsed Time Bug Fix', () {
    test('saves ONLY actual elapsed duration when ending a 25m/50m session early (never full planned duration)', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});

      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      // Start a 50-minute Deep Work Research session
      await provider.setResearchProject('Optics Thesis');
      await provider.startResearchFocusSession(minutes: 50, openFullscreen: false);
      expect(provider.focusDurationSeconds, 50 * 60);
      expect(provider.isFocusRunning, isTrue);

      // End session early after ONLY 10 seconds -> MUST log 10s (0m), NEVER 50m!
      await provider.completeCurrentFocusBlock(elapsedSecondsOverride: 10);
      expect(provider.focusHistory.length, 1);
      expect(provider.focusHistory.first.durationSeconds, 10);
      expect(provider.focusHistory.first.durationMinutes, 0);
      expect(provider.focusHistory.first.formattedDuration, '10s');
      expect(provider.focusSecondsToday, 10);
      expect(provider.focusMinutesToday, 0);
      expect(provider.researchMode.history.length, 1);
      expect(provider.researchMode.history.first.durationSeconds, 10);
      expect(provider.researchMode.history.first.formattedDuration, '10s');
      expect(provider.researchMode.focusMinutesToday, 0);
      expect(provider.researchMode.focusMinutesThisWeek, 0);

      // Start another 50-minute session and end after 12m 15s (735 seconds) -> logs 12m 15s, NOT 50m!
      await provider.startResearchFocusSession(minutes: 50, openFullscreen: false);
      await provider.completeCurrentFocusBlock(elapsedSecondsOverride: 735);
      expect(provider.focusHistory.first.durationSeconds, 735);
      expect(provider.focusHistory.first.durationMinutes, 12);
      expect(provider.focusHistory.first.formattedDuration, '12m 15s');
      expect(provider.focusMinutesToday, 12);
      expect(provider.researchMode.focusMinutesToday, 12);
      expect(provider.researchMode.focusMinutesThisWeek, 12);
      provider.dispose();
    });
  });

  group('v4.5.0 Startup Auto-Speaking Bug Fix', () {
    test('NEVER speaks on app startup, hydration of past-due reminders, project/goal/milestone edits, or app resume', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      // Seed a past-due "Focus Session Start" reminder into persisted storage
      final pastDueReminder = ReminderItem(
        id: 'rem_focus_past',
        title: 'Focus session started',
        body: 'Deep work block',
        type: ReminderType.focusSessionStart,
        scheduledAt: DateTime.now().subtract(const Duration(minutes: 5)),
      );
      SharedPreferences.setMockInitialValues({
        'auraday_reminders': jsonEncode([pastDueReminder.toJson()]),
      });

      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      // Wait briefly past the 1-second alarm/reminder ticker window
      await Future<void>.delayed(const Duration(milliseconds: 1150));

      // Must NOT have spoken automatically on launch!
      expect(provider.voiceService.lastSpokenText, isEmpty);

      // Editing project, goal, or milestones must NEVER auto-speak "Research session started"
      await provider.setResearchProject('Quantum Optics Paper');
      await provider.setResearchGoal('Finish Section 3');
      await provider.addResearchMilestone('Literature synthesis');
      await provider.toggleResearchMilestone(
        provider.researchMode.milestones.first.id,
      );
      await provider.handleAppLifecycleState(AppLifecycleState.resumed);
      expect(provider.voiceService.lastSpokenText, isEmpty);

      // v4.5.1: One-shot focus session announcement guard + immediate lifecycle stop on minimize
      await provider.updateVoicePrefs(
        provider.voicePrefs.copyWith(speakResearchAnnouncements: true),
      );
      await provider.announceResearchSession(
        'Research session started.',
        oneShotToken: 'session_abc',
      );
      expect(provider.voiceService.lastSpokenText, 'Research session started.');

      // Duplicate call with same one-shot token MUST NOT re-speak or loop
      await provider.announceResearchSession(
        'Duplicate looped message',
        oneShotToken: 'session_abc',
      );
      expect(provider.voiceService.lastSpokenText, 'Research session started.');

      // Minimizing/backgrounding (paused, inactive, hidden, detached) MUST stop TTS & mute
      for (final state in const [
        AppLifecycleState.inactive,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.detached,
      ]) {
        await provider.handleAppLifecycleState(state);
        expect(provider.voiceService.isLifecycleMuted, isTrue);
        expect(provider.isSpeaking, isFalse);
        expect(provider.queuedSpeechCount, 0);
      }

      // Speech attempts while minimized are suppressed
      await provider.speakText('Should stay silent while minimized');
      expect(provider.voiceService.lastSpokenText, 'Research session started.');

      // Resuming unmutes cleanly without auto-speaking anything
      await provider.handleAppLifecycleState(AppLifecycleState.resumed);
      expect(provider.voiceService.isLifecycleMuted, isFalse);
      expect(provider.voiceService.lastSpokenText, 'Research session started.');

      // v4.5.1: Graceful Android overlay opt-out persists & theme cache returns identical instance
      await provider.setSkipFloatingOverlay(true);
      expect(provider.skipFloatingOverlay, isTrue);
      final t1 = AuraTheme.build(
        brightness: Brightness.dark,
        atmosphere: AuraAtmosphere.dawnLavender,
        useGoogleFonts: false,
      );
      final t2 = AuraTheme.build(
        brightness: Brightness.dark,
        atmosphere: AuraAtmosphere.dawnLavender,
        useGoogleFonts: false,
      );
      expect(identical(t1, t2), isTrue);

      provider.dispose();
    });
  });

  group('v4.5.0 Scoped Productivity-Only AI & Destructive Confirmation Gate', () {
    test('declines general-purpose non-productivity prompts while executing all Koshira productivity actions', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      // Scope classifier checks
      expect(
        GeminiChatService.isKoshiraProductivityPrompt('Explain quantum mechanics'),
        isFalse,
      );
      expect(
        GeminiChatService.isKoshiraProductivityPrompt('Write a Python sorting script'),
        isFalse,
      );
      expect(
        GeminiChatService.isKoshiraProductivityPrompt('Plan my week and review overdue tasks'),
        isTrue,
      );

      // General-purpose non-productivity question is declined cleanly
      final offTopic = await provider.sendAssistantMessage(
        'Explain quantum mechanics',
      );
      expect(offTopic.text, contains('scoped strictly to your productivity workspace'));
      expect(offTopic.text, contains('Tasks'));

      // Direct productivity commands continue working seamlessly
      final c1 = await provider.executeProductivityCommand(
        'Create a task to finish my physics report tomorrow',
      );
      expect(c1.succeeded, isTrue);
      expect(c1.command.intent, ProductivityCommandIntent.createTask);

      final cEdit = await provider.executeProductivityCommand(
        'Rename task physics report to final physics lab report',
      );
      expect(cEdit.succeeded, isTrue);

      final cPrio = await provider.executeProductivityCommand(
        'Prioritize final physics lab report as urgent',
      );
      expect(cPrio.succeeded, isTrue);

      final cComplete = await provider.executeProductivityCommand(
        'Mark final physics lab report complete',
      );
      expect(cComplete.succeeded, isTrue);

      // Reminders: Create, Modify & Complete
      final cRem = await provider.executeProductivityCommand(
        'Remind me to submit lab grading tomorrow 9 AM',
      );
      expect(cRem.succeeded, isTrue);
      final cModRem = await provider.executeProductivityCommand(
        'Modify reminder submit lab grading tomorrow 11 AM',
      );
      expect(cModRem.succeeded, isTrue);
      final cDoneRem = await provider.executeProductivityCommand(
        'Complete reminder submit lab grading',
      );
      expect(cDoneRem.succeeded, isTrue);

      // Research actions
      final rTask = await provider.executeProductivityCommand(
        'Create a research task to review transformer attention papers',
      );
      expect(rTask.succeeded, isTrue);
      expect(rTask.actionCategory, 'Research');

      final rMilestones = await provider.executeProductivityCommand(
        'Plan research milestones for Quantum Spectroscopy Paper',
      );
      expect(rMilestones.succeeded, isTrue);
      expect(provider.researchMode.currentProject, 'Quantum Spectroscopy Paper');

      // Calendar & Habits
      await provider.addCalendarEvent(
        title: 'Dentist Appointment',
        startTime: DateTime(2026, 12, 16, 14, 0),
        endTime: DateTime(2026, 12, 16, 15, 0),
      );
      final cMove = await provider.executeProductivityCommand(
        'Move my dentist appointment to Friday',
      );
      expect(cMove.succeeded, isTrue);

      final cHabit = await provider.executeProductivityCommand(
        'Create a habit for walking 30 minutes daily',
      );
      expect(cHabit.succeeded, isTrue);

      // Destructive action confirmation gate
      final delPrompt = await provider.sendAssistantMessage('Delete all my tasks');
      expect(delPrompt.text, contains('Are you sure'));
      expect(provider.pendingAiAction, isNotNull);
      final countBeforeConfirm = provider.todos.length;
      provider.cancelPendingAiAction();
      expect(provider.todos.length, countBeforeConfirm);

      await provider.sendAssistantMessage('Delete all my tasks');
      await provider.confirmPendingAiAction();
      expect(provider.todos, isEmpty);

      provider.dispose();
    });
  });

  group('v5.0.0 Hard Lock Detox Mode (Allowlist Enforcement & Unbreakable Schedule)', () {
    test('enforces allowlist-based Hard Lock (allows Koshira, OS essentials & allowedApps; locks every other app) and website blocklist', () {
      // Allowlist mode: VS Code is allowed, Explorer/Koshira are OS essentials, Discord & Spotify are LOCKED!
      expect(
        AuraProvider.matchDetoxEnforcementTarget(
          exeName: 'code.exe',
          windowTitle: 'aura_provider.dart - Visual Studio Code',
          allowlistMode: true,
          allowedApps: const ['Code', 'Notion'],
        ),
        isNull,
      );
      expect(
        AuraProvider.matchDetoxEnforcementTarget(
          exeName: 'koshira.exe',
          windowTitle: 'Koshira',
          allowlistMode: true,
          allowedApps: const ['Code'],
        ),
        isNull,
      );
      expect(
        AuraProvider.matchDetoxEnforcementTarget(
          exeName: 'Discord.exe',
          windowTitle: 'General - Discord',
          allowlistMode: true,
          allowedApps: const ['Code', 'Notion'],
        ),
        'Discord',
      );
      expect(
        AuraProvider.matchDetoxEnforcementTarget(
          exeName: 'chrome.exe',
          windowTitle: 'r/physics - Reddit - Google Chrome',
          allowlistMode: true,
          allowedApps: const ['Chrome'],
          blockedWebsites: const ['reddit.com', 'youtube.com'],
        ),
        'reddit.com',
      );

      // Blocklist mode still works when allowlistMode == false
      expect(
        AuraProvider.matchDetoxEnforcementTarget(
          exeName: 'Discord.exe',
          windowTitle: 'General - Discord',
          allowlistMode: false,
          blockedApps: const ['Discord'],
        ),
        'Discord',
      );
      expect(
        AuraProvider.matchDetoxEnforcementTarget(
          exeName: 'code.exe',
          windowTitle: 'VS Code',
          allowlistMode: false,
          blockedApps: const ['Discord'],
        ),
        isNull,
      );
    });

    test('enforces Unbreakable Scheduled Hard Lock (blocks disabling, pausing, cancelling & allowlist/schedule edits while inside window)', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final now = DateTime.now();

      const activeSchedule = DetoxModeState(
        scheduleEnabled: true,
        scheduleDays: [1, 2, 3, 4, 5, 6, 7],
        scheduleStartHour: 0,
        scheduleStartMinute: 0,
        scheduleEndHour: 23,
        scheduleEndMinute: 59,
        allowlistMode: true,
        allowedApps: ['Phone', 'Messages'],
      );
      expect(activeSchedule.isHardLockActiveAt(now), isTrue);
      expect(activeSchedule.remainingLockDuration(now).inMinutes, greaterThanOrEqualTo(0));

      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      await provider.updateDetoxConfig(
        allowlistMode: true,
        allowedApps: ['Phone', 'VS Code'],
        blockedWebsites: ['reddit.com'],
        focusGoal: 'Finish thesis chapter',
      );

      // Enable an all-day schedule covering right now -> immediately Hard Locks & activates Detox
      final enabled = await provider.updateDetoxSchedule(
        scheduleEnabled: true,
        scheduleDays: const [1, 2, 3, 4, 5, 6, 7],
        startHour: 0,
        startMinute: 0,
        endHour: 23,
        endMinute: 59,
      );
      expect(enabled, isTrue);
      expect(provider.isDetoxHardLocked, isTrue);
      expect(provider.detoxMode.status, DetoxStatus.active);
      expect(provider.detoxMode.blockMode, DetoxBlockMode.hardBlock);

      // Attempting to disable schedule, edit allowlist/blocklist, pause, or cancel MUST be rejected!
      expect(await provider.updateDetoxSchedule(scheduleEnabled: false), isFalse);
      expect(
        await provider.updateDetoxConfig(allowedApps: const ['Discord'], allowlistMode: false),
        isFalse,
      );
      expect(await provider.pauseDetoxSession(), isFalse);
      expect(await provider.stopDetoxSession(completed: false), isFalse);

      // Allowlist & active session remain strictly intact
      expect(provider.detoxMode.allowlistMode, isTrue);
      expect(provider.detoxMode.allowedApps, ['Phone', 'VS Code']);
      expect(provider.detoxMode.status, DetoxStatus.active);
      provider.dispose();
    });
  });

  group('Notifications, Recurring Tasks, OAuth & Clean Workspace', () {
    test('supports all 6 notification types, Quiet Hours & Reschedule', () async {
      expect(ReminderType.values.length, 6);
      const quiet = QuietHoursConfig(
        enabled: true,
        startHour: 22,
        endHour: 7,
        allowMorningBriefing: true,
      );
      final lateNight = DateTime(2026, 12, 14, 23, 30);
      final taskTime = ReminderService.smartScheduleTime(
        proposed: lateNight,
        type: ReminderType.task,
        quietHours: quiet,
      );
      expect(taskTime, DateTime(2026, 12, 15, 7, 0));

      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      await provider.addCustomReminder(
        title: 'Daily Planning Check',
        type: ReminderType.dailyPlanning,
        scheduledAt: DateTime(2026, 12, 16, 18, 0),
      );
      final remId = provider.reminders.first.id;
      final movedTo = DateTime(2026, 12, 17, 9, 0);
      await provider.rescheduleReminder(remId, movedTo);
      expect(provider.reminders.first.scheduledAt, movedTo);
      provider.dispose();
    });

    test('Completing a recurring task automatically spawns the next occurrence', () async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      final created = await provider.addFullTodo(
        title: 'Weekly Team Sync Prep',
        dueDate: DateTime(2026, 12, 14, 9, 0),
        recurrenceConfig: const RecurrenceConfig(
          frequency: RecurrenceFrequency.weekly,
          weekdays: [DateTime.monday],
        ),
      );
      final countBefore = provider.todos.length;
      await provider.toggleTodoCompleted(created.id);

      expect(provider.todos.length, countBefore + 1);
      final spawned = provider.todos.first;
      expect(spawned.title, 'Weekly Team Sync Prep');
      expect(spawned.isCompleted, isFalse);
      expect(spawned.dueDate, DateTime(2026, 12, 21, 9, 0));
      provider.dispose();
    });

    test('Google OAuth stays intact and detects missing Client ID gracefully without asking user for Client ID', () async {
      final result = await GoogleCloudSyncService.signInWithGoogle(
        clientId: '',
        allowBundledFallback: false,
      );
      expect(result.status, GoogleAuthStatus.needsSetup);
      expect(result.friendlyMessage, isNotEmpty);
      expect(result.friendlyMessage!.contains('OAuth Client ID'), isFalse);
    });

    test('Application Update System & Clean Workspace backup/restore', () async {
      expect(UpdateService.isNewerVersion('4.5.0', '4.1.6'), isTrue);
      expect(UpdateService.isNewerVersion('4.1.6', '4.5.0'), isFalse);

      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      expect(provider.todos, isEmpty);
      expect(provider.habits, isEmpty);
      expect(provider.events, isEmpty);
      expect(provider.alarms, isEmpty);

      await provider.addFullTodo(title: 'Local Privacy Backup Task');
      final exported = provider.exportLocalBackupJson();
      provider.dispose();

      SharedPreferences.setMockInitialValues({});
      final restored = AuraProvider();
      await restored.initialize(fetchLiveWeather: false, skipWelcome: true);
      final ok = await restored.importLocalBackupJson(exported);
      expect(ok, isTrue);
      expect(
        restored.todos.any((t) => t.title == 'Local Privacy Backup Task'),
        isTrue,
      );
      restored.dispose();
    });
  });

  group('Koshira v5.1.0 End-to-End 5-Tab Shell Widget Tests', () {
    testWidgets('verifies strictly 5-Tab Shell (Home, Tasks, Calendar, Focus, Settings), Weather+Tasks Morning Briefing, Research+Detox Hard Lock UI & On-Demand 2-Voice Kokoro Settings', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const AuraDayApp(
          useGoogleFonts: false,
          fetchLiveWeather: false,
          skipWelcome: true,
        ),
      );
      await tester.pumpAndSettle();

      // Strictly 5 top-level tabs: Home, Tasks, Calendar, Research, Settings
      expect(find.text('Home'), findsWidgets);
      expect(find.text('Tasks'), findsWidgets);
      expect(find.text('Calendar'), findsWidgets);
      expect(find.text('Research'), findsWidgets);
      expect(find.text('Settings'), findsWidgets);
      expect(find.text('My Day'), findsNothing);
      expect(find.text('AI'), findsNothing);

      final rail = tester.widgetList<NavigationRail>(find.byType(NavigationRail));
      final bar = tester.widgetList<NavigationBar>(find.byType(NavigationBar));
      if (rail.isNotEmpty) {
        expect(rail.first.destinations.length, 5);
      } else {
        expect(bar.first.destinations.length, 5);
      }

      // Home displays Live Weather + Weather+Tasks Morning Briefing card with Speak ↔ Stop toggle
      expect(find.byKey(const ValueKey('morning_briefing_speak_toggle')), findsOneWidget);
      expect(find.text('Speak'), findsOneWidget);

      // Switch to Tasks & Calendar tabs cleanly
      await tester.tap(find.text('Tasks').first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Calendar').first);
      await tester.pump(const Duration(milliseconds: 200));

      // Research tab -> Unified Research Mode & Detox Hard Lock Mode side by side
      await tester.tap(find.text('Research').first);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Research Mode & Detox'), findsOneWidget);
      expect(find.text('Research Mode'), findsOneWidget);
      expect(find.text('Detox · Hard Lock Mode'), findsOneWidget);
      expect(find.textContaining('Cold-Turkey'), findsNothing);
      expect(find.textContaining('Cold Turkey'), findsNothing);

      final focusScrollable = find
          .descendant(
            of: find.byType(FocusHabitsScreen),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first;

      // Start unified Research Session -> Fullscreen -> Minimize -> Floating Timer Bubble
      await tester.scrollUntilVisible(
        find.text('Start Research Session'),
        220,
        scrollable: focusScrollable,
      );
      await tester.ensureVisible(find.text('Start Research Session'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Start Research Session'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Minimize'), findsOneWidget);
      expect(find.text('End & Save Elapsed'), findsOneWidget);
      await tester.tap(find.text('Minimize'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        find.byKey(const ValueKey('floating_session_timer_bubble')),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Pause'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Pause'));
      await tester.pump(const Duration(milliseconds: 200));

      // Verify Allowlist Hard Lock + Scheduled Hard Lock + 5s Overlay
      await tester.scrollUntilVisible(
        find.text('Scheduled Hard Lock'),
        260,
        scrollable: focusScrollable,
      );
      expect(find.text('Scheduled Hard Lock'), findsOneWidget);
      expect(find.text('Allowlist-Based Hard Lock'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Preview Overlay'),
        -220,
        scrollable: focusScrollable,
      );
      await tester.ensureVisible(find.text('Preview Overlay'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Preview Overlay'));
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Detox Mode Active'), findsOneWidget);
      expect(find.text('Return to My Goal'), findsOneWidget);
      await tester.ensureVisible(find.text('Return to My Goal'));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Return to My Goal'));
      await tester.pump(const Duration(milliseconds: 250));

      // Settings -> Voice & Speech Settings (Device Voice + On-Demand 2-Voice Kokoro, ZERO Gemini Live!)
      await tester.tap(find.text('Settings').first);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Voice & Speech Settings'), findsOneWidget);
      expect(find.text('Detox Hard Lock Rules'), findsOneWidget);
      expect(find.textContaining('Google OAuth Client ID'), findsNothing);
      expect(find.textContaining('AuraDay'), findsNothing);

      await tester.tap(find.text('Voice & Speech Settings'));
      await tester.pumpAndSettle();
      expect(find.text('OS / Device Voice (Default)'), findsOneWidget);
      expect(find.text('Studio Voice — Female (Kokoro af_heart)'), findsOneWidget);
      expect(find.text('Studio Voice — Male (Kokoro am_michael)'), findsOneWidget);
      expect(find.text('Download Studio Voice (~110 MB)'), findsOneWidget);
      expect(find.textContaining('Gemini Live'), findsNothing);

      await tester.pageBack();
      await tester.pumpAndSettle();

      // Verify on-demand AI Assistant still accessible cleanly from Settings -> AI Preferences
      await tester.tap(find.text('AI Preferences'));
      await tester.pumpAndSettle();
      expect(find.text('Open Productivity Assistant'), findsOneWidget);
      await tester.tap(find.text('Open Productivity Assistant'));
      await tester.pumpAndSettle();
      expect(find.byType(AiAssistantScreen), findsOneWidget);
      expect(find.text('Ask Koshira...'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      // About Koshira
      final settingsScrollable = find
          .descendant(
            of: find.byType(SettingsSyncScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('About Koshira'),
        250,
        scrollable: settingsScrollable,
      );
      await tester.ensureVisible(find.text('About Koshira'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('About Koshira'));
      await tester.pumpAndSettle();
      expect(find.text('Daily Todo & AI Companion'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    });
  });

  group('Koshira v5.1.0 Pillars — Wake Word, NPU Kokoro, Smarter Focus, Briefing 2.0, APK Updater & Snapshot', () {
    test('parses all Hands-Free "Hey Koshira" voice commands offline-first and executes end-to-end', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final base = DateTime(2026, 12, 24, 9, 0);

      // 1. Add task with date/time after wake phrase
      final addCmd = ProductivityCommandParser.parse(
        'Hey Koshira, add task finish NGC 253 plot tomorrow at 2 PM',
        now: base,
      );
      expect(addCmd.intent, ProductivityCommandIntent.createTask);
      expect(addCmd.subject, contains('finish NGC 253 plot'));
      expect(addCmd.targetDateTime, DateTime(2026, 12, 25, 14, 0));

      // 2. Mark task completed
      final doneCmd = ProductivityCommandParser.parse(
        'Hey Koshira, mark finish NGC 253 plot as done',
        now: base,
      );
      expect(doneCmd.intent, ProductivityCommandIntent.completeTask);
      expect(doneCmd.subject, contains('NGC 253'));

      // 3. Focus / Research Mode (45 min & default research)
      final focusCmd = ProductivityCommandParser.parse(
        'Hey Koshira, start focus mode for 45 minutes',
        now: base,
      );
      expect(focusCmd.intent, ProductivityCommandIntent.createFocusSession);
      expect(focusCmd.durationMinutes, 45);

      final researchCmd = ProductivityCommandParser.parse(
        'Hey Koshira, start research mode',
        now: base,
      );
      expect(researchCmd.intent, ProductivityCommandIntent.createFocusSession);

      // 4. Detox / Hard Lock for 1 hour -> 60 minutes
      final detoxCmd = ProductivityCommandParser.parse(
        'Hey Koshira, turn on detox mode for 1 hour',
        now: base,
      );
      expect(detoxCmd.intent, ProductivityCommandIntent.startDetoxHardLock);
      expect(detoxCmd.durationMinutes, 60);

      // 5. Today's tasks, Stop Focus, Next task & Morning briefing readouts
      expect(
        ProductivityCommandParser.parse('Hey Koshira, stop focus mode').intent,
        ProductivityCommandIntent.stopFocusSession,
      );
      expect(
        ProductivityCommandParser.parse('Hey Koshira, what are my tasks today?').intent,
        ProductivityCommandIntent.queryTasksToday,
      );
      expect(
        ProductivityCommandParser.parse("Hey Koshira, what's my next task?").intent,
        ProductivityCommandIntent.queryNextTask,
      );
      expect(
        ProductivityCommandParser.parse('Hey Koshira, read my morning briefing').intent,
        ProductivityCommandIntent.reviewDay,
      );

      // End-to-end execution via AuraProvider.handleWakeWordUtterance
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      final out1 = await provider.handleWakeWordUtterance(
        'Hey Koshira, add task finish NGC 253 plot tomorrow at 2 PM',
        deviceSilentOverride: true,
      );
      expect(out1?.succeeded, isTrue);
      expect(provider.todos.any((t) => t.title.contains('NGC 253')), isTrue);

      final outNext = await provider.handleWakeWordUtterance(
        "Hey Koshira, what's my next task?",
        deviceSilentOverride: true,
      );
      expect(outNext?.summary, contains('NGC 253'));

      final outDone = await provider.handleWakeWordUtterance(
        'Hey Koshira, mark NGC 253 as done',
        deviceSilentOverride: true,
      );
      expect(outDone?.succeeded, isTrue);
      expect(provider.todos.first.isCompleted, isTrue);

      final outDetox = await provider.handleWakeWordUtterance(
        'Hey Koshira, turn on detox mode for 1 hour',
        deviceSilentOverride: true,
      );
      expect(outDetox?.succeeded, isTrue);
      expect(provider.detoxMode.status, DetoxStatus.active);
      expect(provider.detoxMode.configuredMinutes, 60);
      provider.dispose();
    });

    test('resolves Kokoro NPU-first execution provider chains and streams multi-sentence speech in parallel with zero fallback', () async {
      TestWidgetsFlutterBinding.ensureInitialized();

      // Pixel 10 Pro (Tensor G5) -> NNAPI first
      expect(
        KokoroTtsService.resolveExecutionProviderChain(
          const DeviceHardwareInfo(
            platform: 'android',
            manufacturer: 'Google',
            model: 'Pixel 10 Pro',
            socModel: 'Tensor G5',
          ),
        ),
        ['nnapi', 'cpu'],
      );
      // Snapdragon Android -> QNN -> NNAPI -> CPU
      expect(
        KokoroTtsService.resolveExecutionProviderChain(
          const DeviceHardwareInfo(
            platform: 'android',
            manufacturer: 'Samsung',
            socManufacturer: 'Qualcomm',
            socModel: 'Snapdragon 8 Elite',
          ),
        ),
        ['qnn', 'nnapi', 'cpu'],
      );
      // Windows Snapdragon X Elite -> QNN -> DirectML -> CPU
      expect(
        KokoroTtsService.resolveExecutionProviderChain(
          const DeviceHardwareInfo(
            platform: 'windows',
            hardware: 'ARM64',
            socModel: 'Snapdragon X Elite',
          ),
        ),
        ['qnn', 'directml', 'cpu'],
      );
      // Windows x64 -> DirectML -> CPU
      expect(
        KokoroTtsService.resolveExecutionProviderChain(
          const DeviceHardwareInfo(platform: 'windows', hardware: 'AMD64'),
        ),
        ['directml', 'cpu'],
      );
      // Apple Neural Engine -> CoreML -> CPU
      expect(
        KokoroTtsService.resolveExecutionProviderChain(
          const DeviceHardwareInfo(platform: 'ios'),
        ),
        ['coreml', 'cpu'],
      );

      expect(KokoroTtsService.formatBackendLabel('nnapi'), 'Backend: NPU (NNAPI)');
      expect(KokoroTtsService.formatBackendLabel('qnn'), 'Backend: QNN');
      expect(KokoroTtsService.formatBackendLabel('directml'), 'Backend: DirectML');
      expect(KokoroTtsService.formatBackendLabel('coreml'), 'Backend: CoreML');
      expect(KokoroTtsService.formatBackendLabel('cpu'), 'Backend: CPU');

      // Sentence-level streaming splits Morning Briefing cleanly and synthesizes all sentences via Kokoro only
      final sentences = KokoroTtsService.splitIntoSentences(
        'Good morning, Utsav. Weather is 68 degrees and sunny. You have 2 meetings today.',
      );
      expect(sentences.length, 3);

      final synthCalls = <String>[];
      final tempDir = await Directory.systemTemp.createTemp('koshira_stream_test_');
      try {
        final fakeWav = File('${tempDir.path}${Platform.pathSeparator}chunk.wav')
          ..writeAsBytesSync(List<int>.filled(64, 0));
        final kokoro = KokoroTtsService(
          baseDirProvider: () async => tempDir.path,
          testSynthOverride: (text, _, _) async {
            synthCalls.add(text);
            return KokoroSynthesisResult(
              success: true,
              wavPath: fakeWav.path,
              synthesisMs: 5,
            );
          },
        );
        final mgr = SpeechManager(kokoro: kokoro);
        await mgr.play(
          'Good morning, Utsav. Weather is 68 degrees and sunny. You have 2 meetings today.',
          const KoshiraVoiceSettings(voiceType: KoshiraVoiceType.kokoroFemale),
        );
        expect(synthCalls.length, 3);
        expect(mgr.deviceTtsInvokedOnLastSpeech, isFalse);
      } finally {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      }
    });

    test('Smarter Focus Auto-Link to Hard Lock Detox, Adaptive Breaks, 1-Tap Reflections, Morning Briefing 2.0 & Full Local Snapshot', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});

      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      // 1. Auto-Link Research Mode -> Hard Lock Detox for exact same duration
      await provider.updateFocusSettings(
        provider.focusSettings.copyWith(autoLinkDetox: true),
      );
      await provider.startResearchFocusSession(minutes: 45, openFullscreen: false);
      expect(provider.detoxMode.status, DetoxStatus.active);
      expect(provider.detoxMode.configuredMinutes, 45);

      // 2. Complete session early + record 1-tap reflection -> tracked in history & Peak Focus Hours
      await provider.completeCurrentFocusBlock(elapsedSecondsOverride: 300);
      await provider.recordLastSessionReflection(SessionReflection.lockedIn);
      expect(provider.focusHistory.first.reflection, SessionReflection.lockedIn);
      expect(provider.researchMode.history.first.reflection, SessionReflection.lockedIn);
      expect(provider.peakFocusHoursSummary, contains('Peak focus window:'));

      // 3. Adaptive Break 5m / 15m
      provider.startAdaptiveBreak(15);
      expect(provider.focusPhase, FocusPhase.longBreak);
      expect(provider.focusDurationSeconds, 15 * 60);
      expect(provider.isFocusRunning, isTrue);
      provider.resetFocusTimer();

      // 4. Morning Briefing 2.0: Silent/DND & Quiet-Hour audio suppression + Reschedule Overdue
      await provider.addFullTodo(
        title: 'Overdue Spectra Analysis',
        dueDate: DateTime.now().subtract(const Duration(days: 2)),
      );
      expect(provider.overdueTodos.length, 1);
      final moved = await provider.rescheduleOverdueTasksToToday();
      expect(moved, 1);
      expect(provider.overdueTodos, isEmpty);

      final suppressedSilent = MorningBriefingService.shouldSuppressBriefingAudio(
        now: DateTime(2026, 12, 24, 8, 0),
        config: const MorningBriefingConfig(wakeUpHour: 7, briefingHour: 7, briefingMinute: 30),
        quietHours: const QuietHoursConfig(enabled: true),
        deviceSilentOrDnd: true,
        userExplicitlyPressedPlay: false,
      );
      expect(suppressedSilent.suppress, isTrue);
      expect(suppressedSilent.reason, contains('Silent'));

      final suppressedEvening = MorningBriefingService.shouldSuppressBriefingAudio(
        now: DateTime(2026, 12, 24, 21, 0),
        config: const MorningBriefingConfig(wakeUpHour: 7, briefingHour: 7, briefingMinute: 30),
        quietHours: const QuietHoursConfig(enabled: false),
        deviceSilentOrDnd: false,
        userExplicitlyPressedPlay: false,
      );
      expect(suppressedEvening.suppress, isTrue);

      // 5. One-Tap Local Snapshot preserves tasks, reflections, Detox rules & wake-word preferences
      await provider.updateVoicePrefs(
        provider.voicePrefs.copyWith(wakePhrase: 'Hey Aura'),
      );
      final jsonBackup = provider.exportLocalBackupJson();
      provider.dispose();

      SharedPreferences.setMockInitialValues({});
      final restored = AuraProvider();
      await restored.initialize(fetchLiveWeather: false, skipWelcome: true);
      expect(await restored.importLocalBackupJson(jsonBackup), isTrue);
      expect(restored.focusHistory.first.reflection, SessionReflection.lockedIn);
      expect(restored.voicePrefs.wakePhrase, 'Hey Aura');
      expect(restored.focusSettings.autoLinkDetox, isTrue);
      restored.dispose();
    });

    test('Android In-App Updater selects ABI-matched APK and verifies ZIP magic header & size', () async {
      final rawAssets = [
        {
          'name': 'Koshira-Android-armeabi-v7a.apk',
          'browser_download_url': 'https://example.com/v7a.apk',
          'size': 42000000,
        },
        {
          'name': 'Koshira-Android-arm64-v8a.apk',
          'browser_download_url': 'https://example.com/arm64.apk',
          'size': 45000000,
        },
        {
          'name': 'Koshira-Android.apk',
          'browser_download_url': 'https://example.com/universal.apk',
          'size': 142000000,
        },
      ];
      final pickedArm64 = UpdateService.pickPlatformAsset(
        rawAssets,
        platformHint: 'android',
        androidAbis: const ['arm64-v8a', 'armeabi-v7a'],
      );
      expect(pickedArm64.name, 'Koshira-Android-arm64-v8a.apk');
      expect(pickedArm64.sizeBytes, 45000000);

      final pickedUniversal = UpdateService.pickPlatformAsset(
        rawAssets,
        platformHint: 'android',
        androidAbis: const ['riscv64'],
      );
      expect(pickedUniversal.name, 'Koshira-Android.apk');

      // Verify APK integrity check catches tiny/corrupt file and passes valid PK-header >=1MB file
      final tmp = await Directory.systemTemp.createTemp('koshira_apk_verify_');
      try {
        final badFile = File('${tmp.path}${Platform.pathSeparator}bad.apk')
          ..writeAsBytesSync(List<int>.filled(500, 0));
        final badRes = await UpdateService.verifyApkFile(badFile.path);
        expect(badRes.ok, isFalse);

        final goodBytes = List<int>.filled(1024 * 1024 + 16, 0);
        goodBytes[0] = 0x50; // 'P'
        goodBytes[1] = 0x4B; // 'K'
        goodBytes[2] = 0x03;
        goodBytes[3] = 0x04;
        final goodFile = File('${tmp.path}${Platform.pathSeparator}good.apk')
          ..writeAsBytesSync(goodBytes);
        final goodRes = await UpdateService.verifyApkFile(
          goodFile.path,
          expectedBytes: goodBytes.length,
        );
        expect(goodRes.ok, isTrue);
      } finally {
        if (tmp.existsSync()) tmp.deleteSync(recursive: true);
      }
    });

    test('TTS speechEpoch monotonic cancellation immediately stops playback and discards stale in-flight Kokoro synthesis', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final tempDir = await Directory.systemTemp.createTemp('koshira_epoch_test_');
      try {
        final fakeWav = File('${tempDir.path}${Platform.pathSeparator}s.wav')
          ..writeAsBytesSync(List<int>.filled(64, 0));

        final slowCompleter = Completer<KokoroSynthesisResult>();
        final playedWavs = <String>[];
        int synthCount = 0;

        final kokoro = KokoroTtsService(
          baseDirProvider: () async => tempDir.path,
          testSynthOverride: (text, _, _) {
            synthCount++;
            if (synthCount == 1) {
              // Simulate slow in-flight synthesis still running when Stop is pressed!
              return slowCompleter.future;
            }
            return Future.value(
              KokoroSynthesisResult(
                success: true,
                wavPath: fakeWav.path,
                synthesisMs: 4,
              ),
            );
          },
        );

        int stopCalls = 0;
        final mgr = SpeechManager(
          kokoro: kokoro,
          audioPlayerOverride: (wav) async => playedWavs.add(wav),
          audioStopOverride: () => stopCalls++,
        );

        final initialEpoch = mgr.speechEpoch;
        final playFuture = mgr.play(
          'First long sentence. Second long sentence. Third long sentence.',
          const KoshiraVoiceSettings(voiceType: KoshiraVoiceType.kokoroFemale),
        );
        // Yield microtasks so play() enters synthesis of sentence 1
        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(mgr.isSpeaking, isTrue);
        final activeEpoch = mgr.speechEpoch;
        expect(activeEpoch, greaterThan(initialEpoch));

        // User taps Stop mid-flight!
        await mgr.stop();
        expect(mgr.isSpeaking, isFalse);
        expect(mgr.speechEpoch, greaterThan(activeEpoch));
        expect(stopCalls, greaterThanOrEqualTo(1));

        // Now the stale in-flight isolate finishes late -> MUST be discarded!
        slowCompleter.complete(
          KokoroSynthesisResult(
            success: true,
            wavPath: fakeWav.path,
            synthesisMs: 120,
          ),
        );
        await playFuture;
        expect(playedWavs, isEmpty);
        expect(synthCount, 1);
      } finally {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      }
    });

    test('Offline Whisper RMS energy, voice calibration matching & read-only .ics delete guard', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});

      // Whisper RMS energy & voice calibration gating
      final quietNoise = Int16List.fromList(List.filled(160, 100));
      final clearSpeech = Int16List.fromList(List.filled(160, 12000));
      final quietRms = WhisperSttService.computeRmsEnergy(quietNoise);
      final speechRms = WhisperSttService.computeRmsEnergy(clearSpeech);
      expect(speechRms, greaterThan(quietRms));

      const calProfile = VoiceCalibrationProfile(
        calibrated: true,
        wakePhrase: 'Hey Koshira',
        wakeSamplesRecorded: 3,
        commandSamplesRecorded: 2,
        minTriggerRms: 0.05,
        enrolledVariants: ['Hey Koshira', 'hey coshira'],
      );
      expect(
        WhisperSttService.matchesCalibratedWakeUtterance(
          transcript: 'Hey Koshira add task buy milk',
          profile: calProfile,
          measuredRms: speechRms,
        ),
        isTrue,
      );
      expect(
        WhisperSttService.matchesCalibratedWakeUtterance(
          transcript: 'Hey Koshira add task buy milk',
          profile: calProfile,
          measuredRms: quietRms,
        ),
        isFalse,
      );

      // Zero hardcoded wizard templates
      expect(AuraProvider.wizardTemplates, isEmpty);

      // Read-only .ics events cannot be deleted; Koshira-owned events can
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      await provider.addCalendarEvent(
        title: 'Koshira Own Event',
        startTime: DateTime(2026, 12, 24, 15, 0),
        endTime: DateTime(2026, 12, 24, 16, 0),
      );
      expect(provider.events.length, 1);
      expect(provider.events.first.isKoshiraOwned, isTrue);
      await provider.deleteCalendarEvent(provider.events.first.id);
      expect(provider.events, isEmpty);
      provider.dispose();
    });

    testWidgets('verifies zero preloaded wizard tasks, Weather+Tasks Morning Briefing, Zero-Login .ics Settings, Offline Whisper & Calibration UI, and OEM Battery Guard', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const AuraDayApp(
          useGoogleFonts: false,
          fetchLiveWeather: false,
          skipWelcome: true,
        ),
      );
      await tester.pumpAndSettle();

      // Home: Weather + Tasks Morning Briefing (NO Start Focus chip on briefing card!)
      expect(find.text('Morning Briefing · Weather & Tasks'), findsOneWidget);
      expect(find.text('View Today\'s Tasks'), findsOneWidget);
      expect(find.text('Reschedule Overdue'), findsOneWidget);
      expect(find.text('Start Focus'), findsNothing);
      await tester.scrollUntilVisible(
        find.byTooltip('Voice-to-Task Dump'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byTooltip('Voice-to-Task Dump'), findsOneWidget);

      // Settings -> Zero-Login Private .ics Calendar Sync inputs
      await tester.tap(find.text('Settings').first);
      await tester.pumpAndSettle();
      final settingsScroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('google_ics_url_field')),
        260,
        scrollable: settingsScroll,
      );
      expect(find.byKey(const ValueKey('google_ics_url_field')), findsOneWidget);
      expect(find.byKey(const ValueKey('outlook_ics_url_field')), findsOneWidget);
      expect(find.byKey(const ValueKey('sync_ics_feeds_btn')), findsOneWidget);

      // Scroll back up to Voice & Speech Settings -> Offline Whisper & "Train Hey Koshira"
      await tester.scrollUntilVisible(
        find.text('Voice & Speech Settings'),
        -260,
        scrollable: settingsScroll,
      );
      await tester.ensureVisible(find.text('Voice & Speech Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Voice & Speech Settings'));
      await tester.pumpAndSettle();
      final voiceScrollable = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.textContaining('Backend:'),
        220,
        scrollable: voiceScrollable,
      );
      expect(find.textContaining('Backend:'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Offline Whisper Speech Recognition (tiny.en int8)'),
        240,
        scrollable: voiceScrollable,
      );
      expect(
        find.text('Offline Whisper Speech Recognition (tiny.en int8)'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('train_hey_koshira_btn')),
        240,
        scrollable: voiceScrollable,
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('train_hey_koshira_btn')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('train_hey_koshira_btn')));
      await tester.pumpAndSettle();
      expect(find.byType(WakeWordCalibrationScreen), findsOneWidget);
      expect(find.text('Wake Phrase 1 of 3 · Normal Voice'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Settings -> OEM Battery-Kill Guard screen
      await tester.ensureVisible(
        find.text('Battery & Background Reliability'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Battery & Background Reliability'));
      await tester.pumpAndSettle();
      expect(find.byType(BatteryGuardScreen), findsOneWidget);
      expect(find.text('Google Pixel (Android 14–16)'), findsOneWidget);
      expect(find.text('Samsung Galaxy (One UI)'), findsOneWidget);
    });

    testWidgets('TodoWizardScreen starts 100% empty with zero preloaded tasks or subtasks', (
      WidgetTester tester,
    ) async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      await tester.pumpWidget(
        ChangeNotifierProvider<AuraProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: AuraTheme.build(
              atmosphere: AuraAtmosphere.dawnLavender,
              brightness: Brightness.dark,
              useGoogleFonts: false,
            ),
            home: const TodoWizardScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Finish research paper'), findsNothing);
      final goalField = tester.widget<TextField>(
        find.byKey(const ValueKey('wizard_goal_input')),
      );
      expect(goalField.controller?.text ?? '', isEmpty);

      // Enter user's own task and advance to Step 3 -> strictly 0 prefilled subtasks
      await tester.enterText(
        find.byKey(const ValueKey('wizard_goal_input')),
        'My Own Task',
      );
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Step 3 · Your Subtasks (0)'), findsOneWidget);
      provider.dispose();
    });
  });

  group('Koshira v5.2.0 — VAD 1.2s Auto-Stop, Native Device Calendar + .ics Coexistence & Restricted Settings Helper', () {
    test('AutoVadController transitions through armed -> speaking -> silencePending -> resume -> 1.2s autoStopFinal', () {
      final vad = AutoVadController(
        baseSpeechRmsThreshold: 0.025,
        silenceDurationMs: 1200,
        minSpeechMs: 160,
      );
      expect(vad.phase, VadPhase.idle);

      vad.arm();
      expect(vad.phase, VadPhase.armed);

      // Quiet ambient noise stays armed and updates noise floor
      expect(vad.processChunk(rms: 0.005, chunkDurationMs: 100), VadEvent.none);
      expect(vad.phase, VadPhase.armed);

      // Sustained speech onset >= 160ms transitions armed -> speaking
      expect(vad.processChunk(rms: 0.09, chunkDurationMs: 100), VadEvent.none);
      expect(
        vad.processChunk(rms: 0.11, chunkDurationMs: 100),
        VadEvent.speechStarted,
      );
      expect(vad.phase, VadPhase.speaking);

      // Brief pause (400ms < 1200ms) enters silencePending, then speech resumes cleanly
      expect(vad.processChunk(rms: 0.004, chunkDurationMs: 400), VadEvent.none);
      expect(vad.phase, VadPhase.silencePending);
      expect(vad.processChunk(rms: 0.10, chunkDurationMs: 100), VadEvent.none);
      expect(vad.phase, VadPhase.speaking);
      expect(vad.silenceMs, 0);

      // Now sustain silence for 1200ms -> emits partial decode at 600ms (NOT autoStop yet), then autoStopFinal at 1200ms!
      expect(
        vad.processChunk(rms: 0.003, chunkDurationMs: 600),
        VadEvent.requestPartialDecode,
      );
      expect(vad.phase, VadPhase.silencePending);
      expect(
        vad.processChunk(rms: 0.003, chunkDurationMs: 600),
        VadEvent.autoStopFinal,
      );
      expect(vad.phase, VadPhase.finalizing);

      // Sensitivity mapping: higher sensitivity yields lower RMS threshold
      expect(
        AutoVadController.thresholdFromSensitivity(0.9),
        lessThan(AutoVadController.thresholdFromSensitivity(0.1)),
      );
    });

    test('KoshiraVadVoiceSession auto-stops after 1.2s silence and decodes trimmed buffer via Offline Whisper', () async {
      final ctrl = StreamController<Uint8List>();
      final fakeSource = _FakePcmAudioSource(ctrl.stream);
      Float32List? receivedAudio;
      final whisper = WhisperSttService(
        testTranscribeOverride: (samples) async {
          receivedAudio = samples;
          return const WhisperTranscriptResult(
            success: true,
            text: 'Hey Koshira add task review telescope calibration',
            inferenceMs: 42,
          );
        },
      );

      final session = KoshiraVadVoiceSession(
        whisper: whisper,
        audioSource: fakeSource,
      );
      final captureFuture = session.captureAndTranscribe(
        calibration: const VoiceCalibrationProfile(sensitivity: 0.6),
        silenceAutoStopMs: 1200,
      );

      Uint8List makePcmFrame(int amplitude, int samplesCount) {
        final bd = ByteData(samplesCount * 2);
        for (int i = 0; i < samplesCount; i++) {
          bd.setInt16(i * 2, i.isEven ? amplitude : -amplitude, Endian.little);
        }
        return bd.buffer.asUint8List();
      }

      // 100ms ambient pre-roll + 300ms loud speech + 1200ms silence -> auto-stop!
      ctrl.add(makePcmFrame(120, 1600));
      ctrl.add(makePcmFrame(10000, 1600));
      ctrl.add(makePcmFrame(11000, 1600));
      ctrl.add(makePcmFrame(9500, 1600));
      for (int i = 0; i < 12; i++) {
        ctrl.add(makePcmFrame(80, 1600));
      }

      final result = await captureFuture;
      await ctrl.close();

      expect(result.usedWhisper, isTrue);
      expect(result.transcript, contains('review telescope calibration'));
      expect(receivedAudio, isNotNull);
      expect(receivedAudio!.length, greaterThanOrEqualTo(2400));
      expect(fakeSource.stopped, isTrue);
    });

    test('DeviceCalendarService maps Google/Outlook/Local phone calendars and coexists cleanly with .ics and Koshira-owned events', () {
      final startMs = DateTime(2026, 12, 25, 10, 0).millisecondsSinceEpoch;
      final endMs = DateTime(2026, 12, 25, 11, 0).millisecondsSinceEpoch;

      final googleDev = DeviceCalendarService.mapRawEventToCalendarEvent({
        'id': '1_101_$startMs',
        'calendarId': '1',
        'calendarName': 'Personal Gmail',
        'accountType': 'com.google',
        'title': 'Observatory Standup',
        'location': 'Room 204',
        'startMs': startMs,
        'endMs': endMs,
        'allDay': false,
      });
      final outlookDev = DeviceCalendarService.mapRawEventToCalendarEvent({
        'id': '2_202_$startMs',
        'calendarId': '2',
        'calendarName': 'University Work',
        'accountType': 'com.microsoft.office.outlook',
        'title': 'Faculty Seminar',
        'startMs': startMs,
        'endMs': endMs,
      });

      expect(googleDev.source, TaskSource.google);
      expect(googleDev.isDeviceCalendar, isTrue);
      expect(googleDev.isReadOnly, isTrue);
      expect(googleDev.isKoshiraOwned, isFalse);
      expect(googleDev.calendarName, 'Personal Gmail');

      expect(outlookDev.source, TaskSource.outlook);
      expect(outlookDev.isDeviceCalendar, isTrue);

      // Coexistence check: merge preserves Koshira-owned local event AND .ics event while refreshing device calendar events
      final koshiraOwn = CalendarEvent(
        id: 'local_1',
        title: 'Koshira Own Writing Block',
        startTime: DateTime(2026, 12, 25, 14, 0),
        endTime: DateTime(2026, 12, 25, 15, 0),
        source: TaskSource.local,
      );
      final icsEvent = IcsImportService.parseIcs(
        '''BEGIN:VCALENDAR
BEGIN:VEVENT
UID:ics-520@koshira
SUMMARY:ICS Holiday Feed
DTSTART:20261225T090000
DTEND:20261225T093000
END:VEVENT
END:VCALENDAR''',
        source: TaskSource.google,
        feedUrl: 'https://example.com/basic.ics',
      ).first;
      final staleDev = DeviceCalendarService.mapRawEventToCalendarEvent({
        'id': 'old_999',
        'calendarName': 'Old Cal',
        'accountType': 'local',
        'title': 'Stale Removed Event',
        'startMs': startMs,
        'endMs': endMs,
      });

      final merged = DeviceCalendarService.mergeWithExisting(
        existing: [koshiraOwn, icsEvent, staleDev],
        incomingDeviceEvents: [googleDev, outlookDev],
      );

      expect(merged.any((e) => e.id == 'local_1' && e.isKoshiraOwned), isTrue);
      expect(merged.any((e) => e.title == 'ICS Holiday Feed' && e.isReadOnly && !e.isDeviceCalendar), isTrue);
      expect(merged.any((e) => e.title == 'Observatory Standup' && e.isDeviceCalendar), isTrue);
      expect(merged.any((e) => e.title == 'Faculty Seminar' && e.isDeviceCalendar), isTrue);
      expect(merged.any((e) => e.title == 'Stale Removed Event'), isFalse);
    });

    test('RestrictedSettingsPermissionTracker detects denied Overlay, Accessibility & Device Admin on resume and clears cleanly when granted', () {
      final tracker = RestrictedSettingsPermissionTracker();

      // 1. Overlay requested, user returns with overlay still denied -> surfaces helper!
      tracker.markPermissionRequested(AndroidRestrictedPermission.overlay);
      expect(
        tracker.handleResumePermissions(
          const NativeOverlayPermissions(overlayGranted: false),
        ),
        AndroidRestrictedPermission.overlay,
      );
      // Pending cleared so it won't re-trigger on next resume
      expect(
        tracker.handleResumePermissions(
          const NativeOverlayPermissions(overlayGranted: false),
        ),
        isNull,
      );

      // 2. Accessibility requested, user grants it -> returns null (no dialog!)
      tracker.markPermissionRequested(AndroidRestrictedPermission.accessibility);
      expect(
        tracker.handleResumePermissions(
          const NativeOverlayPermissions(detoxAccessGranted: true),
        ),
        isNull,
      );

      // 3. Device Admin requested, user returns blocked -> surfaces helper!
      tracker.markPermissionRequested(AndroidRestrictedPermission.deviceAdmin);
      expect(
        tracker.handleResumePermissions(
          const NativeOverlayPermissions(deviceAdminActive: false),
        ),
        AndroidRestrictedPermission.deviceAdmin,
      );
    });

    testWidgets('RestrictedSettingsHelperDialog displays 2-step guide and triggers one-tap Open App Info', (
      WidgetTester tester,
    ) async {
      bool openedAppInfo = false;
      bool retriedToggle = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AuraTheme.build(
            atmosphere: AuraAtmosphere.dawnLavender,
            brightness: Brightness.dark,
            useGoogleFonts: false,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () => showRestrictedSettingsHelperDialog(
                    context,
                    permission: AndroidRestrictedPermission.accessibility,
                    onOpenAppInfo: () => openedAppInfo = true,
                    onRetryPermission: () => retriedToggle = true,
                  ),
                  child: const Text('Show Helper'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show Helper'));
      await tester.pumpAndSettle();

      expect(find.text('Allow Restricted Settings'), findsOneWidget);
      expect(find.textContaining('Allow restricted settings'), findsOneWidget);
      expect(find.byKey(const ValueKey('restricted_open_app_info_btn')), findsOneWidget);
      expect(find.byKey(const ValueKey('restricted_retry_toggle_btn')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('restricted_open_app_info_btn')));
      await tester.pumpAndSettle();
      expect(openedAppInfo, isTrue);
      expect(retriedToggle, isFalse);
    });
  });

  group('Unified Calendar-to-Task Integration & Nepali Bikram Sambat Calendar', () {
    test('projects Google, Outlook, Phone, Recurring & All-Day events into Task List with dedupe, update/cancel sync, local completion preservation & zero duplicate reminders', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      final now = DateTime(2026, 12, 25, 9, 0);

      final koshiraTask = TodoItem(
        id: 'local_task_1',
        title: 'Write Thesis Section 3',
        createdAt: now,
      );

      final googleEvt = CalendarEvent(
        id: 'g_100',
        title: 'Physics Research Meeting',
        location: 'Lab 4B',
        startTime: DateTime(2026, 12, 25, 10, 0),
        endTime: DateTime(2026, 12, 25, 11, 0),
        source: TaskSource.google,
        calendarName: 'Google Primary',
      );
      // Duplicate mirror of the exact same Google event coming from Phone Calendar -> MUST dedupe!
      final googlePhoneMirror = CalendarEvent(
        id: 'devcal_1_999',
        title: 'Physics Research Meeting',
        location: 'Lab 4B',
        startTime: DateTime(2026, 12, 25, 10, 0),
        endTime: DateTime(2026, 12, 25, 11, 0),
        source: TaskSource.google,
        isDeviceCalendar: true,
        isReadOnly: true,
        calendarName: 'Google Primary',
      );
      final outlookEvt = CalendarEvent(
        id: 'o_200',
        title: 'Doctor Appointment',
        location: 'City Clinic',
        startTime: DateTime(2026, 12, 25, 14, 0),
        endTime: DateTime(2026, 12, 25, 15, 0),
        source: TaskSource.outlook,
        calendarName: 'Outlook Personal',
      );
      final phoneEvt = CalendarEvent(
        id: 'devcal_3_300',
        title: 'Gym Session',
        startTime: DateTime(2026, 12, 25, 18, 0),
        endTime: DateTime(2026, 12, 25, 19, 0),
        source: TaskSource.local,
        isDeviceCalendar: true,
        isReadOnly: true,
        calendarName: 'Phone Local',
      );
      // Recurring instances + All-day multi-day event
      final recDay1 = CalendarEvent(
        id: 'rec_standup_1',
        title: 'Lab Standup',
        startTime: DateTime(2026, 12, 25, 9, 30),
        endTime: DateTime(2026, 12, 25, 9, 45),
        source: TaskSource.google,
      );
      final recDay2 = CalendarEvent(
        id: 'rec_standup_2',
        title: 'Lab Standup',
        startTime: DateTime(2026, 12, 26, 9, 30),
        endTime: DateTime(2026, 12, 26, 9, 45),
        source: TaskSource.google,
      );
      final allDayMulti = CalendarEvent(
        id: 'allday_conf',
        title: 'Astrophysics Winter Workshop',
        startTime: DateTime(2026, 12, 24),
        endTime: DateTime(2026, 12, 27),
        isAllDay: true,
        source: TaskSource.outlook,
      );

      // Initial sync
      final synced1 = CalendarTaskSyncEngine.reconcile(
        existingTodos: [koshiraTask],
        calendarEvents: [
          googleEvt,
          googlePhoneMirror,
          outlookEvt,
          phoneEvt,
          recDay1,
          recDay2,
          allDayMulti,
        ],
        now: now,
      );

      // Ordinary Koshira task untouched + 6 unique calendar tasks (mirror deduplicated!)
      expect(synced1.length, 7);
      expect(synced1.any((t) => t.id == 'local_task_1' && !t.isCalendarDerived), isTrue);
      expect(
        synced1.where((t) => t.title == 'Physics Research Meeting').length,
        1,
      );
      expect(synced1.any((t) => t.title == 'Doctor Appointment' && t.source == TaskSource.outlook), isTrue);
      expect(synced1.any((t) => t.title == 'Gym Session' && t.calendarLink?.provider == 'phone'), isTrue);
      expect(synced1.where((t) => t.title == 'Lab Standup').length, 2);
      final allDayTask = synced1.firstWhere((t) => t.title == 'Astrophysics Winter Workshop');
      expect(allDayTask.calendarLink?.isAllDay, isTrue);
      expect(allDayTask.inMyDay, isTrue);

      // Repeated sync never duplicates
      final syncedAgain = CalendarTaskSyncEngine.reconcile(
        existingTodos: synced1,
        calendarEvents: [
          googleEvt,
          googlePhoneMirror,
          outlookEvt,
          phoneEvt,
          recDay1,
          recDay2,
          allDayMulti,
        ],
        now: now,
      );
      expect(syncedAgain.length, 7);

      // User marks Physics Research Meeting completed + adds personal notes locally
      final withLocalDone = syncedAgain.map((t) {
        if (t.title == 'Physics Research Meeting') {
          return t.copyWith(
            isCompleted: true,
            completedAt: now,
            notes: 'Bring NGC 253 calibration plots',
            priority: TaskPriority.high,
          );
        }
        return t;
      }).toList();

      // Now event is rescheduled to 11:30 AM AND Doctor Appointment is canceled!
      final rescheduledGoogle = googleEvt.copyWith(
        startTime: DateTime(2026, 12, 25, 11, 30),
        endTime: DateTime(2026, 12, 25, 12, 30),
        location: 'Room 501',
      );
      final syncedAfterChanges = CalendarTaskSyncEngine.reconcile(
        existingTodos: withLocalDone,
        calendarEvents: [rescheduledGoogle, phoneEvt, recDay1, recDay2, allDayMulti],
        now: now,
      );

      // Canceled Doctor Appointment removed; rescheduled Physics Meeting updated WITH local completion & notes preserved!
      expect(syncedAfterChanges.any((t) => t.title == 'Doctor Appointment'), isFalse);
      final updatedPhysics = syncedAfterChanges.firstWhere(
        (t) => t.title == 'Physics Research Meeting',
      );
      expect(updatedPhysics.dueDate, DateTime(2026, 12, 25, 11, 30));
      expect(updatedPhysics.calendarLink?.location, 'Room 501');
      expect(updatedPhysics.isCompleted, isTrue);
      expect(updatedPhysics.notes, 'Bring NGC 253 calibration plots');
      expect(updatedPhysics.priority, TaskPriority.high);

      // Reminder deduplication: calendar-derived tasks with external reminders do NOT create duplicate Koshira task reminders
      final reminders = ReminderService.syncSmartReminders(
        existing: const [],
        todos: syncedAfterChanges,
        events: [rescheduledGoogle, phoneEvt],
        habits: const [],
        alarms: const [],
        quietHours: const QuietHoursConfig(enabled: false),
        now: now,
      );
      expect(
        reminders.any((r) => r.linkedEntityId == 'task_${updatedPhysics.id}'),
        isFalse,
      );

      // Provider-level verification: completing linked task does NOT delete original CalendarEvent,
      // and disabling "Show calendar events in task list" hides from task views while keeping Schedule intact!
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      await provider.addCalendarEvent(
        title: 'Department Colloquium',
        startTime: DateTime(2026, 12, 25, 15, 0),
        endTime: DateTime(2026, 12, 25, 16, 0),
        source: TaskSource.google,
      );
      expect(provider.googleCalendarTodos.length, 1);
      final linkedId = provider.googleCalendarTodos.first.id;
      await provider.toggleTodoCompleted(linkedId);
      expect(provider.googleCalendarTodos.first.isCompleted, isTrue);
      expect(provider.events.any((e) => e.title == 'Department Colloquium'), isTrue);

      await provider.setShowCalendarEventsInTasks(false);
      expect(provider.visibleTodos.any((t) => t.id == linkedId), isFalse);
      expect(provider.events.any((e) => e.title == 'Department Colloquium'), isTrue);
      await provider.setShowCalendarEventsInTasks(true);
      expect(provider.visibleTodos.any((t) => t.id == linkedId), isTrue);
      provider.dispose();
    });

    test('NepaliCalendarService performs accurate bidirectional AD <-> BS conversion, month/year boundaries, Nepali numerals & range validation', () {
      // 1. Nepali New Year 2083 BS = 1 Baisakh 2083 = April 14, 2026 (Tuesday)
      final nyBs = NepaliCalendarService.tryAdToBs(DateTime(2026, 4, 14));
      expect(nyBs.isSupported, isTrue);
      expect(nyBs.value!.year, 2083);
      expect(nyBs.value!.month, 1);
      expect(nyBs.value!.day, 1);
      expect(nyBs.value!.monthNepali, 'बैशाख');
      expect(nyBs.value!.dartWeekday, DateTime.tuesday);

      // Day before Nepali New Year 2083 = last day of Chaitra 2082 BS (year boundary!)
      final yearEndBs = NepaliCalendarService.tryAdToBs(DateTime(2026, 4, 13));
      expect(yearEndBs.isSupported, isTrue);
      expect(yearEndBs.value!.year, 2082);
      expect(yearEndBs.value!.month, 12);
      expect(
        yearEndBs.value!.day,
        NepaliCalendarService.daysInBsMonth(2082, 12),
      );

      // 2. Reverse conversion BS -> AD round-trip across key 2083 BS dates
      final dashainAd = NepaliCalendarService.tryBsToAd(2083, 7, 4);
      expect(dashainAd.isSupported, isTrue);
      expect(dashainAd.value, DateTime(2026, 10, 21));

      final magheAd = NepaliCalendarService.tryBsToAd(2083, 10, 1);
      expect(magheAd.isSupported, isTrue);
      expect(magheAd.value, DateTime(2027, 1, 15));

      // 3. Exact 12 Nepali month names & Devanagari numeral conversion
      expect(NepaliCalendarService.nepaliMonthNames.length, 12);
      expect(NepaliCalendarService.nepaliMonthNames.first, 'बैशाख');
      expect(NepaliCalendarService.nepaliMonthNames.last, 'चैत');
      expect(NepaliCalendarService.toNepaliDigits('2083'), '२०८३');

      // 4. Invalid day & out-of-range year validation (never approximates!)
      expect(NepaliCalendarService.tryBsToAd(2083, 1, 35).isSupported, isFalse);
      expect(
        NepaliCalendarService.tryBsToAd(
          NepaliCalendarService.maxSupportedBsYear + 1,
          1,
          1,
        ).isSupported,
        isFalse,
      );
      expect(
        NepaliCalendarService.tryBsToAd(
          NepaliCalendarService.minSupportedBsYear - 1,
          1,
          1,
        ).isSupported,
        isFalse,
      );
      expect(NepaliCalendarService.tryAdToBs(DateTime(1850, 1, 1)).isSupported, isFalse);

      // 5. Display modes: Gregorian Only, Nepali Only, Dual
      final d = DateTime(2026, 10, 21);
      final adOnly = NepaliCalendarService.formatDateForPrefs(
        d,
        const NepaliCalendarPrefs(displayMode: CalendarDisplayMode.gregorianOnly),
      );
      final bsOnly = NepaliCalendarService.formatDateForPrefs(
        d,
        const NepaliCalendarPrefs(
          displayMode: CalendarDisplayMode.nepaliOnly,
          useNepaliNumerals: true,
        ),
      );
      final dual = NepaliCalendarService.formatDateForPrefs(
        d,
        const NepaliCalendarPrefs(
          displayMode: CalendarDisplayMode.dual,
          useNepaliNumerals: true,
        ),
      );
      expect(adOnly, isNot(contains('कार्तिक')));
      expect(bsOnly, contains('कार्तिक'));
      expect(bsOnly, contains('२०८३'));
      expect(dual, contains('Oct 21'));
      expect(dual, contains('कार्तिक'));
    });

    test('NepaliFestivalsDatabase contains source-verified 2083 BS festivals, categories & opt-in reminders without auto-enabling all', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});

      // Verified 2083 BS festival checks
      final dashain = NepaliFestivalsDatabase.festivalsForAdDate(DateTime(2026, 10, 21));
      expect(dashain.length, 1);
      expect(dashain.first.name, contains('Vijaya Dashami'));
      expect(dashain.first.category, NepaliHolidayCategory.nationalHoliday);
      expect(dashain.first.verified, isTrue);
      expect(dashain.first.source, contains('Nepal Rajpatra'));

      final gaiJatra = NepaliFestivalsDatabase.festivalsForAdDate(DateTime(2026, 8, 29));
      expect(gaiJatra.first.name, 'Gai Jatra');
      expect(gaiJatra.first.category, NepaliHolidayCategory.regionalHoliday);

      final nepalSambat = NepaliFestivalsDatabase.festivalsForAdDate(DateTime(2026, 11, 10));
      expect(nepalSambat.first.name, contains('Nepal Sambat 1147'));

      final holiHill = NepaliFestivalsDatabase.festivalsForAdDate(DateTime(2027, 3, 21));
      final holiTerai = NepaliFestivalsDatabase.festivalsForAdDate(DateTime(2027, 3, 22));
      expect(holiHill.first.category, NepaliHolidayCategory.regionalHoliday);
      expect(holiTerai.first.category, NepaliHolidayCategory.regionalHoliday);

      // Future unannounced year (2085 BS) marks solar New Year transparently as unconfirmed!
      final ny2085Ad = NepaliCalendarService.tryBsToAd(2085, 1, 1).value!;
      final futureObs = NepaliFestivalsDatabase.festivalsForAdDate(ny2085Ad);
      expect(futureObs.length, 1);
      expect(futureObs.first.verified, isFalse);

      // Opt-in festival reminders: none enabled by default, enabling Dashain creates 1 reminder, disabling removes it!
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      expect(provider.nepaliCalendarPrefs.enabledFestivalReminderIds, isEmpty);
      expect(
        provider.reminders.where((r) => (r.linkedEntityId ?? '').startsWith('np_fest_')),
        isEmpty,
      );

      await provider.toggleNepaliFestivalReminder('np_2083_tamu_lhosar');
      expect(
        provider.nepaliCalendarPrefs.enabledFestivalReminderIds,
        contains('np_2083_tamu_lhosar'),
      );
      expect(
        provider.reminders.where((r) => r.linkedEntityId == 'np_fest_np_2083_tamu_lhosar').length,
        1,
      );

      // Calling toggle again disables & cleans up reminder cleanly
      await provider.toggleNepaliFestivalReminder('np_2083_tamu_lhosar');
      expect(
        provider.reminders.where((r) => r.linkedEntityId == 'np_fest_np_2083_tamu_lhosar'),
        isEmpty,
      );
      provider.dispose();
    });

    testWidgets('Dual AD/BS Date Picker converts BS date selection into standard Gregorian DateTime', (
      WidgetTester tester,
    ) async {
      DateTime? picked;
      await tester.pumpWidget(
        MaterialApp(
          theme: AuraTheme.build(
            atmosphere: AuraAtmosphere.dawnLavender,
            brightness: Brightness.dark,
            useGoogleFonts: false,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: FilledButton(
                  onPressed: () async {
                    picked = await showKoshiraDatePicker(
                      context: context,
                      initialDate: DateTime(2026, 4, 14),
                      prefs: const NepaliCalendarPrefs(
                        displayMode: CalendarDisplayMode.dual,
                      ),
                      startInNepali: true,
                    );
                  },
                  child: const Text('Pick BS Date'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Pick BS Date'));
      await tester.pumpAndSettle();

      expect(find.text('Nepali (BS)'), findsOneWidget);
      expect(find.textContaining('April 14, 2026'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('koshira_date_picker_confirm')));
      await tester.pumpAndSettle();

      expect(picked, DateTime(2026, 4, 14));
    });
  });

  group('v5.4.0 Appearance Overhaul, AMOLED Research Mode, Privacy Sync, Banners & Nepali Patro', () {
    test('curated siwakotiutsav.com.np palettes render distinct Classic/Dark tokens and retain palette under ThemeMode.system', () async {
      expect(AuraAtmosphereX.curatedPalettes.length, 10);
      for (final p in AuraAtmosphereX.curatedPalettes) {
        final light = AuraTheme.paletteFor(p, Brightness.light);
        final dark = AuraTheme.paletteFor(p, Brightness.dark);
        expect(light.scaffoldBackground, isNot(equals(dark.scaffoldBackground)));
        expect(light.textStrong, isNot(equals(light.scaffoldBackground)));
        expect(dark.textStrong, isNot(equals(dark.scaffoldBackground)));
      }
      // Classic palette matches siwakotiutsav.com.np KU Blue & Crimson
      final classicLight =
          AuraTheme.paletteFor(AuraAtmosphere.classic, Brightness.light);
      expect(classicLight.primaryAccent, const Color(0xFF0051BA));
      expect(classicLight.secondaryAccent, const Color(0xFFE8000D));

      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      await provider.setManualAtmosphere(AuraAtmosphere.forest);
      await provider.setThemeMode(ThemeMode.system);
      expect(provider.themeMode, ThemeMode.system);
      expect(provider.activeAtmosphere, AuraAtmosphere.forest);
      provider.dispose();
    });

    testWidgets('Research Mode AMOLED screen uses pure #000000, auto-fades controls after 5s, reveals on tap, and pixel-shifts', (
      WidgetTester tester,
    ) async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            theme: AuraTheme.build(
              atmosphere: AuraAtmosphere.classic,
              brightness: Brightness.dark,
              useGoogleFonts: false,
            ),
            home: const FocusFullscreenScreen(
              controlsFadeDelay: Duration(seconds: 5),
              pixelShiftInterval: Duration(seconds: 10),
            ),
          ),
        ),
      );
      await tester.pump();

      // Pure true-black #000000 AMOLED canvas
      final canvas = tester.widget<Material>(
        find.byKey(const ValueKey('research_amoled_canvas')),
      );
      expect(canvas.color, const Color(0xFF000000));
      expect(find.textContaining('RESEARCH MODE'), findsOneWidget);

      // Controls visible initially
      AnimatedOpacity controlsOpacity() => tester.widget<AnimatedOpacity>(
            find.byKey(const ValueKey('research_controls_opacity')),
          );
      expect(controlsOpacity().opacity, 1.0);

      // After 5 seconds of inactivity, controls auto-fade to 0.0
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 500));
      expect(controlsOpacity().opacity, 0.0);

      // Tap anywhere reveals controls immediately
      await tester.tap(find.byKey(const ValueKey('research_amoled_tap_surface')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(controlsOpacity().opacity, 1.0);

      // After pixelShiftInterval (10s), pixel shift transform moves from Offset.zero
      Transform shiftLayer() => tester.widget<Transform>(
            find.byKey(const ValueKey('research_pixel_shift_layer')),
          );
      final initialTx = shiftLayer().transform.getTranslation();
      await tester.pump(const Duration(seconds: 10));
      final shiftedTx = shiftLayer().transform.getTranslation();
      expect(
        shiftedTx.x != initialTx.x || shiftedTx.y != initialTx.y,
        isTrue,
      );

      provider.dispose();
    });

    test('Same-Wi-Fi LAN Sync: authenticated encryption, mDNS codec, unpaired 401 rejection, PIN pairing & UUID/timestamp merge', () async {
      // 1. Authenticated encryption & tamper rejection
      final secret = LocalSyncCrypto.generateSharedSecretHex();
      expect(secret.length, 64);
      final env = LocalSyncCrypto.encryptPayload(
        plaintextJson: '{"hello":"koshira"}',
        sharedSecretHex: secret,
        senderDeviceId: 'dev-a',
      );
      expect(
        LocalSyncCrypto.decryptPayload(envelope: env, sharedSecretHex: secret),
        '{"hello":"koshira"}',
      );
      final tampered = Map<String, dynamic>.from(env)..['ciphertext'] = 'AAAA';
      expect(
        LocalSyncCrypto.decryptPayload(
          envelope: tampered,
          sharedSecretHex: secret,
        ),
        isNull,
      );

      // 2. mDNS announcement packet encode/decode round-trip
      final pkt = LanSyncService.buildMdnsAnnouncementPacket(
        deviceId: 'dev-alpha',
        deviceName: 'Pixel 10 Pro',
        fingerprint: LocalSyncCrypto.computeDeviceFingerprint('dev-alpha'),
        port: 54321,
      );
      final parsedPeer =
          LanSyncService.parseMdnsAnnouncementPacket(pkt, '192.168.1.50');
      expect(parsedPeer, isNotNull);
      expect(parsedPeer!.deviceId, 'dev-alpha');
      expect(parsedPeer.deviceName, 'Pixel 10 Pro');
      expect(parsedPeer.port, 54321);

      // 3. Real loopback LAN pairing + unpaired rejection + encrypted merge
      // (Temporarily clear TestWidgetsFlutterBinding's HTTP 400 interceptor for loopback test)
      final prevHttpOverrides = HttpOverrides.current;
      HttpOverrides.global = null;
      try {
        final storageA = SecureKeyStorage();
        final storageB = SecureKeyStorage();
        final lanA = LanSyncService(secureStorage: storageA);
        final lanB = LanSyncService(secureStorage: storageB);

        var snapA = <String, dynamic>{
          'updatedAt': '2026-12-28T10:00:00.000',
          'todos': [
            {
              'id': 'todo-a',
              'title': 'From Laptop',
              'createdAt': '2026-12-28T10:00:00.000',
              'isCompleted': false,
            },
          ],
          'habits': [
            {
              'id': 'h1',
              'title': 'Walk',
              'iconName': 'walk',
              'completedDateKeys': ['2026-12-27'],
            },
          ],
        };
        var snapB = <String, dynamic>{
          'updatedAt': '2026-12-28T10:05:00.000',
          'todos': [
            {
              'id': 'todo-b',
              'title': 'From Phone',
              'createdAt': '2026-12-28T10:05:00.000',
              'isCompleted': false,
            },
          ],
          'habits': [
            {
              'id': 'h1',
              'title': 'Walk',
              'iconName': 'walk',
              'completedDateKeys': ['2026-12-28'],
            },
          ],
        };

        var cfgA = LanSyncConfig(
          deviceId: 'dev-a',
          deviceName: 'Laptop A',
          deviceFingerprint: LocalSyncCrypto.computeDeviceFingerprint('dev-a'),
        );
        var cfgB = LanSyncConfig(
          deviceId: 'dev-b',
          deviceName: 'Phone B',
          deviceFingerprint: LocalSyncCrypto.computeDeviceFingerprint('dev-b'),
        );

        await lanA.start(
          config: cfgA,
          getSnapshot: () => snapA,
          applyMergedSnapshot: (m) async => snapA = m,
          onPeerPaired: (peer, _) async {
            cfgA = cfgA.copyWith(pairedDevices: [peer]);
            lanA.updateConfig(cfgA);
          },
          loopbackOnly: true,
          enableMdns: false,
        );
        await lanB.start(
          config: cfgB,
          getSnapshot: () => snapB,
          applyMergedSnapshot: (m) async => snapB = m,
          onPeerPaired: (peer, _) async {
            cfgB = cfgB.copyWith(pairedDevices: [peer]);
            lanB.updateConfig(cfgB);
          },
          loopbackOnly: true,
          enableMdns: false,
        );

        try {
          // Unpaired sync MUST be rejected automatically with HTTP 401
          final unauthorizedResp = await http.post(
            Uri.http('127.0.0.1:${lanA.listeningPort}', '/koshira/sync'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'v': 1,
              'senderId': 'stranger-device',
              'nonce': '0' * 32,
              'ciphertext': 'AAAA',
              'mac': '0' * 64,
            }),
          );
          expect(unauthorizedResp.statusCode, 401);

          // Start pairing window on A -> wrong PIN fails
          final pin = lanA.startPairingSession();
          final wrongPin = pin == '123456' ? '654321' : '123456';
          final badPair = await lanB.pairWithPeer(
            host: '127.0.0.1',
            port: lanA.listeningPort,
            pin: wrongPin,
          );
          expect(badPair.ok, isFalse);

          // Valid PIN pairs both devices securely and stores secret in SecureKeyStorage
          final goodPair = await lanB.pairWithPeer(
            host: '127.0.0.1',
            port: lanA.listeningPort,
            pin: pin,
          );
          expect(goodPair.ok, isTrue);
          expect(await storageA.readLanPeerSecret('dev-b'), hasLength(64));
          expect(await storageB.readLanPeerSecret('dev-a'), hasLength(64));

          // Encrypted sync merges tasks & habit streaks from BOTH devices!
          final syncRes = await lanB.syncWithPairedPeer(goodPair.peer!);
          expect(syncRes.ok, isTrue);
          final mergedTodoIdsA =
              (snapA['todos'] as List).map((e) => (e as Map)['id']).toSet();
          final mergedTodoIdsB =
              (snapB['todos'] as List).map((e) => (e as Map)['id']).toSet();
          expect(mergedTodoIdsA, containsAll(['todo-a', 'todo-b']));
          expect(mergedTodoIdsB, containsAll(['todo-a', 'todo-b']));
          final mergedHabitKeys =
              ((snapB['habits'] as List).first as Map)['completedDateKeys']
                  as List;
          expect(mergedHabitKeys, containsAll(['2026-12-27', '2026-12-28']));
        } finally {
          await lanA.stop();
          await lanB.stop();
        }
      } finally {
        HttpOverrides.global = prevHttpOverrides;
      }
    });

    test('OneDrive / Shared Folder FileSyncService performs atomic writes and merges remote updates cleanly', () async {
      final tmpDir = await Directory.systemTemp.createTemp('koshira_file_sync_');
      final syncPath = '${tmpDir.path}${Platform.pathSeparator}koshira-sync.json';
      final service = FileSyncService();
      var localSnap = <String, dynamic>{
        'updatedAt': '2026-12-28T11:00:00.000',
        'todos': [
          {
            'id': 'local-1',
            'title': 'Local Thesis Draft',
            'createdAt': '2026-12-28T11:00:00.000',
          },
        ],
      };

      try {
        // Seed remote file representing another device's OneDrive write
        await FileSyncService.writeAtomically(
          syncPath,
          jsonEncode({
            'updatedAt': '2026-12-28T11:02:00.000',
            'todos': [
              {
                'id': 'remote-1',
                'title': 'Remote Lab Notes',
                'createdAt': '2026-12-28T11:02:00.000',
              },
            ],
          }),
        );

        await service.configure(
          config: FileSyncConfig(enabled: true, filePath: syncPath),
          getSnapshot: () => localSnap,
          applyMergedSnapshot: (m) async => localSnap = m,
        );

        final res = await service.syncNow();
        expect(res.ok, isTrue);
        expect(res.syncedAt, isNotNull);

        // Both tasks merged without loss
        final ids =
            (localSnap['todos'] as List).map((e) => (e as Map)['id']).toSet();
        expect(ids, containsAll(['local-1', 'remote-1']));

        // Atomic write left ZERO stray .tmp.* files
        final files = tmpDir.listSync().map((e) => e.path).toList();
        expect(files.where((p) => p.contains('.tmp.')), isEmpty);
        expect(File(syncPath).existsSync(), isTrue);

        // Direct merger check
        final direct = LocalSyncMerger.mergeSnapshots(
          local: localSnap,
          remote: {'updatedAt': '2026-12-28T11:05:00.000', 'todos': const []},
        );
        expect((direct['todos'] as List).length, 2);
      } finally {
        await service.stop();
        if (tmpDir.existsSync()) {
          await tmpDir.delete(recursive: true);
        }
      }
    });

    testWidgets('Google Sign-In removed from Welcome, Profile & Settings; Appearance Studio & Dismissible Sync Banners work cleanly', (
      WidgetTester tester,
    ) async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      // 1. Welcome wizard has zero "Sign In with Google" buttons
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            theme: AuraTheme.build(
              atmosphere: AuraAtmosphere.classic,
              brightness: Brightness.light,
              useGoogleFonts: false,
            ),
            home: const WelcomeSignInScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await provider.updateOnboardingProgress(
        const OnboardingProgress(currentStep: 2),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Sign In with Google'), findsNothing);
      expect(find.textContaining('Same-Wi-Fi Auto-Sync'), findsOneWidget);

      // 2. Profile sheet has zero "Sign In with Google" buttons
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            theme: AuraTheme.build(
              atmosphere: AuraAtmosphere.classic,
              brightness: Brightness.light,
              useGoogleFonts: false,
            ),
            home: Builder(
              builder: (ctx) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => showAccountProfileSheet(ctx),
                    child: const Text('Open Device Sheet'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open Device Sheet'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sign In with Google'), findsNothing);
      expect(find.textContaining('Same-Wi-Fi Auto-Sync'), findsOneWidget);

      // 3. Settings screen: Appearance Studio + Dismissible Sync Banner + Local/File Sync (zero Google Sign-In)
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            key: const ValueKey('settings_v54_app'),
            theme: AuraTheme.build(
              atmosphere: AuraAtmosphere.classic,
              brightness: Brightness.light,
              useGoogleFonts: false,
            ),
            home: const SettingsSyncScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Sign In with Google'), findsNothing);

      final settingsScroll = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('appearance_studio_card')),
        250,
        scrollable: settingsScroll,
      );
      expect(find.byKey(const ValueKey('appearance_live_preview')), findsOneWidget);

      // Tap Imperial palette swatch -> Apply button appears -> Apply updates provider!
      final imperialFinder = find.byKey(const ValueKey('palette_card_imperial'));
      await tester.scrollUntilVisible(
        imperialFinder,
        200,
        scrollable: settingsScroll,
      );
      await tester.ensureVisible(imperialFinder);
      await tester.pumpAndSettle();
      await tester.tap(imperialFinder);
      await tester.pumpAndSettle();
      final applyFinder = find.byKey(const ValueKey('apply_palette_btn'));
      await tester.ensureVisible(applyFinder);
      await tester.pumpAndSettle();
      await tester.tap(applyFinder);
      await tester.pumpAndSettle();
      expect(provider.activeAtmosphere, AuraAtmosphere.imperial);

      // Dismissible Sync Onboarding Banner disappears permanently when "Got it / Don't show again" is tapped
      final dismissFinder =
          find.byKey(const ValueKey('dismiss_sync_onboarding_banner_btn'));
      await tester.scrollUntilVisible(
        dismissFinder,
        250,
        scrollable: settingsScroll,
      );
      await tester.ensureVisible(dismissFinder);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('sync_onboarding_banner')), findsOneWidget);
      await tester.tap(dismissFinder);
      await tester.pumpAndSettle();
      expect(provider.syncOnboardingPrefs.dismissed, isTrue);
      expect(find.byKey(const ValueKey('sync_onboarding_banner')), findsNothing);

      provider.dispose();
    });

    testWidgets('Nepali Patro Calendar displays crisp grid, prominent BS header alongside AD, and muted-red Saturday/Holiday styling', (
      WidgetTester tester,
    ) async {
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: provider,
          child: MaterialApp(
            theme: AuraTheme.build(
              atmosphere: AuraAtmosphere.classic,
              brightness: Brightness.light,
              useGoogleFonts: false,
            ),
            home: const CalendarScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('nepali_patro_surface_card')), findsOneWidget);
      expect(find.byKey(const ValueKey('patro_header_primary')), findsOneWidget);
      expect(find.byKey(const ValueKey('patro_header_secondary')), findsOneWidget);
      expect(find.text('SAT'), findsOneWidget);
      expect(find.text('शनि'), findsOneWidget);

      // Verify SAT header text is styled in muted Nepali Patro red (#B91C1C in light mode)
      final satText = tester.widget<Text>(find.text('SAT'));
      expect(satText.style?.color, const Color(0xFFB91C1C));

      provider.dispose();
    });
  });
}

class _FakePcmAudioSource implements PcmAudioSource {
  final Stream<Uint8List> _stream;
  bool stopped = false;

  _FakePcmAudioSource(this._stream);

  @override
  bool get isSupported => true;

  @override
  Future<bool> hasPermission() async => true;

  @override
  Stream<Uint8List> startPcm16Stream({int sampleRate = 16000}) => _stream;

  @override
  Future<void> stop() async {
    stopped = true;
  }
}
