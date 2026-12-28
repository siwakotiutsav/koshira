enum ReminderType {
  task,
  meeting,
  habit,
  focusSessionStart,
  morningBriefing,
  dailyPlanning,
}

extension ReminderTypeX on ReminderType {
  String get label => switch (this) {
        ReminderType.task => 'Task Reminder',
        ReminderType.meeting => 'Meeting Reminder',
        ReminderType.habit => 'Habit Reminder',
        ReminderType.focusSessionStart => 'Research Session Start',
        ReminderType.morningBriefing => 'Morning Briefing',
        ReminderType.dailyPlanning => 'Daily Planning',
      };
}

enum ExecutionPrivacyMode { localOnly, hybrid, cloudEnhanced }

extension ExecutionPrivacyModeX on ExecutionPrivacyMode {
  String get label => switch (this) {
        ExecutionPrivacyMode.localOnly => 'Local Only',
        ExecutionPrivacyMode.hybrid => 'Hybrid (Recommended)',
        ExecutionPrivacyMode.cloudEnhanced => 'Cloud Enhanced',
      };

  String get explanation => switch (this) {
        ExecutionPrivacyMode.localOnly =>
            'Keeps all planning on-device using Koshira\'s built-in offline planner. Cloud AI calls are blocked.',
        ExecutionPrivacyMode.hybrid =>
            'Local-first productivity data with optional Google Gemini (BYOK) when configured.',
        ExecutionPrivacyMode.cloudEnhanced =>
            'Full Cloud AI productivity planning while keeping your tasks and calendars strictly in your own accounts.',
      };
}

class MinimalPermissionsConfig {
  final bool notificationsEnabled;
  final bool remindersEnabled;
  final bool alarmsEnabled;
  final bool calendarIntegrationEnabled;
  final bool optionalLocationForWeather;

  /// Strictly opt-in: NEVER requested automatically on first run.
  /// Only requested on-demand when the user enables Voice Activation / Push-to-Talk.
  final bool microphoneEnabled;
  final bool speechRecognitionEnabled;

  const MinimalPermissionsConfig({
    this.notificationsEnabled = true,
    this.remindersEnabled = true,
    this.alarmsEnabled = true,
    this.calendarIntegrationEnabled = false,
    this.optionalLocationForWeather = false,
    this.microphoneEnabled = false,
    this.speechRecognitionEnabled = false,
  });

  MinimalPermissionsConfig copyWith({
    bool? notificationsEnabled,
    bool? remindersEnabled,
    bool? alarmsEnabled,
    bool? calendarIntegrationEnabled,
    bool? optionalLocationForWeather,
    bool? microphoneEnabled,
    bool? speechRecognitionEnabled,
  }) =>
      MinimalPermissionsConfig(
        notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
        remindersEnabled: remindersEnabled ?? this.remindersEnabled,
        alarmsEnabled: alarmsEnabled ?? this.alarmsEnabled,
        calendarIntegrationEnabled:
            calendarIntegrationEnabled ?? this.calendarIntegrationEnabled,
        optionalLocationForWeather:
            optionalLocationForWeather ?? this.optionalLocationForWeather,
        microphoneEnabled: microphoneEnabled ?? this.microphoneEnabled,
        speechRecognitionEnabled:
            speechRecognitionEnabled ?? this.speechRecognitionEnabled,
      );

  Map<String, dynamic> toJson() => {
        'notificationsEnabled': notificationsEnabled,
        'remindersEnabled': remindersEnabled,
        'alarmsEnabled': alarmsEnabled,
        'calendarIntegrationEnabled': calendarIntegrationEnabled,
        'optionalLocationForWeather': optionalLocationForWeather,
        'microphoneEnabled': microphoneEnabled,
        'speechRecognitionEnabled': speechRecognitionEnabled,
      };

  factory MinimalPermissionsConfig.fromJson(Map<String, dynamic> json) =>
      MinimalPermissionsConfig(
        notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
        remindersEnabled: json['remindersEnabled'] as bool? ?? true,
        alarmsEnabled: json['alarmsEnabled'] as bool? ?? true,
        calendarIntegrationEnabled:
            json['calendarIntegrationEnabled'] as bool? ?? false,
        optionalLocationForWeather:
            json['optionalLocationForWeather'] as bool? ?? false,
        microphoneEnabled: json['microphoneEnabled'] as bool? ?? false,
        speechRecognitionEnabled:
            json['speechRecognitionEnabled'] as bool? ?? false,
      );
}

class ReminderItem {
  final String id;
  final String title;
  final String body;
  final ReminderType type;
  final DateTime scheduledAt;
  final bool isCompleted;
  final bool isDismissed;
  final String? linkedEntityId;
  final int snoozeCount;

  const ReminderItem({
    required this.id,
    required this.title,
    this.body = '',
    required this.type,
    required this.scheduledAt,
    this.isCompleted = false,
    this.isDismissed = false,
    this.linkedEntityId,
    this.snoozeCount = 0,
  });

  bool get isDueNow =>
      !isCompleted && !isDismissed && !scheduledAt.isAfter(DateTime.now());

  ReminderItem copyWith({
    String? id,
    String? title,
    String? body,
    ReminderType? type,
    DateTime? scheduledAt,
    bool? isCompleted,
    bool? isDismissed,
    String? linkedEntityId,
    int? snoozeCount,
  }) =>
      ReminderItem(
        id: id ?? this.id,
        title: title ?? this.title,
        body: body ?? this.body,
        type: type ?? this.type,
        scheduledAt: scheduledAt ?? this.scheduledAt,
        isCompleted: isCompleted ?? this.isCompleted,
        isDismissed: isDismissed ?? this.isDismissed,
        linkedEntityId: linkedEntityId ?? this.linkedEntityId,
        snoozeCount: snoozeCount ?? this.snoozeCount,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'type': type.name,
        'scheduledAt': scheduledAt.toIso8601String(),
        'isCompleted': isCompleted,
        'isDismissed': isDismissed,
        'linkedEntityId': linkedEntityId,
        'snoozeCount': snoozeCount,
      };

  factory ReminderItem.fromJson(Map<String, dynamic> json) => ReminderItem(
        id: json['id'] as String,
        title: json['title'] as String,
        body: json['body'] as String? ?? '',
        type: ReminderType.values.firstWhere(
          (t) => t.name == json['type'],
          orElse: () => ReminderType.task,
        ),
        scheduledAt: DateTime.parse(json['scheduledAt'] as String),
        isCompleted: json['isCompleted'] as bool? ?? false,
        isDismissed: json['isDismissed'] as bool? ?? false,
        linkedEntityId: json['linkedEntityId'] as String?,
        snoozeCount: json['snoozeCount'] as int? ?? 0,
      );
}

class QuietHoursConfig {
  final bool enabled;
  final int startHour; // e.g. 22 (10 PM)
  final int startMinute;
  final int endHour; // e.g. 7 (7 AM)
  final int endMinute;
  final bool allowMorningBriefing;

  const QuietHoursConfig({
    this.enabled = true,
    this.startHour = 22,
    this.startMinute = 0,
    this.endHour = 7,
    this.endMinute = 0,
    this.allowMorningBriefing = true,
  });

  bool isQuietAt(DateTime time) {
    if (!enabled) return false;
    final mins = time.hour * 60 + time.minute;
    final start = startHour * 60 + startMinute;
    final end = endHour * 60 + endMinute;
    if (start < end) {
      return mins >= start && mins < end;
    }
    // Wraps overnight (e.g. 22:00 -> 07:00)
    return mins >= start || mins < end;
  }

  DateTime nextActiveTime(DateTime from) {
    if (!isQuietAt(from)) return from;
    var wake = DateTime(from.year, from.month, from.day, endHour, endMinute);
    if (!wake.isAfter(from)) {
      wake = wake.add(const Duration(days: 1));
    }
    return wake;
  }

