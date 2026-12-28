import 'dart:async';
import 'dart:convert';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';
import '../config/app_config.dart';
import '../models/models.dart';
import '../services/ai_assistant_service.dart';
import '../services/calendar_sync_service.dart';
import '../services/calendar_task_sync_engine.dart';
import '../services/device_bridge.dart';
import '../services/device_calendar_service.dart';
import '../services/file_sync_service.dart';
import '../services/gemini_chat_service.dart';
import '../services/google_cloud_sync_service.dart';
import '../services/home_widget_bridge.dart';
import '../services/ics_import_service.dart';
import '../services/koshira_voice_service.dart';
import '../services/lan_sync_service.dart';
import '../services/local_sync_crypto.dart';
import '../services/morning_briefing_service.dart';
import '../services/natural_language_parser.dart';
import '../services/os_overlay_bridge.dart';
import '../services/productivity_command_engine.dart';
import '../services/reminder_service.dart';
import '../services/secure_key_storage.dart';
import '../services/storage_service.dart';
import '../services/update_service.dart';
import '../services/vad_voice_session.dart';
import '../services/weather_service.dart';
import '../services/whisper_stt_service.dart';
import '../theme/aura_theme.dart';
import '../utils/vad_state_machine.dart';

enum FocusPhase { focus, shortBreak, longBreak }

class AuraProvider extends ChangeNotifier {
  final StorageService _storage = StorageService();
  final SecureKeyStorage _secureKeys = SecureKeyStorage();
  late final LanSyncService lanSyncService =
      LanSyncService(secureStorage: _secureKeys);
  final FileSyncService fileSyncService = FileSyncService();
  final KoshiraVoiceService voiceService = KoshiraVoiceService();
  final WhisperSttService whisperService = WhisperSttService();
  final Uuid _uuid = const Uuid();
  bool _isHydrating = true;
  bool _isAppBackgrounded = false;
  bool _skipFloatingOverlay = false;
  final Set<String> _announcedSessionTokens = {};
  DateTime _lastOsDetoxTriggerAt = DateTime.fromMillisecondsSinceEpoch(0);

  bool get skipFloatingOverlay => _skipFloatingOverlay;

  bool _isLoaded = false;
  bool get isLoaded => _isLoaded;

  // Theme & Atmosphere (Classic Light, Dark, Follow System + siwakotiutsav palettes)
  ThemeMode _themeMode = ThemeMode.system;
  bool _dynamicAtmosphere = false;
  AuraAtmosphere _manualAtmosphere = AuraAtmosphere.classic;
  bool _useFahrenheit = true;

  ThemeMode get themeMode => _themeMode;
  bool get dynamicAtmosphere => _dynamicAtmosphere;
  AuraAtmosphere get manualAtmosphere => _manualAtmosphere;
  bool get useFahrenheit => _useFahrenheit;

  AuraAtmosphere get activeAtmosphere => _dynamicAtmosphere
      ? AuraAtmosphereX.fromHour(DateTime.now().hour)
      : _manualAtmosphere;

  // Data collections
  List<TodoListModel> _lists = [];
  List<TodoItem> _todos = [];
  List<CalendarEvent> _events = [];
  List<AlarmModel> _alarms = [];
  List<HabitItem> _habits = [];
  MorningBriefingConfig _briefingConfig = const MorningBriefingConfig();
  WeatherData _weather = WeatherService.fallbackWeather();
  OAuthIntegrationState _oauth = const OAuthIntegrationState();

  bool _isSyncingCalendar = false;
  String _syncStatusMessage = 'Ready · Sync phone calendars or paste private .ics URL';
  bool _isLoadingWeather = false;
  bool _showCalendarEventsInTasks = true;
  IcsFeedConfig _icsFeedConfig = const IcsFeedConfig();
  DeviceCalendarSyncConfig _deviceCalendarConfig =
      const DeviceCalendarSyncConfig();
  NepaliCalendarPrefs _nepaliCalendarPrefs = const NepaliCalendarPrefs();
  Timer? _icsRefreshTimer;
  VoiceCalibrationProfile _voiceCalibration = const VoiceCalibrationProfile();
  KoshiraVadVoiceSession? _activeVadSession;
  VadPhase _vadPhase = VadPhase.idle;

  // Privacy-First Local + File Sync (Same-Wi-Fi mDNS + OneDrive Sync File)
  UserProfile _userProfile = const UserProfile();
  bool _hasCompletedWelcome = false;
  bool _hasCompletedProductTour = false;
  bool _autoCloudSync = false;
  bool _isCloudSyncing = false;
  String _cloudSyncStatus = 'Local-first · Pair Wi-Fi or link a sync file';
  GoogleAccessVerification? _googleVerification;
  Timer? _cloudSyncDebounce;
  LanSyncConfig _lanSyncConfig = const LanSyncConfig();
  FileSyncConfig _fileSyncConfig = const FileSyncConfig();
  SyncOnboardingPrefs _syncOnboardingPrefs = const SyncOnboardingPrefs();
  bool _isLocalSyncing = false;

  // vNext: 8-Step Onboarding, Reminders, Quiet Hours, AI, Calendar Colors, Auto-Update
  OnboardingProgress _onboardingProgress = const OnboardingProgress();
  List<ReminderItem> _reminders = [];
  QuietHoursConfig _quietHours = const QuietHoursConfig();
  AiSettings _aiSettings = const AiSettings();
  CalendarColorPrefs _calendarColors = const CalendarColorPrefs();
  AppUpdateInfo? _availableUpdate;
  UpdatePreferences _updatePrefs = const UpdatePreferences();
  bool _isCheckingForUpdates = false;
  bool _isAiBusy = false;
  AiAssistantResponse? _lastAiResponse;
  final Set<String> _dispatchedReminderIds = {};

  // Privacy Mode, Minimal Permissions, Voice (2-Voice + Optional Wake Word), Research & Detox Modes
  ExecutionPrivacyMode _privacyMode = ExecutionPrivacyMode.hybrid;
  MinimalPermissionsConfig _permissions = const MinimalPermissionsConfig();
  KoshiraVoiceSettings _voicePrefs = const KoshiraVoiceSettings();
  ResearchModeState _researchMode = const ResearchModeState();
  DetoxModeState _detoxMode = const DetoxModeState();
  Timer? _detoxTimer;
  int _detoxPollCounter = 0;
  DateTime? _detoxSoftGraceUntil;
  String? _activeDetoxBlockedTarget;
  bool _isListeningVoice = false;
  String _voiceStatusMessage = '';
  bool _isFocusSessionFullscreen = false;
  bool _isActiveSessionResearch = false;
  ProductivityCommandOutcome? _lastAssistantCommandOutcome;
  final List<ProductivityCommandOutcome> _assistantHistory = [];

  // Live Alarm ringing state
  AlarmModel? _ringingAlarm;
  String? _lastTriggeredAlarmMinuteKey;
  Timer? _clockTimer;

  // Built-in Research / Focus Mode (accurate wall-clock elapsed time tracking)
  Timer? _focusTimer;
  FocusPhase _focusPhase = FocusPhase.focus;
  FocusSettings _focusSettings = const FocusSettings();
  List<FocusSessionRecord> _focusHistory = [];
  int _focusDurationSeconds = 25 * 60;
  int _focusRemainingSeconds = 25 * 60;
  DateTime? _focusRunStartedAt;
  int _focusAccumulatedElapsedSeconds = 0;
  bool _isFocusRunning = false;
  String? _focusedTaskId;
  int _completedFocusSessionsToday = 0;
  int _focusMinutesToday = 0;
  int _focusSecondsToday = 0;
  int _focusTasksCompletedToday = 0;
  int _currentSessionTasksCompleted = 0;
  final List<ReminderItem> _suppressedDuringFocus = [];
  bool _breakReminderPending = false;
  String _breakReminderMessage = '';
  String? _lastCompletedFocusSessionId;
  String? _lastCompletedResearchSessionId;
  SessionReflection? _lastSessionReflection;
  String? _briefingAudioNotice;
  String? _lastWakeWordFeedback;

  List<TodoListModel> get lists => List.unmodifiable(_lists);
  List<TodoItem> get todos => List.unmodifiable(_todos);
  List<CalendarEvent> get events => List.unmodifiable(_events);
  List<AlarmModel> get alarms => List.unmodifiable(_alarms);
  List<HabitItem> get habits => List.unmodifiable(_habits);
  MorningBriefingConfig get briefingConfig => _briefingConfig;
  WeatherData get weather => _weather;
  OAuthIntegrationState get oauth => _oauth;

  bool get isSyncingCalendar => _isSyncingCalendar;
  String get syncStatusMessage => _syncStatusMessage;
  bool get isLoadingWeather => _isLoadingWeather;
  bool get showCalendarEventsInTasks => _showCalendarEventsInTasks;
  IcsFeedConfig get icsFeedConfig => _icsFeedConfig;
  DeviceCalendarSyncConfig get deviceCalendarConfig => _deviceCalendarConfig;
  NepaliCalendarPrefs get nepaliCalendarPrefs => _nepaliCalendarPrefs;
  DateTime? get lastCalendarSyncAt {
    final candidates = <DateTime>[
      if (_deviceCalendarConfig.lastSyncedAt != null)
        _deviceCalendarConfig.lastSyncedAt!,
      if (_icsFeedConfig.lastFetchedAt != null) _icsFeedConfig.lastFetchedAt!,
      if (_oauth.lastSyncedAt != null) _oauth.lastSyncedAt!,
    ];
    if (candidates.isEmpty) return null;
    candidates.sort();
    return candidates.last;
  }
  VoiceCalibrationProfile get voiceCalibration => _voiceCalibration;
  VadPhase get vadPhase => _vadPhase;
  WhisperReadinessState get whisperReadiness => whisperService.readiness;
  double get whisperDownloadProgress => whisperService.downloadProgress;
  String get whisperStatusDetail => whisperService.statusDetail;
  String get whisperBackendLabel => whisperService.activeBackendLabel;
  bool get isWhisperDownloaded => whisperService.isDownloaded;
  AlarmModel? get ringingAlarm => _ringingAlarm;

  UserProfile get userProfile => _userProfile;
  bool get hasCompletedWelcome => _hasCompletedWelcome;
  bool get hasCompletedProductTour => _hasCompletedProductTour;
  bool get autoCloudSync => _autoCloudSync;
  bool get isCloudSyncing => _isCloudSyncing;
  String get cloudSyncStatus => _cloudSyncStatus;
  GoogleAccessVerification? get googleVerification => _googleVerification;
  LanSyncConfig get lanSyncConfig => _lanSyncConfig;
  FileSyncConfig get fileSyncConfig => _fileSyncConfig;
  SyncOnboardingPrefs get syncOnboardingPrefs => _syncOnboardingPrefs;
  bool get isLocalSyncing => _isLocalSyncing;
  List<DiscoveredLanPeer> get discoveredLanPeers =>
      lanSyncService.discoveredPeers;
  String? get activeLanPairingPin => lanSyncService.activePairingPin;
  String? get activeLanQrPayload => lanSyncService.buildActiveQrPayload();
  bool get isLanSyncServerRunning => lanSyncService.isRunning;
  String get localLanAddress => lanSyncService.localIpAddress;
  int get localLanPort => lanSyncService.listeningPort;

  OnboardingProgress get onboardingProgress => _onboardingProgress;
  List<ReminderItem> get reminders => List.unmodifiable(_reminders);
  List<ReminderItem> get activeReminders =>
      _reminders.where((r) => !r.isCompleted && !r.isDismissed).toList();
  List<ReminderItem> get dueReminders =>
      _reminders.where((r) => r.isDueNow).toList();
  QuietHoursConfig get quietHours => _quietHours;
  AiSettings get aiSettings => _aiSettings;
  CalendarColorPrefs get calendarColors => _calendarColors;
  AppUpdateInfo? get availableUpdate => _availableUpdate;
  UpdatePreferences get updatePrefs => _updatePrefs;
  bool get isCheckingForUpdates => _isCheckingForUpdates;
  bool get shouldShowUpdatePrompt => UpdateService.shouldPromptUser(
        info: _availableUpdate,
        prefs: _updatePrefs,
      );
  bool get isAiBusy => _isAiBusy;
  AiAssistantResponse? get lastAiResponse => _lastAiResponse;

  ExecutionPrivacyMode get privacyMode => _privacyMode;
  MinimalPermissionsConfig get permissions => _permissions;
  KoshiraVoiceSettings get voicePrefs => _voicePrefs;
  bool get isSpeaking => voiceService.isSpeaking;
  bool get isSpeechPaused => voiceService.isPaused;
  int get queuedSpeechCount => voiceService.queuedCount;
  SpeechErrorState? get lastSpeechError => voiceService.lastSpeechError;
  KokoroReadinessState get kokoroReadiness => voiceService.kokoroReadiness;
  double get kokoroDownloadProgress => voiceService.kokoroDownloadProgress;
  String get kokoroStatusDetail => voiceService.kokoroStatusDetail;
  String get kokoroBackendLabel => voiceService.kokoroBackendLabel;
  bool get isKokoroDownloaded => voiceService.isKokoroDownloaded;
  String? get briefingAudioNotice => _briefingAudioNotice;
  String? get lastWakeWordFeedback => _lastWakeWordFeedback;
  String? get lastCompletedFocusSessionId => _lastCompletedFocusSessionId;
  SessionReflection? get lastSessionReflection => _lastSessionReflection;
  bool get isListeningVoice => _isListeningVoice;
  String get voiceStatusMessage => _voiceStatusMessage;
  VoicePipelineStage _voicePipelineStage = VoicePipelineStage.idle;
  VoicePipelineStage get voicePipelineStage => _voicePipelineStage;
  double _micActivityLevel = 0.0;
  double get micActivityLevel => _micActivityLevel;
  final List<AiChatMessage> _chatMessages = [];
  List<AiChatMessage> get chatMessages => List.unmodifiable(_chatMessages);
  PendingAiAction? _pendingAiAction;
  PendingAiAction? get pendingAiAction => _pendingAiAction;
  GeminiModelCheckResult? _lastModelCheck;
  GeminiModelCheckResult? get lastModelCheck => _lastModelCheck;
  bool _isCheckingGeminiModels = false;
  bool get isCheckingGeminiModels => _isCheckingGeminiModels;
  bool get isDetoxHardLocked =>
      _detoxMode.isHardLockActiveAt(DateTime.now());
  String get detoxHardLockRemainingLabel =>
      _detoxMode.formattedLockRemaining(DateTime.now());
  bool get isAppBackgrounded => _isAppBackgrounded;
  bool get isFocusSessionFullscreen => _isFocusSessionFullscreen;
  bool get isActiveSessionResearch => _isActiveSessionResearch;
  String? get activeDetoxBlockedTarget => _activeDetoxBlockedTarget;
  bool get hasMinimizedSessionBubble =>
      (_isFocusRunning || _detoxMode.status == DetoxStatus.active) &&
      !_isFocusSessionFullscreen;
  ResearchModeState get researchMode => _researchMode;
  DetoxModeState get detoxMode => _detoxMode;
  List<TodoItem> get researchTasks => _todos
      .where(
        (t) =>
            !t.isCompleted &&
            (t.listId == 'research' ||
                t.notes.toLowerCase().contains('[research]') ||
                t.title.toLowerCase().contains('research')),
      )
      .toList();
  int get researchTasksRemainingCount => researchTasks.length;
  int get completedResearchTasksCount => _todos
      .where(
        (t) =>
            t.isCompleted &&
            (t.listId == 'research' ||
                t.notes.toLowerCase().contains('[research]') ||
                t.title.toLowerCase().contains('research')),
      )
      .length;
  int get researchFocusMinutesToday =>
      _researchMode.focusMinutesToday + _focusMinutesToday;
  int get researchFocusMinutesThisWeek =>
      _researchMode.focusMinutesThisWeek + _focusMinutesToday;
  ProductivityCommandOutcome? get lastAssistantCommandOutcome =>
      _lastAssistantCommandOutcome;
  List<ProductivityCommandOutcome> get assistantHistory =>
      List.unmodifiable(_assistantHistory);

  FocusPhase get focusPhase => _focusPhase;
  FocusSettings get focusSettings => _focusSettings;
  List<FocusSessionRecord> get focusHistory => List.unmodifiable(_focusHistory);
  int get focusDurationSeconds => _focusDurationSeconds;
  int get focusRemainingSeconds => _focusRemainingSeconds;
  int get focusActualElapsedSeconds {
    final activeExtra = (_isFocusRunning && _focusRunStartedAt != null)
        ? DateTime.now().difference(_focusRunStartedAt!).inSeconds
        : 0;
    return (_focusAccumulatedElapsedSeconds + activeExtra)
        .clamp(0, _focusDurationSeconds);
  }
  bool get isFocusRunning => _isFocusRunning;
  String? get focusedTaskId => _focusedTaskId;
  int get completedFocusSessionsToday => _completedFocusSessionsToday;
  int get focusMinutesToday => _focusMinutesToday;
  int get focusSecondsToday => _focusSecondsToday;
  int get focusTasksCompletedToday => _focusTasksCompletedToday;
  bool get isSuppressingNotifications =>
      _isFocusRunning &&
      _focusPhase == FocusPhase.focus &&
      _focusSettings.suppressNotifications;
  List<ReminderItem> get suppressedNotificationsDuringFocus =>
      List.unmodifiable(_suppressedDuringFocus);
  bool get breakReminderPending => _breakReminderPending;
  String get breakReminderMessage => _breakReminderMessage;
  AiFocusRecommendation get aiFocusRecommendation =>
      AiAssistantService.recommendFocusSession(todos: _todos, events: _events);

  /// Top priority open task for Morning Briefing 2.0 ("Start Top Task") and
  /// hands-free "What's my next task?" voice readouts.
  TodoItem? get topOpenTask {
    final open = _todos.where((t) => !t.isCompleted).toList()
      ..sort(_compareTodos);
    return open.isEmpty ? null : open.first;
  }

  /// Overdue incomplete tasks (due before midnight today).
  List<TodoItem> get overdueTodos {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    return _todos
        .where(
          (t) =>
              !t.isCompleted &&
              t.dueDate != null &&
              t.dueDate!.isBefore(startOfToday),
        )
        .toList();
  }

  /// Computes peak focus hours from saved "Locked In" session reflections.
  String get peakFocusHoursSummary {
    final lockedHours = <int, int>{};
    for (final rec in _focusHistory) {
      if (rec.reflection == SessionReflection.lockedIn) {
        final h = rec.completedAt.hour;
        lockedHours[h] = (lockedHours[h] ?? 0) + 1;
      }
    }
    if (lockedHours.isEmpty) {
      return 'Rate sessions after completion to discover your peak focus hours.';
    }
    final best = lockedHours.entries.reduce((a, b) => a.value >= b.value ? a : b);
    final h12 = best.key % 12 == 0 ? 12 : best.key % 12;
    final ap = best.key >= 12 ? 'PM' : 'AM';
    final nextH = (best.key + 1) % 24;
    final nextH12 = nextH % 12 == 0 ? 12 : nextH % 12;
    final nextAp = nextH >= 12 ? 'PM' : 'AM';
    return 'Peak focus window: $h12 $ap – $nextH12 $nextAp (${best.value} Locked In ${best.value == 1 ? 'session' : 'sessions'})';
  }

  TodoItem? get focusedTask {
    if (_focusedTaskId == null) return null;
    for (final t in _todos) {
      if (t.id == _focusedTaskId) return t;
    }
    return null;
  }

  /// Zero preloaded or hardcoded wizard task/subtask templates — new users
  /// always start with a completely clean workspace.
  static const List<WizardTemplate> wizardTemplates = [];

  AuraProvider() {
    voiceService.onStateChanged = notifyListeners;
    whisperService.onStateChanged = notifyListeners;
    OsOverlayBridge.setOnWindowMinimizedChanged(_handleOsBackgroundChanged);
    OsOverlayBridge.setOnQuickAddCallbacks(
      onSubmitted: (raw) => unawaited(_handleGlobalQuickAdd(raw)),
      onVoiceRequested: () => unawaited(captureVoiceToTaskDump()),
    );
    DeviceBridge.setOnWakeWordUtterance(
      (utterance) => unawaited(handleWakeWordUtterance(utterance)),
    );
  }

  Future<void> _handleGlobalQuickAdd(String raw) async {
    final clean = raw.trim();
    if (clean.isEmpty) return;
    await addQuickTask(clean);
  }

  Future<TodoItem?> captureVoiceToTaskDump({String? fallbackListId}) async {
    final hasMic = await DeviceBridge.hasMicrophonePermission();
    if (!hasMic) {
      final ok = await requestVoiceAndSpeechPermissions();
      if (!ok) return null;
    }
    final spoken = await DeviceBridge.listenOnce(
      prompt: 'Speak your task (e.g., Finish NGC 253 plot tomorrow at 2 PM !high)',
    );
    if (spoken == null || spoken.trim().isEmpty) return null;
    return addQuickTask(spoken.trim(), fallbackListId: fallbackListId);
  }

  Future<void> syncHomeWidgets() async {
    if (_isHydrating || !_isLoaded) return;
    await HomeWidgetBridge.syncState(
      myDayTodos: myDayTodos,
      todayEvents: todayEvents,
      focusLabel: _activeResearchOverlayLabel,
      focusTimeText: _formatTimerMMSS(_focusRemainingSeconds),
      focusRunning: _isFocusRunning,
      detox: _detoxMode,
      isHardLocked: isDetoxHardLocked,
      lastCalendarSyncAt: lastCalendarSyncAt,
    );
  }

  Future<void> processWidgetAction(WidgetActionEvent evt) async {
    switch (evt.type) {
      case 'complete_todo':
        if (evt.value.isNotEmpty) {
          final match = _todos.where((t) => t.id == evt.value);
          if (match.isNotEmpty && !match.first.isCompleted) {
            await toggleTodoCompleted(evt.value);
          }
        }
      case 'toggle_focus':
        toggleFocusTimer();
      case 'start_detox':
        if (_detoxMode.status != DetoxStatus.active) {
          await startDetoxSession();
        }
    }
    unawaited(syncHomeWidgets());
  }

  Future<void> _replayPendingWidgetActions() async {
    final pending = await HomeWidgetBridge.consumePendingActions();
    for (final evt in pending) {
      await processWidgetAction(evt);
    }
  }

  Future<void> initialize({
    bool fetchLiveWeather = true,
    bool skipWelcome = false,
    bool skipTour = false,
  }) async {
    if (_isLoaded) return;
    _isHydrating = true;

    await _loadOrSeedData();

    // STARTUP AUTO-SPEAKING BUG FIX:
    // Mark all already-past-due persisted reminders as dispatched BEFORE starting
    // the 1s ticker so old "Focus Session Start" / task reminders NEVER auto-speak on launch!
    for (final rem in _reminders) {
      if (rem.isDueNow) {
        _dispatchedReminderIds.add(rem.id);
      }
    }

    if (skipWelcome) {
      _hasCompletedWelcome = true;
      _hasCompletedProductTour = true;
    } else if (skipTour) {
      _hasCompletedProductTour = true;
    }
    _isLoaded = true;
    _isHydrating = false;
    notifyListeners();

    _startAlarmClockTicker();

    // If user is currently inside a Scheduled Hard Lock Detox window, enforce silently!
    if (_detoxMode.isHardLockActiveAt(DateTime.now())) {
      await _activateHardLockWindowSilently();
    }

    if (fetchLiveWeather) {
      unawaited(refreshWeather());
      if (_deviceCalendarConfig.enabled &&
          _deviceCalendarConfig.selectedCalendarIds.isNotEmpty) {
        unawaited(syncDeviceCalendarsNow());
      }
      if (_icsFeedConfig.hasAnyFeed) {
        unawaited(syncIcsFeedsNow());
      }
      _startIcsPeriodicRefresh();
      if (UpdateService.shouldAutoCheck(_updatePrefs)) {
        unawaited(checkForAppUpdates());
      }
      if (_lanSyncConfig.enabled) {
        unawaited(startLanSyncService());
      }
      if (_fileSyncConfig.isConfigured) {
        unawaited(_configureFileSyncWatcher());
      }
    }

    // Preload & warm up on-demand Kokoro Studio Voice & check Offline Whisper
    unawaited(_syncKokoroPreload());
    unawaited(whisperService.checkInstalled());
    unawaited(_replayPendingWidgetActions());
    unawaited(syncHomeWidgets());
    if (_voicePrefs.wakeWordEnabled) {
      unawaited(DeviceBridge.startWakeWordService(_voicePrefs.wakePhrase));
    }
  }

  void _startIcsPeriodicRefresh() {
    _icsRefreshTimer?.cancel();
    _icsRefreshTimer = Timer.periodic(const Duration(minutes: 15), (_) {
      if (_isAppBackgrounded) return;
      if (_deviceCalendarConfig.enabled &&
          _deviceCalendarConfig.selectedCalendarIds.isNotEmpty) {
        unawaited(syncDeviceCalendarsNow());
      }
      if (_icsFeedConfig.hasAnyFeed) {
        unawaited(syncIcsFeedsNow());
      }
    });
  }

