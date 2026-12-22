import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:auraday/main.dart';
import 'package:auraday/models/models.dart';
import 'package:auraday/screens/ai_assistant_screen.dart';
import 'package:auraday/screens/ai_voice_preferences_screen.dart';
import 'package:auraday/screens/dashboard_screen.dart';
import 'package:auraday/screens/focus_habits_screen.dart';
import 'package:auraday/screens/settings_sync_screen.dart';
import 'package:auraday/services/gemini_chat_service.dart';
import 'package:auraday/services/gemini_live_service.dart';
import 'package:auraday/services/google_cloud_sync_service.dart';
import 'package:auraday/services/ics_import_service.dart';
import 'package:auraday/services/koshira_voice_service.dart';
import 'package:auraday/services/morning_briefing_service.dart';
import 'package:auraday/services/natural_language_parser.dart';
import 'package:auraday/services/productivity_command_engine.dart';
import 'package:auraday/services/reminder_service.dart';
import 'package:auraday/services/speech_manager.dart';
import 'package:auraday/services/update_service.dart';
import 'package:auraday/services/weather_service.dart';
import 'package:auraday/state/aura_provider.dart';
import 'package:auraday/theme/aura_theme.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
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

  group('Morning Briefing Notification, Weather & ICS Import', () {
    test('composes structured Morning Briefing with weather, meetings, tasks, habits, focus & overdue counts', () {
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
      expect(text, contains('Physics meeting at 10:00 AM'));
      expect(text, contains('Submit lab grading'));
      expect(text, contains('Habit Reminders:'));
      expect(text, contains('Focus Session Suggestion:'));
      expect(text, contains('You have 2 pending tasks and 1 overdue task.'));
    });

    test('parses RFC 5545 .ics calendar events accurately', () {
      const sampleIcs = '''BEGIN:VCALENDAR
BEGIN:VEVENT
SUMMARY:Algorithms Lecture
DTSTART:20261215T100000
DTEND:20261215T113000
LOCATION:Hall 101
END:VEVENT
END:VCALENDAR''';
      final parsed = IcsImportService.parseIcs(sampleIcs);
      expect(parsed.length, 1);
      expect(parsed.first.title, 'Algorithms Lecture');
      expect(parsed.first.location, 'Hall 101');
      expect(parsed.first.startTime, DateTime(2026, 12, 15, 10, 0));
    });
  });

  group('v4.5.0 Gemini Live (BYOK), Device Voice Fallback & Secure Key Storage', () {
    test('ranks natural/enhanced OS voices above legacy voices', () {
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
    });

    test('wraps 24kHz PCM into valid WAV, excludes API key from plaintext JSON, and auto-falls back to Device Voice when Gemini key is missing', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});

      // 0. v4.5.1 Gemini Live WebSocket URI & API key sanitization / masking
      const dirtyKey = '  "AIzaSyDemoTestKey9876543210#fragment"  ';
      final cleanKey = GeminiLiveService.sanitizeApiKey(dirtyKey);
      expect(cleanKey, 'AIzaSyDemoTestKey9876543210');

      final wsUri = GeminiLiveService.buildWebSocketUri(dirtyKey);
      expect(wsUri.scheme, 'wss');
      expect(wsUri.hasPort, isFalse);
      expect(
        wsUri.toString(),
        'wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key=AIzaSyDemoTestKey9876543210',
      );
      expect(wsUri.toString().contains(':0'), isFalse);
      expect(wsUri.toString().contains('#'), isFalse);
      expect(wsUri.toString().startsWith('https://'), isFalse);

      final maskedErr = GeminiLiveService.sanitizeErrorMessage(
        "Connection to 'https://generativelanguage.googleapis.com/ws?key=AIzaSyDemoTestKey9876543210' failed",
        apiKey: cleanKey,
      );
      expect(maskedErr.contains('AIzaSyDemoTestKey9876543210'), isFalse);
      expect(maskedErr, contains('...3210'));

      // 1. PCM -> WAV container header verification
      final fakePcm = Uint8List.fromList(List<int>.filled(480, 0));
      final wav = GeminiLiveService.wrapPcm16AsWav(fakePcm, sampleRate: 24000);
      expect(String.fromCharCodes(wav.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(wav.sublist(8, 12)), 'WAVE');
      expect(wav.length, 44 + fakePcm.length);

      // 2. AiSettings.toJson() must NEVER serialize the Gemini API key into plaintext prefs
      const settingsWithKey = AiSettings(
        provider: AiProviderType.gemini,
        model: 'gemini-2.5-flash',
        geminiApiKey: 'TEST_SECRET_DO_NOT_SERIALIZE',
      );
      final json = settingsWithKey.toJson();
      expect(json.containsKey('geminiApiKey'), isFalse);
      expect(AiProviderType.values, [AiProviderType.gemini]);

      // 3. Legacy v4.1.x/v4.5.0 prefs safely migrate to Device Voice & quiet-by-default toggles
      final migrated = KoshiraVoiceSettings.fromJson({
        'voiceType': 'koshiraFemaleAfHeart',
        'voiceChoice': 'bestFemale',
        'speakMorningBriefing': true,
        'speakResearchAnnouncements': true,
        'speakTaskReminders': true,
      });
      expect(migrated.voiceType, KoshiraVoiceType.deviceVoice);
      expect(migrated.speakMorningBriefing, isFalse);
      expect(migrated.speakResearchAnnouncements, isFalse);
      expect(migrated.speakTaskReminders, isFalse);
      expect(migrated.speechPolicyVersion, KoshiraVoiceSettings.currentSpeechPolicyVersion);

      // 4. Gemini Live BYOK selected with no API key -> clean error & automatic fallback to Device Voice
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      expect(provider.voicePrefs.voiceType, KoshiraVoiceType.deviceVoice);

      await provider.setVoiceType(KoshiraVoiceType.geminiLiveByok);
      await provider.speakText('Reminder: submit physics lab.');
      expect(provider.voiceService.usedFallbackOnLastSpeech, isTrue);
      expect(provider.lastSpeechError, isNotNull);
      expect(provider.lastSpeechError!.message, contains('Google AI Studio'));

      // Queue / pause / cancel controls remain rock-solid
      await provider.speakText('First update', enqueue: true);
      await provider.pauseSpeaking();
      await provider.resumeSpeaking();
      await provider.cancelAllSpeech();
      expect(provider.isSpeaking, isFalse);
      expect(provider.queuedSpeechCount, 0);
      provider.dispose();
    });

    test('v4.6.0 Gemini Live sends models/gemini-live-1 + AUDIO modality, waits for setupComplete, and surfaces closeCode/closeReason/rawErrorFrame', () async {
      TestWidgetsFlutterBinding.ensureInitialized();

      // 1. Verify setup payload contract directly
      final payload = GeminiLiveService.buildSetupPayload(
        voiceChoice: KoshiraVoiceChoice.bestFemale,
        systemInstruction: 'Read clearly.',
      );
      final setup = payload['setup'] as Map<String, dynamic>;
      expect(setup['model'], 'models/gemini-live-1');
      final genCfg = setup['generationConfig'] as Map<String, dynamic>;
      expect(genCfg['responseModalities'], ['AUDIO']);

      // 2. Local WebSocket server: rejects setup with raw JSON error + closeCode 1008 + closeReason
      final serverReject = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      var rejectClientContentReceived = false;
      Map<String, dynamic>? receivedSetup;
      serverReject.listen((req) async {
        final ws = await WebSocketTransformer.upgrade(req);
        ws.listen((data) async {
          final frame = jsonDecode(data as String) as Map<String, dynamic>;
          if (frame.containsKey('setup')) {
            receivedSetup = frame['setup'] as Map<String, dynamic>;
            ws.add(jsonEncode({
              'error': {'code': 400, 'message': 'Model access denied for key'},
            }));
            await ws.close(1008, 'Model policy rejected');
          } else if (frame.containsKey('clientContent')) {
            rejectClientContentReceived = true;
          }
        });
      });

      try {
        final svcReject = GeminiLiveService(
          socketConnector: (_) =>
              WebSocket.connect('ws://127.0.0.1:${serverReject.port}'),
        );
        final resReject = await svcReject.synthesizeSpeechTurn(
          apiKey: 'AIzaSyFakeKeyForTest9999',
          textToSpeak: 'Preview voice test',
          voiceChoice: KoshiraVoiceChoice.bestFemale,
        );
        expect(receivedSetup?['model'], 'models/gemini-live-1');
        expect(
          (receivedSetup?['generationConfig'] as Map?)?['responseModalities'],
          ['AUDIO'],
        );
        expect(rejectClientContentReceived, isFalse);
        expect(resReject.success, isFalse);
        expect(resReject.closeCode, 1008);
        expect(resReject.closeReason, 'Model policy rejected');
        expect(resReject.rawErrorFrame, contains('Model access denied'));
        expect(resReject.error, contains('closeCode=1008'));
        expect(resReject.error, contains('Model policy rejected'));
        expect(resReject.error, contains('Model access denied'));
        expect(resReject.error!.contains('AIzaSyFakeKeyForTest9999'), isFalse);
      } finally {
        await serverReject.close(force: true);
      }

      // 3. Local WebSocket server: enforces setupComplete BEFORE clientContent, returns audio + turnComplete
      final serverOk = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      var sentSetupComplete = false;
      var clientContentArrivedBeforeSetup = false;
      serverOk.listen((req) async {
        final ws = await WebSocketTransformer.upgrade(req);
        ws.listen((data) async {
          final frame = jsonDecode(data as String) as Map<String, dynamic>;
          if (frame.containsKey('setup')) {
            await Future<void>.delayed(const Duration(milliseconds: 60));
            sentSetupComplete = true;
            ws.add(jsonEncode({'setupComplete': {}}));
          } else if (frame.containsKey('clientContent')) {
            if (!sentSetupComplete) {
              clientContentArrivedBeforeSetup = true;
            }
            final fakePcm = Uint8List.fromList(List<int>.filled(320, 7));
            ws.add(jsonEncode({
              'serverContent': {
                'modelTurn': {
                  'parts': [
                    {
                      'inlineData': {
                        'mimeType': 'audio/pcm;rate=24000',
                        'data': base64Encode(fakePcm),
                      },
                    },
                  ],
                },
                'turnComplete': true,
              },
            }));
          }
        });
      });

      try {
        final svcOk = GeminiLiveService(
          socketConnector: (_) =>
              WebSocket.connect('ws://127.0.0.1:${serverOk.port}'),
        );
        final resOk = await svcOk.synthesizeSpeechTurn(
          apiKey: 'AIzaSyFakeKeyForTest9999',
          textToSpeak: 'Hello from Koshira',
          voiceChoice: KoshiraVoiceChoice.bestMale,
        );
        expect(clientContentArrivedBeforeSetup, isFalse);
        expect(resOk.success, isTrue);
        expect(resOk.audioWavPath, isNotNull);
        final f = File(resOk.audioWavPath!);
        expect(f.existsSync(), isTrue);
        if (f.existsSync()) f.deleteSync();
      } finally {
        await serverOk.close(force: true);
      }

      // 4. Local WebSocket server: setupComplete succeeds, then closes with 1011 & reason without audio
      final serverNoAudio = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      serverNoAudio.listen((req) async {
        final ws = await WebSocketTransformer.upgrade(req);
        ws.listen((data) async {
          final frame = jsonDecode(data as String) as Map<String, dynamic>;
          if (frame.containsKey('setup')) {
            ws.add(jsonEncode({'setupComplete': {}}));
          } else if (frame.containsKey('clientContent')) {
            await ws.close(1011, 'Upstream audio stream empty');
          }
        });
      });

      try {
        final svcNoAudio = GeminiLiveService(
          socketConnector: (_) =>
              WebSocket.connect('ws://127.0.0.1:${serverNoAudio.port}'),
        );
        final resNoAudio = await svcNoAudio.synthesizeSpeechTurn(
          apiKey: 'AIzaSyFakeKeyForTest9999',
          textToSpeak: 'Test no audio close',
          voiceChoice: KoshiraVoiceChoice.bestFemale,
        );
        expect(resNoAudio.success, isFalse);
        expect(resNoAudio.closeCode, 1011);
        expect(resNoAudio.closeReason, 'Upstream audio stream empty');
        expect(resNoAudio.error, contains('closeCode=1011'));
        expect(resNoAudio.error, contains('Upstream audio stream empty'));
      } finally {
        await serverNoAudio.close(force: true);
      }
    });

    test('v4.6.2 Managed Gemini Live session reuses single pre-warmed socket, auto-reconnects after idle close, enforces 2s first-audio timeout & respects toggle/lifecycle gating', () async {
      TestWidgetsFlutterBinding.ensureInitialized();

      // 1. Single persistent pre-warmed socket reused across 3 consecutive utterances + auto-reconnect after server drop
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      int connectCount = 0;
      int setupCount = 0;
      int clientContentCount = 0;
      WebSocket? latestServerSocket;

      server.listen((req) async {
        connectCount++;
        final ws = await WebSocketTransformer.upgrade(req);
        latestServerSocket = ws;
        ws.listen((data) {
          final frame = jsonDecode(data as String) as Map<String, dynamic>;
          if (frame.containsKey('setup')) {
            setupCount++;
            ws.add(jsonEncode({'setupComplete': {}}));
          } else if (frame.containsKey('clientContent')) {
            clientContentCount++;
            final fakePcm = Uint8List.fromList(List<int>.filled(320, 9));
            ws.add(jsonEncode({
              'serverContent': {
                'modelTurn': {
                  'parts': [
                    {
                      'inlineData': {
                        'mimeType': 'audio/pcm;rate=24000',
                        'data': base64Encode(fakePcm),
                      },
                    },
                  ],
                },
                'turnComplete': true,
              },
            }));
          }
        });
      });

      final svc = GeminiLiveService(
        socketConnector: (_) =>
            WebSocket.connect('ws://127.0.0.1:${server.port}'),
      );
      final mgr = SpeechManager(geminiLive: svc);

      try {
        // Eligibility gate: ALL speech toggles OFF -> must NOT open socket on prewarm!
        const quietSettings = KoshiraVoiceSettings(
          voiceType: KoshiraVoiceType.geminiLiveByok,
        );
        expect(quietSettings.hasAnySpeechToggleEnabled, isFalse);
        final skipped = await mgr.prewarmGeminiLiveIfEligible(
          quietSettings,
          geminiApiKey: 'AIzaSyFakeKeyForTest4620',
        );
        expect(skipped, isFalse);
        expect(connectCount, 0);
        expect(svc.sessionState, GeminiLiveSessionState.disconnected);

        // Enable one toggle -> pre-warms cleanly in foreground (1 connection, 1 setup)
        final enabledSettings = quietSettings.copyWith(
          speakMorningBriefing: true,
        );
        expect(enabledSettings.hasAnySpeechToggleEnabled, isTrue);
        final warmed = await mgr.prewarmGeminiLiveIfEligible(
          enabledSettings,
          geminiApiKey: 'AIzaSyFakeKeyForTest4620',
        );
        expect(warmed, isTrue);
        expect(svc.isReady, isTrue);
        expect(connectCount, 1);
        expect(setupCount, 1);

        // Reuse the SAME open socket across 3 consecutive utterances (zero reconnects!)
        for (final prompt in const [
          'Preview Voice utterance',
          'Morning Briefing summary',
          'Research session prompt',
        ]) {
          final res = await svc.synthesizeSpeechTurn(
            apiKey: 'AIzaSyFakeKeyForTest4620',
            textToSpeak: prompt,
            voiceChoice: KoshiraVoiceChoice.bestFemale,
          );
          expect(res.success, isTrue);
          expect(res.audioWavPath, isNotNull);
          final f = File(res.audioWavPath!);
          if (f.existsSync()) f.deleteSync();
        }
        expect(connectCount, 1);
        expect(setupCount, 1);
        expect(clientContentCount, 3);
        expect(svc.isReady, isTrue);

        // Simulate idle/server drop -> resets state to disconnected & transparently reconnects on next call
        await latestServerSocket?.close(1001, 'Idle timeout');
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(svc.sessionState, GeminiLiveSessionState.disconnected);

        final reconnectedRes = await svc.synthesizeSpeechTurn(
          apiKey: 'AIzaSyFakeKeyForTest4620',
          textToSpeak: 'After idle reconnect',
          voiceChoice: KoshiraVoiceChoice.bestFemale,
        );
        expect(reconnectedRes.success, isTrue);
        expect(connectCount, 2);
        expect(setupCount, 2);
        if (reconnectedRes.audioWavPath != null) {
          final f = File(reconnectedRes.audioWavPath!);
          if (f.existsSync()) f.deleteSync();
        }

        // Lifecycle pause/minimize -> immediately closes WebSocket & mutes
        await mgr.setLifecycleMuted(true);
        expect(svc.sessionState, GeminiLiveSessionState.disconnected);
        expect(svc.isReady, isFalse);

        // Lifecycle resume -> silently re-prewarms socket without speaking
        await mgr.setLifecycleMuted(false);
        final rewarmed = await mgr.prewarmGeminiLiveIfEligible(
          enabledSettings,
          geminiApiKey: 'AIzaSyFakeKeyForTest4620',
        );
        expect(rewarmed, isTrue);
        expect(svc.isReady, isTrue);
        expect(connectCount, 3);
        expect(mgr.lastSpokenText, isEmpty);
      } finally {
        await svc.closeSession();
        await server.close(force: true);
      }

      // 2. Fast first-audio timeout (~250ms in test, 2000ms default in prod) falls back quickly without hanging
      final stallServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      stallServer.listen((req) async {
        final ws = await WebSocketTransformer.upgrade(req);
        ws.listen((data) {
          final frame = jsonDecode(data as String) as Map<String, dynamic>;
          if (frame.containsKey('setup')) {
            ws.add(jsonEncode({'setupComplete': {}}));
          }
          // Intentionally never send audio on clientContent to simulate cold/stalled socket
        });
      });

      final fastTimeoutSvc = GeminiLiveService(
        socketConnector: (_) =>
            WebSocket.connect('ws://127.0.0.1:${stallServer.port}'),
        firstAudioTimeout: const Duration(milliseconds: 250),
      );
      try {
        final sw = Stopwatch()..start();
        final stallRes = await fastTimeoutSvc.synthesizeSpeechTurn(
          apiKey: 'AIzaSyFakeKeyForTest4620',
          textToSpeak: 'Stalled socket test',
          voiceChoice: KoshiraVoiceChoice.bestFemale,
        );
        sw.stop();
        expect(stallRes.success, isFalse);
        expect(stallRes.error, contains('timed out waiting for first audio'));
        expect(sw.elapsedMilliseconds, lessThan(2000));
        expect(fastTimeoutSvc.sessionState, GeminiLiveSessionState.disconnected);
      } finally {
        await fastTimeoutSvc.closeSession();
        await stallServer.close(force: true);
      }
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

  group('v4.5.0 Hardened Detox Mode (Background Matching & Scheduled Cold-Turkey Lock)', () {
    test('matches foreground process exe names and browser titles accurately', () {
      final hitExe = AuraProvider.matchBlockedTarget(
        exeName: 'Discord.exe',
        windowTitle: 'General - Discord',
        blockedApps: const ['Discord', 'Instagram'],
        blockedWebsites: const ['reddit.com'],
      );
      expect(hitExe, 'Discord');

      final hitSite = AuraProvider.matchBlockedTarget(
        exeName: 'chrome.exe',
        windowTitle: 'r/physics - Reddit - Google Chrome',
        blockedApps: const ['Discord'],
        blockedWebsites: const ['reddit.com', 'youtube.com'],
      );
      expect(hitSite, 'reddit.com');

      final miss = AuraProvider.matchBlockedTarget(
        exeName: 'code.exe',
        windowTitle: 'aura_provider.dart - Visual Studio Code',
        blockedApps: const ['Discord'],
        blockedWebsites: const ['reddit.com'],
      );
      expect(miss, isNull);
    });

    test('enforces Scheduled Cold-Turkey Lock (blocks disabling, pausing, cancelling & blocklist edits while inside window)', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final now = DateTime.now();

      // Model-level check: active window around current minute
      const activeSchedule = DetoxModeState(
        scheduleEnabled: true,
        scheduleDays: [1, 2, 3, 4, 5, 6, 7],
        scheduleStartHour: 0,
        scheduleStartMinute: 0,
        scheduleEndHour: 23,
        scheduleEndMinute: 59,
        blockedApps: ['Discord'],
      );
      expect(activeSchedule.isColdTurkeyLockedAt(now), isTrue);
      expect(activeSchedule.remainingLockDuration(now).inMinutes, greaterThanOrEqualTo(0));

      // Provider-level enforcement
      final provider = AuraProvider();
      await provider.initialize(fetchLiveWeather: false, skipWelcome: true);
      await provider.updateDetoxConfig(
        blockedApps: ['Discord'],
        blockedWebsites: ['reddit.com'],
        focusGoal: 'Finish thesis chapter',
      );

      // Enable an all-day schedule covering right now -> immediately locks & activates Detox
      final enabled = await provider.updateDetoxSchedule(
        scheduleEnabled: true,
        scheduleDays: const [1, 2, 3, 4, 5, 6, 7],
        startHour: 0,
        startMinute: 0,
        endHour: 23,
        endMinute: 59,
      );
      expect(enabled, isTrue);
      expect(provider.isDetoxColdTurkeyLocked, isTrue);
      expect(provider.detoxMode.status, DetoxStatus.active);
      expect(provider.detoxMode.blockMode, DetoxBlockMode.hardBlock);

      // Attempting to disable schedule, edit blocklist, pause, or cancel MUST be rejected!
      expect(await provider.updateDetoxSchedule(scheduleEnabled: false), isFalse);
      expect(
        await provider.updateDetoxConfig(blockedApps: const []),
        isFalse,
      );
      expect(await provider.pauseDetoxSession(), isFalse);
      expect(await provider.stopDetoxSession(completed: false), isFalse);

      // Blocklist & active session remain intact
      expect(provider.detoxMode.blockedApps, ['Discord']);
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

  group('Koshira v4.5.0 End-to-End Widget Tests', () {
    testWidgets('verifies Unified Research Mode, Scheduled Cold-Turkey Lock UI, 5s Detox Overlay & Gemini Live BYOK Voice Settings', (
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

      // Verify clean navigation (AI tab removed from bottom nav / rail)
      expect(find.text('My Day'), findsWidgets);
      expect(find.text('To-Do'), findsWidgets);
      expect(find.text('Calendar'), findsWidgets);
      expect(find.text('AI'), findsNothing);
      expect(find.text('Focus'), findsWidgets);
      expect(find.text('Settings'), findsWidgets);

      final homeScrollable = find
          .descendant(
            of: find.byType(DashboardScreen),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Morning Briefing Summary'),
        280,
        scrollable: homeScrollable,
      );
      expect(find.text('Morning Briefing Summary'), findsWidgets);

      // Verify To-Do and Calendar tabs switch cleanly with updated indices
      await tester.tap(find.text('To-Do').first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Calendar').first);
      await tester.pump(const Duration(milliseconds: 200));

      // Focus tab -> Unified Research Mode (NO redundant duplicate Focus Sessions section!)
      await tester.tap(find.text('Focus').first);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Research & Detox'), findsOneWidget);
      expect(find.text('Research Mode'), findsOneWidget);
      expect(find.text('Focus Sessions'), findsNothing);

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

      // Scroll down to Hardened Detox Mode & verify Scheduled Cold-Turkey Lock + 5s Overlay
      await tester.scrollUntilVisible(
        find.text('Detox Mode'),
        260,
        scrollable: focusScrollable,
      );
      expect(find.text('Detox Mode'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Scheduled Cold-Turkey Lock'),
        260,
        scrollable: focusScrollable,
      );
      expect(find.text('Scheduled Cold-Turkey Lock'), findsOneWidget);

      // Preview 5-second Detox Overlay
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

      // Settings -> Voice & Speech Settings (Device Voice + Gemini Live BYOK + granular toggles)
      await tester.tap(find.text('Settings').first);
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Voice & Speech Settings'), findsOneWidget);
      expect(find.textContaining('Google OAuth Client ID'), findsNothing);
      expect(find.textContaining('AuraDay'), findsNothing);

      await tester.tap(find.text('Voice & Speech Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Device Voice (Default)'), findsOneWidget);
      expect(find.text('Gemini Live Voice (BYOK)'), findsOneWidget);
      // Select Gemini Live Voice (BYOK) -> reveals Google AI Studio BYOK instruction card & secure key field
      await tester.tap(find.text('Gemini Live Voice (BYOK)'));
      await tester.pumpAndSettle();
      expect(find.byType(GeminiByokGuideCard), findsOneWidget);
      expect(find.textContaining('aistudio.google.com'), findsOneWidget);
      // Switch back to Device Voice (Default)
      await tester.tap(find.text('Device Voice (Default)'));
      await tester.pumpAndSettle();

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
      await tester.tap(find.text('About Koshira'));
      await tester.pumpAndSettle();
      expect(find.text('Daily Todo & AI Companion'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
    });
  });
}