  QuietHoursConfig copyWith({
    bool? enabled,
    int? startHour,
    int? startMinute,
    int? endHour,
    int? endMinute,
    bool? allowMorningBriefing,
  }) =>
      QuietHoursConfig(
        enabled: enabled ?? this.enabled,
        startHour: startHour ?? this.startHour,
        startMinute: startMinute ?? this.startMinute,
        endHour: endHour ?? this.endHour,
        endMinute: endMinute ?? this.endMinute,
        allowMorningBriefing:
            allowMorningBriefing ?? this.allowMorningBriefing,
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'startHour': startHour,
        'startMinute': startMinute,
        'endHour': endHour,
        'endMinute': endMinute,
        'allowMorningBriefing': allowMorningBriefing,
      };

  factory QuietHoursConfig.fromJson(Map<String, dynamic> json) =>
      QuietHoursConfig(
        enabled: json['enabled'] as bool? ?? true,
        startHour: json['startHour'] as int? ?? 22,
        startMinute: json['startMinute'] as int? ?? 0,
        endHour: json['endHour'] as int? ?? 7,
        endMinute: json['endMinute'] as int? ?? 0,
        allowMorningBriefing: json['allowMorningBriefing'] as bool? ?? true,
      );
}

enum AiProviderType { gemini }

extension AiProviderTypeX on AiProviderType {
  String get label => 'Google Gemini (BYOK · Free Tier)';

  String get defaultModel => 'gemini-2.5-flash';

  List<String> get recommendedModels => const [
        'gemini-2.5-flash',
        'gemini-2.5-flash-lite',
        'gemini-2.5-pro',
      ];

  bool get requiresApiKey => true;
  bool get isLocalOffline => false;
}

class AiSettings {
  final AiProviderType provider;
  final String model;
  final String geminiApiKey; // Kept in memory & persisted strictly via flutter_secure_storage
  final int totalRequests;
  final int estimatedTokensUsed;
  final DateTime? lastUsedAt;

  const AiSettings({
    this.provider = AiProviderType.gemini,
    this.model = 'gemini-2.5-flash',
    this.geminiApiKey = '',
    this.totalRequests = 0,
    this.estimatedTokensUsed = 0,
    this.lastUsedAt,
  });

  String get activeApiKey => geminiApiKey;

  AiSettings copyWith({
    AiProviderType? provider,
    String? model,
    String? geminiApiKey,
    int? totalRequests,
    int? estimatedTokensUsed,
    DateTime? lastUsedAt,
  }) =>
      AiSettings(
        provider: provider ?? this.provider,
        model: model ?? this.model,
        geminiApiKey: geminiApiKey ?? this.geminiApiKey,
        totalRequests: totalRequests ?? this.totalRequests,
        estimatedTokensUsed: estimatedTokensUsed ?? this.estimatedTokensUsed,
        lastUsedAt: lastUsedAt ?? this.lastUsedAt,
      );

  /// Intentionally excludes `geminiApiKey` from plaintext SharedPreferences —
  /// the API key is stored strictly in platform secure storage (`SecureKeyStorage`).
  Map<String, dynamic> toJson() => {
        'provider': provider.name,
        'model': model,
        'totalRequests': totalRequests,
        'estimatedTokensUsed': estimatedTokensUsed,
        'lastUsedAt': lastUsedAt?.toIso8601String(),
      };

  factory AiSettings.fromJson(Map<String, dynamic> json) {
    final savedModel = json['model'] as String? ?? 'gemini-2.5-flash';
    final validModel = AiProviderType.gemini.recommendedModels.contains(savedModel)
        ? savedModel
        : AiProviderType.gemini.defaultModel;
    return AiSettings(
      provider: AiProviderType.gemini,
      model: validModel,
      geminiApiKey: json['geminiApiKey'] as String? ?? '',
      totalRequests: json['totalRequests'] as int? ?? 0,
      estimatedTokensUsed: json['estimatedTokensUsed'] as int? ?? 0,
      lastUsedAt: json['lastUsedAt'] != null
          ? DateTime.tryParse(json['lastUsedAt'] as String)
          : null,
    );
  }
}

/// Readiness lifecycle of Koshira's On-Demand 2-Voice Studio Kokoro engine.
enum KokoroReadinessState {
  notInstalled,
  downloading,
  downloaded,
  initializing,
  ready,
  error,
}

extension KokoroReadinessStateX on KokoroReadinessState {
  String get label => switch (this) {
        KokoroReadinessState.notInstalled => 'Not Downloaded',
        KokoroReadinessState.downloading => 'Downloading...',
        KokoroReadinessState.downloaded => 'Downloaded',
        KokoroReadinessState.initializing => 'Preloading...',
        KokoroReadinessState.ready => 'Ready (Instant)',
        KokoroReadinessState.error => 'Error',
      };
}

/// Clean Voice Engine selection in Koshira v5.0:
/// - **OS / Device Voice (Default):** Built-in OS/NPU voice (`flutter_tts`) so the base installer stays lightweight.
/// - **Studio Voice — Kokoro (On-Demand, 2 Voices ONLY):** `af_heart` (Female) or `am_michael` (Male), preloaded for instant playback with ZERO fallback.
enum KoshiraVoiceType {
  deviceVoice,
  kokoroFemale,
  kokoroMale,
}

extension KoshiraVoiceTypeX on KoshiraVoiceType {
  String get label => switch (this) {
        KoshiraVoiceType.deviceVoice => 'OS / Device Voice (Default)',
        KoshiraVoiceType.kokoroFemale => 'Studio Voice — Female (Kokoro af_heart)',
        KoshiraVoiceType.kokoroMale => 'Studio Voice — Male (Kokoro am_michael)',
      };

  String get subtitle => switch (this) {
        KoshiraVoiceType.deviceVoice =>
            'Built-in OS/NPU natural voice — lightweight with zero download required',
        KoshiraVoiceType.kokoroFemale =>
            'On-demand natural Studio Female voice (af_heart) · Preloaded & exclusive (no fallback)',
        KoshiraVoiceType.kokoroMale =>
            'On-demand natural Studio Male voice (am_michael) · Preloaded & exclusive (no fallback)',
      };

  bool get isKokoro =>
      this == KoshiraVoiceType.kokoroFemale ||
      this == KoshiraVoiceType.kokoroMale;
}

/// Simplified 2-voice gender preference for OS / NPU Device Voice selection.
enum KoshiraVoiceChoice { bestFemale, bestMale }

extension KoshiraVoiceChoiceX on KoshiraVoiceChoice {
  String get label => switch (this) {
        KoshiraVoiceChoice.bestFemale => 'Best Female Voice',
        KoshiraVoiceChoice.bestMale => 'Best Male Voice',
      };

  String get subtitle => switch (this) {
        KoshiraVoiceChoice.bestFemale =>
            'Automatically selects your OS\'s highest-quality natural female voice',
        KoshiraVoiceChoice.bestMale =>
            'Automatically selects your OS\'s highest-quality natural male voice',
      };
}

/// Visual feedback stage for Push-to-Talk & active voice sessions.
enum VoicePipelineStage {
  idle,
  listening,
  processing,
  executing,
  speaking,
}

extension VoicePipelineStageX on VoicePipelineStage {
  String get label => switch (this) {
        VoicePipelineStage.idle => 'Ready',
        VoicePipelineStage.listening => 'Listening',
        VoicePipelineStage.processing => 'Processing',
        VoicePipelineStage.executing => 'Executing',
        VoicePipelineStage.speaking => 'Speaking',
      };
}

/// Structured error surfaced when speech synthesis or playback fails.
class SpeechErrorState {
  final String message;
  final String failedText;
  final KoshiraVoiceType voiceType;
  final DateTime occurredAt;

  const SpeechErrorState({
    required this.message,
    required this.failedText,
    required this.voiceType,
    required this.occurredAt,
  });
}

/// Productivity assistant message for Koshira action history.
class AiChatMessage {
  final String id;
  final bool isUser;
  final String text;
  final String? providerLabel;
  final String? actionBadge;
  final bool isStreaming;
  final DateTime createdAt;