  Future<void> setVoiceSensitivity(double sensitivity) async {
    final clamped = sensitivity.clamp(0.0, 1.0);
    final threshold = AutoVadController.thresholdFromSensitivity(clamped);
    _voiceCalibration = _voiceCalibration.copyWith(
      sensitivity: clamped,
      minTriggerRms: threshold,
    );
    notifyListeners();
    await _storage.saveVoiceCalibration(_voiceCalibration.toJson());
  }

  Future<bool> downloadWhisperModel() async {
    final ok = await whisperService.downloadModel();
    if (ok) {
      unawaited(whisperService.preload());
    }
    notifyListeners();
    return ok;
  }

  Future<void> deleteWhisperModel() async {
    await whisperService.deleteModel();
    notifyListeners();
  }

  Future<void> saveVoiceCalibration(VoiceCalibrationProfile profile) async {
    _voiceCalibration = profile;
    notifyListeners();
    await _storage.saveVoiceCalibration(_voiceCalibration.toJson());
  }

  Future<void> resetVoiceCalibration() async {
    _voiceCalibration = VoiceCalibrationProfile(
      wakePhrase: _voicePrefs.wakePhrase,
    );
    notifyListeners();
    await _storage.saveVoiceCalibration(_voiceCalibration.toJson());
  }

  Future<void> _syncKokoroPreload() async {
    if (_isHydrating || !_isLoaded) return;
    await voiceService.syncKokoroPreload(_voicePrefs);
  }

  Future<bool> downloadKokoroPack({bool activateAfterDownload = true}) async {
    final ok = await voiceService.downloadKokoroPack();
    if (ok) {
      if (activateAfterDownload && !_voicePrefs.voiceType.isKokoro) {
        await setVoiceType(KoshiraVoiceType.kokoroFemale);
      } else {
        unawaited(_syncKokoroPreload());
      }
    }
    notifyListeners();
    return ok;
  }

  Future<void> deleteKokoroPack() async {
    await voiceService.deleteKokoroPack();
    if (_voicePrefs.voiceType.isKokoro) {
      await setVoiceType(KoshiraVoiceType.deviceVoice);
    }
    notifyListeners();
  }