  const AiChatMessage({
    required this.id,
    required this.isUser,
    required this.text,
    this.providerLabel,
    this.actionBadge,
    this.isStreaming = false,
    required this.createdAt,
  });

  AiChatMessage copyWith({
    String? text,
    String? providerLabel,
    String? actionBadge,
    bool? isStreaming,
  }) =>
      AiChatMessage(
        id: id,
        isUser: isUser,
        text: text ?? this.text,
        providerLabel: providerLabel ?? this.providerLabel,
        actionBadge: actionBadge ?? this.actionBadge,
        isStreaming: isStreaming ?? this.isStreaming,
        createdAt: createdAt,
      );
}

/// Validated destructive or significant AI tool call awaiting explicit user confirmation.
class PendingAiAction {
  final String id;
  final String toolName;
  final Map<String, dynamic> arguments;
  final String confirmationPrompt;
  final String category;

  const PendingAiAction({
    required this.id,
    required this.toolName,
    required this.arguments,
    required this.confirmationPrompt,
    required this.category,
  });
}

class KoshiraVoiceSettings {
  /// Bumped in v4.5.1 so upgrading users inherit quiet-by-default speech
  /// toggles (nothing auto-speaks unless explicitly opted in).
  static const int currentSpeechPolicyVersion = 2;

  final KoshiraVoiceType voiceType;
  final KoshiraVoiceChoice voiceChoice;
  final double speechRate; // 0.35..0.65 (flutter_tts scale)
  final bool speakAssistantReplies; // AI Responses (off by default)
  final bool speakMorningBriefing; // Morning Briefings (off by default)
  final bool speakTaskReminders; // Task Reminders (off by default)
  final bool speakMeetingReminders; // Meeting Reminders (off by default)
  final bool speakResearchAnnouncements; // Focus / Research Mode prompts (off by default)
  final bool speakDetoxMessages; // Detox Mode Messages (off by default)
  final String assistantName; // Default: "Koshira"
  final bool wakeWordEnabled; // Opt-in on-device "Hey Koshira" listener (off by default)
  final String wakePhrase; // Default: "Hey Koshira"
  final int speechPolicyVersion;

  const KoshiraVoiceSettings({
    this.voiceType = KoshiraVoiceType.deviceVoice,
    this.voiceChoice = KoshiraVoiceChoice.bestFemale,
    this.speechRate = 0.48,
    this.speakAssistantReplies = false,
    this.speakMorningBriefing = false,
    this.speakTaskReminders = false,
    this.speakMeetingReminders = false,
    this.speakResearchAnnouncements = false,
    this.speakDetoxMessages = false,
    this.assistantName = 'Koshira',
    this.wakeWordEnabled = false,
    this.wakePhrase = 'Hey Koshira',
    this.speechPolicyVersion = currentSpeechPolicyVersion,
  });

  /// Concise summary of the currently selected voice type.
  String get activeVoiceSummary => switch (voiceType) {
        KoshiraVoiceType.deviceVoice =>
            'OS / Device Voice · ${voiceChoice.label}',
        KoshiraVoiceType.kokoroFemale => 'Studio Female (Kokoro af_heart)',
        KoshiraVoiceType.kokoroMale => 'Studio Male (Kokoro am_michael)',
      };

  /// True when at least one spoken readout toggle is explicitly enabled by the user.
  bool get hasAnySpeechToggleEnabled =>
      speakMorningBriefing ||
      speakResearchAnnouncements ||
      speakTaskReminders ||
      speakMeetingReminders ||
      speakAssistantReplies ||
      speakDetoxMessages;

  KoshiraVoiceSettings copyWith({
    KoshiraVoiceType? voiceType,
    KoshiraVoiceChoice? voiceChoice,
    double? speechRate,
    bool? speakAssistantReplies,
    bool? speakMorningBriefing,
    bool? speakTaskReminders,
    bool? speakMeetingReminders,
    bool? speakResearchAnnouncements,
    bool? speakDetoxMessages,
    String? assistantName,
    bool? wakeWordEnabled,
    String? wakePhrase,
    int? speechPolicyVersion,
  }) =>
      KoshiraVoiceSettings(
        voiceType: voiceType ?? this.voiceType,
        voiceChoice: voiceChoice ?? this.voiceChoice,
        speechRate: speechRate ?? this.speechRate,
        speakAssistantReplies:
            speakAssistantReplies ?? this.speakAssistantReplies,
        speakMorningBriefing:
            speakMorningBriefing ?? this.speakMorningBriefing,
        speakTaskReminders: speakTaskReminders ?? this.speakTaskReminders,
        speakMeetingReminders:
            speakMeetingReminders ?? this.speakMeetingReminders,
        speakResearchAnnouncements:
            speakResearchAnnouncements ?? this.speakResearchAnnouncements,
        speakDetoxMessages: speakDetoxMessages ?? this.speakDetoxMessages,
        assistantName: assistantName ?? this.assistantName,
        wakeWordEnabled: wakeWordEnabled ?? this.wakeWordEnabled,
        wakePhrase: wakePhrase ?? this.wakePhrase,
        speechPolicyVersion: speechPolicyVersion ?? this.speechPolicyVersion,
      );

  Map<String, dynamic> toJson() => {
        'voiceType': voiceType.name,
        'voiceChoice': voiceChoice.name,
        'speechRate': speechRate,
        'speakAssistantReplies': speakAssistantReplies,
        'speakMorningBriefing': speakMorningBriefing,
        'speakTaskReminders': speakTaskReminders,
        'speakMeetingReminders': speakMeetingReminders,
        'speakResearchAnnouncements': speakResearchAnnouncements,
        'speakDetoxMessages': speakDetoxMessages,
        'assistantName': assistantName,
        'wakeWordEnabled': wakeWordEnabled,
        'wakePhrase': wakePhrase,
        'speechPolicyVersion': speechPolicyVersion,
      };

  factory KoshiraVoiceSettings.fromJson(Map<String, dynamic> json) {
    // Graceful migration from legacy voice types -> OS Device Voice or 2-voice Kokoro
    KoshiraVoiceType resolvedType = KoshiraVoiceType.deviceVoice;
    final rawType = json['voiceType'] as String?;
    if (rawType == KoshiraVoiceType.kokoroFemale.name ||
        rawType == 'koshiraFemaleAfHeart') {
      resolvedType = KoshiraVoiceType.kokoroFemale;
    } else if (rawType == KoshiraVoiceType.kokoroMale.name ||
        rawType == 'koshiraMaleAmMichael') {
      resolvedType = KoshiraVoiceType.kokoroMale;
    }

    // Migrate legacy prefs (< v4.5.1) to quiet-by-default so nothing auto-speaks
    // until the user explicitly opts in under Settings -> Voice & Speech Settings.
    final savedPolicyVersion = json['speechPolicyVersion'] as int? ?? 1;
    final isQuietV2 = savedPolicyVersion >= currentSpeechPolicyVersion;
    return KoshiraVoiceSettings(
      voiceType: resolvedType,
      voiceChoice: KoshiraVoiceChoice.values.firstWhere(
        (v) => v.name == json['voiceChoice'],
        orElse: () => KoshiraVoiceChoice.bestFemale,
      ),
      speechRate: (json['speechRate'] as num?)?.toDouble() ?? 0.48,
      speakAssistantReplies:
          isQuietV2 ? (json['speakAssistantReplies'] as bool? ?? false) : false,
      speakMorningBriefing:
          isQuietV2 ? (json['speakMorningBriefing'] as bool? ?? false) : false,
      speakTaskReminders:
          isQuietV2 ? (json['speakTaskReminders'] as bool? ?? false) : false,
      speakMeetingReminders:
          isQuietV2 ? (json['speakMeetingReminders'] as bool? ?? false) : false,
      speakResearchAnnouncements: isQuietV2
          ? (json['speakResearchAnnouncements'] as bool? ?? false)
          : false,
      speakDetoxMessages:
          isQuietV2 ? (json['speakDetoxMessages'] as bool? ?? false) : false,
      assistantName: json['assistantName'] as String? ?? 'Koshira',
      wakeWordEnabled: json['wakeWordEnabled'] as bool? ?? false,
      wakePhrase: (json['wakePhrase'] as String?)?.trim().isNotEmpty == true
          ? (json['wakePhrase'] as String).trim()
          : 'Hey Koshira',
      speechPolicyVersion: currentSpeechPolicyVersion,
    );
  }
}

/// 1-tap end-of-session focus reflection saved to session history so Koshira
/// can track peak focus hours over time.
enum SessionReflection { lockedIn, okay, distracted }

extension SessionReflectionX on SessionReflection {
  String get label => switch (this) {
        SessionReflection.lockedIn => 'Locked In',
        SessionReflection.okay => 'Okay',
        SessionReflection.distracted => 'Distracted',
      };
}

class ResearchMilestone {
  final String id;
  final String title;
  final bool isCompleted;

  const ResearchMilestone({
    required this.id,
    required this.title,
    this.isCompleted = false,
  });

  ResearchMilestone copyWith({String? id, String? title, bool? isCompleted}) =>
      ResearchMilestone(
        id: id ?? this.id,
        title: title ?? this.title,
        isCompleted: isCompleted ?? this.isCompleted,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'isCompleted': isCompleted,
      };

  factory ResearchMilestone.fromJson(Map<String, dynamic> json) =>
      ResearchMilestone(
        id: json['id'] as String,
        title: json['title'] as String? ?? 'Milestone',
        isCompleted: json['isCompleted'] as bool? ?? false,
      );
}

class ResearchSessionRecord {
  final String id;
  final String projectName;
  final String goal;
  final int durationMinutes;
  final int durationSeconds;
  final int milestonesCompleted;
  final SessionReflection? reflection;
  final DateTime completedAt;

  const ResearchSessionRecord({
    required this.id,
    required this.projectName,
    required this.goal,
    required this.durationMinutes,
    int? durationSeconds,
    this.milestonesCompleted = 0,
    this.reflection,
    required this.completedAt,
  }) : durationSeconds = durationSeconds ?? (durationMinutes * 60);

  ResearchSessionRecord copyWith({SessionReflection? reflection}) =>
      ResearchSessionRecord(
        id: id,
        projectName: projectName,
        goal: goal,
        durationMinutes: durationMinutes,
        durationSeconds: durationSeconds,
        milestonesCompleted: milestonesCompleted,
        reflection: reflection ?? this.reflection,
        completedAt: completedAt,
      );

  String get formattedDuration {
    if (durationSeconds < 60) return '${durationSeconds}s';
    final mins = durationSeconds ~/ 60;
    final secs = durationSeconds % 60;
    return secs == 0 ? '${mins}m' : '${mins}m ${secs}s';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'projectName': projectName,
        'goal': goal,
        'durationMinutes': durationMinutes,
        'durationSeconds': durationSeconds,
        'milestonesCompleted': milestonesCompleted,
        'reflection': reflection?.name,
        'completedAt': completedAt.toIso8601String(),
      };

  factory ResearchSessionRecord.fromJson(Map<String, dynamic> json) {
    final mins = json['durationMinutes'] as int? ?? 0;
    final secs = json['durationSeconds'] as int? ?? (mins * 60);
    final rawRef = json['reflection'] as String?;
    return ResearchSessionRecord(
      id: json['id'] as String,
      projectName: json['projectName'] as String? ?? 'Research Project',
      goal: json['goal'] as String? ?? 'Deep Research',
      durationMinutes: mins,
      durationSeconds: secs,
      milestonesCompleted: json['milestonesCompleted'] as int? ?? 0,
      reflection: rawRef != null
          ? SessionReflection.values
              .where((r) => r.name == rawRef)
              .firstOrNull
          : null,
      completedAt: DateTime.parse(json['completedAt'] as String),
    );
  }
}

class ResearchModeState {
  final String currentProject;
  final String currentGoal;
  final int focusMinutesToday;
  final int focusMinutesThisWeek;
  final int researchStreakDays;
  final String? lastSessionTaskId;
  final String? lastSessionTaskTitle;
  final DateTime? lastSessionAt;
  final List<ResearchMilestone> milestones;
  final List<ResearchSessionRecord> history;

  const ResearchModeState({
    this.currentProject = 'Not set',
    this.currentGoal = 'Complete next research milestone',
    this.focusMinutesToday = 0,
    this.focusMinutesThisWeek = 0,
    this.researchStreakDays = 0,
    this.lastSessionTaskId,
    this.lastSessionTaskTitle,
    this.lastSessionAt,
    this.milestones = const [],
    this.history = const [],
  });

  ResearchModeState copyWith({
    String? currentProject,
    String? currentGoal,
    int? focusMinutesToday,
    int? focusMinutesThisWeek,
    int? researchStreakDays,
    String? lastSessionTaskId,
    String? lastSessionTaskTitle,
    DateTime? lastSessionAt,
    List<ResearchMilestone>? milestones,
    List<ResearchSessionRecord>? history,
  }) =>
      ResearchModeState(
        currentProject: currentProject ?? this.currentProject,
        currentGoal: currentGoal ?? this.currentGoal,
        focusMinutesToday: focusMinutesToday ?? this.focusMinutesToday,
        focusMinutesThisWeek: focusMinutesThisWeek ?? this.focusMinutesThisWeek,
        researchStreakDays: researchStreakDays ?? this.researchStreakDays,
        lastSessionTaskId: lastSessionTaskId ?? this.lastSessionTaskId,
        lastSessionTaskTitle: lastSessionTaskTitle ?? this.lastSessionTaskTitle,
        lastSessionAt: lastSessionAt ?? this.lastSessionAt,
        milestones: milestones ?? this.milestones,
        history: history ?? this.history,
      );

  Map<String, dynamic> toJson() => {
        'currentProject': currentProject,
        'currentGoal': currentGoal,
        'focusMinutesToday': focusMinutesToday,
        'focusMinutesThisWeek': focusMinutesThisWeek,
        'researchStreakDays': researchStreakDays,
        'lastSessionTaskId': lastSessionTaskId,
        'lastSessionTaskTitle': lastSessionTaskTitle,
        'lastSessionAt': lastSessionAt?.toIso8601String(),
        'milestones': milestones.map((m) => m.toJson()).toList(),
        'history': history.map((h) => h.toJson()).toList(),
      };