  String _formatTimerMMSS(int totalSeconds) {
    final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String get _activeResearchOverlayLabel {
    if (focusedTask != null) return focusedTask!.title;
    if (_researchMode.currentProject != 'Not set' &&
        _researchMode.currentProject.trim().isNotEmpty) {
      return _researchMode.currentProject;
    }
    return 'Research Mode';
  }

  Future<void> setSkipFloatingOverlay(bool skip) async {
    if (_skipFloatingOverlay == skip) return;
    _skipFloatingOverlay = skip;
    if (skip) {
      unawaited(OsOverlayBridge.hideFloatingTimer());
    }
    notifyListeners();
    await _persistPrefs();
  }

  void _handleOsBackgroundChanged(bool backgrounded) {
    _isAppBackgrounded = backgrounded;
    if (backgrounded) {
      // CRITICAL: immediately stop FlutterTts + Kokoro playback whenever minimized/backgrounded.
      unawaited(voiceService.setLifecycleMuted(true));
      if (_isFocusRunning && !_skipFloatingOverlay) {
        unawaited(
          OsOverlayBridge.showFloatingTimer(
            timeText: _formatTimerMMSS(_focusRemainingSeconds),
            label: _activeResearchOverlayLabel,
          ),
        );
      }
    } else {
      unawaited(voiceService.setLifecycleMuted(false));
      unawaited(OsOverlayBridge.hideFloatingTimer());
      if (_isFocusRunning) {
        _syncFocusRemainingFromWallClock();
      }
      unawaited(_syncKokoroPreload());
      unawaited(_replayPendingWidgetActions());
    }
    notifyListeners();
  }

  /// Coordinates OS lifecycle transitions (Android/iOS backgrounding & Windows minimize).
  /// Immediately stops active playback on pause/inactive/hidden/detach;
  /// resyncs accurate Focus wall-clock elapsed seconds on resume (and NEVER auto-speaks).
  Future<void> handleAppLifecycleState(AppLifecycleState state) async {
    if (state == AppLifecycleState.detached) {
      await voiceService.setLifecycleMuted(true);
      await OsOverlayBridge.hideFloatingTimer();
      return;
    }
    if (state == AppLifecycleState.inactive) {
      await voiceService.setLifecycleMuted(true);
      return;
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      await voiceService.setLifecycleMuted(true);
      _handleOsBackgroundChanged(true);
    } else if (state == AppLifecycleState.resumed) {
      await voiceService.setLifecycleMuted(false);
      _handleOsBackgroundChanged(false);
    }
  }

  Future<void> handleMemoryPressure() async {
    await voiceService.kokoro.releaseEngine(keepDiskCache: true);
  }

  Future<void> _loadOrSeedData() async {
    final prefs = await _storage.loadPrefs();
    if (prefs != null) {
      final modeName = prefs['themeMode'] as String? ?? 'system';
      _themeMode = ThemeMode.values.firstWhere(
        (m) => m.name == modeName,
        orElse: () => ThemeMode.system,
      );
      _dynamicAtmosphere = prefs['dynamicAtmosphere'] as bool? ?? false;
      final atmoName = prefs['manualAtmosphere'] as String? ?? 'classic';
      _manualAtmosphere = AuraAtmosphereX.fromName(
        atmoName,
        fallback: AuraAtmosphere.classic,
      );
      _useFahrenheit = prefs['useFahrenheit'] as bool? ?? true;
      _completedFocusSessionsToday = prefs['focusSessions'] as int? ?? 0;
      _focusMinutesToday = prefs['focusMinutes'] as int? ?? 0;
      _focusSecondsToday =
          prefs['focusSeconds'] as int? ?? (_focusMinutesToday * 60);
      _focusTasksCompletedToday = prefs['focusTasksCompleted'] as int? ?? 0;
      _skipFloatingOverlay = prefs['skipFloatingOverlay'] as bool? ?? false;
      _showCalendarEventsInTasks =
          prefs['showCalendarEventsInTasks'] as bool? ?? true;
    }

    final savedLanSync = await _storage.loadLanSyncConfig();
    if (savedLanSync != null) {
      _lanSyncConfig = LanSyncConfig.fromJson(savedLanSync);
    }
    if (_lanSyncConfig.deviceId.trim().isEmpty) {
      final newId = _uuid.v4();
      _lanSyncConfig = _lanSyncConfig.copyWith(
        deviceId: newId,
        deviceName: 'Koshira ${AppConfig.currentPlatformName}',
        deviceFingerprint: LocalSyncCrypto.computeDeviceFingerprint(newId),
      );
      await _storage.saveLanSyncConfig(_lanSyncConfig.toJson());
    } else if (_lanSyncConfig.deviceFingerprint.trim().isEmpty) {
      _lanSyncConfig = _lanSyncConfig.copyWith(
        deviceFingerprint:
            LocalSyncCrypto.computeDeviceFingerprint(_lanSyncConfig.deviceId),
      );
      await _storage.saveLanSyncConfig(_lanSyncConfig.toJson());
    }

    final savedFileSync = await _storage.loadFileSyncConfig();
    if (savedFileSync != null) {
      _fileSyncConfig = FileSyncConfig.fromJson(savedFileSync);
    }

    final savedSyncBanner = await _storage.loadSyncOnboardingPrefs();
    if (savedSyncBanner != null) {
      _syncOnboardingPrefs = SyncOnboardingPrefs.fromJson(savedSyncBanner);
    }

    // Start with a clean workspace — do not auto-create sample projects/lists.
    final savedLists = await _storage.loadLists();
    if (savedLists != null && savedLists.isNotEmpty) {
      _lists = savedLists
          .map((e) => TodoListModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      _lists = [];
    }

    final savedOAuth = await _storage.loadOAuth();
    if (savedOAuth != null) {
      _oauth = OAuthIntegrationState.fromJson(savedOAuth);
    } else if (AppConfig.hasBundledGoogleAuth || AppConfig.hasBundledOutlookAuth) {
      _oauth = OAuthIntegrationState(
        demoMode: false,
        googleClientId: AppConfig.googleClientId,
        outlookClientId: AppConfig.outlookClientId,
      );
    }

    final savedProfile = await _storage.loadUserProfile();
    if (savedProfile != null) {
      _userProfile = UserProfile.fromJson(savedProfile);
      if (_userProfile.isSignedIn) {
        _cloudSyncStatus = 'Signed in as ${_userProfile.email}';
      }
    }
    final savedOnboarding = await _storage.loadOnboardingProgress();
    if (savedOnboarding != null) {
      _onboardingProgress = OnboardingProgress.fromJson(savedOnboarding);
    }
    _hasCompletedWelcome =
        _onboardingProgress.completed ||
        await _storage.isOnboardingDone() ||
        _userProfile.isSignedIn;
    _hasCompletedProductTour =
        await _storage.isProductTourDone() || _hasCompletedWelcome;
    if (prefs != null) {
      _autoCloudSync = prefs['autoCloudSync'] as bool? ?? true;
    }

    final savedQuiet = await _storage.loadQuietHours();
    if (savedQuiet != null) {
      _quietHours = QuietHoursConfig.fromJson(savedQuiet);
    }

    final savedAi = await _storage.loadAiSettings();
    final secureGeminiKey = await _secureKeys.readGeminiApiKey();
    if (savedAi != null) {
      final parsed = AiSettings.fromJson(savedAi);
      if (secureGeminiKey.isEmpty && parsed.geminiApiKey.trim().isNotEmpty) {
        // One-time migration: move legacy plaintext key into platform secure storage
        await _secureKeys.writeGeminiApiKey(parsed.geminiApiKey.trim());
        _aiSettings = parsed;
        await _storage.saveAiSettings(_aiSettings.toJson());
      } else {
        _aiSettings = parsed.copyWith(geminiApiKey: secureGeminiKey);
      }
    } else if (secureGeminiKey.isNotEmpty) {
      _aiSettings = _aiSettings.copyWith(geminiApiKey: secureGeminiKey);
    }

    final savedCalColors = await _storage.loadCalendarColors();
    if (savedCalColors != null) {
      _calendarColors = CalendarColorPrefs.fromJson(savedCalColors);
    }

    final savedPrivacy = await _storage.loadPrivacyMode();
    if (savedPrivacy != null) {
      _privacyMode = ExecutionPrivacyMode.values.firstWhere(
        (m) => m.name == savedPrivacy,
        orElse: () => ExecutionPrivacyMode.hybrid,
      );
    }

    final savedPerms = await _storage.loadPermissions();
    if (savedPerms != null) {
      _permissions = MinimalPermissionsConfig.fromJson(savedPerms);
    }

    final savedVoice = await _storage.loadKoshiraVoice();
    if (savedVoice != null) {
      _voicePrefs = KoshiraVoiceSettings.fromJson(savedVoice);
    }

    final savedIcs = await _storage.loadIcsFeedConfig();
    if (savedIcs != null) {
      _icsFeedConfig = IcsFeedConfig.fromJson(savedIcs);
    }

    final savedDevCal = await _storage.loadDeviceCalendarConfig();
    if (savedDevCal != null) {
      _deviceCalendarConfig = DeviceCalendarSyncConfig.fromJson(savedDevCal);
    }

    final savedNepali = await _storage.loadNepaliCalendarPrefs();
    if (savedNepali != null) {
      _nepaliCalendarPrefs = NepaliCalendarPrefs.fromJson(savedNepali);
    }

    final savedCal = await _storage.loadVoiceCalibration();
    if (savedCal != null) {
      _voiceCalibration = VoiceCalibrationProfile.fromJson(savedCal);
    }

    final savedResearch = await _storage.loadResearchMode();
    if (savedResearch != null) {
      _researchMode = ResearchModeState.fromJson(savedResearch);
    }

    final savedDetox = await _storage.loadDetoxMode();
    if (savedDetox != null) {
      final loaded = DetoxModeState.fromJson(savedDetox);
      // If app closed mid-session, restore gracefully in paused state so user can resume.
      _detoxMode = loaded.status == DetoxStatus.active
          ? loaded.copyWith(status: DetoxStatus.paused)
          : loaded;
    }

    final savedFocus = await _storage.loadFocusSettings();
    if (savedFocus != null) {
      _focusSettings = FocusSettings.fromJson(savedFocus);
      _focusDurationSeconds = _focusSettings.focusMinutes * 60;
      _focusRemainingSeconds = _focusDurationSeconds;
    }

    final savedFocusHistory = await _storage.loadFocusHistory();
    if (savedFocusHistory != null && savedFocusHistory.isNotEmpty) {
      _focusHistory = savedFocusHistory
          .map((e) => FocusSessionRecord.fromJson(e as Map<String, dynamic>))
          .toList();
    }

    final savedUpdatePrefs = await _storage.loadUpdatePrefs();
    if (savedUpdatePrefs != null) {
      _updatePrefs = UpdatePreferences.fromJson(savedUpdatePrefs);
      if (_updatePrefs.lastKnownLatestVersion.isNotEmpty) {
        _availableUpdate = AppUpdateInfo(
          latestVersion: _updatePrefs.lastKnownLatestVersion,
          releaseUrl: _updatePrefs.lastKnownReleaseUrl.isNotEmpty
              ? _updatePrefs.lastKnownReleaseUrl
              : 'https://github.com/${AppConfig.githubRepo}/releases/latest',
          releaseNotes: _updatePrefs.lastKnownReleaseNotes,
          hasUpdate: UpdateService.isNewerVersion(
            _updatePrefs.lastKnownLatestVersion,
            AppConfig.appVersion,
          ),
          channel: _updatePrefs.channel,
        );
      }
    }

    final savedReminders = await _storage.loadReminders();
    if (savedReminders != null && savedReminders.isNotEmpty) {
      _reminders = savedReminders
          .map((e) => ReminderItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      _reminders = [];
    }

    final savedWeather = await _storage.loadWeather();
    if (savedWeather != null) {
      _weather = WeatherData.fromJson(savedWeather);
    }

    final savedBriefing = await _storage.loadBriefing();
    if (savedBriefing != null) {
      _briefingConfig = MorningBriefingConfig.fromJson(savedBriefing);
    }

    // Start with a clean workspace — no auto-seeded tasks, calendar entries,
    // alarms, habits, or reminders.
    final savedTodos = await _storage.loadTodos();
    if (savedTodos != null && savedTodos.isNotEmpty) {
      _todos = savedTodos
          .map((e) => TodoItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      _todos = [];
    }

    final savedEvents = await _storage.loadEvents();
    if (savedEvents != null && savedEvents.isNotEmpty) {
      _events = savedEvents
          .map((e) => CalendarEvent.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      _events = [];
    }

    final savedAlarms = await _storage.loadAlarms();
    if (savedAlarms != null && savedAlarms.isNotEmpty) {
      _alarms = savedAlarms
          .map((e) => AlarmModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      _alarms = [];
    }

    final savedHabits = await _storage.loadHabits();
    if (savedHabits != null && savedHabits.isNotEmpty) {
      _habits = savedHabits
          .map((e) => HabitItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } else {
      _habits = [];
    }

    if (_events.isNotEmpty) {
      _reconcileCalendarDerivedTasks();
    }

    if (_todos.isNotEmpty ||
        _events.isNotEmpty ||
        _habits.isNotEmpty ||
        _alarms.isNotEmpty ||
        _nepaliCalendarPrefs.enabledFestivalReminderIds.isNotEmpty) {
      _refreshSmartReminders();
    }
  }

  // --- Derived Views & Metrics ---

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Projects all connected external calendar events (Google, Outlook, Phone
  /// Calendar, `.ics`) into linked tasks in [_todos] while preserving local
  /// completion state, notes, priority, and subtasks.
  void _reconcileCalendarDerivedTasks({DateTime? now}) {
    _todos = CalendarTaskSyncEngine.reconcile(
      existingTodos: _todos,
      calendarEvents: _events,
      now: now,
    );
  }

  /// Active task list honoring the `"Show calendar events in task list"` toggle.
  List<TodoItem> get visibleTodos => _showCalendarEventsInTasks
      ? List.unmodifiable(_todos)
      : _todos.where((t) => !t.isCalendarDerived).toList();

  List<TodoItem> get myDayTodos {
    final now = DateTime.now();
    return visibleTodos
        .where((t) =>
            t.inMyDay || (t.dueDate != null && _isSameDay(t.dueDate!, now)))
        .toList()
      ..sort(_compareTodos);
  }

  List<TodoItem> get importantTodos =>
      visibleTodos.where((t) => t.isImportant && !t.isCompleted).toList()
        ..sort(_compareTodos);

  List<TodoItem> get plannedTodos =>
      visibleTodos.where((t) => t.dueDate != null).toList()
        ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));

  List<TodoItem> get koshiraOnlyTodos =>
      _todos.where((t) => !t.isCalendarDerived).toList()..sort(_compareTodos);

  List<TodoItem> get calendarSyncedTodos => _todos
      .where((t) =>
          t.isCalendarDerived ||
          t.source == TaskSource.outlook ||
          t.source == TaskSource.google ||
          t.listId == 'from_calendars')
      .toList()
    ..sort(_compareTodos);

  List<TodoItem> get googleCalendarTodos => _todos
      .where((t) =>
          t.isCalendarDerived &&
          (t.source == TaskSource.google || t.calendarLink?.provider == 'google'))
      .toList()
    ..sort(_compareTodos);

  List<TodoItem> get outlookCalendarTodos => _todos
      .where((t) =>
          t.isCalendarDerived &&
          (t.source == TaskSource.outlook ||
              t.calendarLink?.provider == 'outlook'))
      .toList()
    ..sort(_compareTodos);

  List<TodoItem> get phoneCalendarTodos => _todos
      .where(
          (t) => t.isCalendarDerived && t.calendarLink?.provider == 'phone')
      .toList()
    ..sort(_compareTodos);

  List<TodoItem> get upcomingTodos {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    return visibleTodos
        .where((t) =>
            !t.isCompleted &&
            t.dueDate != null &&
            !t.dueDate!.isBefore(startOfToday))
        .toList()
      ..sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
  }

  List<TodoItem> get completedTodos =>
      visibleTodos.where((t) => t.isCompleted).toList()..sort(_compareTodos);

  Future<void> setShowCalendarEventsInTasks(bool show) async {
    if (_showCalendarEventsInTasks == show) return;
    _showCalendarEventsInTasks = show;
    notifyListeners();
    await _persistPrefs();
    unawaited(syncHomeWidgets());
  }

  Future<void> updateNepaliCalendarPrefs(NepaliCalendarPrefs next) async {
    _nepaliCalendarPrefs = next;
    _refreshSmartReminders();
    notifyListeners();
    await _storage.saveNepaliCalendarPrefs(_nepaliCalendarPrefs.toJson());
    await _storage.saveReminders(_reminders.map((r) => r.toJson()).toList());
  }

  Future<void> toggleNepaliFestivalReminder(String festivalId) async {
    final current =
        List<String>.from(_nepaliCalendarPrefs.enabledFestivalReminderIds);
    if (current.contains(festivalId)) {
      current.remove(festivalId);
    } else {
      current.add(festivalId);
    }
    await updateNepaliCalendarPrefs(
      _nepaliCalendarPrefs.copyWith(enabledFestivalReminderIds: current),
    );
  }

  /// Finds the original [CalendarEvent] linked to a calendar-derived task.
  CalendarEvent? findLinkedCalendarEvent(TodoItem task) {
    final origId = task.calendarLink?.originalEventId ?? task.externalId;
    if (origId == null || origId.isEmpty) return null;
    for (final e in _events) {
      if (e.id == origId) return e;
    }
    return null;
  }

  /// Manually reconciles external events (e.g. after importing or editing
  /// external events in tests or sync flows) and persists linked tasks.
  Future<void> syncCalendarEventsToTasks({DateTime? now}) async {
    _reconcileCalendarDerivedTasks(now: now);
    _refreshSmartReminders();
    notifyListeners();
    await _persistTodos();
    unawaited(syncHomeWidgets());
  }

  List<TodoItem> todosForList(String listId) =>
      _todos.where((t) => t.listId == listId).toList()..sort(_compareTodos);

  List<CalendarEvent> eventsForDay(DateTime day) =>
      _events.where((e) => _isSameDay(e.startTime, day)).toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));

  List<CalendarEvent> get todayEvents => eventsForDay(DateTime.now());

  double get todayCompletionRatio {
    final todayItems = myDayTodos;
    if (todayItems.isEmpty) return 0.0;
    final done = todayItems.where((t) => t.isCompleted).length;
    return done / todayItems.length;
  }

  int get topHabitStreak {
    final now = DateTime.now();
    int best = 0;
    for (final h in _habits) {
      final s = h.currentStreak(now);
      if (s > best) best = s;
    }
    return best;
  }

  int _compareTodos(TodoItem a, TodoItem b) {
    if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
    if (a.isImportant != b.isImportant) return a.isImportant ? -1 : 1;
    return b.priority.index.compareTo(a.priority.index);
  }

  // --- Task & Subtask Mutations ---

  Future<TodoItem> addQuickTask(String rawInput, {String? fallbackListId}) async {
    final parsed = NaturalLanguageParser.parse(rawInput);
    String resolvedListId = fallbackListId ?? '';
    if (parsed.listTag != null) {
      final match = _lists.where(
        (l) => l.name.toLowerCase().contains(parsed.listTag!.toLowerCase()),
      );
      if (match.isNotEmpty) {
        resolvedListId = match.first.id;
      } else {
        final newList = await createList(parsed.listTag!, 'label', 0xFF9333EA);
        resolvedListId = newList.id;
      }
    }

    final item = TodoItem(
      id: _uuid.v4(),
      title: parsed.title,
      listId: resolvedListId,
      inMyDay: parsed.inMyDay,
      dueDate: parsed.dueDate,
      priority: parsed.priority,
      isImportant: parsed.priority == TaskPriority.urgent,
      recurrence: parsed.recurrence,
      recurrenceConfig: parsed.recurrenceConfig,
      createdAt: DateTime.now(),
    );
    _todos.insert(0, item);
    _refreshSmartReminders();
    notifyListeners();
    await _persistTodos();
    return item;
  }

  Future<TodoItem> addFullTodo({
    required String title,
    String notes = '',
    String listId = 'personal',
    bool inMyDay = true,
    bool isImportant = false,
    DateTime? dueDate,
    DateTime? reminderAt,
    TaskPriority priority = TaskPriority.medium,
    RecurrenceRule recurrence = RecurrenceRule.none,
    RecurrenceConfig? recurrenceConfig,
    List<String> stepTitles = const [],
    int estimatedMinutes = 25,
    bool alsoCreateCalendarBlock = false,
  }) async {
    final resolvedConfig = recurrenceConfig ??
        switch (recurrence) {
          RecurrenceRule.none => const RecurrenceConfig(),
          RecurrenceRule.daily =>
            const RecurrenceConfig(frequency: RecurrenceFrequency.daily),
          RecurrenceRule.weekdays => const RecurrenceConfig(
              frequency: RecurrenceFrequency.weekdays,
              weekdays: [1, 2, 3, 4, 5],
            ),
          RecurrenceRule.weekly =>
            const RecurrenceConfig(frequency: RecurrenceFrequency.weekly),
          RecurrenceRule.monthly =>
            const RecurrenceConfig(frequency: RecurrenceFrequency.monthly),
        };
    final item = TodoItem(
      id: _uuid.v4(),
      title: title.trim(),
      notes: notes.trim(),
      listId: listId,
      inMyDay: inMyDay,
      isImportant: isImportant,
      dueDate: dueDate,
      reminderAt: reminderAt,
      priority: priority,
      recurrence: recurrence,
      recurrenceConfig: resolvedConfig,
      estimatedMinutes: estimatedMinutes,
      subTasks: stepTitles
          .where((s) => s.trim().isNotEmpty)
          .map((s) => SubTask(id: _uuid.v4(), title: s.trim()))
          .toList(),
      createdAt: DateTime.now(),
    );
    _todos.insert(0, item);

    if (alsoCreateCalendarBlock && dueDate != null) {
      _events.add(
        CalendarEvent(
          id: 'local_evt_${_uuid.v4()}',
          title: item.title,
          description: item.notes.isNotEmpty
              ? item.notes
              : 'Scheduled via Koshira To-Do Wizard',
          startTime: dueDate,
          endTime: dueDate.add(Duration(minutes: estimatedMinutes)),
          source: TaskSource.local,
        ),
      );
      await _persistEvents();
    }

    _refreshSmartReminders();
    notifyListeners();
    await _persistTodos();
    return item;
  }

  Future<void> updateTodo(TodoItem updated) async {
    final idx = _todos.indexWhere((t) => t.id == updated.id);
    if (idx == -1) return;
    _todos[idx] = updated;
    notifyListeners();
    await _persistTodos();
  }

  Future<void> toggleTodoCompleted(String id) async {
    final idx = _todos.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    final current = _todos[idx];
    final nextDone = !current.isCompleted;
    _todos[idx] = current.copyWith(
      isCompleted: nextDone,
      completedAt: nextDone ? DateTime.now() : null,
      clearCompletedAt: !nextDone,
    );

    // Automatically spawn next occurrence for recurring tasks when ticked off
    if (nextDone && current.recurrenceConfig.isRecurring) {
      final baseDue = current.dueDate ?? DateTime.now();
      final nextDate = current.recurrenceConfig.nextOccurrence(baseDue);
      if (nextDate != null) {
        final nextRecurrence = current.recurrenceConfig.copyWith(
          completedOccurrences:
              current.recurrenceConfig.completedOccurrences + 1,
        );
        final nextTask = TodoItem(
          id: _uuid.v4(),
          title: current.title,
          notes: current.notes,
          listId: current.listId,
          isImportant: current.isImportant,
          inMyDay: _isSameDay(nextDate, DateTime.now()),
          dueDate: nextDate,
          reminderAt: current.reminderAt != null && current.dueDate != null
              ? nextDate.subtract(
                  current.dueDate!.difference(current.reminderAt!),
                )
              : null,
          priority: current.priority,
          recurrence: current.recurrence,
          recurrenceConfig: nextRecurrence,
          estimatedMinutes: current.estimatedMinutes,
          subTasks: current.subTasks
              .map((s) => SubTask(id: _uuid.v4(), title: s.title))
              .toList(),
          createdAt: DateTime.now(),
        );
        _todos.insert(0, nextTask);
      }
    }

    _refreshSmartReminders();
    notifyListeners();
    await _persistTodos();
  }

  Future<void> toggleTodoImportant(String id) async {
    final idx = _todos.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    _todos[idx] = _todos[idx].copyWith(isImportant: !_todos[idx].isImportant);
    notifyListeners();
    await _persistTodos();
  }

  Future<void> toggleSubTask(String todoId, String subTaskId) async {
    final idx = _todos.indexWhere((t) => t.id == todoId);
    if (idx == -1) return;
    final todo = _todos[idx];
    final updatedSteps = todo.subTasks
        .map((s) =>
            s.id == subTaskId ? s.copyWith(isCompleted: !s.isCompleted) : s)
        .toList();
    final allDone =
        updatedSteps.isNotEmpty && updatedSteps.every((s) => s.isCompleted);
    _todos[idx] = todo.copyWith(
      subTasks: updatedSteps,
      isCompleted: allDone ? true : todo.isCompleted,
      completedAt: allDone ? DateTime.now() : todo.completedAt,
    );
    notifyListeners();
    await _persistTodos();
  }

  Future<void> addSubTask(String todoId, String title) async {
    if (title.trim().isEmpty) return;
    final idx = _todos.indexWhere((t) => t.id == todoId);
    if (idx == -1) return;
    final todo = _todos[idx];
    final next = [
      ...todo.subTasks,
      SubTask(id: _uuid.v4(), title: title.trim()),
    ];
    _todos[idx] = todo.copyWith(subTasks: next);
    notifyListeners();
    await _persistTodos();
  }

  Future<void> removeSubTask(String todoId, String subTaskId) async {
    final idx = _todos.indexWhere((t) => t.id == todoId);
    if (idx == -1) return;
    final todo = _todos[idx];
    _todos[idx] = todo.copyWith(
      subTasks: todo.subTasks.where((s) => s.id != subTaskId).toList(),
    );
    notifyListeners();
    await _persistTodos();
  }

  Future<void> deleteTodo(String id) async {
    _todos.removeWhere((t) => t.id == id);
    if (_focusedTaskId == id) _focusedTaskId = null;
    notifyListeners();
    await _persistTodos();
  }

  Future<TodoListModel> createList(
    String name,
    String iconName,
    int colorValue,
  ) async {
    final list = TodoListModel(
      id: _uuid.v4(),
      name: name.trim(),
      iconName: iconName,
      colorValue: colorValue,
    );
    _lists.add(list);
    notifyListeners();
    await _storage.saveLists(_lists.map((l) => l.toJson()).toList());
    return list;
  }

  Future<void> deleteList(String listId) async {
    _lists.removeWhere((l) => l.id == listId && !l.isBuiltIn);
    _todos = _todos
        .map((t) => t.listId == listId ? t.copyWith(listId: 'personal') : t)
        .toList();
    notifyListeners();
    await _storage.saveLists(_lists.map((l) => l.toJson()).toList());
    await _persistTodos();
  }

  // --- Calendar & OAuth Sync ---

  Future<void> addCalendarEvent({
    required String title,
    String description = '',
    String location = '',
    required DateTime startTime,
    required DateTime endTime,
    TaskSource source = TaskSource.local,
    bool alsoAddToTodos = false,
  }) async {
    final evt = CalendarEvent(
      id: _uuid.v4(),
      title: title.trim(),
      description: description.trim(),
      location: location.trim(),
      startTime: startTime,
      endTime: endTime,
      source: source,
    );
    _events.add(evt);
    if (evt.source != TaskSource.local || evt.isDeviceCalendar || evt.isReadOnly) {
      _reconcileCalendarDerivedTasks();
      await _persistTodos();
    } else if (alsoAddToTodos) {
      await convertEventToTodo(evt);
    }
    notifyListeners();
    await _persistEvents();
  }

  Future<void> toggleCalendarEventCompleted(String eventId) async {
    final idx = _events.indexWhere((e) => e.id == eventId);
    if (idx == -1) return;
    _events[idx] = _events[idx].copyWith(isCompleted: !_events[idx].isCompleted);
    notifyListeners();
    await _persistEvents();
  }

  Future<void> convertEventToTodo(CalendarEvent event) async {
    if (_todos.any((t) => t.externalId == event.id)) return;
    _todos.insert(
      0,
      TodoItem(
        id: _uuid.v4(),
        externalId: event.id,
        title: event.title,
        notes: [
          if (event.location.isNotEmpty) 'Location: ${event.location}',
          if (event.description.isNotEmpty) event.description,
        ].join('\n'),
        listId: 'from_calendars',
        inMyDay: _isSameDay(event.startTime, DateTime.now()),
        dueDate: event.startTime,
        source: event.source,
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
    await _persistTodos();
  }

  /// Zero-login native OS Device Calendar permission + discovery (Android
  /// `CalendarContract`: automatically lists Google, Outlook, Exchange, and
  /// local calendars synced on the phone with zero OAuth setup).
  Future<bool> requestAndDiscoverDeviceCalendars() async {
    if (!DeviceCalendarService.isSupportedPlatform) {
      _deviceCalendarConfig = _deviceCalendarConfig.copyWith(
        lastStatus: 'Native Device Calendar sync is available on Android (use .ics on desktop)',
      );
      notifyListeners();
      return false;
    }
    final granted = await DeviceCalendarService.requestPermission();
    if (!granted) {
      _deviceCalendarConfig = _deviceCalendarConfig.copyWith(
        enabled: false,
        lastStatus: 'Calendar permission denied — grant permission in App Settings to sync phone calendars.',
      );
      notifyListeners();
      await _storage.saveDeviceCalendarConfig(_deviceCalendarConfig.toJson());
      return false;
    }

    final discovered = await DeviceCalendarService.listCalendars();
    final existingSel = _deviceCalendarConfig.selectedCalendarIds.toSet();
    final selectedIds = existingSel.isNotEmpty
        ? discovered
            .where((c) => existingSel.contains(c.id))
            .map((c) => c.id)
            .toList()
        : discovered.map((c) => c.id).toList();

    _deviceCalendarConfig = _deviceCalendarConfig.copyWith(
      enabled: true,
      discoveredCalendars: discovered,
      selectedCalendarIds: selectedIds,
      lastStatus: discovered.isEmpty
          ? 'Permission granted, but no visible calendars found on device.'
          : 'Found ${discovered.length} phone calendar(s) · ${selectedIds.length} selected',
    );
    notifyListeners();
    await _storage.saveDeviceCalendarConfig(_deviceCalendarConfig.toJson());
    if (selectedIds.isNotEmpty) {
      await syncDeviceCalendarsNow();
    }
    return true;
  }

  Future<void> toggleDeviceCalendarSelection(
    String calendarId,
    bool selected,
  ) async {
    final next = List<String>.from(_deviceCalendarConfig.selectedCalendarIds);
    if (selected && !next.contains(calendarId)) {
      next.add(calendarId);
    } else if (!selected) {
      next.remove(calendarId);
    }
    _deviceCalendarConfig = _deviceCalendarConfig.copyWith(
      selectedCalendarIds: next,
      enabled: next.isNotEmpty,
    );
    notifyListeners();
    await _storage.saveDeviceCalendarConfig(_deviceCalendarConfig.toJson());
    await syncDeviceCalendarsNow();
  }

  /// Fetches events from the user's toggled OS calendars and merges them
  /// cleanly alongside Koshira-owned events and read-only `.ics` feed events.
  Future<int> syncDeviceCalendarsNow() async {
    if (!DeviceCalendarService.isSupportedPlatform ||
        !_deviceCalendarConfig.enabled) {
      return 0;
    }
    final hasPerm = await DeviceCalendarService.hasPermission();
    if (!hasPerm) {
      _deviceCalendarConfig = _deviceCalendarConfig.copyWith(
        lastStatus: 'Calendar permission required — tap Connect Phone Calendars.',
      );
      notifyListeners();
      return 0;
    }

    _isSyncingCalendar = true;
    notifyListeners();
    try {
      final fetched = await DeviceCalendarService.fetchEvents(
        calendarIds: _deviceCalendarConfig.selectedCalendarIds,
      );
      _events = DeviceCalendarService.mergeWithExisting(
        existing: _events,
        incomingDeviceEvents: fetched,
      );
      final now = DateTime.now();
      _deviceCalendarConfig = _deviceCalendarConfig.copyWith(
        lastSyncedAt: now,
        cachedEventCount: fetched.length,
        lastStatus:
            'Synced ${fetched.length} phone calendar event(s) at ${DateFormat('h:mm a').format(now)}',
      );
      _syncStatusMessage = _deviceCalendarConfig.lastStatus;
      _reconcileCalendarDerivedTasks(now: now);
      _refreshSmartReminders();
      await _persistEvents();
      await _persistTodos();
      await _storage.saveDeviceCalendarConfig(_deviceCalendarConfig.toJson());
      unawaited(syncHomeWidgets());
      return fetched.length;
    } finally {
      _isSyncingCalendar = false;
      notifyListeners();
    }
  }

  Future<void> updateIcsFeeds({
    String? googleIcsUrl,
    String? outlookIcsUrl,
  }) async {
    _icsFeedConfig = _icsFeedConfig.copyWith(
      googleIcsUrl: googleIcsUrl != null
          ? IcsImportService.normalizeFeedUrl(googleIcsUrl)
          : _icsFeedConfig.googleIcsUrl,
      outlookIcsUrl: outlookIcsUrl != null
          ? IcsImportService.normalizeFeedUrl(outlookIcsUrl)
          : _icsFeedConfig.outlookIcsUrl,
    );
    notifyListeners();
    await _storage.saveIcsFeedConfig(_icsFeedConfig.toJson());
  }

  /// Zero-login private `.ics` feed sync for Google Calendar & Outlook.
  /// Imported `.ics` events are cached locally as read-only items while
  /// Koshira-owned local events stay 100% intact and editable.
  Future<int> syncIcsFeedsNow() async {
    if (!_icsFeedConfig.hasAnyFeed) {
      _icsFeedConfig = _icsFeedConfig.copyWith(
        lastStatus: 'No .ics URLs configured yet',
        cachedEventCount: _events.where((e) => e.isReadOnly).length,
      );
      notifyListeners();
      await _storage.saveIcsFeedConfig(_icsFeedConfig.toJson());
      return 0;
    }

    _isSyncingCalendar = true;
    notifyListeners();
    try {
      final fetched = <CalendarEvent>[];
      final notes = <String>[];

      if (_icsFeedConfig.googleIcsUrl.trim().isNotEmpty) {
        final gRes = await IcsImportService.fetchFeedFromUrl(
          _icsFeedConfig.googleIcsUrl,
          source: TaskSource.google,
        );
        if (gRes.ok) {
          fetched.addAll(gRes.events);
          notes.add('Google .ics: ${gRes.events.length}');
        } else {
          notes.add('Google .ics error: ${gRes.message}');
        }
      }

      if (_icsFeedConfig.outlookIcsUrl.trim().isNotEmpty) {
        final oRes = await IcsImportService.fetchFeedFromUrl(
          _icsFeedConfig.outlookIcsUrl,
          source: TaskSource.outlook,
        );
        if (oRes.ok) {
          fetched.addAll(oRes.events);
          notes.add('Outlook .ics: ${oRes.events.length}');
        } else {
          notes.add('Outlook .ics error: ${oRes.message}');
        }
      }

      // Preserve ALL Koshira-owned local events & Device Calendar events;
      // replace only cached read-only URL `.ics` feed events cleanly without duplicates.
      final preserved = _events
          .where((e) =>
              e.isDeviceCalendar || !e.isReadOnly || (e.feedUrl ?? '').isEmpty)
          .toList();
      final byId = <String, CalendarEvent>{
        for (final e in preserved) e.id: e,
        for (final e in fetched) e.id: e,
      };
      _events = byId.values.toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));

      final statusText = notes.isEmpty
          ? 'Synced ${fetched.length} read-only .ics events'
          : notes.join(' · ');
      _icsFeedConfig = _icsFeedConfig.copyWith(
        lastFetchedAt: DateTime.now(),
        lastStatus: statusText,
        cachedEventCount: fetched.length,
      );
      _syncStatusMessage = statusText;
      _reconcileCalendarDerivedTasks();
      _refreshSmartReminders();
      await _persistEvents();
      await _persistTodos();
      await _storage.saveIcsFeedConfig(_icsFeedConfig.toJson());
      unawaited(syncHomeWidgets());
      return fetched.length;
    } finally {
      _isSyncingCalendar = false;
      notifyListeners();
    }
  }

  Future<void> syncCalendars() async {
    _isSyncingCalendar = true;
    notifyListeners();
    try {
      int deviceCount = 0;
      if (_deviceCalendarConfig.enabled &&
          _deviceCalendarConfig.selectedCalendarIds.isNotEmpty) {
        deviceCount = await syncDeviceCalendarsNow();
      }
      int icsCount = 0;
      if (_icsFeedConfig.hasAnyFeed) {
        icsCount = await syncIcsFeedsNow();
      }
      if (_oauth.googleConnected || _oauth.outlookConnected) {
        final result = await CalendarSyncService.syncAll(_oauth);
        final kept = _events
            .where((e) =>
                e.source == TaskSource.local ||
                e.isDeviceCalendar ||
                (e.feedUrl ?? '').isNotEmpty)
            .toList();
        final byId = <String, CalendarEvent>{
          for (final e in kept) e.id: e,
          for (final e in result.events) e.id: e,
        };
        _events = byId.values.toList()
          ..sort((a, b) => a.startTime.compareTo(b.startTime));

        for (final incoming in result.scheduledTodos) {
          final existingIdx = _todos.indexWhere(
            (t) => t.id == incoming.id ||
                (incoming.externalId != null && t.externalId == incoming.externalId),
          );
          if (existingIdx == -1) {
            _todos.add(incoming);
          }
        }

        _oauth = _oauth.copyWith(lastSyncedAt: DateTime.now());
        _syncStatusMessage = icsCount > 0
            ? '${result.message} · $icsCount .ics events'
            : result.message;
        _reconcileCalendarDerivedTasks();
        _refreshSmartReminders();
        await _persistEvents();
        await _persistTodos();
        await _storage.saveOAuth(_oauth.toJson());
      } else if (!_icsFeedConfig.hasAnyFeed && deviceCount == 0) {
        _syncStatusMessage =
            'Connect Phone Calendars or paste a private .ics URL in Settings → Calendar Sync (zero login).';
      }
      unawaited(syncHomeWidgets());
    } finally {
      _isSyncingCalendar = false;
      notifyListeners();
    }
  }

  Future<void> updateOAuthConfig({
    bool? demoMode,
    String? googleClientId,
    String? outlookClientId,
  }) async {
    _oauth = _oauth.copyWith(
      demoMode: demoMode,
      googleClientId: googleClientId,
      outlookClientId: outlookClientId,
    );
    notifyListeners();
    await _storage.saveOAuth(_oauth.toJson());
    if (demoMode != null) {
      await syncCalendars();
    }
  }

  Future<bool> connectGoogleAccount() async {
    final result = await signInWithGmailDetailed();
    return result.isSuccess;
  }

  Future<bool> connectOutlookAccount() async {
    final result = await CalendarSyncService.signInOutlook(
      clientId: _oauth.outlookClientId,
    );
    if (result == null) return false;
    _oauth = _oauth.copyWith(
      demoMode: false,
      outlookConnected: true,
      outlookAccessToken: result.accessToken,
      outlookEmail: result.email,
    );
    notifyListeners();
    await _storage.saveOAuth(_oauth.toJson());
    await syncCalendars();
    return true;
  }

  Future<void> disconnectAccount(TaskSource source) async {
    if (source == TaskSource.google) {
      _oauth = _oauth.copyWith(
        googleConnected: false,
        googleAccessToken: '',
        googleEmail: '',
      );
    } else if (source == TaskSource.outlook) {
      _oauth = _oauth.copyWith(
        outlookConnected: false,
        outlookAccessToken: '',
        outlookEmail: '',
      );
    }
    notifyListeners();
    await _storage.saveOAuth(_oauth.toJson());
  }

  // --- Weather ---

  Future<void> refreshWeather({
    String? city,
    double? latitude,
    double? longitude,
  }) async {
    _isLoadingWeather = true;
    notifyListeners();
    try {
      final fetched = await WeatherService.fetchWeather(
        city: city ?? _weather.city,
        latitude: latitude ?? _weather.latitude,
        longitude: longitude ?? _weather.longitude,
      );
      _weather = fetched;
      await _storage.saveWeather(_weather.toJson());
    } finally {
      _isLoadingWeather = false;
      notifyListeners();
    }
  }

  // --- Alarms & Morning Voice Briefing ---

  void _startAlarmClockTicker() {
    _clockTimer?.cancel();
    _clockTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      final now = DateTime.now();
      final minuteKey =
          '${now.year}-${now.month}-${now.day}-${now.hour}:${now.minute}';
      if (_lastTriggeredAlarmMinuteKey != minuteKey) {
        for (final alarm in _alarms) {
          if (!alarm.enabled) continue;
          final matchesDay =
              alarm.weekdays.isEmpty || alarm.weekdays.contains(now.weekday);
          if (matchesDay &&
              alarm.hour == now.hour &&
              alarm.minute == now.minute) {
            _lastTriggeredAlarmMinuteKey = minuteKey;
            triggerAlarm(alarm);
            break;
          }
        }
      }
      // Dispatch any newly due cross-platform reminders (honoring Quiet Hours & Focus Suppression)
      for (final rem in _reminders) {
        if (rem.isDueNow && !_dispatchedReminderIds.contains(rem.id)) {
          if (isSuppressingNotifications &&
              rem.type != ReminderType.morningBriefing) {
            if (!_suppressedDuringFocus.any((r) => r.id == rem.id)) {
              _suppressedDuringFocus.add(rem);
              notifyListeners();
            }
            continue;
          }
          _dispatchedReminderIds.add(rem.id);
          unawaited(
            ReminderService.notifyOsIfAllowed(
              reminder: rem,
              quietHours: _quietHours,
            ),
          );
          final shouldSpeakRem = !_isHydrating &&
              ((rem.type == ReminderType.meeting &&
                      _voicePrefs.speakMeetingReminders) ||
                  (rem.type != ReminderType.meeting &&
                      _voicePrefs.speakTaskReminders));
          if (shouldSpeakRem) {
            unawaited(speakReminder(rem));
          }
          notifyListeners();
        }
      }

      // Enforce Scheduled Hard Lock automatically whenever entering the window
      if (_detoxMode.isHardLockActiveAt(now) &&
          _detoxMode.status != DetoxStatus.active) {
        unawaited(_activateHardLockWindowSilently());
      }
    });
  }

  void triggerAlarm(AlarmModel alarm) {
    _ringingAlarm = alarm;
    notifyListeners();
  }

  Future<void> dismissRingingAlarm({required bool showBriefing}) async {
    final alarm = _ringingAlarm;
    _ringingAlarm = null;
    notifyListeners();
    if (showBriefing && (alarm?.showMorningBriefing ?? true)) {
      await sendMorningBriefingNotificationNow();
      if (_voicePrefs.speakMorningBriefing) {
        unawaited(speakMorningBriefing(userExplicitlyPressedPlay: false));
      }
    }
  }

  void snoozeRingingAlarm() {
    _ringingAlarm = null;
    notifyListeners();
  }

  String get currentBriefingText {
    final highPriority = activeReminders
        .where((r) =>
            r.type == ReminderType.task ||
            r.type == ReminderType.meeting ||
            r.type == ReminderType.focusSessionStart)
        .take(3)
        .toList();
    return MorningBriefingService.buildBriefingText(
      config: _briefingConfig,
      weather: _weather,
      useFahrenheit: _useFahrenheit,
      todayEvents: todayEvents,
      todayTodos: myDayTodos,
      allTodos: _todos,
      highPriorityReminders: highPriority,
      activeHabits: _habits,
      focusSettings: _focusSettings,
    );
  }

  Future<void> sendMorningBriefingNotificationNow() async {
    final summary = MorningBriefingService.buildNotificationSummary(
      weather: _weather,
      useFahrenheit: _useFahrenheit,
      todayEvents: todayEvents,
      allTodos: _todos,
    );
    final rem = ReminderItem(
      id: _uuid.v4(),
      title: 'Koshira Morning Briefing',
      body: summary,
      type: ReminderType.morningBriefing,
      scheduledAt: DateTime.now(),
    );
    await ReminderService.notifyOsIfAllowed(
      reminder: rem,
      quietHours: _quietHours,
    );
  }

  // --- Unified Voice System (Device Voice Default + On-Demand Instant 2-Voice Kokoro, ZERO Fallback) ---

  Future<void> updateVoicePrefs(KoshiraVoiceSettings next) async {
    _voicePrefs = next;
    notifyListeners();
    await _storage.saveKoshiraVoice(_voicePrefs.toJson());
    unawaited(_syncKokoroPreload());
  }

  Future<void> setVoiceType(KoshiraVoiceType type) async {
    voiceService.clearError();
    await updateVoicePrefs(_voicePrefs.copyWith(voiceType: type));
    if (voiceService.isSpeaking) {
      await voiceService.stop();
    }
  }

  /// Strictly event-driven speech helper: NEVER speaks while hydrating,
  /// loading state, or minimized/backgrounded.
  Future<void> speakText(
    String text, {
    bool enqueue = false,
    String sourceTag = 'general',
  }) {
    if (_isHydrating || !_isLoaded || _isAppBackgrounded) return Future.value();
    return voiceService.speak(
      text,
      _voicePrefs,
      enqueue: enqueue,
      sourceTag: sourceTag,
    );
  }

  Future<void> pauseSpeaking() => voiceService.pause();
  Future<void> resumeSpeaking() => voiceService.resume();
  Future<void> stopSpeaking() => voiceService.stop();
  Future<void> cancelAllSpeech() => voiceService.cancelAll();

  Future<void> retryLastSpeech() => voiceService.retryLast(
        overrideSettings: _voicePrefs,
      );

  Future<void> switchToDeviceVoiceAndRetry() async {
    await setVoiceType(KoshiraVoiceType.deviceVoice);
    await voiceService.retryLast(
      overrideSettings: _voicePrefs,
    );
  }

  void dismissSpeechError() => voiceService.clearError();

  Future<void> previewVoice() => voiceService.preview(_voicePrefs);

  /// Morning Briefing 2.0: automatically suppresses audio readout when device
  /// is on Silent/DND or outside the configured morning/quiet window unless
  /// the user explicitly pressed the Play button.
  Future<void> speakMorningBriefing({
    bool userExplicitlyPressedPlay = true,
    bool? deviceSilentOverride,
    DateTime? nowOverride,
  }) async {
    final isSilent =
        deviceSilentOverride ?? await DeviceBridge.isDeviceSilentOrDnd();
    final check = MorningBriefingService.shouldSuppressBriefingAudio(
      now: nowOverride ?? DateTime.now(),
      config: _briefingConfig,
      quietHours: _quietHours,
      deviceSilentOrDnd: isSilent,
      userExplicitlyPressedPlay: userExplicitlyPressedPlay,
    );
    if (check.suppress) {
      _briefingAudioNotice = check.reason;
      notifyListeners();
      return;
    }
    _briefingAudioNotice = null;
    notifyListeners();
    await speakText(currentBriefingText, sourceTag: 'morning_briefing');
  }

  /// Morning Briefing 2.0 actionable chip: reschedules all overdue tasks to today.
  Future<int> rescheduleOverdueTasksToToday() async {
    final overdue = overdueTodos;
    if (overdue.isEmpty) return 0;
    final now = DateTime.now();
    final todayDue = DateTime(now.year, now.month, now.day, 17, 0);
    for (final t in overdue) {
      final idx = _todos.indexWhere((x) => x.id == t.id);
      if (idx != -1) {
        _todos[idx] = _todos[idx].copyWith(dueDate: todayDue, inMyDay: true);
      }
    }
    _refreshSmartReminders();
    notifyListeners();
    await _persistTodos();
    return overdue.length;
  }

  /// Opt-in 100% on-device Hands-Free Wake Word ("Hey Koshira") toggle.
  Future<bool> setWakeWordEnabled(bool enabled) async {
    if (enabled) {
      final hasMic = await DeviceBridge.hasMicrophonePermission();
      if (!hasMic) {
        final granted = await requestVoiceAndSpeechPermissions();
        if (!granted) {
          _lastWakeWordFeedback =
              'Microphone permission denied — Wake Word remains off.';
          notifyListeners();
          return false;
        }
      }
      await updateVoicePrefs(_voicePrefs.copyWith(wakeWordEnabled: true));
      await DeviceBridge.startWakeWordService(_voicePrefs.wakePhrase);
      _lastWakeWordFeedback =
          'Listening on-device for "${_voicePrefs.wakePhrase}"';
      notifyListeners();
      return true;
    } else {
      await updateVoicePrefs(_voicePrefs.copyWith(wakeWordEnabled: false));
      await DeviceBridge.stopWakeWordService();
      _lastWakeWordFeedback = 'Hands-free wake word disabled.';
      notifyListeners();
      return false;
    }
  }

  Future<void> setWakePhrase(String phrase) async {
    final clean = phrase.trim().isEmpty ? 'Hey Koshira' : phrase.trim();
    await updateVoicePrefs(_voicePrefs.copyWith(wakePhrase: clean));
    if (_voicePrefs.wakeWordEnabled) {
      await DeviceBridge.startWakeWordService(clean);
    }
  }

  /// Zero-latency wake-word pipeline:
  /// Wake phrase -> local intent parser -> execute action -> instant Kokoro confirmation
  /// (automatically respects Quiet Hours and device silent/DND mode).
  Future<ProductivityCommandOutcome?> handleWakeWordUtterance(
    String rawUtterance, {
    bool? deviceSilentOverride,
    DateTime? nowOverride,
  }) async {
    final stripped = ProductivityCommandParser.stripWakePhrase(
      rawUtterance,
      customWakePhrase: _voicePrefs.wakePhrase,
    );
    if (stripped.isEmpty) {
      // User said only "Hey Koshira" -> capture follow-up spoken command
      final followUp = await DeviceBridge.listenOnce(
        prompt: 'Listening for your Koshira command...',
      );
      if (followUp == null || followUp.trim().isEmpty) return null;
      return handleWakeWordUtterance(
        followUp,
        deviceSilentOverride: deviceSilentOverride,
        nowOverride: nowOverride,
      );
    }
    final isSilent =
        deviceSilentOverride ?? await DeviceBridge.isDeviceSilentOrDnd();
    final isQuiet = _quietHours.isQuietAt(nowOverride ?? DateTime.now());
    final outcome = await executeProductivityCommand(
      rawUtterance,
      speakOutcome: !isSilent && !isQuiet,
    );
    _lastWakeWordFeedback = 'Heard "$stripped" → ${outcome.summary}';
    notifyListeners();
    return outcome;
  }

  Future<void> speakReminder(ReminderItem rem) => speakText(
        '${rem.type.label}: ${rem.title}. ${rem.body}',
        enqueue: true,
        sourceTag: 'reminder',
      );

  Future<void> announceResearchSession(
    String message, {
    String? oneShotToken,
  }) async {
    if (_isHydrating || !_isLoaded || _isAppBackgrounded) return;
    if (!_voicePrefs.speakResearchAnnouncements) return;
    if (oneShotToken != null) {
      if (_announcedSessionTokens.contains(oneShotToken)) return;
      _announcedSessionTokens.add(oneShotToken);
      if (_announcedSessionTokens.length > 64) {
        _announcedSessionTokens.remove(_announcedSessionTokens.first);
      }
    }
    await speakText(message, enqueue: false, sourceTag: 'research');
  }

  Future<void> announceDetoxMessage(String message) async {
    if (_isHydrating || !_isLoaded || _isAppBackgrounded) return;
    if (_voicePrefs.speakDetoxMessages) {
      await speakText(message, enqueue: false, sourceTag: 'detox');
    }
  }

  Future<void> speakDaySchedule(DateTime day) {
    final list = eventsForDay(day);
    final label = DateFormat('EEEE, MMMM d').format(day);
    if (list.isEmpty) {
      return speakText('Your calendar is clear on $label.');
    }
    final items = list
        .take(5)
        .map((e) => '${e.title} at ${DateFormat('h:mm a').format(e.startTime)}')
        .join(', ');
    return speakText(
      'On $label you have ${list.length} ${list.length == 1 ? 'event' : 'events'}: $items.',
    );
  }

  // --- Push-to-Talk Voice Command Capture (Native OS STT) ---

  Future<bool> requestVoiceAndSpeechPermissions() async {
    final granted = await DeviceBridge.requestVoicePermissions();
    if (granted) {
      await updatePermissions(
        _permissions.copyWith(
          microphoneEnabled: true,
          speechRecognitionEnabled: true,
          notificationsEnabled: true,
        ),
      );
    }
    return granted;
  }

  /// Captures a spoken command using Koshira's SpanishLingo-derived offline
  /// VAD + 1.2s silence auto-stop + Whisper `tiny.en` `int8` pipeline when
  /// available, falling back cleanly to OS speech capture on desktop/when
  /// Offline Whisper is not yet downloaded.
  Future<String?> captureVoiceCommand({bool requireWakePhrase = false}) async {
    if (_isListeningVoice) return null;
    if (!_permissions.microphoneEnabled ||
        !_permissions.speechRecognitionEnabled) {
      final ok = await requestVoiceAndSpeechPermissions();
      if (!ok) {
        _voiceStatusMessage =
            'Microphone permission denied. Grant access in Settings to use voice commands.';
        notifyListeners();
        return null;
      }
    }

    await voiceService.stop();
    _isListeningVoice = true;
    _voicePipelineStage = VoicePipelineStage.listening;
    _vadPhase = VadPhase.armed;
    notifyListeners();

    try {
      String? transcript;
      final micSource = NativeMicPcmAudioSource();
      if (micSource.isSupported && whisperService.isDownloaded) {
        _voiceStatusMessage =
            'Listening (Offline Whisper + VAD · auto-stops after 1.2s silence)...';
        notifyListeners();
        final session = KoshiraVadVoiceSession(
          whisper: whisperService,
          audioSource: micSource,
        );
        _activeVadSession = session;
        final res = await session.captureAndTranscribe(
          calibration: _voiceCalibration,
          silenceAutoStopMs: 1200,
          onProgress: (phase, level) {
            _vadPhase = phase;
            _micActivityLevel = level;
            if (phase == VadPhase.speaking) {
              _voiceStatusMessage = 'Speaking... (auto-stops after 1.2s silence)';
            } else if (phase == VadPhase.finalizing) {
              _voiceStatusMessage = 'Decoding offline with Whisper...';
            }
            notifyListeners();
          },
        );
        _activeVadSession = null;
        if (res.hasTranscript) {
          transcript = res.transcript;
        }
      }

      if (transcript == null || transcript.trim().isEmpty) {
        _voiceStatusMessage = 'Listening via OS Speech Recognition... speak now';
        notifyListeners();
        transcript = await DeviceBridge.listenOnce(
          prompt: 'Speak a Koshira productivity command...',
        );
      }

      if (transcript == null || transcript.trim().isEmpty) {
        _voiceStatusMessage = 'No speech detected. Try again.';
        return null;
      }
      _voiceStatusMessage = 'Heard: "${transcript.trim()}"';
      notifyListeners();
      await sendAssistantMessage(transcript.trim(), speakReply: true);
      return transcript.trim();
    } finally {
      _activeVadSession = null;
      _isListeningVoice = false;
      _micActivityLevel = 0.0;
      _vadPhase = VadPhase.idle;
      _voicePipelineStage = VoicePipelineStage.idle;
      notifyListeners();
    }
  }

  Future<void> stopActiveVoiceCapture() async {
    await _activeVadSession?.cancel();
    _activeVadSession = null;
    _isListeningVoice = false;
    _micActivityLevel = 0.0;
    _vadPhase = VadPhase.idle;
    _voicePipelineStage = VoicePipelineStage.idle;
    notifyListeners();
  }

  void openFullscreenSession({bool? isResearch}) {
    if (isResearch != null) {
      _isActiveSessionResearch = isResearch;
    }
    _isFocusSessionFullscreen = true;
    notifyListeners();
  }

  void minimizeFullscreenSession() {
    _isFocusSessionFullscreen = false;
    notifyListeners();
  }

  Future<void> startFullscreenFocusSession() async {
    await startResearchFocusSession(
      minutes: _focusSettings.focusMinutes,
      openFullscreen: true,
    );
  }

  // --- Unified Research Mode & Hardened Detox Mode ---

  Future<void> setResearchProject(String projectName) async {
    final clean = projectName.trim().isEmpty ? 'Not set' : projectName.trim();
    _researchMode = _researchMode.copyWith(currentProject: clean);
    notifyListeners();
    await _storage.saveResearchMode(_researchMode.toJson());
  }

  Future<void> setResearchGoal(String goal) async {
    final clean = goal.trim().isEmpty
        ? 'Complete next research milestone'
        : goal.trim();
    _researchMode = _researchMode.copyWith(currentGoal: clean);
    notifyListeners();
    await _storage.saveResearchMode(_researchMode.toJson());
  }

  Future<void> addResearchMilestone(String title) async {
    final clean = title.trim();
    if (clean.isEmpty) return;
    final next = List<ResearchMilestone>.from(_researchMode.milestones)
      ..add(ResearchMilestone(id: _uuid.v4(), title: clean));
    _researchMode = _researchMode.copyWith(milestones: next);
    notifyListeners();
    await _storage.saveResearchMode(_researchMode.toJson());
  }

  Future<void> toggleResearchMilestone(String id) async {
    final next = _researchMode.milestones
        .map((m) => m.id == id ? m.copyWith(isCompleted: !m.isCompleted) : m)
        .toList();
    _researchMode = _researchMode.copyWith(milestones: next);
    notifyListeners();
    await _storage.saveResearchMode(_researchMode.toJson());
  }

  Future<void> deleteResearchMilestone(String id) async {
    final next = _researchMode.milestones.where((m) => m.id != id).toList();
    _researchMode = _researchMode.copyWith(milestones: next);
    notifyListeners();
    await _storage.saveResearchMode(_researchMode.toJson());
  }

  Future<TodoItem> createResearchTask(
    String title, {
    TaskPriority priority = TaskPriority.high,
    DateTime? dueDate,
  }) async {
    // Ensure a dedicated "Research" list exists once user creates a research task
    if (!_lists.any((l) => l.id == 'research')) {
      _lists.add(
        const TodoListModel(
          id: 'research',
          name: 'Research',
          iconName: 'school',
          colorValue: 0xFF7C3AED,
        ),
      );
      await _storage.saveLists(_lists.map((l) => l.toJson()).toList());
    }
    final proj = _researchMode.currentProject == 'Not set'
        ? ''
        : ' · Project: ${_researchMode.currentProject}';
    final created = await addFullTodo(
      title: title.trim(),
      notes: '[Research]$proj',
      listId: 'research',
      priority: priority,
      dueDate: dueDate,
      inMyDay: true,
    );
    _researchMode = _researchMode.copyWith(
      lastSessionTaskId: created.id,
      lastSessionTaskTitle: created.title,
    );
    await _storage.saveResearchMode(_researchMode.toJson());
    return created;
  }

  Future<void> startResearchFocusSession({
    TodoItem? task,
    int minutes = 50,
    bool openFullscreen = true,
  }) async {
    final targetTask = task ??
        (researchTasks.isNotEmpty ? researchTasks.first : null);
    await setFocusMode(FocusModeType.deepWork, deepWorkMinutes: minutes);
    if (targetTask != null) {
      bindTaskToFocus(targetTask);
    }
    _isActiveSessionResearch = true;
    if (!_isFocusRunning) {
      toggleFocusTimer();
    }
    if (openFullscreen) {
      _isFocusSessionFullscreen = true;
    }
    final now = DateTime.now();
    final sameDay = _researchMode.lastSessionAt != null &&
        _isSameDay(_researchMode.lastSessionAt!, now);
    _researchMode = _researchMode.copyWith(
      lastSessionTaskId: targetTask?.id ?? _researchMode.lastSessionTaskId,
      lastSessionTaskTitle:
          targetTask?.title ?? _researchMode.lastSessionTaskTitle ?? _researchMode.currentProject,
      lastSessionAt: now,
      researchStreakDays:
          sameDay ? _researchMode.researchStreakDays.clamp(1, 365) : _researchMode.researchStreakDays + 1,
    );
    notifyListeners();
    await _storage.saveResearchMode(_researchMode.toJson());
    // Smarter Focus: Auto-Link to Hard Lock Detox for the exact same duration
    if (_focusSettings.autoLinkDetox && _detoxMode.status != DetoxStatus.active) {
      await startDetoxSession(
        durationMinutes: minutes,
        focusGoal: targetTask?.title ?? _researchMode.currentGoal,
      );
    }
    unawaited(syncHomeWidgets());
    unawaited(
      announceResearchSession(
        'Research session started for ${_researchMode.currentProject}. Goal: ${_researchMode.currentGoal}.',
        oneShotToken: 'research_start_${now.millisecondsSinceEpoch}',
      ),
    );
  }

  Future<void> continuePreviousResearchSession() async {
    TodoItem? prev;
    if (_researchMode.lastSessionTaskId != null) {
      for (final t in _todos) {
        if (t.id == _researchMode.lastSessionTaskId) {
          prev = t;
          break;
        }
      }
    }
    await startResearchFocusSession(task: prev);
  }

  Future<bool> updateDetoxConfig({
    bool? allowlistMode,
    List<String>? allowedApps,
    List<String>? blockedApps,
    List<String>? blockedWebsites,
    String? focusGoal,
    int? durationMinutes,
    DetoxBlockMode? blockMode,
  }) async {
    // Scheduled Hard Lock: strictly refuse allowlist, blocklist, or mode edits while locked!
    if (isDetoxHardLocked) {
      return false;
    }
    final nextMins = durationMinutes ?? _detoxMode.configuredMinutes;
    _detoxMode = _detoxMode.copyWith(
      allowlistMode: allowlistMode ?? _detoxMode.allowlistMode,
      allowedApps: allowedApps ?? _detoxMode.allowedApps,
      blockedApps: blockedApps ?? _detoxMode.blockedApps,
      blockedWebsites: blockedWebsites ?? _detoxMode.blockedWebsites,
      currentFocusGoal: focusGoal ?? _detoxMode.currentFocusGoal,
      configuredMinutes: nextMins,
      blockMode: blockMode ?? _detoxMode.blockMode,
      remainingSeconds: _detoxMode.status == DetoxStatus.inactive
          ? nextMins * 60
          : _detoxMode.remainingSeconds,
    );
    notifyListeners();
    await _storage.saveDetoxMode(_detoxMode.toJson());
    await _syncNativeDetoxState();
    return true;
  }

  Future<bool> updateDetoxSchedule({
    bool? scheduleEnabled,
    List<int>? scheduleDays,
    int? startHour,
    int? startMinute,
    int? endHour,
    int? endMinute,
  }) async {
    // Cannot disable or alter Scheduled Hard Lock while actively locked!
    if (isDetoxHardLocked) {
      return false;
    }
    _detoxMode = _detoxMode.copyWith(
      scheduleEnabled: scheduleEnabled ?? _detoxMode.scheduleEnabled,
      scheduleDays: scheduleDays ?? _detoxMode.scheduleDays,
      scheduleStartHour: startHour ?? _detoxMode.scheduleStartHour,
      scheduleStartMinute: startMinute ?? _detoxMode.scheduleStartMinute,
      scheduleEndHour: endHour ?? _detoxMode.scheduleEndHour,
      scheduleEndMinute: endMinute ?? _detoxMode.scheduleEndMinute,
    );
    notifyListeners();
    await _storage.saveDetoxMode(_detoxMode.toJson());
    if (_detoxMode.isHardLockActiveAt(DateTime.now())) {
      await _activateHardLockWindowSilently();
    }
    return true;
  }

  Future<void> _activateHardLockWindowSilently() async {
    final remSecs = _detoxMode
        .remainingLockDuration(DateTime.now())
        .inSeconds
        .clamp(60, 86400);
    _detoxMode = _detoxMode.copyWith(
      status: DetoxStatus.active,
      blockMode: DetoxBlockMode.hardBlock,
      remainingSeconds: remSecs,
    );
    notifyListeners();
    await _storage.saveDetoxMode(_detoxMode.toJson());
    await _syncNativeDetoxState();
    _startDetoxTicker();
  }

  Future<void> _syncNativeDetoxState() async {
    final tokens = <String>[
      ..._detoxMode.blockedApps,
      ..._detoxMode.blockedWebsites,
    ];
    await OsOverlayBridge.syncDetoxNativeConfig(
      active: _detoxMode.status == DetoxStatus.active,
      allowlistMode: _detoxMode.allowlistMode,
      allowedApps: _detoxMode.allowedApps,
      blockedTokens: tokens,
      hardLockActive: isDetoxHardLocked,
      goal: _detoxMode.currentFocusGoal,
    );
    unawaited(syncHomeWidgets());
  }

  Future<void> triggerDetoxBlockOverlay(String targetName) async {
    _activeDetoxBlockedTarget = targetName;
    _detoxMode = _detoxMode.copyWith(
      blocksTriggeredCount: _detoxMode.blocksTriggeredCount + 1,
    );
    notifyListeners();
    await _storage.saveDetoxMode(_detoxMode.toJson());
    final msg = _detoxMode.blockMode == DetoxBlockMode.hardBlock
        ? 'Hard Lock Mode active. You committed to this focus session. Stay on track and return to your goal.'
        : 'Detox Mode active. Stay focused. Your future self will thank you.';
    unawaited(announceDetoxMessage(msg));
  }

  void dismissDetoxBlockOverlay({bool allowSoftGrace = false}) {
    _activeDetoxBlockedTarget = null;
    if (allowSoftGrace) {
      _detoxSoftGraceUntil = DateTime.now().add(const Duration(seconds: 45));
    }
    notifyListeners();
  }

  Future<void> startDetoxSession({int? durationMinutes, String? focusGoal}) async {
    _detoxTimer?.cancel();
    final mins = durationMinutes ?? _detoxMode.configuredMinutes;
    _detoxMode = _detoxMode.copyWith(
      status: DetoxStatus.active,
      configuredMinutes: mins,
      remainingSeconds: mins * 60,
      currentFocusGoal: focusGoal ?? _detoxMode.currentFocusGoal,
    );
    notifyListeners();
    await _storage.saveDetoxMode(_detoxMode.toJson());
    await _syncNativeDetoxState();
    _startDetoxTicker();
  }

  Future<bool> pauseDetoxSession() async {
    if (_detoxMode.status != DetoxStatus.active) return false;
    if (isDetoxHardLocked) return false;
    _detoxTimer?.cancel();
    _detoxMode = _detoxMode.copyWith(status: DetoxStatus.paused);
    notifyListeners();
    await _storage.saveDetoxMode(_detoxMode.toJson());
    await _syncNativeDetoxState();
    return true;
  }

  Future<void> resumeDetoxSession() async {
    if (_detoxMode.status == DetoxStatus.active) return;
    if (_detoxMode.remainingSeconds <= 0) {
      await startDetoxSession();
      return;
    }
    _detoxMode = _detoxMode.copyWith(status: DetoxStatus.active);
    notifyListeners();
    await _storage.saveDetoxMode(_detoxMode.toJson());
    await _syncNativeDetoxState();
    _startDetoxTicker();
  }

  Future<bool> stopDetoxSession({bool completed = false}) async {
    // Scheduled Hard Lock: strictly refuse early cancellation until timeframe expires!
    if (!completed && isDetoxHardLocked) {
      return false;
    }
    _detoxTimer?.cancel();
    final elapsedMins = completed
        ? _detoxMode.configuredMinutes
        : ((_detoxMode.configuredMinutes * 60 - _detoxMode.remainingSeconds) ~/
                60)
            .clamp(0, _detoxMode.configuredMinutes);

    final nextHistory = List<DetoxSessionRecord>.from(_detoxMode.history);
    int nextCompleted = _detoxMode.totalCompletedSessions;
    int nextTotalMins = _detoxMode.totalDetoxMinutes;

    if (completed || elapsedMins >= 1) {
      nextCompleted++;
      nextTotalMins += elapsedMins.clamp(1, 360);
      nextHistory.insert(
        0,
        DetoxSessionRecord(
          id: _uuid.v4(),
          focusGoal: _detoxMode.currentFocusGoal,
          durationMinutes: elapsedMins.clamp(1, 360),
          blockedAppsCount: _detoxMode.allowlistMode
              ? _detoxMode.allowedApps.length
              : _detoxMode.blockedApps.length,
          blockedWebsitesCount: _detoxMode.blockedWebsites.length,
          completedAt: DateTime.now(),
        ),
      );
      if (nextHistory.length > 25) {
        nextHistory.removeRange(25, nextHistory.length);
      }
    }

    _detoxMode = _detoxMode.copyWith(
      status: DetoxStatus.inactive,
      remainingSeconds: _detoxMode.configuredMinutes * 60,
      totalCompletedSessions: nextCompleted,
      totalDetoxMinutes: nextTotalMins,
      history: nextHistory,
    );
    notifyListeners();
    await _storage.saveDetoxMode(_detoxMode.toJson());
    await _syncNativeDetoxState();
    await OsOverlayBridge.hideDetoxOverlay();
    return true;
  }

  void _startDetoxTicker() {
    _detoxTimer?.cancel();
    _detoxPollCounter = 0;
    _detoxTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_detoxMode.status != DetoxStatus.active) {
        _detoxTimer?.cancel();
        return;
      }
      if (_detoxMode.remainingSeconds <= 1) {
        _activeDetoxBlockedTarget = null;
        unawaited(stopDetoxSession(completed: true));
      } else {
        _detoxMode = _detoxMode.copyWith(
          remainingSeconds: _detoxMode.remainingSeconds - 1,
        );
        _detoxPollCounter++;
        // Poll active foreground window every 2 seconds (works even when Koshira is minimized!)
        if (_detoxPollCounter % 2 == 0 &&
            (_detoxMode.allowlistMode ||
                _detoxMode.blockedApps.isNotEmpty ||
                _detoxMode.blockedWebsites.isNotEmpty) &&
            (_detoxSoftGraceUntil == null ||
                DateTime.now().isAfter(_detoxSoftGraceUntil!))) {
          unawaited(_checkBlockedAppsRunning());
        }
        notifyListeners();
      }
    });
  }

  static bool isWindowsSystemEssential(String exeNorm) {
    if (exeNorm.isEmpty) return true;
    const essentials = {
      'koshira',
      'auraday',
      'explorer',
      'shellexperiencehost',
      'searchhost',
      'searchapp',
      'startmenuexperiencehost',
      'lockapp',
      'dwm',
      'applicationframehost',
      'systemsettings',
      'taskmgr',
      'textinputhost',
      'conhost',
      'csrss',
    };
    return essentials.contains(exeNorm);
  }

  /// Determines whether the foreground process should be blocked under either
  /// Allowlist Hard Lock (everything NOT in [allowedApps] is locked) or
  /// traditional blocklist mode.
  static String? matchDetoxEnforcementTarget({
    required String exeName,
    required String windowTitle,
    bool allowlistMode = false,
    List<String> allowedApps = const [],
    List<String> blockedApps = const [],
    List<String> blockedWebsites = const [],
  }) {
    final exeNorm = exeName
        .toLowerCase()
        .replaceAll('.exe', '')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '');
    final titleLower = windowTitle.toLowerCase();

    // Website blocklist always applies (even if a browser is allowlisted).
    for (final site in blockedWebsites) {
      final clean = site
          .toLowerCase()
          .replaceFirst(RegExp(r'^https?://'), '')
          .replaceFirst(RegExp(r'^www\.'), '')
          .split('/')
          .first
          .split('.')
          .first
          .trim();
      if (clean.length < 3) continue;
      if (titleLower.contains(clean)) {
        return site;
      }
    }

    if (allowlistMode) {
      if (isWindowsSystemEssential(exeNorm)) return null;
      for (final allowed in allowedApps) {
        final token = allowed
            .toLowerCase()
            .replaceAll('.exe', '')
            .replaceAll(RegExp(r'[^a-z0-9]+'), '')
            .trim();
        if (token.length < 2) continue;
        if (exeNorm.contains(token) ||
            token.contains(exeNorm) ||
            titleLower.contains(allowed.toLowerCase())) {
          return null;
        }
      }
      return exeName.replaceAll('.exe', '').trim().isNotEmpty
          ? exeName.replaceAll('.exe', '').trim()
          : windowTitle;
    }

    for (final app in blockedApps) {
      final token =
          app.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '').trim();
      if (token.length < 3) continue;
      if (exeNorm.contains(token) || titleLower.contains(app.toLowerCase())) {
        return app;
      }
    }
    return null;
  }

  Future<void> _checkBlockedAppsRunning() async {
    if (_detoxMode.status != DetoxStatus.active) return;
    final now = DateTime.now();
    if (now.difference(_lastOsDetoxTriggerAt) < const Duration(seconds: 7)) {
      return;
    }

    // 1. Native Windows foreground window check (works even when minimized!)
    final fg = await OsOverlayBridge.getForegroundProcessInfo();
    if (!fg.isEmpty) {
      final matched = matchDetoxEnforcementTarget(
        exeName: fg.exeName,
        windowTitle: fg.windowTitle,
        allowlistMode: _detoxMode.allowlistMode,
        allowedApps: _detoxMode.allowedApps,
        blockedApps: _detoxMode.blockedApps,
        blockedWebsites: _detoxMode.blockedWebsites,
      );
      if (matched != null) {
        _lastOsDetoxTriggerAt = now;
        _detoxMode = _detoxMode.copyWith(
          blocksTriggeredCount: _detoxMode.blocksTriggeredCount + 1,
        );
        notifyListeners();
        await _storage.saveDetoxMode(_detoxMode.toJson());
        final msg =
            'Hard Lock active — stay focused on "${_detoxMode.currentFocusGoal}". Closing $matched automatically.';
        final shownNative = await OsOverlayBridge.showDetoxCountdownAndKill(
          pid: fg.pid,
          targetName: matched,
          message: msg,
          countdownSeconds: 5,
        );
        if (!shownNative && _activeDetoxBlockedTarget == null) {
          await triggerDetoxBlockOverlay(matched);
        }
        return;
      }
    }

    // 2. Fallback desktop process scan when foreground hook is unavailable
    if (!_detoxMode.allowlistMode &&
        _activeDetoxBlockedTarget == null &&
        _detoxMode.blockedApps.isNotEmpty) {
      final hit = await DeviceBridge.detectRunningBlockedApp(
        _detoxMode.blockedApps,
      );
      if (hit != null && _detoxMode.status == DetoxStatus.active) {
        _lastOsDetoxTriggerAt = now;
        await triggerDetoxBlockOverlay(hit);
      }
    }
  }

  // --- Privacy Mode & Minimal Permissions ---

  Future<void> setPrivacyMode(ExecutionPrivacyMode mode) async {
    _privacyMode = mode;
    notifyListeners();
    await _storage.savePrivacyMode(mode.name);
  }

  Future<void> updatePermissions(MinimalPermissionsConfig next) async {
    _permissions = next;
    _onboardingProgress = _onboardingProgress.copyWith(
      notificationsEnabled: next.notificationsEnabled,
    );
    notifyListeners();
    await _storage.savePermissions(_permissions.toJson());
    await _storage.saveOnboardingProgress(_onboardingProgress.toJson());
  }

  // --- Habits Pause / Resume & Calendar Edit / Delete ---

  Future<void> setHabitPaused(String habitId, bool paused) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return;
    _habits[idx] = _habits[idx].copyWith(isPaused: paused);
    notifyListeners();
    await _storage.saveHabits(_habits.map((h) => h.toJson()).toList());
    _scheduleCloudPush();
  }

  Future<void> moveCalendarEvent(String eventId, DateTime newStart) async {
    final idx = _events.indexWhere((e) => e.id == eventId);
    if (idx == -1) return;
    final evt = _events[idx];
    if (evt.isReadOnly) return; // Read-only .ics events stay immutable locally
    final duration = evt.endTime.difference(evt.startTime);
    _events[idx] = evt.copyWith(
      startTime: newStart,
      endTime: newStart.add(duration),
    );
    _refreshSmartReminders();
    notifyListeners();
    await _persistEvents();
  }

  Future<void> deleteCalendarEvent(String eventId) async {
    final idx = _events.indexWhere((e) => e.id == eventId);
    if (idx == -1) return;
    if (_events[idx].isReadOnly) return; // Read-only .ics events stay protected
    _events.removeAt(idx);
    _refreshSmartReminders();
    notifyListeners();
    await _persistEvents();
  }

  // --- Koshira Productivity Assistant Command Engine (Text-Only, Action-First) ---

  Future<ProductivityCommandOutcome> executeProductivityCommand(
    String rawText, {
    bool requireWakePhrase = false,
    bool speakOutcome = false,
  }) async {
    final effectiveInput = rawText.trim();

    final cmd = ProductivityCommandParser.parse(
      effectiveInput,
      customWakePhrase: _voicePrefs.wakePhrase,
    );
    String summary = '';
    String category = 'Assistant';
    bool ok = true;

    switch (cmd.intent) {
      case ProductivityCommandIntent.createTask:
        category = 'Tasks';
        final created = await addFullTodo(
          title: cmd.subject.isEmpty ? rawText.trim() : cmd.subject,
          dueDate: cmd.targetDateTime,
          priority: cmd.priority,
          recurrenceConfig: cmd.recurrence,
          inMyDay: cmd.targetDateTime == null ||
              _isSameDay(cmd.targetDateTime!, DateTime.now()),
        );
        final dueDesc = created.dueDate != null
            ? ' (${DateFormat('EEE, MMM d · h:mm a').format(created.dueDate!)})'
            : '';
        final recDesc = created.isRecurring
            ? ' · Repeats ${created.recurrenceSummary}'
            : '';
        summary = 'Created task: "${created.title}"$dueDesc$recDesc.';

      case ProductivityCommandIntent.editTask:
        category = 'Tasks';
        final match = _findMatchingTodo(cmd.subject);
        if (match != null &&
            cmd.secondarySubject != null &&
            cmd.secondarySubject!.isNotEmpty) {
          await updateTodo(match.copyWith(title: cmd.secondarySubject!));
          summary =
              'Renamed task "${match.title}" to "${cmd.secondarySubject!}".';
        } else {
          ok = false;
          summary =
              'Could not find a task matching "${cmd.subject}" to rename.';
        }

      case ProductivityCommandIntent.completeTask:
        category = 'Tasks';
        final match = _findMatchingTodo(cmd.subject);
        if (match != null) {
          if (!match.isCompleted) await toggleTodoCompleted(match.id);
          summary = 'Marked "${match.title}" as completed.';
        } else {
          ok = false;
          summary = 'Could not find an open task matching "${cmd.subject}".';
        }

      case ProductivityCommandIntent.deleteTask:
        category = 'Tasks';
        final match = _findMatchingTodo(cmd.subject);
        if (match != null) {
          await deleteTodo(match.id);
          summary = 'Deleted task "${match.title}".';
        } else {
          ok = false;
          summary = 'Could not find a task matching "${cmd.subject}".';
        }

      case ProductivityCommandIntent.rescheduleTask:
        category = 'Tasks';
        final match = _findMatchingTodo(cmd.subject);
        if (match != null && cmd.targetDateTime != null) {
          await updateTodo(match.copyWith(dueDate: cmd.targetDateTime));
          summary =
              'Rescheduled "${match.title}" to ${DateFormat('EEEE, MMM d').format(cmd.targetDateTime!)}.';
        } else {
          ok = false;
          summary = 'Could not reschedule "${cmd.subject}".';
        }

      case ProductivityCommandIntent.prioritizeTask:
        category = 'Tasks';
        final match = _findMatchingTodo(cmd.subject);
        if (match != null) {
          await updateTodo(
            match.copyWith(
              priority: cmd.priority,
              isImportant: cmd.priority == TaskPriority.urgent ||
                  cmd.priority == TaskPriority.high,
            ),
          );
          summary =
              'Updated "${match.title}" to ${cmd.priority.label} priority.';
        } else {
          ok = false;
          summary = 'Could not find a task matching "${cmd.subject}".';
        }

      case ProductivityCommandIntent.queryOverdueTasks:
        category = 'Tasks';
        final now = DateTime.now();
        final startOfToday = DateTime(now.year, now.month, now.day);
        final overdue = _todos
            .where((t) =>
                !t.isCompleted &&
                t.dueDate != null &&
                t.dueDate!.isBefore(startOfToday))
            .toList();
        if (overdue.isEmpty) {
          summary = 'You have 0 overdue tasks right now.';
        } else {
          final lines = overdue
              .take(5)
              .map((t) =>
                  '• ${t.title} (due ${DateFormat('MMM d').format(t.dueDate!)})')
              .join('\n');
          summary =
              'You have ${overdue.length} overdue ${overdue.length == 1 ? 'task' : 'tasks'}:\n$lines';
        }

      case ProductivityCommandIntent.queryNextTask:
        category = 'Tasks';
        final next = topOpenTask;
        if (next == null) {
          summary = 'You have no pending tasks right now.';
        } else {
          final due = next.dueDate != null
              ? ' (due ${DateFormat('EEE, MMM d h:mm a').format(next.dueDate!)})'
              : '';
          summary = 'Your next task is "${next.title}"$due.';
        }

      case ProductivityCommandIntent.queryTasksToday:
        category = 'Tasks';
        final openToday = myDayTodos.where((t) => !t.isCompleted).toList();
        if (openToday.isEmpty) {
          summary = 'You have no pending tasks scheduled for today.';
        } else {
          final items = openToday.take(5).map((t) => '• ${t.title}').join('\n');
          summary =
              'You have ${openToday.length} ${openToday.length == 1 ? 'task' : 'tasks'} today:\n$items';
        }

      case ProductivityCommandIntent.startDetoxHardLock:
        category = 'Detox';
        final mins = (cmd.durationMinutes ?? _detoxMode.configuredMinutes)
            .clamp(5, 480);
        await startDetoxSession(durationMinutes: mins);
        summary = 'Hard Lock Detox Mode started for $mins minutes.';

      case ProductivityCommandIntent.createCalendarEvent:
        category = 'Calendar';
        final start =
            cmd.targetDateTime ?? DateTime.now().add(const Duration(hours: 2));
        final title = cmd.subject.isEmpty ? 'Scheduled Event' : cmd.subject;
        await addCalendarEvent(
          title: title,
          startTime: start,
          endTime: start.add(const Duration(hours: 1)),
        );
        summary =
            'Created calendar event "$title" on ${DateFormat('EEEE, MMM d at h:mm a').format(start)}.';

      case ProductivityCommandIntent.moveCalendarEvent:
        category = 'Calendar';
        final evt = _findMatchingEvent(cmd.subject);
        if (evt != null && cmd.targetDateTime != null) {
          final target = DateTime(
            cmd.targetDateTime!.year,
            cmd.targetDateTime!.month,
            cmd.targetDateTime!.day,
            evt.startTime.hour,
            evt.startTime.minute,
          );
          await moveCalendarEvent(evt.id, target);
          summary =
              'Moved "${evt.title}" to ${DateFormat('EEEE, MMM d at h:mm a').format(target)}.';
        } else {
          ok = false;
          summary =
              'Could not find a calendar event matching "${cmd.subject}".';
        }

      case ProductivityCommandIntent.deleteCalendarEvent:
        category = 'Calendar';
        final evt = _findMatchingEvent(cmd.subject);
        if (evt != null) {
          await deleteCalendarEvent(evt.id);
          summary = 'Removed "${evt.title}" from your calendar.';
        } else {
          ok = false;
          summary =
              'Could not find a calendar event matching "${cmd.subject}".';
        }

      case ProductivityCommandIntent.suggestScheduling:
        category = 'Calendar';
        final r = await runAiAction(
          AiActionType.optimizeCalendar,
          userInput: cmd.subject,
        );
        summary = r.text;

      case ProductivityCommandIntent.queryCalendarToday:
        category = 'Calendar';
        final list = todayEvents;
        if (list.isEmpty) {
          summary = 'Your calendar is clear today.';
        } else {
          final lines = list
              .take(6)
              .map((e) =>
                  '• ${DateFormat('h:mm a').format(e.startTime)} — ${e.title}')
              .join('\n');
          summary = 'Today\'s upcoming events (${list.length}):\n$lines';
        }

      case ProductivityCommandIntent.queryCalendarTomorrow:
        category = 'Calendar';
        final tmr = DateTime.now().add(const Duration(days: 1));
        final list = eventsForDay(tmr);
        if (list.isEmpty) {
          summary = 'Your calendar is completely clear tomorrow.';
        } else {
          final lines = list
              .take(6)
              .map((e) =>
                  '• ${DateFormat('h:mm a').format(e.startTime)} — ${e.title}')
              .join('\n');
          summary = 'Tomorrow\'s events (${list.length}):\n$lines';
        }

      case ProductivityCommandIntent.createHabit:
        category = 'Habits';
        final title = cmd.subject.isEmpty ? 'Daily Habit' : cmd.subject;
        await addHabit(title, 'fitness');
        summary = 'Created daily habit: "$title".';

      case ProductivityCommandIntent.completeHabit:
        category = 'Habits';
        final h = _findMatchingHabit(cmd.subject);
        if (h != null) {
          if (!h.isDoneOn(DateTime.now())) await toggleHabitToday(h.id);
          summary =
              'Tracked habit "${h.title}" for today! Current streak: ${h.currentStreak(DateTime.now()) + 1} days.';
        } else {
          ok = false;
          summary = 'Could not find a habit matching "${cmd.subject}".';
        }

      case ProductivityCommandIntent.pauseHabit:
        category = 'Habits';
        final h = _findMatchingHabit(cmd.subject);
        if (h != null) {
          await setHabitPaused(h.id, true);
          summary = 'Paused habit "${h.title}".';
        } else {
          ok = false;
          summary = 'Could not find a habit matching "${cmd.subject}".';
        }

      case ProductivityCommandIntent.resumeHabit:
        category = 'Habits';
        final h = _findMatchingHabit(cmd.subject);
        if (h != null) {
          await setHabitPaused(h.id, false);
          summary = 'Resumed habit "${h.title}".';
        } else {
          ok = false;
          summary = 'Could not find a habit matching "${cmd.subject}".';
        }

      case ProductivityCommandIntent.queryHabitProgress:
        category = 'Habits';
        final active = _habits.where((h) => !h.isPaused).toList();
        final doneCount =
            active.where((h) => h.isDoneOn(DateTime.now())).length;
        summary =
            'Habit progress: $doneCount of ${active.length} active habits completed today (top streak: $topHabitStreak days).';

      case ProductivityCommandIntent.improveHabits:
        category = 'Habits';
        final r = await runAiAction(AiActionType.suggestHabitImprovements);
        summary = r.text;

      case ProductivityCommandIntent.createReminder:
        category = 'Reminders';
        final when =
            cmd.targetDateTime ?? DateTime.now().add(const Duration(hours: 1));
        final remTitle = cmd.subject.isEmpty ? 'Reminder' : cmd.subject;
        await addCustomReminder(
          title: remTitle,
          type: ReminderType.task,
          scheduledAt: when,
        );
        summary =
            'Created reminder "$remTitle" for ${DateFormat('EEEE, MMM d at h:mm a').format(when)}.';

      case ProductivityCommandIntent.modifyReminder:
        category = 'Reminders';
        final match = _reminders.where(
          (r) =>
              !r.isCompleted &&
              !r.isDismissed &&
              (cmd.subject.isEmpty ||
                  r.title.toLowerCase().contains(cmd.subject.toLowerCase())),
        );
        if (match.isNotEmpty) {
          final targetRem = match.first;
          final target =
              cmd.targetDateTime ?? DateTime.now().add(const Duration(hours: 1));
          await rescheduleReminder(targetRem.id, target);
          summary =
              'Updated reminder "${targetRem.title}" to ${DateFormat('EEE, MMM d at h:mm a').format(target)}.';
        } else {
          ok = false;
          summary = 'Could not find an active reminder matching "${cmd.subject}".';
        }

      case ProductivityCommandIntent.completeReminder:
        category = 'Reminders';
        final matches = _reminders.where(
          (r) =>
              !r.isCompleted &&
              !r.isDismissed &&
              (cmd.subject.isEmpty ||
                  r.title.toLowerCase().contains(cmd.subject.toLowerCase())),
        );
        if (matches.isNotEmpty) {
          final targetRem = matches.first;
          await completeReminder(targetRem.id);
          summary = 'Marked reminder "${targetRem.title}" complete.';
        } else {
          ok = false;
          summary = 'Could not find an active reminder matching "${cmd.subject}".';
        }

      case ProductivityCommandIntent.deleteReminder:
        category = 'Reminders';
        final matches = _reminders.where(
          (r) =>
              !r.isDismissed &&
              r.title.toLowerCase().contains(cmd.subject.toLowerCase()),
        );
        if (matches.isNotEmpty) {
          final targetRem = matches.first;
          await dismissReminder(targetRem.id);
          summary = 'Removed reminder "${targetRem.title}".';
        } else {
          ok = false;
          summary = 'Could not find a reminder matching "${cmd.subject}".';
        }

      case ProductivityCommandIntent.manageReminders:
        category = 'Reminders';
        final active = activeReminders;
        if (active.isEmpty) {
          summary = 'You have no active reminders scheduled right now.';
        } else {
          final lines = active
              .take(5)
              .map((r) =>
                  '• [${r.type.label}] ${r.title} (${DateFormat('MMM d · h:mm a').format(r.scheduledAt)})')
              .join('\n');
          summary = 'Active reminders (${active.length}):\n$lines';
        }

      case ProductivityCommandIntent.createFocusSession:
        category = 'Focus';
        final mins = cmd.durationMinutes ?? 25;
        final isDeep = mins >= 45;
        final rec = await startAiRecommendedFocusSession(
          override: AiFocusRecommendation(
            mode: isDeep ? FocusModeType.deepWork : FocusModeType.pomodoro,
            minutes: mins,
            taskId: aiFocusRecommendation.taskId,
            taskTitle: aiFocusRecommendation.taskTitle,
            reason: 'Created by Koshira Productivity Assistant.',
          ),
          autoStart: true,
        );
        await addCustomReminder(
          title: 'Research Session Started: ${rec.taskTitle}',
          body: '${rec.minutes}m ${rec.mode.label} · Notifications suppressed',
          type: ReminderType.focusSessionStart,
          scheduledAt: DateTime.now(),
          markAlreadyDispatched: true,
        );
        summary =
            'Started a ${rec.minutes}-minute ${rec.mode.label} for "${rec.taskTitle}" with notifications suppressed.';

      case ProductivityCommandIntent.stopFocusSession:
        category = 'Research';
        if (_isFocusRunning || focusActualElapsedSeconds > 0) {
          await completeCurrentFocusBlock();
          summary = 'Stopped the active Research Mode session and saved actual elapsed time.';
        } else {
          summary = 'No Research Mode session is currently running.';
        }

      case ProductivityCommandIntent.suggestDeepWorkBlocks:
        category = 'Research';
        final r = await runAiAction(AiActionType.generateFocusBlocks);
        final addedBlocks = await applyAiTimeBlocks(r.suggestedTimeBlocks);
        summary = addedBlocks > 0
            ? 'Scheduled $addedBlocks deep work research ${addedBlocks == 1 ? 'block' : 'blocks'} on your calendar and added Research Session Start reminders.'
            : r.text;

      case ProductivityCommandIntent.protectFocusTime:
        category = 'Research';
        final mins = cmd.durationMinutes ?? 50;
        final start = DateTime.now().add(const Duration(minutes: 15));
        await updateFocusSettings(
          _focusSettings.copyWith(
            mode: FocusModeType.deepWork,
            deepWorkMinutes: mins,
            suppressNotifications: true,
          ),
        );
        await addCalendarEvent(
          title: 'Protected Deep Work Research Block',
          location: 'Research Mode · Notifications Suppressed',
          startTime: start,
          endTime: start.add(Duration(minutes: mins)),
          alsoAddToTodos: false,
        );
        summary =
            'Protected a $mins-minute Deep Work block starting at ${DateFormat('h:mm a').format(start)} with notification suppression enabled.';

      case ProductivityCommandIntent.createResearchTask:
        category = 'Research';
        final title = cmd.subject.isEmpty
            ? 'Literature review & synthesis'
            : cmd.subject;
        final created = await createResearchTask(
          title,
          priority: cmd.priority == TaskPriority.medium
              ? TaskPriority.high
              : cmd.priority,
          dueDate: cmd.targetDateTime,
        );
        final dueDesc = created.dueDate != null
            ? ' (due ${DateFormat('EEE, MMM d').format(created.dueDate!)})'
            : '';
        summary =
            'Created research task "${created.title}"$dueDesc under ${_researchMode.currentProject == 'Not set' ? 'Research' : _researchMode.currentProject}.';

      case ProductivityCommandIntent.planResearchMilestones:
        category = 'Research';
        final projectName = cmd.subject.isNotEmpty
            ? cmd.subject
            : (_researchMode.currentProject == 'Not set'
                ? 'Active Research Project'
                : _researchMode.currentProject);
        if (cmd.subject.isNotEmpty || _researchMode.currentProject == 'Not set') {
          await setResearchProject(projectName);
        }
        final now = DateTime.now();
        final milestones = [
          (
            'M1: Literature review & scope — $projectName',
            TaskPriority.high,
            now.add(const Duration(days: 2)),
          ),
          (
            'M2: Methodology & core experiments — $projectName',
            TaskPriority.high,
            now.add(const Duration(days: 5)),
          ),
          (
            'M3: Data analysis & draft synthesis — $projectName',
            TaskPriority.medium,
            now.add(const Duration(days: 9)),
          ),
          (
            'M4: Revision, citations & final submission — $projectName',
            TaskPriority.urgent,
            now.add(const Duration(days: 12)),
          ),
        ];
        for (final m in milestones) {
          await createResearchTask(m.$1, priority: m.$2, dueDate: m.$3);
        }
        summary =
            'Planned 4 research milestones for "$projectName" and added them to your Research list:\n'
            '${milestones.map((m) => '• ${m.$1} (${DateFormat('MMM d').format(m.$3)})').join('\n')}';

      case ProductivityCommandIntent.trackResearchProgress:
        category = 'Research';
        final remaining = researchTasksRemainingCount;
        final completed = completedResearchTasksCount;
        final total = remaining + completed;
        final pct = total == 0 ? 0 : ((completed / total) * 100).round();
        summary =
            'Research Progress — ${_researchMode.currentProject}:\n'
            '• Tasks: $completed/$total completed ($pct%) · $remaining remaining\n'
            '• Focus Time: ${researchFocusMinutesToday}m today · ${researchFocusMinutesThisWeek}m this week\n'
            '• Research Streak: ${_researchMode.researchStreakDays} ${_researchMode.researchStreakDays == 1 ? 'day' : 'days'}';

      case ProductivityCommandIntent.reviewDay:
        category = 'Daily Review';
        summary = currentBriefingText;

      case ProductivityCommandIntent.planWeek:
        category = 'Planning';
        final r = await runAiAction(AiActionType.planMyWeek, userInput: cmd.subject);
        summary = r.text;

      case ProductivityCommandIntent.planDay:
        category = 'Planning';
        final r = await runAiAction(
          AiActionType.whatsMostImportantToday,
          userInput: 'Plan my day',
        );
        summary = r.text;

      case ProductivityCommandIntent.studySchedule:
        category = 'Planning';
        final r = await runAiAction(
          AiActionType.generateStudySchedule,
          userInput: cmd.subject,
        );
        summary = r.text;

      case ProductivityCommandIntent.breakProject:
        category = 'Planning';
        final r = await runAiAction(
          AiActionType.breakProjectIntoTasks,
          userInput: cmd.subject,
        );
        summary = r.text;

      case ProductivityCommandIntent.suggestPriorities:
        category = 'Planning';
        final r = await runAiAction(AiActionType.suggestPriorities);
        summary = r.text;

      case ProductivityCommandIntent.summarizeTomorrow:
        category = 'Planning';
        final r = await runAiAction(AiActionType.summarizeTomorrowsAgenda);
        summary = r.text;

      case ProductivityCommandIntent.unknown:
        final orchestratorResp = await runOrchestratorPrompt(rawText);
        category = AiAssistantService.classifyProductivityRequest(rawText) != null
            ? 'Productivity Assistant'
            : 'Koshira AI';
        ok = !orchestratorResp.usedOfflineFallback ||
            AiAssistantService.classifyProductivityRequest(rawText) != null;
        summary = orchestratorResp.text;
    }

    final outcome = ProductivityCommandOutcome(
      command: cmd,
      summary: summary,
      succeeded: ok,
      actionCategory: category,
    );
    _lastAssistantCommandOutcome = outcome;
    _assistantHistory.insert(0, outcome);
    if (_assistantHistory.length > 20) {
      _assistantHistory.removeRange(20, _assistantHistory.length);
    }
    notifyListeners();
    if (speakOutcome || _voicePrefs.speakAssistantReplies) {
      unawaited(speakText(summary));
    }
    return outcome;
  }

  TodoItem? _findMatchingTodo(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return null;
    if (RegExp(r'^(this|current|top|next|my)(\s+task)?$').hasMatch(q)) {
      final activeFocused = focusedTask;
      if (activeFocused != null && !activeFocused.isCompleted) {
        return activeFocused;
      }
      final open = _todos.where((t) => !t.isCompleted).toList();
      if (open.isNotEmpty) return open.first;
    }
    for (final t in _todos) {
      if (t.title.toLowerCase().contains(q)) return t;
    }
    // Fuzzy word overlap fallback (e.g. "grocery shopping" -> "groceries")
    final words = q.split(RegExp(r'\s+')).where((w) => w.length >= 4).toList();
    for (final t in _todos) {
      final tl = t.title.toLowerCase();
      final listMatch = _lists
          .where((l) => l.id == t.listId)
          .any((l) => words.any((w) => l.name.toLowerCase().contains(w.substring(0, 4))));
      if (words.any((w) => tl.contains(w.substring(0, 4))) || listMatch) {
        return t;
      }
    }
    return null;
  }

  CalendarEvent? _findMatchingEvent(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final e in _events) {
      if (e.title.toLowerCase().contains(q)) return e;
    }
    final words = q.split(RegExp(r'\s+')).where((w) => w.length >= 4).toList();
    for (final e in _events) {
      if (words.any((w) => e.title.toLowerCase().contains(w))) return e;
    }
    return null;
  }

  HabitItem? _findMatchingHabit(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final h in _habits) {
      if (h.title.toLowerCase().contains(q)) return h;
    }
    return null;
  }

  Future<void> saveAlarm(AlarmModel alarm) async {
    final idx = _alarms.indexWhere((a) => a.id == alarm.id);
    if (idx == -1) {
      _alarms.add(alarm);
    } else {
      _alarms[idx] = alarm;
    }
    notifyListeners();
    await _storage.saveAlarms(_alarms.map((a) => a.toJson()).toList());
    _scheduleCloudPush();
  }

  Future<void> toggleAlarm(String id) async {
    final idx = _alarms.indexWhere((a) => a.id == id);
    if (idx == -1) return;
    _alarms[idx] = _alarms[idx].copyWith(enabled: !_alarms[idx].enabled);
    notifyListeners();
    await _storage.saveAlarms(_alarms.map((a) => a.toJson()).toList());
    _scheduleCloudPush();
  }

  Future<void> deleteAlarm(String id) async {
    _alarms.removeWhere((a) => a.id == id);
    notifyListeners();
    await _storage.saveAlarms(_alarms.map((a) => a.toJson()).toList());
    _scheduleCloudPush();
  }

  Future<void> updateBriefingConfig(MorningBriefingConfig updated) async {
    _briefingConfig = updated;
    notifyListeners();
    await _storage.saveBriefing(_briefingConfig.toJson());
    _scheduleCloudPush();
  }

  // --- Habits & Streaks ---

  Future<void> toggleHabitToday(String habitId) async {
    final idx = _habits.indexWhere((h) => h.id == habitId);
    if (idx == -1) return;
    _habits[idx] = _habits[idx].toggleDate(DateTime.now());
    notifyListeners();
    await _storage.saveHabits(_habits.map((h) => h.toJson()).toList());
    _scheduleCloudPush();
  }

  Future<void> addHabit(String title, String iconName) async {
    if (title.trim().isEmpty) return;
    _habits.add(
      HabitItem(id: _uuid.v4(), title: title.trim(), iconName: iconName),
    );
    notifyListeners();
    await _storage.saveHabits(_habits.map((h) => h.toJson()).toList());
    _scheduleCloudPush();
  }

  Future<void> deleteHabit(String habitId) async {
    _habits.removeWhere((h) => h.id == habitId);
    notifyListeners();
    await _storage.saveHabits(_habits.map((h) => h.toJson()).toList());
    _scheduleCloudPush();
  }

  // --- AI-Assisted Focus Mode (Pomodoro, Deep Work, Suppression & Break Reminders) ---

  Future<void> updateFocusSettings(FocusSettings next) async {
    _focusSettings = next;
    if (!_isFocusRunning && _focusPhase == FocusPhase.focus) {
      _focusDurationSeconds = _focusSettings.focusMinutes * 60;
      _focusRemainingSeconds = _focusDurationSeconds;
    }
    notifyListeners();
    await _storage.saveFocusSettings(_focusSettings.toJson());
  }

  Future<void> setFocusMode(FocusModeType mode, {int? deepWorkMinutes}) async {
    await updateFocusSettings(
      _focusSettings.copyWith(
        mode: mode,
        deepWorkMinutes: deepWorkMinutes ?? _focusSettings.deepWorkMinutes,
      ),
    );
    setFocusPhase(FocusPhase.focus);
  }

  void setFocusPhase(FocusPhase phase, {int? customMinutes}) {
    _focusTimer?.cancel();
    _isFocusRunning = false;
    _focusRunStartedAt = null;
    _focusAccumulatedElapsedSeconds = 0;
    _focusPhase = phase;
    final mins = customMinutes ??
        switch (phase) {
          FocusPhase.focus => _focusSettings.focusMinutes,
          FocusPhase.shortBreak => _focusSettings.shortBreakMinutes,
          FocusPhase.longBreak => _focusSettings.longBreakMinutes,
        };
    _focusDurationSeconds = mins * 60;
    _focusRemainingSeconds = _focusDurationSeconds;
    _releaseSuppressedNotifications();
    notifyListeners();
  }

  void bindTaskToFocus(TodoItem? task) {
    _focusedTaskId = task?.id;
    if (task != null && !_isFocusRunning) {
      final mins = _focusSettings.mode == FocusModeType.deepWork
          ? _focusSettings.deepWorkMinutes
          : task.estimatedMinutes.clamp(15, 50);
      _focusPhase = FocusPhase.focus;
      _focusRunStartedAt = null;
      _focusAccumulatedElapsedSeconds = 0;
      _focusDurationSeconds = mins * 60;
      _focusRemainingSeconds = _focusDurationSeconds;
    }
    notifyListeners();
  }

  void _syncFocusRemainingFromWallClock() {
    final elapsed = focusActualElapsedSeconds;
    _focusRemainingSeconds = (_focusDurationSeconds - elapsed).clamp(0, _focusDurationSeconds);
    if (_focusRemainingSeconds <= 0 && _isFocusRunning) {
      unawaited(completeCurrentFocusBlock(elapsedSecondsOverride: _focusDurationSeconds));
    }
  }

  void toggleFocusTimer() {
    if (_isFocusRunning) {
      // Accumulate exact wall-clock elapsed seconds before pausing
      if (_focusRunStartedAt != null) {
        _focusAccumulatedElapsedSeconds = (_focusAccumulatedElapsedSeconds +
                DateTime.now().difference(_focusRunStartedAt!).inSeconds)
            .clamp(0, _focusDurationSeconds);
        _focusRunStartedAt = null;
      }
      _focusRemainingSeconds =
          (_focusDurationSeconds - _focusAccumulatedElapsedSeconds)
              .clamp(0, _focusDurationSeconds);
      _focusTimer?.cancel();
      _isFocusRunning = false;
      _releaseSuppressedNotifications();
      unawaited(OsOverlayBridge.hideFloatingTimer());
      notifyListeners();
      return;
    }
    _breakReminderPending = false;
    _focusRunStartedAt = DateTime.now();
    _isFocusRunning = true;
    notifyListeners();
    _focusTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final elapsed = focusActualElapsedSeconds;
      final remaining = (_focusDurationSeconds - elapsed).clamp(0, _focusDurationSeconds);
      if (remaining <= 0) {
        unawaited(
          completeCurrentFocusBlock(elapsedSecondsOverride: _focusDurationSeconds),
        );
      } else {
        _focusRemainingSeconds = remaining;
        if (_isAppBackgrounded && !_skipFloatingOverlay) {
          unawaited(
            OsOverlayBridge.updateFloatingTimer(
              timeText: _formatTimerMMSS(_focusRemainingSeconds),
              label: _activeResearchOverlayLabel,
            ),
          );
        }
        notifyListeners();
      }
    });
  }

  /// Completes the active research/focus block using ONLY the actual active
  /// elapsed duration (never the planned total duration when ended early!),
  /// logs accurate session metrics, releases suppressed notifications, hides
  /// OS floating overlay, and triggers Break Reminder when applicable.
  Future<void> completeCurrentFocusBlock({int? elapsedSecondsOverride}) async {
    final actualSeconds =
        (elapsedSecondsOverride ?? focusActualElapsedSeconds)
            .clamp(0, _focusDurationSeconds);
    _focusTimer?.cancel();
    _isFocusRunning = false;
    _focusRunStartedAt = null;
    _focusAccumulatedElapsedSeconds = 0;
    _focusRemainingSeconds = 0;
    unawaited(OsOverlayBridge.hideFloatingTimer());

    if (_focusPhase == FocusPhase.focus) {
      final actualMinutes = actualSeconds ~/ 60;
      if (actualSeconds > 0) {
        _completedFocusSessionsToday++;
        _focusSecondsToday += actualSeconds;
        _focusMinutesToday = _focusSecondsToday ~/ 60;
        final activeTask = focusedTask;
        final focusRecordId = _uuid.v4();
        _lastCompletedFocusSessionId = focusRecordId;
        _lastSessionReflection = null;
        _focusHistory.insert(
          0,
          FocusSessionRecord(
            id: focusRecordId,
            mode: _focusSettings.mode,
            durationMinutes: actualMinutes,
            durationSeconds: actualSeconds,
            taskId: activeTask?.id,
            taskTitle: activeTask?.title,
            tasksCompletedCount: _currentSessionTasksCompleted,
            completedAt: DateTime.now(),
          ),
        );
        if (_focusHistory.length > 20) {
          _focusHistory = _focusHistory.take(20).toList();
        }
        if (_isActiveSessionResearch) {
          final resId = _uuid.v4();
          _lastCompletedResearchSessionId = resId;
          final nextResearchHistory =
              List<ResearchSessionRecord>.from(_researchMode.history)
                ..insert(
                  0,
                  ResearchSessionRecord(
                    id: resId,
                    projectName: _researchMode.currentProject,
                    goal: _researchMode.currentGoal,
                    durationMinutes: actualMinutes,
                    durationSeconds: actualSeconds,
                    milestonesCompleted: _researchMode.milestones
                        .where((m) => m.isCompleted)
                        .length,
                    completedAt: DateTime.now(),
                  ),
                );
          if (nextResearchHistory.length > 25) {
            nextResearchHistory.removeRange(25, nextResearchHistory.length);
          }
          _researchMode = _researchMode.copyWith(
            focusMinutesToday: _researchMode.focusMinutesToday + actualMinutes,
            focusMinutesThisWeek:
                _researchMode.focusMinutesThisWeek + actualMinutes,
            lastSessionAt: DateTime.now(),
            history: nextResearchHistory,
          );
          await _storage.saveResearchMode(_researchMode.toJson());
        }
      }
      _isFocusSessionFullscreen = false;
      _currentSessionTasksCompleted = 0;

      _releaseSuppressedNotifications();

      final isLongBreak =
          _completedFocusSessionsToday > 0 && _completedFocusSessionsToday % 4 == 0;
      final breakMins = isLongBreak
          ? _focusSettings.longBreakMinutes
          : _focusSettings.shortBreakMinutes;
      _focusPhase = isLongBreak ? FocusPhase.longBreak : FocusPhase.shortBreak;
      _focusDurationSeconds = breakMins * 60;
      _focusRemainingSeconds = _focusDurationSeconds;

      if (_focusSettings.enableBreakReminders && actualSeconds > 0) {
        final elapsedLabel = actualSeconds < 60
            ? '$actualSeconds-second'
            : '$actualMinutes-minute';
        _breakReminderPending = true;
        _breakReminderMessage =
            'Logged $elapsedLabel Research session! Take a $breakMins-minute break to stretch and hydrate.';
        unawaited(
          announceResearchSession(
            _breakReminderMessage,
            oneShotToken: 'break_${DateTime.now().millisecondsSinceEpoch}',
          ),
        );
        await addCustomReminder(
          title: 'Focus Break Reminder ($breakMins min)',
          body: _breakReminderMessage,
          type: ReminderType.focusSessionStart,
          scheduledAt: DateTime.now(),
          markAlreadyDispatched: true,
        );
      }

      await _storage.saveFocusHistory(
        _focusHistory.map((h) => h.toJson()).toList(),
      );
      await _persistPrefs();
    } else {
      // Break finished -> ready for next focus block
      _breakReminderPending = false;
      _focusPhase = FocusPhase.focus;
      _focusDurationSeconds = _focusSettings.focusMinutes * 60;
      _focusRemainingSeconds = _focusDurationSeconds;
    }

    notifyListeners();
  }

  void dismissBreakReminder() {
    _breakReminderPending = false;
    notifyListeners();
  }

  /// Adaptive Break Suggestion: starts a 5m or 15m break immediately.
  void startAdaptiveBreak(int minutes) {
    _breakReminderPending = false;
    setFocusPhase(
      minutes >= 15 ? FocusPhase.longBreak : FocusPhase.shortBreak,
      customMinutes: minutes,
    );
    toggleFocusTimer();
  }

  /// 1-Tap Session Reflection (`Locked In` / `Okay` / `Distracted`) saved to
  /// history so Koshira can track peak focus hours over time.
  Future<void> recordLastSessionReflection(SessionReflection reflection) async {
    _lastSessionReflection = reflection;
    if (_lastCompletedFocusSessionId != null) {
      final idx =
          _focusHistory.indexWhere((h) => h.id == _lastCompletedFocusSessionId);
      if (idx != -1) {
        _focusHistory[idx] = _focusHistory[idx].copyWith(reflection: reflection);
        await _storage.saveFocusHistory(
          _focusHistory.map((h) => h.toJson()).toList(),
        );
      }
    }
    if (_lastCompletedResearchSessionId != null) {
      final nextHistory = _researchMode.history
          .map(
            (r) => r.id == _lastCompletedResearchSessionId
                ? r.copyWith(reflection: reflection)
                : r,
          )
          .toList();
      _researchMode = _researchMode.copyWith(history: nextHistory);
      await _storage.saveResearchMode(_researchMode.toJson());
    }
    notifyListeners();
  }

  Future<void> completeFocusedTaskInSession() async {
    final task = focusedTask;
    if (task == null || task.isCompleted) return;
    await toggleTodoCompleted(task.id);
    _focusTasksCompletedToday++;
    _currentSessionTasksCompleted++;
    notifyListeners();
    await _persistPrefs();
  }

  void _releaseSuppressedNotifications() {
    if (_suppressedDuringFocus.isEmpty) return;
    final held = List<ReminderItem>.from(_suppressedDuringFocus);
    _suppressedDuringFocus.clear();
    for (final rem in held) {
      if (!_dispatchedReminderIds.contains(rem.id)) {
        _dispatchedReminderIds.add(rem.id);
        unawaited(
          ReminderService.notifyOsIfAllowed(
            reminder: rem,
            quietHours: _quietHours,
          ),
        );
      }
    }
  }

  /// Launches an AI-recommended Focus Session (Deep Work vs Pomodoro) bound
  /// to the top priority task with notification suppression enabled.
  Future<AiFocusRecommendation> startAiRecommendedFocusSession({
    AiFocusRecommendation? override,
    bool autoStart = true,
  }) async {
    final rec = override ?? aiFocusRecommendation;
    await updateFocusSettings(
      _focusSettings.copyWith(
        mode: rec.mode,
        deepWorkMinutes: rec.mode == FocusModeType.deepWork
            ? rec.minutes
            : _focusSettings.deepWorkMinutes,
        suppressNotifications: true,
      ),
    );
    _focusedTaskId = rec.taskId;
    setFocusPhase(FocusPhase.focus, customMinutes: rec.minutes);
    if (autoStart) {
      toggleFocusTimer();
    }
    return rec;
  }

  void resetFocusTimer() {
    _focusTimer?.cancel();
    _isFocusRunning = false;
    _focusRunStartedAt = null;
    _focusAccumulatedElapsedSeconds = 0;
    _focusRemainingSeconds = _focusDurationSeconds;
    _releaseSuppressedNotifications();
    notifyListeners();
  }

  // --- Theme & Preferences ---

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    await _persistPrefs();
  }

  Future<void> setDynamicAtmosphere(bool value) async {
    _dynamicAtmosphere = value;
    notifyListeners();
    await _persistPrefs();
  }

  Future<void> setManualAtmosphere(AuraAtmosphere atmosphere) async {
    _manualAtmosphere = atmosphere;
    _dynamicAtmosphere = false;
    notifyListeners();
    await _persistPrefs();
  }

  Future<void> setUseFahrenheit(bool value) async {
    _useFahrenheit = value;
    notifyListeners();
    await _persistPrefs();
  }

  Future<void> _persistTodos() async {
    await _storage.saveTodos(_todos.map((t) => t.toJson()).toList());
    unawaited(syncHomeWidgets());
    _scheduleCloudPush();
  }

  Future<void> _persistEvents() async {
    await _storage.saveEvents(_events.map((e) => e.toJson()).toList());
    unawaited(syncHomeWidgets());
    _scheduleCloudPush();
  }

  Future<void> _persistPrefs() async {
    await _storage.savePrefs({
      'themeMode': _themeMode.name,
      'dynamicAtmosphere': _dynamicAtmosphere,
      'manualAtmosphere': _manualAtmosphere.name,
      'useFahrenheit': _useFahrenheit,
      'focusSessions': _completedFocusSessionsToday,
      'focusMinutes': _focusMinutesToday,
      'focusSeconds': _focusSecondsToday,
      'focusTasksCompleted': _focusTasksCompletedToday,
      'autoCloudSync': _autoCloudSync,
      'skipFloatingOverlay': _skipFloatingOverlay,
      'showCalendarEventsInTasks': _showCalendarEventsInTasks,
    });
    _scheduleCloudPush();
  }

  // --- Gmail Profile & Multi-Device Google Drive Cloud Sync ---

  Future<void> completeWelcomeOffline() async {
    _hasCompletedWelcome = true;
    notifyListeners();
    await _storage.setOnboardingDone(true);
  }

  Future<void> setAutoCloudSync(bool enabled) async {
    _autoCloudSync = enabled;
    notifyListeners();
    await _persistPrefs();
  }

  CloudSyncSnapshot _buildLocalSnapshot() => CloudSyncSnapshot(
        updatedAt: DateTime.now(),
        lists: _lists,
        todos: _todos,
        localEvents: _events.where((e) => e.source == TaskSource.local).toList(),
        alarms: _alarms,
        habits: _habits,
        briefingConfig: _briefingConfig,
        prefs: {
          'themeMode': _themeMode.name,
          'dynamicAtmosphere': _dynamicAtmosphere,
          'manualAtmosphere': _manualAtmosphere.name,
          'useFahrenheit': _useFahrenheit,
          'focusSessions': _completedFocusSessionsToday,
          'autoCloudSync': _autoCloudSync,
        },
        weatherLocation: {
          'city': _weather.city,
          'latitude': _weather.latitude,
          'longitude': _weather.longitude,
        },
      );

  Future<void> _applyMergedSnapshot(CloudSyncSnapshot merged) async {
    if (merged.lists.isNotEmpty) _lists = merged.lists;
    if (merged.todos.isNotEmpty) _todos = merged.todos;
    final externalEvents =
        _events.where((e) => e.source != TaskSource.local).toList();
    _events = [...merged.localEvents, ...externalEvents];
    if (merged.alarms.isNotEmpty) _alarms = merged.alarms;
    if (merged.habits.isNotEmpty) _habits = merged.habits;
    _briefingConfig = merged.briefingConfig;

    final p = merged.prefs;
    if (p['themeMode'] is String) {
      _themeMode = ThemeMode.values.firstWhere(
        (m) => m.name == p['themeMode'],
        orElse: () => _themeMode,
      );
    }
    if (p['dynamicAtmosphere'] is bool) {
      _dynamicAtmosphere = p['dynamicAtmosphere'] as bool;
    }
    if (p['manualAtmosphere'] is String) {
      _manualAtmosphere = AuraAtmosphereX.fromName(
        p['manualAtmosphere'] as String,
        fallback: _manualAtmosphere,
      );
    }
    if (p['useFahrenheit'] is bool) {
      _useFahrenheit = p['useFahrenheit'] as bool;
    }

    await _storage.saveLists(_lists.map((l) => l.toJson()).toList());
    await _storage.saveTodos(_todos.map((t) => t.toJson()).toList());
    await _storage.saveEvents(_events.map((e) => e.toJson()).toList());
    await _storage.saveAlarms(_alarms.map((a) => a.toJson()).toList());
    await _storage.saveHabits(_habits.map((h) => h.toJson()).toList());
    await _storage.saveBriefing(_briefingConfig.toJson());
    await _storage.savePrefs({
      'themeMode': _themeMode.name,
      'dynamicAtmosphere': _dynamicAtmosphere,
      'manualAtmosphere': _manualAtmosphere.name,
      'useFahrenheit': _useFahrenheit,
      'focusSessions': _completedFocusSessionsToday,
      'focusMinutes': _focusMinutesToday,
      'focusSeconds': _focusSecondsToday,
      'focusTasksCompleted': _focusTasksCompletedToday,
      'autoCloudSync': _autoCloudSync,
      'skipFloatingOverlay': _skipFloatingOverlay,
      'showCalendarEventsInTasks': _showCalendarEventsInTasks,
    });
  }

  void _scheduleCloudPush() {
    final canLanPush = _lanSyncConfig.enabled &&
        _lanSyncConfig.autoSyncOnLan &&
        _lanSyncConfig.pairedDevices.isNotEmpty &&
        lanSyncService.isRunning;
    final canFilePush = _fileSyncConfig.isConfigured;
    if (!canLanPush && !canFilePush) return;
    _cloudSyncDebounce?.cancel();
    _cloudSyncDebounce = Timer(const Duration(seconds: 2), () {
      if (canLanPush) {
        unawaited(syncLanPeersNow(silent: true));
      }
      if (canFilePush) {
        unawaited(syncFileNow(silent: true));
      }
    });
  }

  // --- Privacy-First Same-Wi-Fi Auto-Sync & OneDrive / Shared Folder Sync ---

  Map<String, dynamic> _buildFullSyncSnapshotMap() {
    final snapshot = _buildLocalSnapshot().toJson();
    snapshot['koshiraSnapshotVersion'] = 3;
    snapshot['focusSettings'] = _focusSettings.toJson();
    snapshot['focusHistory'] = _focusHistory.map((h) => h.toJson()).toList();
    snapshot['researchMode'] = _researchMode.toJson();
    snapshot['detoxMode'] = _detoxMode.toJson();
    snapshot['voicePrefs'] = _voicePrefs.toJson();
    snapshot['quietHours'] = _quietHours.toJson();
    snapshot['icsFeedConfig'] = _icsFeedConfig.toJson();
    snapshot['deviceCalendarConfig'] = _deviceCalendarConfig.toJson();
    snapshot['nepaliCalendarPrefs'] = _nepaliCalendarPrefs.toJson();
    snapshot['voiceCalibration'] = _voiceCalibration.toJson();
    return snapshot;
  }

  Future<void> _applyFullMergedSyncSnapshot(
    Map<String, dynamic> merged,
  ) async {
    final snap = CloudSyncSnapshot.fromJson(merged);
    await _applyMergedSnapshot(snap);
    if (merged['focusSettings'] is Map<String, dynamic>) {
      _focusSettings = FocusSettings.fromJson(
        merged['focusSettings'] as Map<String, dynamic>,
      );
      await _storage.saveFocusSettings(_focusSettings.toJson());
    }
    if (merged['focusHistory'] is List) {
      _focusHistory = (merged['focusHistory'] as List)
          .whereType<Map<String, dynamic>>()
          .map(FocusSessionRecord.fromJson)
          .toList();
      await _storage.saveFocusHistory(
        _focusHistory.map((h) => h.toJson()).toList(),
      );
    }
    if (merged['researchMode'] is Map<String, dynamic>) {
      _researchMode = ResearchModeState.fromJson(
        merged['researchMode'] as Map<String, dynamic>,
      );
      await _storage.saveResearchMode(_researchMode.toJson());
    }
    if (merged['nepaliCalendarPrefs'] is Map<String, dynamic>) {
      _nepaliCalendarPrefs = NepaliCalendarPrefs.fromJson(
        merged['nepaliCalendarPrefs'] as Map<String, dynamic>,
      );
      await _storage.saveNepaliCalendarPrefs(_nepaliCalendarPrefs.toJson());
    }
    unawaited(syncHomeWidgets());
    notifyListeners();
  }

  Future<void> startLanSyncService() async {
    if (!_lanSyncConfig.enabled) return;
    try {
      await lanSyncService.start(
        config: _lanSyncConfig,
        getSnapshot: _buildFullSyncSnapshotMap,
        applyMergedSnapshot: _applyFullMergedSyncSnapshot,
        onPeerPaired: _handleLanPeerPaired,
        onPeersChanged: notifyListeners,
        onStatusChanged: (status) {
          _lanSyncConfig = _lanSyncConfig.copyWith(
            lastSyncedAt: DateTime.now(),
            lastStatus: status,
          );
          unawaited(_storage.saveLanSyncConfig(_lanSyncConfig.toJson()));
          notifyListeners();
        },
      );
      notifyListeners();
    } catch (_) {
      // Network sandbox or offline mode — keep local-first operation smooth
    }
  }

  Future<void> _handleLanPeerPaired(
    PairedSyncDevice peer,
    String sharedSecretHex,
  ) async {
    final updated = [
      ..._lanSyncConfig.pairedDevices
          .where((d) => d.deviceId != peer.deviceId),
      peer,
    ];
    _lanSyncConfig = _lanSyncConfig.copyWith(
      pairedDevices: updated,
      lastStatus: 'Paired with ${peer.deviceName} (${peer.fingerprint})',
    );
    lanSyncService.updateConfig(_lanSyncConfig);
    await _storage.saveLanSyncConfig(_lanSyncConfig.toJson());
    notifyListeners();
  }

  Future<void> setLanSyncEnabled(bool enabled) async {
    _lanSyncConfig = _lanSyncConfig.copyWith(
      enabled: enabled,
      lastStatus: enabled
          ? 'Listening for paired Koshira devices on local Wi-Fi'
          : 'Same-Wi-Fi Auto-Sync paused',
    );
    await _storage.saveLanSyncConfig(_lanSyncConfig.toJson());
    if (enabled) {
      await startLanSyncService();
    } else {
      await lanSyncService.stop();
    }
    notifyListeners();
  }

  Future<void> setLanAutoSync(bool autoSync) async {
    _lanSyncConfig = _lanSyncConfig.copyWith(autoSyncOnLan: autoSync);
    lanSyncService.updateConfig(_lanSyncConfig);
    await _storage.saveLanSyncConfig(_lanSyncConfig.toJson());
    notifyListeners();
  }

  Future<void> setLocalDeviceName(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    _lanSyncConfig = _lanSyncConfig.copyWith(deviceName: clean);
    lanSyncService.updateConfig(_lanSyncConfig);
    await _storage.saveLanSyncConfig(_lanSyncConfig.toJson());
    notifyListeners();
  }

  Future<String> startLanPairingSession() async {
    if (!lanSyncService.isRunning && _lanSyncConfig.enabled) {
      await startLanSyncService();
    }
    final pin = lanSyncService.startPairingSession();
    notifyListeners();
    return pin;
  }

  void cancelLanPairingSession() {
    lanSyncService.cancelPairingSession();
    notifyListeners();
  }

  Future<void> triggerLanDiscovery() async {
    if (!lanSyncService.isRunning && _lanSyncConfig.enabled) {
      await startLanSyncService();
    }
    await lanSyncService.triggerMdnsDiscovery();
    notifyListeners();
  }

  Future<({bool ok, String message})> pairWithLanPeer({
    required String host,
    required int port,
    required String pin,
  }) async {
    if (!lanSyncService.isRunning && _lanSyncConfig.enabled) {
      await startLanSyncService();
    }
    final res = await lanSyncService.pairWithPeer(
      host: host,
      port: port,
      pin: pin,
    );
    if (res.ok && res.peer != null) {
      unawaited(syncLanPeersNow(silent: true));
    }
    notifyListeners();
    return (ok: res.ok, message: res.message);
  }

  Future<({bool ok, String message})> pairFromQrPayload(
    String rawPayload,
  ) async {
    final parsed = LocalSyncCrypto.parsePairingQrPayload(rawPayload);
    if (parsed == null) {
      return (
        ok: false,
        message: 'Invalid Koshira pairing QR payload. Scan or paste the code from your other device.',
      );
    }
    return pairWithLanPeer(
      host: parsed['h'] as String,
      port: parsed['p'] as int,
      pin: parsed['pin'] as String,
    );
  }

  Future<void> unpairLanDevice(String deviceId) async {
    await _secureKeys.deleteLanPeerSecret(deviceId);
    _lanSyncConfig = _lanSyncConfig.copyWith(
      pairedDevices: _lanSyncConfig.pairedDevices
          .where((d) => d.deviceId != deviceId)
          .toList(),
      lastStatus: 'Device unpaired & secure key deleted',
    );
    lanSyncService.updateConfig(_lanSyncConfig);
    await _storage.saveLanSyncConfig(_lanSyncConfig.toJson());
    notifyListeners();
  }

  Future<int> syncLanPeersNow({bool silent = false}) async {
    if (_lanSyncConfig.pairedDevices.isEmpty) return 0;
    if (!silent) {
      _isLocalSyncing = true;
      notifyListeners();
    }
    try {
      final count = await lanSyncService.syncAllReachablePairedPeers();
      if (count > 0) {
        _lanSyncConfig = _lanSyncConfig.copyWith(
          lastSyncedAt: DateTime.now(),
          lastStatus: 'Synced encrypted snapshot with $count paired ${count == 1 ? 'device' : 'devices'}',
        );
        await _storage.saveLanSyncConfig(_lanSyncConfig.toJson());
      } else if (!silent) {
        _lanSyncConfig = _lanSyncConfig.copyWith(
          lastStatus: 'No paired devices currently reachable on this Wi-Fi',
        );
        await _storage.saveLanSyncConfig(_lanSyncConfig.toJson());
      }
      return count;
    } finally {
      _isLocalSyncing = false;
      notifyListeners();
    }
  }

  String? detectDefaultOneDriveSyncPath() =>
      FileSyncService.detectDefaultOneDriveSyncPath();

  Future<void> _configureFileSyncWatcher() async {
    await fileSyncService.configure(
      config: _fileSyncConfig,
      getSnapshot: _buildFullSyncSnapshotMap,
      applyMergedSnapshot: _applyFullMergedSyncSnapshot,
      onSyncUpdated: (syncedAt, status, hash) {
        _fileSyncConfig = _fileSyncConfig.copyWith(
          lastSyncedAt: syncedAt,
          lastStatus: status,
          lastSyncedHash: hash,
        );
        unawaited(_storage.saveFileSyncConfig(_fileSyncConfig.toJson()));
        notifyListeners();
      },
    );
  }

  Future<void> configureFileSync({
    required bool enabled,
    required String filePath,
  }) async {
    final cleanPath = filePath.trim();
    _fileSyncConfig = _fileSyncConfig.copyWith(
      enabled: enabled && cleanPath.isNotEmpty,
      filePath: cleanPath,
      lastStatus: (enabled && cleanPath.isNotEmpty)
          ? 'Linked · Watching $cleanPath'
          : 'Not linked · Choose a OneDrive or shared folder file',
    );
    await _storage.saveFileSyncConfig(_fileSyncConfig.toJson());
    await _configureFileSyncWatcher();
    if (_fileSyncConfig.isConfigured) {
      await syncFileNow(silent: true);
    }
    notifyListeners();
  }

  Future<({bool ok, String status})> syncFileNow({bool silent = false}) async {
    if (!silent) {
      _isLocalSyncing = true;
      notifyListeners();
    }
    try {
      final res = await fileSyncService.syncNow();
      _fileSyncConfig = _fileSyncConfig.copyWith(
        lastSyncedAt: res.syncedAt ?? _fileSyncConfig.lastSyncedAt,
        lastStatus: res.status,
        lastSyncedHash: res.hash.isNotEmpty
            ? res.hash
            : _fileSyncConfig.lastSyncedHash,
      );
      await _storage.saveFileSyncConfig(_fileSyncConfig.toJson());
      return (ok: res.ok, status: res.status);
    } finally {
      _isLocalSyncing = false;
      notifyListeners();
    }
  }

  Future<void> dismissSyncOnboardingBanner() async {
    _syncOnboardingPrefs = SyncOnboardingPrefs(
      dismissed: true,
      dismissedAt: DateTime.now(),
    );
    notifyListeners();
    await _storage.saveSyncOnboardingPrefs(_syncOnboardingPrefs.toJson());
  }

  Future<void> resetSyncOnboardingBanner() async {
    _syncOnboardingPrefs = const SyncOnboardingPrefs(dismissed: false);
    notifyListeners();
    await _storage.saveSyncOnboardingPrefs(_syncOnboardingPrefs.toJson());
  }

  Future<GoogleAuthResult> signInWithGmailDetailed() async {
    _isCloudSyncing = true;
    _cloudSyncStatus = 'Waiting for Google sign-in...';
    notifyListeners();

    try {
      final result = await GoogleCloudSyncService.signInWithGoogle(
        clientId: AppConfig.platformGoogleClientId,
      );

      if (!result.isSuccess) {
        _cloudSyncStatus = result.friendlyMessage ?? 'Google sign-in not completed';
        notifyListeners();
        return result;
      }

      _userProfile = result.profile!;
      _googleVerification = result.verification;
      _hasCompletedWelcome = true;
      _onboardingProgress = _onboardingProgress.copyWith(completed: true);
      await _storage.setOnboardingDone(true);
      await _storage.saveOnboardingProgress(_onboardingProgress.toJson());
      await _storage.saveUserProfile(_userProfile.toJson());

      if (_briefingConfig.greetingName == 'there' &&
          _userProfile.firstName.isNotEmpty) {
        _briefingConfig = _briefingConfig.copyWith(
          greetingName: _userProfile.firstName,
        );
        await _storage.saveBriefing(_briefingConfig.toJson());
      }

      _oauth = _oauth.copyWith(
        demoMode: false,
        googleConnected: true,
        googleAccessToken: _userProfile.accessToken,
        googleEmail: _userProfile.email,
      );
      await _storage.saveOAuth(_oauth.toJson());

      notifyListeners();

      await syncCloudNow(silent: false);
      unawaited(syncCalendars());
      return result;
    } finally {
      _isCloudSyncing = false;
      notifyListeners();
    }
  }

  Future<String?> signInWithGmail() async {
    final result = await signInWithGmailDetailed();
    return result.isSuccess ? null : result.friendlyMessage;
  }

  Future<GoogleAccessVerification?> verifyGoogleConnectionNow() async {
    final token = _userProfile.accessToken.isNotEmpty
        ? _userProfile.accessToken
        : _oauth.googleAccessToken;
    if (token.isEmpty) return null;
    final v = await GoogleCloudSyncService.verifyGoogleAccess(token);
    _googleVerification = v;
    notifyListeners();
    return v;
  }

  // --- 8-Step Resumable First-Run Onboarding ---

  Future<void> updateOnboardingProgress(OnboardingProgress next) async {
    _onboardingProgress = next;
    if (next.completed) {
      _hasCompletedWelcome = true;
      await _storage.setOnboardingDone(true);
    }
    notifyListeners();
    await _storage.saveOnboardingProgress(_onboardingProgress.toJson());
  }

  Future<void> reopenOnboardingWizard() async {
    _hasCompletedProductTour = true;
    _hasCompletedWelcome = false;
    _onboardingProgress = _onboardingProgress.copyWith(completed: false);
    notifyListeners();
    await _storage.setProductTourDone(true);
    await _storage.setOnboardingDone(false);
    await _storage.saveOnboardingProgress(_onboardingProgress.toJson());
  }

  Future<void> completeProductTour({bool alsoSkipSetup = false}) async {
    _hasCompletedProductTour = true;
    if (alsoSkipSetup) {
      _hasCompletedWelcome = true;
      _onboardingProgress = _onboardingProgress.copyWith(completed: true);
    }
    notifyListeners();
    await _storage.setProductTourDone(true);
    if (alsoSkipSetup) {
      await _storage.setOnboardingDone(true);
      await _storage.saveOnboardingProgress(_onboardingProgress.toJson());
    }
  }

  Future<void> restartProductTour() async {
    _hasCompletedProductTour = false;
    notifyListeners();
    await _storage.setProductTourDone(false);
  }

  // --- Calendar Wizard: ICS Import & Calendar Colors ---

  Future<int> importIcsCalendar(String icsText) async {
    final parsed = IcsImportService.parseIcs(icsText);
    if (parsed.isEmpty) return 0;
    _events.addAll(parsed);
    _refreshSmartReminders();
    notifyListeners();
    await _persistEvents();
    return parsed.length;
  }

  Future<void> updateCalendarColors(CalendarColorPrefs colors) async {
    _calendarColors = colors;
    notifyListeners();
    await _storage.saveCalendarColors(_calendarColors.toJson());
  }

  // --- Cross-Platform Reminder System & Quiet Hours ---

  void _refreshSmartReminders() {
    _reminders = ReminderService.syncSmartReminders(
      existing: _reminders,
      todos: _todos,
      events: _events,
      habits: _habits,
      alarms: _alarms,
      quietHours: _quietHours,
      briefingConfig: _briefingConfig,
      weather: _weather,
      useFahrenheit: _useFahrenheit,
      nepaliCalendarPrefs: _nepaliCalendarPrefs,
    );
  }

  Future<void> addCustomReminder({
    required String title,
    String body = '',
    required ReminderType type,
    required DateTime scheduledAt,
    bool markAlreadyDispatched = false,
  }) async {
    final adjusted = ReminderService.smartScheduleTime(
      proposed: scheduledAt,
      type: type,
      quietHours: _quietHours,
    );
    final newId = _uuid.v4();
    if (markAlreadyDispatched) {
      _dispatchedReminderIds.add(newId);
    }
    _reminders.add(
      ReminderItem(
        id: newId,
        title: title.trim(),
        body: body.trim(),
        type: type,
        scheduledAt: adjusted,
      ),
    );
    _reminders.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    notifyListeners();
    await _storage.saveReminders(_reminders.map((r) => r.toJson()).toList());
  }

  Future<void> rescheduleReminder(String id, DateTime newTime) async {
    final idx = _reminders.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final rem = _reminders[idx];
    final adjusted = ReminderService.smartScheduleTime(
      proposed: newTime,
      type: rem.type,
      quietHours: _quietHours,
    );
    _reminders[idx] = rem.copyWith(scheduledAt: adjusted);
    _reminders.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    _dispatchedReminderIds.remove(id);
    notifyListeners();
    await _storage.saveReminders(_reminders.map((r) => r.toJson()).toList());
  }

  Future<void> modifyReminder(
    String id, {
    String? title,
    String? body,
    DateTime? scheduledAt,
    ReminderType? type,
  }) async {
    final idx = _reminders.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final rem = _reminders[idx];
    final nextType = type ?? rem.type;
    final nextScheduled = scheduledAt != null
        ? ReminderService.smartScheduleTime(
            proposed: scheduledAt,
            type: nextType,
            quietHours: _quietHours,
          )
        : rem.scheduledAt;
    _reminders[idx] = rem.copyWith(
      title: title ?? rem.title,
      body: body ?? rem.body,
      type: nextType,
      scheduledAt: nextScheduled,
    );
    _reminders.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    _dispatchedReminderIds.remove(id);
    notifyListeners();
    await _storage.saveReminders(_reminders.map((r) => r.toJson()).toList());
  }

  Future<void> snoozeReminder(String id, Duration duration) async {
    final idx = _reminders.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final rem = _reminders[idx];
    final nextTime = ReminderService.smartScheduleTime(
      proposed: DateTime.now().add(duration),
      type: rem.type,
      quietHours: _quietHours,
    );
    _reminders[idx] = rem.copyWith(
      scheduledAt: nextTime,
      snoozeCount: rem.snoozeCount + 1,
    );
    _dispatchedReminderIds.remove(id);
    notifyListeners();
    await _storage.saveReminders(_reminders.map((r) => r.toJson()).toList());
  }

  Future<void> completeReminder(String id) async {
    final idx = _reminders.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    final rem = _reminders[idx];
    _reminders[idx] = rem.copyWith(isCompleted: true);
    if (rem.linkedEntityId != null) {
      if (rem.linkedEntityId!.startsWith('task_')) {
        await toggleTodoCompleted(rem.linkedEntityId!.substring(5));
      } else if (rem.linkedEntityId!.startsWith('evt_')) {
        await toggleCalendarEventCompleted(rem.linkedEntityId!.substring(4));
      }
    }
    notifyListeners();
    await _storage.saveReminders(_reminders.map((r) => r.toJson()).toList());
  }

  Future<void> dismissReminder(String id) async {
    final idx = _reminders.indexWhere((r) => r.id == id);
    if (idx == -1) return;
    _reminders[idx] = _reminders[idx].copyWith(isDismissed: true);
    notifyListeners();
    await _storage.saveReminders(_reminders.map((r) => r.toJson()).toList());
  }

  Future<void> updateQuietHours(QuietHoursConfig config) async {
    _quietHours = config;
    _refreshSmartReminders();
    notifyListeners();
    await _storage.saveQuietHours(_quietHours.toJson());
  }

  // --- Multi-Provider AI Assistant ---

  Future<void> updateAiSettings(AiSettings next) async {
    final sanitizedKey = SecureKeyStorage.sanitizeApiKey(next.geminiApiKey);
    final cleanedNext = next.copyWith(geminiApiKey: sanitizedKey);
    final prevKey = _aiSettings.geminiApiKey;
    _aiSettings = cleanedNext;
    notifyListeners();
    if (prevKey != sanitizedKey) {
      await _secureKeys.writeGeminiApiKey(sanitizedKey);
    }
    await _storage.saveAiSettings(_aiSettings.toJson());
  }

  Future<AiAssistantResponse> runAiAction(
    AiActionType action, {
    String userInput = '',
  }) async {
    _isAiBusy = true;
    notifyListeners();
    try {
      final resp = await AiAssistantService.runAction(
        action: action,
        userInput: userInput,
        settings: _aiSettings,
        privacyMode: _privacyMode,
        todos: _todos,
        events: _events,
        habits: _habits,
      );
      _lastAiResponse = resp;
      _aiSettings = _aiSettings.copyWith(
        totalRequests: _aiSettings.totalRequests + 1,
        estimatedTokensUsed:
            _aiSettings.estimatedTokensUsed + resp.estimatedTokens,
        lastUsedAt: DateTime.now(),
      );
      await _storage.saveAiSettings(_aiSettings.toJson());
      return resp;
    } finally {
      _isAiBusy = false;
      notifyListeners();
    }
  }

  /// Bulk-deletes all tasks — strictly gated behind explicit user confirmation.
  Future<int> deleteAllTasks() async {
    final count = _todos.length;
    _todos.clear();
    _refreshSmartReminders();
    notifyListeners();
    await _persistTodos();
    return count;
  }

  void clearChatHistory() {
    _chatMessages.clear();
    _pendingAiAction = null;
    notifyListeners();
  }

  Future<GeminiModelCheckResult> checkGeminiModels() async {
    _isCheckingGeminiModels = true;
    notifyListeners();
    try {
      final key = _aiSettings.geminiApiKey.trim();
      final res = await GeminiChatService.checkModelAvailability(key);
      _lastModelCheck = res;
      return res;
    } finally {
      _isCheckingGeminiModels = false;
      notifyListeners();
    }
  }

  /// Strictly productivity-scoped Gemini Assistant + Structured Validated Actions
  /// across Tasks, Calendar, Reminders, Research Mode & Detox Mode.
  Future<AiChatMessage> sendAssistantMessage(
    String rawInput, {
    bool requireWakePhrase = false,
    bool speakReply = false,
  }) async {
    final effective = rawInput.trim();

    _chatMessages.add(
      AiChatMessage(
        id: _uuid.v4(),
        isUser: true,
        text: effective,
        createdAt: DateTime.now(),
      ),
    );
    _isAiBusy = true;
    _voicePipelineStage = VoicePipelineStage.processing;
    notifyListeners();

    try {
      // 1. Destructive bulk-delete guard (works both offline & online — NEVER mutates without confirmation!)
      if (RegExp(r'\b(delete|remove|clear|wipe)\s+(all\s+)?(my\s+)?(tasks|todos|to-dos)\b', caseSensitive: false)
          .hasMatch(effective)) {
        final prompt =
            'Are you sure you want to delete all ${_todos.length} of your tasks? This cannot be undone.';
        _pendingAiAction = PendingAiAction(
          id: _uuid.v4(),
          toolName: 'delete_all_tasks',
          arguments: const {},
          confirmationPrompt: prompt,
          category: 'Tasks',
        );
        final msg = AiChatMessage(
          id: _uuid.v4(),
          isUser: false,
          text: prompt,
          providerLabel: 'Koshira Safety Confirmation',
          actionBadge: 'Confirmation Required',
          createdAt: DateTime.now(),
        );
        _chatMessages.add(msg);
        notifyListeners();
        if (speakReply || _voicePrefs.speakAssistantReplies) {
          unawaited(speakText(prompt, sourceTag: 'ai_confirm'));
        }
        return msg;
      }

      // 2. Direct single-task deletion guard
      final cmd = ProductivityCommandParser.parse(effective);
      if (cmd.intent == ProductivityCommandIntent.deleteTask) {
        final match = _findMatchingTodo(cmd.subject);
        final prompt = match != null
            ? 'Are you sure you want to delete the task "${match.title}"?'
            : 'Could not find a task matching "${cmd.subject}" to delete.';
        if (match != null) {
          _pendingAiAction = PendingAiAction(
            id: _uuid.v4(),
            toolName: 'delete_task',
            arguments: {'query': match.title},
            confirmationPrompt: prompt,
            category: 'Tasks',
          );
        }
        final msg = AiChatMessage(
          id: _uuid.v4(),
          isUser: false,
          text: prompt,
          providerLabel: 'Koshira Safety Confirmation',
          actionBadge: match != null ? 'Confirmation Required' : 'Tasks',
          createdAt: DateTime.now(),
        );
        _chatMessages.add(msg);
        notifyListeners();
        if (speakReply || _voicePrefs.speakAssistantReplies) {
          unawaited(speakText(prompt, sourceTag: 'ai_confirm'));
        }
        return msg;
      }

      // 3. Direct deterministic local productivity action (works 100% offline!)
      if (cmd.intent != ProductivityCommandIntent.unknown) {
        _voicePipelineStage = VoicePipelineStage.executing;
        notifyListeners();
        final outcome = await executeProductivityCommand(
          effective,
          requireWakePhrase: false,
          speakOutcome: false,
        );
        final msg = AiChatMessage(
          id: _uuid.v4(),
          isUser: false,
          text: outcome.summary,
          providerLabel: 'Koshira Action Engine',
          actionBadge: outcome.actionCategory,
          createdAt: DateTime.now(),
        );
        _chatMessages.add(msg);
        notifyListeners();
        if (speakReply || _voicePrefs.speakAssistantReplies) {
          unawaited(speakText(outcome.summary, sourceTag: 'ai_reply'));
        }
        return msg;
      }

      // 4. General-purpose Gemini AI with streaming + structured function calling
      final streamMsgId = _uuid.v4();
      _chatMessages.add(
        AiChatMessage(
          id: streamMsgId,
          isUser: false,
          text: '',
          providerLabel: _aiSettings.provider.label,
          isStreaming: true,
          createdAt: DateTime.now(),
        ),
      );
      notifyListeners();

      final turn = await GeminiChatService.sendChatTurn(
        userPrompt: effective,
        history: _chatMessages
            .where((m) => m.id != streamMsgId && m.text.trim().isNotEmpty)
            .toList(),
        settings: _aiSettings,
        privacyMode: _privacyMode,
        todos: _todos,
        events: _events,
        reminders: _reminders,
        research: _researchMode,
        detox: _detoxMode,
        onStreamDelta: (accumulated) {
          final idx = _chatMessages.indexWhere((m) => m.id == streamMsgId);
          if (idx != -1) {
            _chatMessages[idx] = _chatMessages[idx].copyWith(text: accumulated);
            notifyListeners();
          }
        },
      );

      final actionSummaries = <String>[];
      String? badge;
      if (turn.toolCalls.isNotEmpty) {
        _voicePipelineStage = VoicePipelineStage.executing;
        notifyListeners();
        for (final call in turn.toolCalls) {
          final res = await _executeValidatedToolCall(call);
          actionSummaries.add(res.summary);
          badge ??= res.category;
        }
      }

      String finalText;
      if (turn.error != null && turn.text.isEmpty && actionSummaries.isEmpty) {
        finalText = turn.error!;
      } else {
        final parts = <String>[
          if (turn.text.isNotEmpty) turn.text,
          if (actionSummaries.isNotEmpty) actionSummaries.join('\n'),
        ];
        finalText = parts.isEmpty ? 'Done.' : parts.join('\n\n');
      }

      final completedMsg = AiChatMessage(
        id: streamMsgId,
        isUser: false,
        text: finalText,
        providerLabel: turn.providerUsed,
        actionBadge: badge ?? 'Productivity AI',
        isStreaming: false,
        createdAt: DateTime.now(),
      );

      final idx = _chatMessages.indexWhere((m) => m.id == streamMsgId);
      if (idx != -1) {
        _chatMessages[idx] = completedMsg;
      } else {
        _chatMessages.add(completedMsg);
      }

      _lastAiResponse = AiAssistantResponse(
        text: finalText,
        providerUsed: turn.providerUsed,
        estimatedTokens: turn.estimatedTokens,
        usedOfflineFallback: turn.error != null,
      );
      if (turn.estimatedTokens > 0) {
        _aiSettings = _aiSettings.copyWith(
          totalRequests: _aiSettings.totalRequests + 1,
          estimatedTokensUsed:
              _aiSettings.estimatedTokensUsed + turn.estimatedTokens,
          lastUsedAt: DateTime.now(),
        );
        await _storage.saveAiSettings(_aiSettings.toJson());
      }
      notifyListeners();

      if ((speakReply || _voicePrefs.speakAssistantReplies) &&
          finalText.isNotEmpty) {
        unawaited(speakText(finalText, sourceTag: 'ai_reply'));
      }
      return completedMsg;
    } finally {
      _isAiBusy = false;
      if (_voicePipelineStage == VoicePipelineStage.processing ||
          _voicePipelineStage == VoicePipelineStage.executing) {
        _voicePipelineStage = VoicePipelineStage.idle;
      }
      notifyListeners();
    }
  }

  /// Executes a validated Gemini structured function call. Destructive or
  /// high-impact calls pause and populate [_pendingAiAction] for confirmation.
  Future<({String summary, String category})> _executeValidatedToolCall(
    GeminiToolCall call, {
    bool confirmed = false,
  }) async {
    if (!confirmed &&
        GeminiChatService.requiresConfirmation(call.name, call.args)) {
      final prompt = switch (call.name) {
        'delete_all_tasks' =>
          'Are you sure you want to delete all ${_todos.length} of your tasks?',
        'delete_task' =>
          'Are you sure you want to delete the task "${call.args['query'] ?? ''}"?',
        'delete_calendar_event' =>
          'Are you sure you want to delete the calendar event "${call.args['query'] ?? ''}"?',
        'start_detox_session' =>
          'Start Hard Block Detox Mode for ${call.args['durationMinutes'] ?? _detoxMode.configuredMinutes} minutes?',
        _ => 'Confirm action "${call.name}"?',
      };
      _pendingAiAction = PendingAiAction(
        id: _uuid.v4(),
        toolName: call.name,
        arguments: call.args,
        confirmationPrompt: prompt,
        category: 'Confirmation',
      );
      notifyListeners();
      return (summary: prompt, category: 'Confirmation Required');
    }

    switch (call.name) {
      case 'create_task':
        final title = (call.args['title'] ?? '').toString().trim();
        if (title.isEmpty) {
          return (summary: 'Skipped empty task title.', category: 'Tasks');
        }
        final due = call.args['dueIso'] != null
            ? DateTime.tryParse(call.args['dueIso'].toString())
            : null;
        final prioStr = (call.args['priority'] ?? 'medium').toString().toLowerCase();
        final prio = TaskPriority.values.firstWhere(
          (p) => p.name == prioStr,
          orElse: () => TaskPriority.medium,
        );
        final created = await addFullTodo(
          title: title,
          dueDate: due,
          priority: prio,
          inMyDay: call.args['inMyDay'] as bool? ?? true,
        );
        return (summary: 'Created task "${created.title}".', category: 'Tasks');

      case 'edit_task':
        final match = _findMatchingTodo((call.args['query'] ?? '').toString());
        if (match == null) {
          return (summary: 'No task matched "${call.args['query']}".', category: 'Tasks');
        }
        final newTitle = (call.args['newTitle'] ?? match.title).toString().trim();
        await updateTodo(match.copyWith(title: newTitle.isEmpty ? match.title : newTitle));
        return (summary: 'Updated task "${match.title}".', category: 'Tasks');

      case 'complete_task':
        final match = _findMatchingTodo((call.args['query'] ?? '').toString());
        if (match == null) {
          return (summary: 'No task matched "${call.args['query']}".', category: 'Tasks');
        }
        if (!match.isCompleted) await toggleTodoCompleted(match.id);
        return (summary: 'Marked "${match.title}" complete.', category: 'Tasks');

      case 'delete_task':
        final match = _findMatchingTodo((call.args['query'] ?? '').toString());
        if (match == null) {
          return (summary: 'No task matched "${call.args['query']}".', category: 'Tasks');
        }
        await deleteTodo(match.id);
        return (summary: 'Deleted task "${match.title}".', category: 'Tasks');

      case 'delete_all_tasks':
        final removed = await deleteAllTasks();
        return (summary: 'Deleted all $removed tasks.', category: 'Tasks');

      case 'reschedule_task':
        final match = _findMatchingTodo((call.args['query'] ?? '').toString());
        final newDue = DateTime.tryParse((call.args['newDueIso'] ?? '').toString());
        if (match == null || newDue == null) {
          return (summary: 'Could not reschedule task.', category: 'Tasks');
        }
        await updateTodo(match.copyWith(dueDate: newDue));
        return (
          summary: 'Rescheduled "${match.title}" to ${DateFormat('EEE, MMM d').format(newDue)}.',
          category: 'Tasks',
        );

      case 'prioritize_task':
        final match = _findMatchingTodo((call.args['query'] ?? '').toString());
        if (match == null) {
          return (summary: 'No task matched "${call.args['query']}".', category: 'Tasks');
        }
        final prioStr = (call.args['priority'] ?? 'high').toString().toLowerCase();
        final prio = TaskPriority.values.firstWhere(
          (p) => p.name == prioStr,
          orElse: () => TaskPriority.high,
        );
        await updateTodo(match.copyWith(priority: prio, isImportant: prio.index >= 2));
        return (summary: 'Set "${match.title}" priority to ${prio.label}.', category: 'Tasks');

      case 'review_calendar':
        final isTmr = call.args['day'] == 'tomorrow';
        final target = isTmr ? DateTime.now().add(const Duration(days: 1)) : DateTime.now();
        final list = eventsForDay(target);
        return (
          summary: list.isEmpty
              ? 'No events scheduled for ${isTmr ? 'tomorrow' : 'today'}.'
              : list.map((e) => '• ${DateFormat('h:mm a').format(e.startTime)} — ${e.title}').join('\n'),
          category: 'Calendar',
        );

      case 'create_calendar_event':
        final title = (call.args['title'] ?? '').toString().trim();
        final start = DateTime.tryParse((call.args['startIso'] ?? '').toString()) ??
            DateTime.now().add(const Duration(hours: 1));
        final dur = (call.args['durationMinutes'] as num?)?.toInt() ?? 60;
        await addCalendarEvent(
          title: title.isEmpty ? 'Event' : title,
          startTime: start,
          endTime: start.add(Duration(minutes: dur.clamp(15, 480))),
        );
        return (
          summary: 'Scheduled "$title" for ${DateFormat('EEE, MMM d h:mm a').format(start)}.',
          category: 'Calendar',
        );

      case 'modify_calendar_event':
        final ev = _findMatchingEvent((call.args['query'] ?? '').toString());
        final nextStart = DateTime.tryParse((call.args['newStartIso'] ?? '').toString());
        if (ev == null || nextStart == null) {
          return (summary: 'Could not find matching event to move.', category: 'Calendar');
        }
        await moveCalendarEvent(ev.id, nextStart);
        return (summary: 'Moved "${ev.title}" to ${DateFormat('EEE, MMM d h:mm a').format(nextStart)}.', category: 'Calendar');

      case 'suggest_schedule':
        final r = await runAiAction(AiActionType.optimizeCalendar);
        return (summary: r.text, category: 'Calendar');

      case 'create_reminder':
        final title = (call.args['title'] ?? 'Reminder').toString().trim();
        final when = DateTime.tryParse((call.args['scheduledIso'] ?? '').toString()) ??
            DateTime.now().add(const Duration(hours: 1));
        await addCustomReminder(title: title, type: ReminderType.task, scheduledAt: when);
        return (summary: 'Created reminder "$title" for ${DateFormat('EEE, MMM d h:mm a').format(when)}.', category: 'Reminders');

      case 'snooze_reminder':
        final q = (call.args['query'] ?? '').toString().toLowerCase();
        final mins = (call.args['minutes'] as num?)?.toInt() ?? 15;
        final rem = activeReminders.cast<ReminderItem?>().firstWhere(
              (r) => r != null && r.title.toLowerCase().contains(q),
              orElse: () => activeReminders.isNotEmpty ? activeReminders.first : null,
            );
        if (rem == null) return (summary: 'No active reminder found to snooze.', category: 'Reminders');
        await snoozeReminder(rem.id, Duration(minutes: mins));
        return (summary: 'Snoozed "${rem.title}" for $mins minutes.', category: 'Reminders');

      case 'complete_reminder':
        final q = (call.args['query'] ?? '').toString().toLowerCase();
        final rem = activeReminders.cast<ReminderItem?>().firstWhere(
              (r) => r != null && r.title.toLowerCase().contains(q),
              orElse: () => activeReminders.isNotEmpty ? activeReminders.first : null,
            );
        if (rem == null) return (summary: 'No active reminder found.', category: 'Reminders');
        await completeReminder(rem.id);
        return (summary: 'Completed reminder "${rem.title}".', category: 'Reminders');

      case 'start_focus_session':
        final mins = (call.args['minutes'] as num?)?.toInt() ?? 25;
        final isDeep = call.args['mode'] == 'deepWork' || mins >= 45;
        await setFocusMode(isDeep ? FocusModeType.deepWork : FocusModeType.pomodoro, deepWorkMinutes: mins);
        await startFullscreenFocusSession();
        return (summary: 'Started a $mins-minute research session.', category: 'Research');

      case 'stop_focus_session':
        if (_isFocusRunning) toggleFocusTimer();
        minimizeFullscreenSession();
        return (summary: 'Stopped the active research session.', category: 'Research');

      case 'schedule_focus_block':
        final r = await runAiAction(AiActionType.generateFocusBlocks);
        final added = await applyAiTimeBlocks(r.suggestedTimeBlocks);
        return (summary: 'Scheduled $added deep work block(s) on your calendar.', category: 'Research');

      case 'create_research_project':
        final name = (call.args['projectName'] ?? '').toString().trim();
        if (name.isNotEmpty) {
          await setResearchProject(name);
        }
        return (summary: 'Set active Research project to "$name".', category: 'Research');

      case 'create_research_task':
        final title = (call.args['title'] ?? '').toString().trim();
        await createResearchTask(title);
        return (summary: 'Added research task "$title".', category: 'Research');

      case 'plan_research_milestones':
        final proj = (call.args['projectName'] ?? _researchMode.currentProject).toString().trim();
        await setResearchProject(proj.isEmpty ? 'Research Project' : proj);
        for (final step in const ['Literature review', 'Methodology design', 'Core experiments', 'Draft & revisions']) {
          await createResearchTask('$proj — $step');
        }
        return (summary: 'Planned 4 research milestones for "$proj".', category: 'Research');

      case 'review_research_progress':
        return (
          summary:
              'Research "${_researchMode.currentProject}": ${researchFocusMinutesToday}m today, ${_researchMode.researchStreakDays}d streak, $researchTasksRemainingCount task(s) remaining.',
          category: 'Research',
        );

      case 'configure_detox_session':
        final sites = List<String>.from(_detoxMode.blockedWebsites);
        final extra = (call.args['addWebsites'] as List?)?.map((e) => e.toString()) ?? const <String>[];
        for (final s in extra) {
          if (!sites.contains(s)) sites.add(s);
        }
        await updateDetoxConfig(
          focusGoal: call.args['focusGoal']?.toString(),
          durationMinutes: (call.args['durationMinutes'] as num?)?.toInt(),
          blockedWebsites: sites,
          blockMode: call.args['enforcementMode'] == 'hard'
              ? DetoxBlockMode.hardBlock
              : null,
        );
        return (summary: 'Updated Detox Mode settings.', category: 'Detox');

      case 'start_detox_session':
        final mins = (call.args['durationMinutes'] as num?)?.toInt();
        if (mins != null) {
          await updateDetoxConfig(durationMinutes: mins);
        }
        await startDetoxSession();
        return (summary: 'Started Detox Mode session.', category: 'Detox');

      case 'review_detox_progress':
        return (
          summary:
              'Detox Mode is ${_detoxMode.status.label}. Completed ${_detoxMode.totalCompletedSessions} session(s) (${_detoxMode.totalDetoxMinutes}m total).',
          category: 'Detox',
        );

      default:
        return (summary: 'Executed ${call.name}.', category: 'Assistant');
    }
  }

  Future<void> confirmPendingAiAction() async {
    final pending = _pendingAiAction;
    if (pending == null) return;
    _pendingAiAction = null;
    notifyListeners();

    final res = await _executeValidatedToolCall(
      GeminiToolCall(name: pending.toolName, args: pending.arguments),
      confirmed: true,
    );
    _chatMessages.add(
      AiChatMessage(
        id: _uuid.v4(),
        isUser: false,
        text: res.summary,
        providerLabel: 'Koshira Confirmed Action',
        actionBadge: res.category,
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
    if (_voicePrefs.speakAssistantReplies) {
      unawaited(speakText(res.summary, sourceTag: 'ai_confirmed'));
    }
  }

  void cancelPendingAiAction() {
    if (_pendingAiAction == null) return;
    final cancelledName = _pendingAiAction!.toolName;
    _pendingAiAction = null;
    _chatMessages.add(
      AiChatMessage(
        id: _uuid.v4(),
        isUser: false,
        text: 'Cancelled "$cancelledName". No changes were made.',
        providerLabel: 'Koshira Safety Confirmation',
        actionBadge: 'Cancelled',
        createdAt: DateTime.now(),
      ),
    );
    notifyListeners();
  }

  Future<AiAssistantResponse> runOrchestratorPrompt(
    String rawPrompt,
  ) async {
    final classified = AiAssistantService.classifyProductivityRequest(rawPrompt);
    if (classified != null) {
      return runAiAction(
        classified,
        userInput: rawPrompt,
      );
    }

    // General-purpose Gemini conversation (no productivity-only restriction!)
    final turn = await GeminiChatService.sendChatTurn(
      userPrompt: rawPrompt,
      history: _chatMessages,
      settings: _aiSettings,
      privacyMode: _privacyMode,
      todos: _todos,
      events: _events,
      reminders: _reminders,
      research: _researchMode,
      detox: _detoxMode,
    );
    final resp = AiAssistantResponse(
      actionType: AiActionType.whatsMostImportantToday,
      providerUsed: turn.providerUsed,
      estimatedTokens: turn.estimatedTokens,
      usedOfflineFallback: turn.error != null,
      text: turn.text.isNotEmpty
          ? turn.text
          : (turn.error ?? 'Add your free Gemini API key in AI Settings to chat about any topic.'),
    );
    _lastAiResponse = resp;
    notifyListeners();
    return resp;
  }

  Future<int> applyAiSuggestedTasks(List<AiSuggestedTask> suggested) async {
    int count = 0;
    final now = DateTime.now();
    for (final s in suggested) {
      await addFullTodo(
        title: s.title,
        priority: s.priority,
        dueDate: DateTime(now.year, now.month, now.day, 10, 0)
            .add(Duration(days: s.daysFromNow)),
        recurrenceConfig: s.recurrence,
        stepTitles: s.subtasks,
        inMyDay: s.daysFromNow == 0,
      );
      count++;
    }
    return count;
  }

  Future<int> applyAiTimeBlocks(List<AiSuggestedTimeBlock> blocks) async {
    int added = 0;
    for (final block in blocks) {
      final exists = _events.any(
        (e) => e.title == block.title && e.startTime == block.startTime,
      );
      if (exists) continue;
      await addCalendarEvent(
        title: block.title,
        location: block.isDeepWork ? 'Research Mode · Deep Work' : 'Research Mode · Pomodoro',
        startTime: block.startTime,
        endTime: block.endTime,
        alsoAddToTodos: false,
      );
      added++;
    }
    return added;
  }

  Future<int> applyAiTaskReschedules(List<AiTaskReschedule> reschedules) async {
    int moved = 0;
    for (final r in reschedules) {
      final idx = _todos.indexWhere((t) => t.id == r.taskId);
      if (idx == -1) continue;
      final existing = _todos[idx];
      _todos[idx] = existing.copyWith(
        dueDate: r.newDueDate,
        inMyDay: r.removeFromMyDay ? false : existing.inMyDay,
      );
      moved++;
    }
    if (moved > 0) {
      _refreshSmartReminders();
      notifyListeners();
      await _persistTodos();
    }
    return moved;
  }

  // --- Application Update Manager (GitHub Releases & Web Deployment) ---

  Future<void> updateUpdatePreferences(UpdatePreferences next) async {
    _updatePrefs = next;
    notifyListeners();
    await _storage.saveUpdatePrefs(_updatePrefs.toJson());
  }

  Future<void> setUpdateFrequency(UpdateCheckFrequency freq) =>
      updateUpdatePreferences(
        _updatePrefs.copyWith(
          frequency: freq,
          autoCheckEnabled: freq != UpdateCheckFrequency.manualOnly,
        ),
      );

  Future<void> setUpdateAutoCheckEnabled(bool enabled) =>
      updateUpdatePreferences(
        _updatePrefs.copyWith(
          autoCheckEnabled: enabled,
          frequency: enabled &&
                  _updatePrefs.frequency == UpdateCheckFrequency.manualOnly
              ? UpdateCheckFrequency.daily
              : (!enabled
                  ? UpdateCheckFrequency.manualOnly
                  : _updatePrefs.frequency),
        ),
      );

  Future<void> setUpdateChannel(UpdateChannel channel) =>
      updateUpdatePreferences(_updatePrefs.copyWith(channel: channel));

  Future<void> skipUpdateVersion([String? version]) async {
    final target = version ?? _availableUpdate?.latestVersion ?? '';
    if (target.isEmpty) return;
    await updateUpdatePreferences(
      _updatePrefs.copyWith(skippedVersion: target, clearRemindAfter: true),
    );
  }

  Future<void> clearSkippedVersion() => updateUpdatePreferences(
        _updatePrefs.copyWith(skippedVersion: '', clearRemindAfter: true),
      );

  Future<void> remindUpdateLater({Duration snooze = const Duration(hours: 24)}) =>
      updateUpdatePreferences(
        _updatePrefs.copyWith(remindAfter: DateTime.now().add(snooze)),
      );

  void setDetectedUpdateForTest(AppUpdateInfo info) {
    _availableUpdate = info;
    notifyListeners();
  }

  Future<AppUpdateInfo?> checkForAppUpdates({bool manual = false}) async {
    _isCheckingForUpdates = true;
    notifyListeners();
    try {
      final info = await UpdateService.checkForUpdate(
        channel: _updatePrefs.channel,
      );
      final checkedAt = DateTime.now();
      if (info != null) {
        _availableUpdate = info;
        _updatePrefs = _updatePrefs.copyWith(
          lastCheckedAt: checkedAt,
          lastKnownLatestVersion: info.latestVersion,
          lastKnownReleaseUrl: info.releaseUrl,
          lastKnownReleaseNotes: info.releaseNotes,
          clearRemindAfter: manual,
        );
      } else {
        _updatePrefs = _updatePrefs.copyWith(lastCheckedAt: checkedAt);
      }
      await _storage.saveUpdatePrefs(_updatePrefs.toJson());
      return info;
    } finally {
      _isCheckingForUpdates = false;
      notifyListeners();
    }
  }

  Future<bool> syncCloudNow({bool silent = false}) async {
    if (!_userProfile.isSignedIn) return false;
    if (!silent) {
      _isCloudSyncing = true;
      _cloudSyncStatus = 'Syncing across devices...';
      notifyListeners();
    }

    try {
      if (_userProfile.isTokenExpired) {
        final refreshed = await GoogleCloudSyncService.refreshAccessToken(
          profile: _userProfile,
          clientId: AppConfig.platformGoogleClientId,
        );
        if (refreshed != null) {
          _userProfile = refreshed;
          await _storage.saveUserProfile(_userProfile.toJson());
        }
      }

      final local = _buildLocalSnapshot();
      final remote = await GoogleCloudSyncService.pullCloudSnapshot(
        _userProfile.accessToken,
      );

      final merged = remote != null
          ? GoogleCloudSyncService.mergeSnapshots(local: local, remote: remote)
          : local;

      if (remote != null) {
        await _applyMergedSnapshot(merged);
      }

      final pushed = await GoogleCloudSyncService.pushCloudSnapshot(
        accessToken: _userProfile.accessToken,
        snapshot: merged,
      );

      if (pushed) {
        _userProfile = _userProfile.copyWith(lastCloudSyncAt: DateTime.now());
        await _storage.saveUserProfile(_userProfile.toJson());
        _cloudSyncStatus = 'Cloud synced · Google Drive';
      } else {
        _cloudSyncStatus = 'Saved locally · Will retry cloud sync';
      }
      return pushed;
    } catch (_) {
      _cloudSyncStatus = 'Saved locally · Offline';
      return false;
    } finally {
      _isCloudSyncing = false;
      notifyListeners();
    }
  }

  /// One-Tap Local Snapshot: exports the entire local-first Koshira workspace
  /// including tasks, calendar, Focus/Research history (with reflections),
  /// Detox Hard Lock rules/schedule, and voice/wake-word preferences as JSON.
  String exportLocalBackupJson() {
    final snapshot = _buildLocalSnapshot().toJson();
    snapshot['koshiraSnapshotVersion'] = 2;
    snapshot['focusSettings'] = _focusSettings.toJson();
    snapshot['focusHistory'] = _focusHistory.map((h) => h.toJson()).toList();
    snapshot['researchMode'] = _researchMode.toJson();
    snapshot['detoxMode'] = _detoxMode.toJson();
    snapshot['voicePrefs'] = _voicePrefs.toJson();
    snapshot['quietHours'] = _quietHours.toJson();
    snapshot['icsFeedConfig'] = _icsFeedConfig.toJson();
    snapshot['deviceCalendarConfig'] = _deviceCalendarConfig.toJson();
    snapshot['nepaliCalendarPrefs'] = _nepaliCalendarPrefs.toJson();
    snapshot['voiceCalibration'] = _voiceCalibration.toJson();
    return const JsonEncoder.withIndent('  ').convert(snapshot);
  }

  /// Imports and merges a user-supplied JSON snapshot into the local workspace
  /// (preserving tasks, Focus reflections, Detox Hard Lock rules & voice prefs).
  Future<bool> importLocalBackupJson(String rawJson) async {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) return false;
      final incoming = CloudSyncSnapshot.fromJson(decoded);
      final merged = GoogleCloudSyncService.mergeSnapshots(
        local: _buildLocalSnapshot(),
        remote: incoming,
      );
      await _applyMergedSnapshot(merged);

      if (decoded['focusSettings'] is Map<String, dynamic>) {
        _focusSettings =
            FocusSettings.fromJson(decoded['focusSettings'] as Map<String, dynamic>);
        await _storage.saveFocusSettings(_focusSettings.toJson());
      }
      if (decoded['focusHistory'] is List) {
        _focusHistory = (decoded['focusHistory'] as List)
            .whereType<Map<String, dynamic>>()
            .map(FocusSessionRecord.fromJson)
            .toList();
        await _storage.saveFocusHistory(
          _focusHistory.map((h) => h.toJson()).toList(),
        );
      }
      if (decoded['researchMode'] is Map<String, dynamic>) {
        _researchMode = ResearchModeState.fromJson(
          decoded['researchMode'] as Map<String, dynamic>,
        );
        await _storage.saveResearchMode(_researchMode.toJson());
      }
      if (decoded['detoxMode'] is Map<String, dynamic> && !isDetoxHardLocked) {
        _detoxMode = DetoxModeState.fromJson(
          decoded['detoxMode'] as Map<String, dynamic>,
        );
        await _storage.saveDetoxMode(_detoxMode.toJson());
        await _syncNativeDetoxState();
      }
      if (decoded['voicePrefs'] is Map<String, dynamic>) {
        _voicePrefs = KoshiraVoiceSettings.fromJson(
          decoded['voicePrefs'] as Map<String, dynamic>,
        );
        await _storage.saveKoshiraVoice(_voicePrefs.toJson());
      }
      if (decoded['quietHours'] is Map<String, dynamic>) {
        _quietHours = QuietHoursConfig.fromJson(
          decoded['quietHours'] as Map<String, dynamic>,
        );
        await _storage.saveQuietHours(_quietHours.toJson());
      }
      if (decoded['icsFeedConfig'] is Map<String, dynamic>) {
        _icsFeedConfig = IcsFeedConfig.fromJson(
          decoded['icsFeedConfig'] as Map<String, dynamic>,
        );
        await _storage.saveIcsFeedConfig(_icsFeedConfig.toJson());
      }
      if (decoded['deviceCalendarConfig'] is Map<String, dynamic>) {
        _deviceCalendarConfig = DeviceCalendarSyncConfig.fromJson(
          decoded['deviceCalendarConfig'] as Map<String, dynamic>,
        );
        await _storage.saveDeviceCalendarConfig(_deviceCalendarConfig.toJson());
      }
      if (decoded['nepaliCalendarPrefs'] is Map<String, dynamic>) {
        _nepaliCalendarPrefs = NepaliCalendarPrefs.fromJson(
          decoded['nepaliCalendarPrefs'] as Map<String, dynamic>,
        );
        await _storage.saveNepaliCalendarPrefs(_nepaliCalendarPrefs.toJson());
      }
      if (decoded['voiceCalibration'] is Map<String, dynamic>) {
        _voiceCalibration = VoiceCalibrationProfile.fromJson(
          decoded['voiceCalibration'] as Map<String, dynamic>,
        );
        await _storage.saveVoiceCalibration(_voiceCalibration.toJson());
      }

      unawaited(syncHomeWidgets());
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> signOutGmail() async {
    _cloudSyncDebounce?.cancel();
    _userProfile = const UserProfile();
    _cloudSyncStatus = 'Signed out · Local device only';
    _oauth = _oauth.copyWith(
      googleConnected: false,
      googleAccessToken: '',
      googleEmail: '',
    );
    await _storage.saveUserProfile(_userProfile.toJson());
    await _storage.saveOAuth(_oauth.toJson());
    notifyListeners();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _focusTimer?.cancel();
    _detoxTimer?.cancel();
    _cloudSyncDebounce?.cancel();
    _icsRefreshTimer?.cancel();
    unawaited(lanSyncService.stop());
    unawaited(fileSyncService.stop());
    OsOverlayBridge.setOnWindowMinimizedChanged(null);
    OsOverlayBridge.setOnQuickAddCallbacks(
      onSubmitted: null,
      onVoiceRequested: null,
    );
    DeviceBridge.setOnWakeWordUtterance(null);
    unawaited(OsOverlayBridge.hideFloatingTimer());
    voiceService.onStateChanged = null;
    whisperService.onStateChanged = null;
    unawaited(voiceService.dispose());
    unawaited(whisperService.dispose());
    super.dispose();
  }
}