  factory ResearchModeState.fromJson(Map<String, dynamic> json) =>
      ResearchModeState(
        currentProject: json['currentProject'] as String? ?? 'Not set',
        currentGoal: json['currentGoal'] as String? ??
            'Complete next research milestone',
        focusMinutesToday: json['focusMinutesToday'] as int? ?? 0,
        focusMinutesThisWeek: json['focusMinutesThisWeek'] as int? ?? 0,
        researchStreakDays: json['researchStreakDays'] as int? ?? 0,
        lastSessionTaskId: json['lastSessionTaskId'] as String?,
        lastSessionTaskTitle: json['lastSessionTaskTitle'] as String?,
        lastSessionAt: json['lastSessionAt'] != null
            ? DateTime.tryParse(json['lastSessionAt'] as String)
            : null,
        milestones: (json['milestones'] as List<dynamic>? ?? const [])
            .map((e) => ResearchMilestone.fromJson(e as Map<String, dynamic>))
            .toList(),
        history: (json['history'] as List<dynamic>? ?? const [])
            .map((e) =>
                ResearchSessionRecord.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

enum DetoxBlockMode { softBlock, hardBlock }

extension DetoxBlockModeX on DetoxBlockMode {
  String get label => switch (this) {
        DetoxBlockMode.softBlock => 'Soft Block Mode',
        DetoxBlockMode.hardBlock => 'Hard Block Mode',
      };

  String get subtitle => switch (this) {
        DetoxBlockMode.softBlock =>
            '10-second mindful countdown with motivational coaching before continuing',
        DetoxBlockMode.hardBlock =>
            'Full-screen supportive lock until your Detox session finishes',
      };
}

enum DetoxStatus { inactive, active, paused }

extension DetoxStatusX on DetoxStatus {
  String get label => switch (this) {
        DetoxStatus.inactive => 'Inactive',
        DetoxStatus.active => 'Active',
        DetoxStatus.paused => 'Paused',
      };
}

class DetoxSessionRecord {
  final String id;
  final String focusGoal;
  final int durationMinutes;
  final int blockedAppsCount;
  final int blockedWebsitesCount;
  final DateTime completedAt;

  const DetoxSessionRecord({
    required this.id,
    required this.focusGoal,
    required this.durationMinutes,
    required this.blockedAppsCount,
    required this.blockedWebsitesCount,
    required this.completedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'focusGoal': focusGoal,
        'durationMinutes': durationMinutes,
        'blockedAppsCount': blockedAppsCount,
        'blockedWebsitesCount': blockedWebsitesCount,
        'completedAt': completedAt.toIso8601String(),
      };

  factory DetoxSessionRecord.fromJson(Map<String, dynamic> json) =>
      DetoxSessionRecord(
        id: json['id'] as String,
        focusGoal: json['focusGoal'] as String? ?? 'Deep Focus',
        durationMinutes: json['durationMinutes'] as int? ?? 45,
        blockedAppsCount: json['blockedAppsCount'] as int? ?? 0,
        blockedWebsitesCount: json['blockedWebsitesCount'] as int? ?? 0,
        completedAt: DateTime.parse(json['completedAt'] as String),
      );
}

class DetoxModeState {
  final DetoxStatus status;
  final DetoxBlockMode blockMode;
  final int configuredMinutes;
  final int remainingSeconds;
  final bool allowlistMode;
  final List<String> allowedApps;
  final List<String> blockedApps;
  final List<String> blockedWebsites;
  final String currentFocusGoal;
  final int totalCompletedSessions;
  final int totalDetoxMinutes;
  final int blocksTriggeredCount;
  final List<DetoxSessionRecord> history;

  // Scheduled Hard Lock Mode (days 1=Mon..7=Sun + unbreakable time window)
  final bool scheduleEnabled;
  final List<int> scheduleDays;
  final int scheduleStartHour;
  final int scheduleStartMinute;
  final int scheduleEndHour;
  final int scheduleEndMinute;

  const DetoxModeState({
    this.status = DetoxStatus.inactive,
    this.blockMode = DetoxBlockMode.hardBlock,
    this.configuredMinutes = 45,
    this.remainingSeconds = 45 * 60,
    this.allowlistMode = true,
    this.allowedApps = const ['Phone', 'Messages'],
    this.blockedApps = const [],
    this.blockedWebsites = const [],
    this.currentFocusGoal = 'Distraction-free focus',
    this.totalCompletedSessions = 0,
    this.totalDetoxMinutes = 0,
    this.blocksTriggeredCount = 0,
    this.history = const [],
    this.scheduleEnabled = false,
    this.scheduleDays = const [1, 2, 3, 4, 5],
    this.scheduleStartHour = 9,
    this.scheduleStartMinute = 0,
    this.scheduleEndHour = 17,
    this.scheduleEndMinute = 0,
  });

  /// Returns true when a Scheduled Hard Lock window is enabled and [now] falls
  /// inside the configured days & time window — strictly blocking disabling
  /// Detox Mode, cancelling the session, editing the allowlist, or modifying
  /// the schedule until the scheduled end time is reached.
  bool isHardLockActiveAt(DateTime now) {
    if (!scheduleEnabled || scheduleDays.isEmpty) return false;
    final nowMins = now.hour * 60 + now.minute;
    final startMins = scheduleStartHour * 60 + scheduleStartMinute;
    final endMins = scheduleEndHour * 60 + scheduleEndMinute;
    if (startMins == endMins) return false;
    if (startMins < endMins) {
      return scheduleDays.contains(now.weekday) &&
          nowMins >= startMins &&
          nowMins < endMins;
    }
    // Overnight window (e.g. 22:00 -> 06:00)
    final prevDay = now.weekday == 1 ? 7 : now.weekday - 1;
    if (nowMins >= startMins) return scheduleDays.contains(now.weekday);
    if (nowMins < endMins) return scheduleDays.contains(prevDay);
    return false;
  }

  Duration remainingLockDuration(DateTime now) {
    if (!isHardLockActiveAt(now)) return Duration.zero;
    var end = DateTime(
      now.year,
      now.month,
      now.day,
      scheduleEndHour,
      scheduleEndMinute,
    );
    if (!end.isAfter(now)) {
      end = end.add(const Duration(days: 1));
    }
    return end.difference(now);
  }

  String formattedLockRemaining(DateTime now) {
    final dur = remainingLockDuration(now);
    if (dur <= Duration.zero) return 'Unlocked';
    final h = dur.inHours;
    final m = dur.inMinutes % 60;
    if (h > 0) return '${h}h ${m}m remaining';
    return '${m}m ${dur.inSeconds % 60}s remaining';
  }

  String get scheduleWindowLabel {
    String fmt(int h, int m) {
      final hr = h % 12 == 0 ? 12 : h % 12;
      final ap = h >= 12 ? 'PM' : 'AM';
      return '$hr:${m.toString().padLeft(2, '0')} $ap';
    }
    return '${fmt(scheduleStartHour, scheduleStartMinute)} – ${fmt(scheduleEndHour, scheduleEndMinute)}';
  }

  String get formattedRemaining {
    final m = (remainingSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (remainingSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  DetoxModeState copyWith({
    DetoxStatus? status,
    DetoxBlockMode? blockMode,
    int? configuredMinutes,
    int? remainingSeconds,
    bool? allowlistMode,
    List<String>? allowedApps,
    List<String>? blockedApps,
    List<String>? blockedWebsites,
    String? currentFocusGoal,
    int? totalCompletedSessions,
    int? totalDetoxMinutes,
    int? blocksTriggeredCount,
    List<DetoxSessionRecord>? history,
    bool? scheduleEnabled,
    List<int>? scheduleDays,
    int? scheduleStartHour,
    int? scheduleStartMinute,
    int? scheduleEndHour,
    int? scheduleEndMinute,
  }) =>
      DetoxModeState(
        status: status ?? this.status,
        blockMode: blockMode ?? this.blockMode,
        configuredMinutes: configuredMinutes ?? this.configuredMinutes,
        remainingSeconds: remainingSeconds ?? this.remainingSeconds,
        allowlistMode: allowlistMode ?? this.allowlistMode,
        allowedApps: allowedApps ?? this.allowedApps,
        blockedApps: blockedApps ?? this.blockedApps,
        blockedWebsites: blockedWebsites ?? this.blockedWebsites,
        currentFocusGoal: currentFocusGoal ?? this.currentFocusGoal,
        totalCompletedSessions:
            totalCompletedSessions ?? this.totalCompletedSessions,
        totalDetoxMinutes: totalDetoxMinutes ?? this.totalDetoxMinutes,
        blocksTriggeredCount:
            blocksTriggeredCount ?? this.blocksTriggeredCount,
        history: history ?? this.history,
        scheduleEnabled: scheduleEnabled ?? this.scheduleEnabled,
        scheduleDays: scheduleDays ?? this.scheduleDays,
        scheduleStartHour: scheduleStartHour ?? this.scheduleStartHour,
        scheduleStartMinute: scheduleStartMinute ?? this.scheduleStartMinute,
        scheduleEndHour: scheduleEndHour ?? this.scheduleEndHour,
        scheduleEndMinute: scheduleEndMinute ?? this.scheduleEndMinute,
      );

  Map<String, dynamic> toJson() => {
        'status': status.name,
        'blockMode': blockMode.name,
        'configuredMinutes': configuredMinutes,
        'remainingSeconds': remainingSeconds,
        'allowlistMode': allowlistMode,
        'allowedApps': allowedApps,
        'blockedApps': blockedApps,
        'blockedWebsites': blockedWebsites,
        'currentFocusGoal': currentFocusGoal,
        'totalCompletedSessions': totalCompletedSessions,
        'totalDetoxMinutes': totalDetoxMinutes,
        'blocksTriggeredCount': blocksTriggeredCount,
        'history': history.map((h) => h.toJson()).toList(),
        'scheduleEnabled': scheduleEnabled,
        'scheduleDays': scheduleDays,
        'scheduleStartHour': scheduleStartHour,
        'scheduleStartMinute': scheduleStartMinute,
        'scheduleEndHour': scheduleEndHour,
        'scheduleEndMinute': scheduleEndMinute,
      };

  factory DetoxModeState.fromJson(Map<String, dynamic> json) => DetoxModeState(
        status: DetoxStatus.values.firstWhere(
          (s) => s.name == json['status'],
          orElse: () => DetoxStatus.inactive,
        ),
        blockMode: DetoxBlockMode.values.firstWhere(
          (m) => m.name == json['blockMode'],
          orElse: () => DetoxBlockMode.hardBlock,
        ),
        configuredMinutes: json['configuredMinutes'] as int? ?? 45,
        remainingSeconds: json['remainingSeconds'] as int? ??
            ((json['configuredMinutes'] as int? ?? 45) * 60),
        allowlistMode: json['allowlistMode'] as bool? ?? true,
        allowedApps: (json['allowedApps'] as List<dynamic>? ??
                const ['Phone', 'Messages'])
            .cast<String>(),
        blockedApps:
            (json['blockedApps'] as List<dynamic>? ?? const []).cast<String>(),
        blockedWebsites: (json['blockedWebsites'] as List<dynamic>? ?? const [])
            .cast<String>(),
        currentFocusGoal:
            json['currentFocusGoal'] as String? ?? 'Distraction-free focus',
        totalCompletedSessions: json['totalCompletedSessions'] as int? ?? 0,
        totalDetoxMinutes: json['totalDetoxMinutes'] as int? ?? 0,
        blocksTriggeredCount: json['blocksTriggeredCount'] as int? ?? 0,
        history: (json['history'] as List<dynamic>? ?? const [])
            .map((e) => DetoxSessionRecord.fromJson(e as Map<String, dynamic>))
            .toList(),
        scheduleEnabled: json['scheduleEnabled'] as bool? ?? false,
        scheduleDays:
            (json['scheduleDays'] as List<dynamic>? ?? const [1, 2, 3, 4, 5])
                .map((e) => (e as num).toInt())
                .toList(),
        scheduleStartHour: json['scheduleStartHour'] as int? ?? 9,
        scheduleStartMinute: json['scheduleStartMinute'] as int? ?? 0,
        scheduleEndHour: json['scheduleEndHour'] as int? ?? 17,
        scheduleEndMinute: json['scheduleEndMinute'] as int? ?? 0,
      );
}

class OnboardingProgress {
  final int currentStep; // 0..7
  final bool completed;
  final List<String> selectedServices; // google_calendar, outlook_calendar, google_tasks, ms_todo
  final bool notificationsEnabled;

  const OnboardingProgress({
    this.currentStep = 0,
    this.completed = false,
    this.selectedServices = const ['google_calendar', 'google_tasks'],
    this.notificationsEnabled = true,
  });

  OnboardingProgress copyWith({
    int? currentStep,
    bool? completed,
    List<String>? selectedServices,
    bool? notificationsEnabled,
  }) =>
      OnboardingProgress(
        currentStep: currentStep ?? this.currentStep,
        completed: completed ?? this.completed,
        selectedServices: selectedServices ?? this.selectedServices,
        notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      );

  Map<String, dynamic> toJson() => {
        'currentStep': currentStep,
        'completed': completed,
        'selectedServices': selectedServices,
        'notificationsEnabled': notificationsEnabled,
      };

  factory OnboardingProgress.fromJson(Map<String, dynamic> json) =>
      OnboardingProgress(
        currentStep: json['currentStep'] as int? ?? 0,
        completed: json['completed'] as bool? ?? false,
        selectedServices:
            (json['selectedServices'] as List<dynamic>? ?? ['google_calendar', 'google_tasks'])
                .cast<String>(),
        notificationsEnabled: json['notificationsEnabled'] as bool? ?? true,
      );
}

class CalendarColorPrefs {
  final int googleColor;
  final int outlookColor;
  final int localColor;

  const CalendarColorPrefs({
    this.googleColor = 0xFF10B981,
    this.outlookColor = 0xFF3B82F6,
    this.localColor = 0xFF9333EA,
  });

  CalendarColorPrefs copyWith({
    int? googleColor,
    int? outlookColor,
    int? localColor,
  }) =>
      CalendarColorPrefs(
        googleColor: googleColor ?? this.googleColor,
        outlookColor: outlookColor ?? this.outlookColor,
        localColor: localColor ?? this.localColor,
      );

  Map<String, dynamic> toJson() => {
        'googleColor': googleColor,
        'outlookColor': outlookColor,
        'localColor': localColor,
      };

  factory CalendarColorPrefs.fromJson(Map<String, dynamic> json) =>
      CalendarColorPrefs(
        googleColor: json['googleColor'] as int? ?? 0xFF10B981,
        outlookColor: json['outlookColor'] as int? ?? 0xFF3B82F6,
        localColor: json['localColor'] as int? ?? 0xFF9333EA,
      );
}

enum FocusModeType { pomodoro, deepWork }

extension FocusModeTypeX on FocusModeType {
  String get label => switch (this) {
        FocusModeType.pomodoro => 'Pomodoro Mode',
        FocusModeType.deepWork => 'Deep Work Block',
      };

  String get subtitle => switch (this) {
        FocusModeType.pomodoro => '25m focus sprints · 5m short & 15m long breaks',
        FocusModeType.deepWork => '50m or 90m uninterrupted blocks · 10m recovery break',
      };
}

class FocusSettings {
  final FocusModeType mode;
  final int deepWorkMinutes; // 50 or 90
  final bool suppressNotifications;
  final bool enableBreakReminders;
  final bool autoLinkDetox; // Automatically starts Hard Lock Detox for same duration

  const FocusSettings({
    this.mode = FocusModeType.pomodoro,
    this.deepWorkMinutes = 50,
    this.suppressNotifications = true,
    this.enableBreakReminders = true,
    this.autoLinkDetox = false,
  });

  int get focusMinutes =>
      mode == FocusModeType.deepWork ? deepWorkMinutes : 25;

  int get shortBreakMinutes => mode == FocusModeType.deepWork ? 10 : 5;

  int get longBreakMinutes => 15;

  FocusSettings copyWith({
    FocusModeType? mode,
    int? deepWorkMinutes,
    bool? suppressNotifications,
    bool? enableBreakReminders,
    bool? autoLinkDetox,
  }) =>
      FocusSettings(
        mode: mode ?? this.mode,
        deepWorkMinutes: deepWorkMinutes ?? this.deepWorkMinutes,
        suppressNotifications:
            suppressNotifications ?? this.suppressNotifications,
        enableBreakReminders: enableBreakReminders ?? this.enableBreakReminders,
        autoLinkDetox: autoLinkDetox ?? this.autoLinkDetox,
      );

  Map<String, dynamic> toJson() => {
        'mode': mode.name,
        'deepWorkMinutes': deepWorkMinutes,
        'suppressNotifications': suppressNotifications,
        'enableBreakReminders': enableBreakReminders,
        'autoLinkDetox': autoLinkDetox,
      };

  factory FocusSettings.fromJson(Map<String, dynamic> json) => FocusSettings(
        mode: FocusModeType.values.firstWhere(
          (m) => m.name == json['mode'],
          orElse: () => FocusModeType.pomodoro,
        ),
        deepWorkMinutes: json['deepWorkMinutes'] as int? ?? 50,
        suppressNotifications: json['suppressNotifications'] as bool? ?? true,
        enableBreakReminders: json['enableBreakReminders'] as bool? ?? true,
        autoLinkDetox: json['autoLinkDetox'] as bool? ?? false,
      );
}

class FocusSessionRecord {
  final String id;
  final FocusModeType mode;
  final int durationMinutes;
  final int durationSeconds;
  final String? taskId;
  final String? taskTitle;
  final int tasksCompletedCount;
  final SessionReflection? reflection;
  final DateTime completedAt;

  const FocusSessionRecord({
    required this.id,
    required this.mode,
    required this.durationMinutes,
    int? durationSeconds,
    this.taskId,
    this.taskTitle,
    this.tasksCompletedCount = 0,
    this.reflection,
    required this.completedAt,
  }) : durationSeconds = durationSeconds ?? (durationMinutes * 60);

  FocusSessionRecord copyWith({SessionReflection? reflection}) =>
      FocusSessionRecord(
        id: id,
        mode: mode,
        durationMinutes: durationMinutes,
        durationSeconds: durationSeconds,
        taskId: taskId,
        taskTitle: taskTitle,
        tasksCompletedCount: tasksCompletedCount,
        reflection: reflection ?? this.reflection,
        completedAt: completedAt,
      );

  String get formattedDuration {
    if (durationSeconds < 60) return '${durationSeconds}s';
    final mins = durationSeconds ~/ 60;
    final secs = durationSeconds % 60;
    return secs == 0 ? '${mins}m' : '${mins}m ${secs}s';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'mode': mode.name,
        'durationMinutes': durationMinutes,
        'durationSeconds': durationSeconds,
        'taskId': taskId,
        'taskTitle': taskTitle,
        'tasksCompletedCount': tasksCompletedCount,
        'reflection': reflection?.name,
        'completedAt': completedAt.toIso8601String(),
      };

  factory FocusSessionRecord.fromJson(Map<String, dynamic> json) {
    final mins = json['durationMinutes'] as int? ?? 0;
    final secs = json['durationSeconds'] as int? ?? (mins * 60);
    final rawRef = json['reflection'] as String?;
    return FocusSessionRecord(
      id: json['id'] as String,
      mode: FocusModeType.values.firstWhere(
        (m) => m.name == json['mode'],
        orElse: () => FocusModeType.pomodoro,
      ),
      durationMinutes: mins,
      durationSeconds: secs,
      taskId: json['taskId'] as String?,
      taskTitle: json['taskTitle'] as String?,
      tasksCompletedCount: json['tasksCompletedCount'] as int? ?? 0,
      reflection: rawRef != null
          ? SessionReflection.values
              .where((r) => r.name == rawRef)
              .firstOrNull
          : null,
      completedAt: DateTime.parse(json['completedAt'] as String),
    );
  }
}

/// Zero-login private `.ics` (iCal) calendar feed configuration for Google
/// Calendar & Outlook. Events fetched from these feeds are cached locally and
/// displayed read-only alongside editable Koshira-owned events.
class IcsFeedConfig {
  final String googleIcsUrl;
  final String outlookIcsUrl;
  final DateTime? lastFetchedAt;
  final String lastStatus;
  final int cachedEventCount;

  const IcsFeedConfig({
    this.googleIcsUrl = '',
    this.outlookIcsUrl = '',
    this.lastFetchedAt,
    this.lastStatus = 'No private .ics calendar feeds configured yet',
    this.cachedEventCount = 0,
  });

  bool get hasAnyFeed =>
      googleIcsUrl.trim().isNotEmpty || outlookIcsUrl.trim().isNotEmpty;

  IcsFeedConfig copyWith({
    String? googleIcsUrl,
    String? outlookIcsUrl,
    DateTime? lastFetchedAt,
    String? lastStatus,
    int? cachedEventCount,
  }) =>
      IcsFeedConfig(
        googleIcsUrl: googleIcsUrl ?? this.googleIcsUrl,
        outlookIcsUrl: outlookIcsUrl ?? this.outlookIcsUrl,
        lastFetchedAt: lastFetchedAt ?? this.lastFetchedAt,
        lastStatus: lastStatus ?? this.lastStatus,
        cachedEventCount: cachedEventCount ?? this.cachedEventCount,
      );

  Map<String, dynamic> toJson() => {
        'googleIcsUrl': googleIcsUrl,
        'outlookIcsUrl': outlookIcsUrl,
        'lastFetchedAt': lastFetchedAt?.toIso8601String(),
        'lastStatus': lastStatus,
        'cachedEventCount': cachedEventCount,
      };

  factory IcsFeedConfig.fromJson(Map<String, dynamic> json) => IcsFeedConfig(
        googleIcsUrl: json['googleIcsUrl'] as String? ?? '',
        outlookIcsUrl: json['outlookIcsUrl'] as String? ?? '',
        lastFetchedAt: json['lastFetchedAt'] != null
            ? DateTime.tryParse(json['lastFetchedAt'] as String)
            : null,
        lastStatus: json['lastStatus'] as String? ??
            'No private .ics calendar feeds configured yet',
        cachedEventCount: json['cachedEventCount'] as int? ?? 0,
      );
}

/// Lightweight local voice calibration / speaker enrollment profile built
/// during the 5-prompt "Hey Koshira" training wizard (3 wake phrase samples +
/// 2 command calibration prompts) so Koshira wakes reliably for the user's
/// voice and rejects background TV/noise.
class VoiceCalibrationProfile {
  final bool calibrated;
  final String wakePhrase;
  final int wakeSamplesRecorded;
  final int commandSamplesRecorded;
  final double sensitivity; // 0.0 (strict / rejects TV) .. 1.0 (high sensitivity)
  final double micGainScale;
  final double noiseFloorRms;
  final double minTriggerRms;
  final List<String> enrolledVariants;
  final DateTime? calibratedAt;

  const VoiceCalibrationProfile({
    this.calibrated = false,
    this.wakePhrase = 'Hey Koshira',
    this.wakeSamplesRecorded = 0,
    this.commandSamplesRecorded = 0,
    this.sensitivity = 0.55,
    this.micGainScale = 1.0,
    this.noiseFloorRms = 0.015,
    this.minTriggerRms = 0.035,
    this.enrolledVariants = const [],
    this.calibratedAt,
  });

  VoiceCalibrationProfile copyWith({
    bool? calibrated,
    String? wakePhrase,
    int? wakeSamplesRecorded,
    int? commandSamplesRecorded,
    double? sensitivity,
    double? micGainScale,
    double? noiseFloorRms,
    double? minTriggerRms,
    List<String>? enrolledVariants,
    DateTime? calibratedAt,
  }) =>
      VoiceCalibrationProfile(
        calibrated: calibrated ?? this.calibrated,
        wakePhrase: wakePhrase ?? this.wakePhrase,
        wakeSamplesRecorded: wakeSamplesRecorded ?? this.wakeSamplesRecorded,
        commandSamplesRecorded:
            commandSamplesRecorded ?? this.commandSamplesRecorded,
        sensitivity: sensitivity ?? this.sensitivity,
        micGainScale: micGainScale ?? this.micGainScale,
        noiseFloorRms: noiseFloorRms ?? this.noiseFloorRms,
        minTriggerRms: minTriggerRms ?? this.minTriggerRms,
        enrolledVariants: enrolledVariants ?? this.enrolledVariants,
        calibratedAt: calibratedAt ?? this.calibratedAt,
      );

  Map<String, dynamic> toJson() => {
        'calibrated': calibrated,
        'wakePhrase': wakePhrase,
        'wakeSamplesRecorded': wakeSamplesRecorded,
        'commandSamplesRecorded': commandSamplesRecorded,
        'sensitivity': sensitivity,
        'micGainScale': micGainScale,
        'noiseFloorRms': noiseFloorRms,
        'minTriggerRms': minTriggerRms,
        'enrolledVariants': enrolledVariants,
        'calibratedAt': calibratedAt?.toIso8601String(),
      };

  factory VoiceCalibrationProfile.fromJson(Map<String, dynamic> json) =>
      VoiceCalibrationProfile(
        calibrated: json['calibrated'] as bool? ?? false,
        wakePhrase: json['wakePhrase'] as String? ?? 'Hey Koshira',
        wakeSamplesRecorded: json['wakeSamplesRecorded'] as int? ?? 0,
        commandSamplesRecorded: json['commandSamplesRecorded'] as int? ?? 0,
        sensitivity: (json['sensitivity'] as num?)?.toDouble() ?? 0.55,
        micGainScale: (json['micGainScale'] as num?)?.toDouble() ?? 1.0,
        noiseFloorRms: (json['noiseFloorRms'] as num?)?.toDouble() ?? 0.015,
        minTriggerRms: (json['minTriggerRms'] as num?)?.toDouble() ?? 0.035,
        enrolledVariants:
            (json['enrolledVariants'] as List<dynamic>? ?? const [])
                .map((e) => e.toString())
                .toList(),
        calibratedAt: json['calibratedAt'] != null
            ? DateTime.tryParse(json['calibratedAt'] as String)
            : null,
      );
}

/// Represents a calendar discovered from the device's OS calendar provider
/// (Android `CalendarContract`: Google, Outlook, Exchange, local calendars).
class DeviceCalendarAccount {
  final String id;
  final String name;
  final String accountName;
  final String accountType;
  final int color;
  final bool isPrimary;

  const DeviceCalendarAccount({
    required this.id,
    required this.name,
    this.accountName = '',
    this.accountType = '',
    this.color = 0xFF7C3AED,
    this.isPrimary = false,
  });

  String get providerLabel {
    final lower = '$accountType $accountName $name'.toLowerCase();
    if (lower.contains('google') || lower.contains('gmail')) return 'Google';
    if (lower.contains('outlook') ||
        lower.contains('microsoft') ||
        lower.contains('exchange') ||
        lower.contains('office365') ||
        lower.contains('hotmail') ||
        lower.contains('live.com')) {
      return 'Outlook';
    }
    return 'Device';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'accountName': accountName,
        'accountType': accountType,
        'color': color,
        'isPrimary': isPrimary,
      };

  factory DeviceCalendarAccount.fromJson(Map<String, dynamic> json) =>
      DeviceCalendarAccount(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? 'Calendar').toString(),
        accountName: (json['accountName'] ?? '').toString(),
        accountType: (json['accountType'] ?? '').toString(),
        color: (json['color'] as num?)?.toInt() ?? 0xFF7C3AED,
        isPrimary: json['isPrimary'] == true,
      );
}

/// Zero-login native OS Device Calendar sync settings alongside `.ics` feeds.
class DeviceCalendarSyncConfig {
  final bool enabled;
  final List<String> selectedCalendarIds;
  final List<DeviceCalendarAccount> discoveredCalendars;
  final DateTime? lastSyncedAt;
  final String lastStatus;
  final int cachedEventCount;

  const DeviceCalendarSyncConfig({
    this.enabled = false,
    this.selectedCalendarIds = const [],
    this.discoveredCalendars = const [],
    this.lastSyncedAt,
    this.lastStatus = 'Grant permission once to sync phone calendars (zero login)',
    this.cachedEventCount = 0,
  });

  DeviceCalendarSyncConfig copyWith({
    bool? enabled,
    List<String>? selectedCalendarIds,
    List<DeviceCalendarAccount>? discoveredCalendars,
    DateTime? lastSyncedAt,
    String? lastStatus,
    int? cachedEventCount,
  }) =>
      DeviceCalendarSyncConfig(
        enabled: enabled ?? this.enabled,
        selectedCalendarIds: selectedCalendarIds ?? this.selectedCalendarIds,
        discoveredCalendars: discoveredCalendars ?? this.discoveredCalendars,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
        lastStatus: lastStatus ?? this.lastStatus,
        cachedEventCount: cachedEventCount ?? this.cachedEventCount,
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'selectedCalendarIds': selectedCalendarIds,
        'discoveredCalendars':
            discoveredCalendars.map((c) => c.toJson()).toList(),
        'lastSyncedAt': lastSyncedAt?.toIso8601String(),
        'lastStatus': lastStatus,
        'cachedEventCount': cachedEventCount,
      };

  factory DeviceCalendarSyncConfig.fromJson(Map<String, dynamic> json) =>
      DeviceCalendarSyncConfig(
        enabled: json['enabled'] as bool? ?? false,
        selectedCalendarIds: (json['selectedCalendarIds'] as List<dynamic>? ??
                const [])
            .map((e) => e.toString())
            .toList(),
        discoveredCalendars: (json['discoveredCalendars'] as List<dynamic>? ??
                const [])
            .whereType<Map<String, dynamic>>()
            .map(DeviceCalendarAccount.fromJson)
            .toList(),
        lastSyncedAt: json['lastSyncedAt'] != null
            ? DateTime.tryParse(json['lastSyncedAt'] as String)
            : null,
        lastStatus: json['lastStatus'] as String? ??
            'Grant permission once to sync phone calendars (zero login)',
        cachedEventCount: json['cachedEventCount'] as int? ?? 0,
      );
}

enum CalendarDisplayMode {
  gregorianOnly,
  nepaliOnly,
  dual,
}

extension CalendarDisplayModeX on CalendarDisplayMode {
  String get label => switch (this) {
        CalendarDisplayMode.gregorianOnly => 'Gregorian (AD) Only',
        CalendarDisplayMode.nepaliOnly => 'Nepali (BS) Only',
        CalendarDisplayMode.dual => 'Dual (AD + BS)',
      };

  String get shortLabel => switch (this) {
        CalendarDisplayMode.gregorianOnly => 'AD',
        CalendarDisplayMode.nepaliOnly => 'BS',
        CalendarDisplayMode.dual => 'AD + BS',
      };
}

/// User configuration for Nepali Bikram Sambat calendar display, numeral style,
/// cultural festival indicators, and opt-in per-festival reminder IDs.
class NepaliCalendarPrefs {
  final CalendarDisplayMode displayMode;
  final bool useNepaliNumerals;
  final bool showFestivals;
  final List<String> enabledFestivalReminderIds;
  final int festivalReminderDaysBefore;

  const NepaliCalendarPrefs({
    this.displayMode = CalendarDisplayMode.dual,
    this.useNepaliNumerals = false,
    this.showFestivals = true,
    this.enabledFestivalReminderIds = const [],
    this.festivalReminderDaysBefore = 1,
  });

  NepaliCalendarPrefs copyWith({
    CalendarDisplayMode? displayMode,
    bool? useNepaliNumerals,
    bool? showFestivals,
    List<String>? enabledFestivalReminderIds,
    int? festivalReminderDaysBefore,
  }) =>
      NepaliCalendarPrefs(
        displayMode: displayMode ?? this.displayMode,
        useNepaliNumerals: useNepaliNumerals ?? this.useNepaliNumerals,
        showFestivals: showFestivals ?? this.showFestivals,
        enabledFestivalReminderIds:
            enabledFestivalReminderIds ?? this.enabledFestivalReminderIds,
        festivalReminderDaysBefore:
            festivalReminderDaysBefore ?? this.festivalReminderDaysBefore,
      );

  Map<String, dynamic> toJson() => {
        'displayMode': displayMode.name,
        'useNepaliNumerals': useNepaliNumerals,
        'showFestivals': showFestivals,
        'enabledFestivalReminderIds': enabledFestivalReminderIds,
        'festivalReminderDaysBefore': festivalReminderDaysBefore,
      };

  factory NepaliCalendarPrefs.fromJson(Map<String, dynamic> json) =>
      NepaliCalendarPrefs(
        displayMode: CalendarDisplayMode.values.firstWhere(
          (m) => m.name == json['displayMode'],
          orElse: () => CalendarDisplayMode.dual,
        ),
        useNepaliNumerals: json['useNepaliNumerals'] as bool? ?? false,
        showFestivals: json['showFestivals'] as bool? ?? true,
        enabledFestivalReminderIds:
            (json['enabledFestivalReminderIds'] as List<dynamic>? ?? const [])
                .map((e) => e.toString())
                .toList(),
        festivalReminderDaysBefore:
            (json['festivalReminderDaysBefore'] as num?)?.toInt() ?? 1,
      );
}
