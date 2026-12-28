import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/app_config.dart';
import 'device_bridge.dart';
import 'platform_updater.dart';

enum UpdateCheckFrequency {
  everyLaunch,
  daily,
  weekly,
  monthly,
  manualOnly,
}

extension UpdateCheckFrequencyX on UpdateCheckFrequency {
  String get label => switch (this) {
        UpdateCheckFrequency.everyLaunch => 'Check on startup',
        UpdateCheckFrequency.daily => 'Daily',
        UpdateCheckFrequency.weekly => 'Weekly',
        UpdateCheckFrequency.monthly => 'Monthly',
        UpdateCheckFrequency.manualOnly => 'Manual only',
      };

  Duration? get interval => switch (this) {
        UpdateCheckFrequency.everyLaunch => Duration.zero,
        UpdateCheckFrequency.daily => const Duration(hours: 24),
        UpdateCheckFrequency.weekly => const Duration(days: 7),
        UpdateCheckFrequency.monthly => const Duration(days: 30),
        UpdateCheckFrequency.manualOnly => null,
      };
}

enum UpdateChannel { stable, beta }

extension UpdateChannelX on UpdateChannel {
  String get label => switch (this) {
        UpdateChannel.stable => 'Stable (GitHub Releases)',
        UpdateChannel.beta => 'Beta (Pre-releases)',
      };
}

enum UpdateSourceType {
  githubReleases,
}

extension UpdateSourceTypeX on UpdateSourceType {
  String get label => 'GitHub Releases';
}

class UpdatePreferences {
  final UpdateCheckFrequency frequency;
  final UpdateChannel channel;
  final bool autoCheckEnabled;
  final String skippedVersion;
  final DateTime? lastCheckedAt;
  final DateTime? remindAfter;
  final String lastKnownLatestVersion;
  final String lastKnownReleaseUrl;
  final String lastKnownReleaseNotes;

  const UpdatePreferences({
    this.frequency = UpdateCheckFrequency.daily,
    this.channel = UpdateChannel.stable,
    this.autoCheckEnabled = true,
    this.skippedVersion = '',
    this.lastCheckedAt,
    this.remindAfter,
    this.lastKnownLatestVersion = '',
    this.lastKnownReleaseUrl = '',
    this.lastKnownReleaseNotes = '',
  });

  UpdatePreferences copyWith({
    UpdateCheckFrequency? frequency,
    UpdateChannel? channel,
    bool? autoCheckEnabled,
    String? skippedVersion,
    DateTime? lastCheckedAt,
    DateTime? remindAfter,
    bool clearRemindAfter = false,
    String? lastKnownLatestVersion,
    String? lastKnownReleaseUrl,
    String? lastKnownReleaseNotes,
  }) =>
      UpdatePreferences(
        frequency: frequency ?? this.frequency,
        channel: channel ?? this.channel,
        autoCheckEnabled: autoCheckEnabled ?? this.autoCheckEnabled,
        skippedVersion: skippedVersion ?? this.skippedVersion,
        lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
        remindAfter:
            clearRemindAfter ? null : (remindAfter ?? this.remindAfter),
        lastKnownLatestVersion:
            lastKnownLatestVersion ?? this.lastKnownLatestVersion,
        lastKnownReleaseUrl: lastKnownReleaseUrl ?? this.lastKnownReleaseUrl,
        lastKnownReleaseNotes:
            lastKnownReleaseNotes ?? this.lastKnownReleaseNotes,
      );

  Map<String, dynamic> toJson() => {
        'frequency': frequency.name,
        'channel': channel.name,
        'autoCheckEnabled': autoCheckEnabled,
        'skippedVersion': skippedVersion,
        'lastCheckedAt': lastCheckedAt?.toIso8601String(),
        'remindAfter': remindAfter?.toIso8601String(),
        'lastKnownLatestVersion': lastKnownLatestVersion,
        'lastKnownReleaseUrl': lastKnownReleaseUrl,
        'lastKnownReleaseNotes': lastKnownReleaseNotes,
      };

  factory UpdatePreferences.fromJson(Map<String, dynamic> json) =>
      UpdatePreferences(
        frequency: UpdateCheckFrequency.values.firstWhere(
          (f) => f.name == json['frequency'],
          orElse: () => UpdateCheckFrequency.daily,
        ),
        channel: UpdateChannel.values.firstWhere(
          (c) => c.name == json['channel'],
          orElse: () => UpdateChannel.stable,
        ),
        autoCheckEnabled: json['autoCheckEnabled'] as bool? ?? true,
        skippedVersion: json['skippedVersion'] as String? ?? '',
        lastCheckedAt: json['lastCheckedAt'] != null
            ? DateTime.tryParse(json['lastCheckedAt'] as String)
            : null,
        remindAfter: json['remindAfter'] != null
            ? DateTime.tryParse(json['remindAfter'] as String)
            : null,
        lastKnownLatestVersion:
            json['lastKnownLatestVersion'] as String? ?? '',
        lastKnownReleaseUrl: json['lastKnownReleaseUrl'] as String? ?? '',
        lastKnownReleaseNotes: json['lastKnownReleaseNotes'] as String? ?? '',
      );
}

class AppUpdateInfo {
  final String latestVersion;
  final String releaseUrl;
  final String releaseNotes;
  final bool hasUpdate;
  final String assetDownloadUrl;
  final String assetFileName;
  final int assetSizeBytes;
  final DateTime? publishedAt;
  final UpdateChannel channel;
  final UpdateSourceType source;

  const AppUpdateInfo({
    required this.latestVersion,
    required this.releaseUrl,
    this.releaseNotes = '',
    required this.hasUpdate,
    this.assetDownloadUrl = '',
    this.assetFileName = '',
    this.assetSizeBytes = 0,
    this.publishedAt,
    this.channel = UpdateChannel.stable,
    this.source = UpdateSourceType.githubReleases,
  });
}

class ChangelogEntry {
  final String version;
  final String date;
  final List<String> highlights;

  const ChangelogEntry({
    required this.version,
    required this.date,
    required this.highlights,
  });
}

/// Privacy-first Application Update Manager using GitHub Releases only.
/// Checks strictly for public version metadata and release assets—no telemetry,
/// no user account required, and no central application server.
class UpdateService {
  static const List<ChangelogEntry> builtInChangelog = [
    ChangelogEntry(
      version: '5.4.0',
      date: '2026-12-28',
      highlights: [
        'Color & Appearance Overhaul inspired by siwakotiutsav.com.np: Classic (Light), Dark, and Follow System theme modes plus 10 curated palettes (Classic, Imperial, Prism, Nebula, Forest, Ember, Arctic, Amber, Aurora, Sakura) with live swatch preview cards showing primary, accent, background, and text contrast before applying.',
        'Renamed Focus Mode → Research Mode everywhere and upgraded fullscreen Research Mode with a True AMOLED Battery-Saver: pure #000000 canvas, dim low-opacity typography, 5-second control auto-fade (tap anywhere to reveal), and periodic pixel-shifting to prevent OLED burn-in.',
        'Removed Google Sign-In buttons and OAuth login flows from Welcome, Profile, Calendar Wizard, and Settings → Sync, replacing them with privacy-first Same-Wi-Fi Auto-Sync (mDNS discovery, one-time QR/6-digit PIN pairing, OS secure key storage, authenticated-encrypted payloads, automatic rejection of unpaired devices, UUID/timestamp merging) and OneDrive / Shared Folder Sync File (koshira-sync.json with continuous watching, atomic temp+rename writes, last-synced status & manual Sync Now).',
        'Added clean, dismissible Sync Onboarding Banners on Home and Settings → Sync explaining Wi-Fi pairing and OneDrive file sync with a persisted "Got it / Don\'t show again" option.',
        'Redesigned the Nepali Calendar (Patro) grid for readability and authenticity: crisp cell borders, prominent BS month/year header alongside AD, bold centered high-contrast primary dates with smaller corner secondary dates, and traditional muted-red accents for Saturdays (शनिवार) and Nepal Rajpatra public holidays/festivals.',
      ],
    ),
    ChangelogEntry(
      version: '5.3.0',
      date: '2026-12-25',
      highlights: [
        'Added Unified Calendar-to-Task Integration: Google Calendar, Microsoft Outlook, Android Phone Calendar, and .ics events now automatically appear in Koshira\'s existing Task List as linked native task cards with subtle source badges, start–end times, locations, deduplication across phone & cloud mirrors, local completion preservation without altering external events, extended source filters, and a "Show calendar events in task list" setting.',
        'Added Complete Nepali Bikram Sambat (BS) Calendar Support powered by nepali_utils (MIT, BS 1969–2250 verified Nepal Panchanga month lengths): Dual (AD primary + BS secondary), Gregorian-only, and Nepali-only display modes across Month/Week/Day views, English or Nepali Devanagari numerals (०–९), exact Nepali months (बैशाख–चैत) & weekdays.',
        'Added 25 source-verified 2083 BS Nepali festivals & public holidays (Nepal Rajpatra Vol. 75, No. 67) with holiday classifications, concise cultural info cards, optional opt-in per-festival reminders, and Dual AD/BS date pickers for creating tasks in Bikram Sambat dates.',
      ],
    ),
    ChangelogEntry(
      version: '5.2.0',
      date: '2026-12-25',
      highlights: [
        'Added Android 13/14/15+ "Restricted Settings" Guided Helper for Overlay (Display over other apps), Accessibility (Hard Lock Detox), and Device Admin (anti-uninstall): detects denied/restricted permissions automatically on resume, explains App Info → (⋮) → Allow restricted settings, offers one-tap "Open App Info", and updates status live without restarting the app.',
        'Added Zero-Login Native Device Calendar Sync on Android (CalendarContract): grant calendar permission once in Settings → Calendar Sync to automatically list and toggle Google, Outlook, Exchange, and local phone calendars right alongside Private .ics URLs and Koshira-owned events.',
        'Upgraded "Hey Koshira" voice capture with the SpanishLingo offline audio pipeline: adaptive Voice Activity Detection (VAD) + 1.2s silence auto-stop feeding trimmed 16 kHz audio directly into local Whisper (tiny.en int8) on a background isolate, paired with 5-prompt voice calibration and a Mic & Wake Sensitivity slider.',
        'Aligned all Morning Briefing docs and notification fallback text strictly to Weather + Tasks only, and added a live "Synced h:mm a" freshness timestamp on the Today\'s Agenda Android home-screen widget.',
      ],
    ),
    ChangelogEntry(
      version: '5.1.0',
      date: '2026-12-24',
      highlights: [
        'Restored the Calendar tab in a clean, focused 5-tab shell: Home, Tasks, Calendar, Focus, and Settings.',
        'Added Zero-Login Private .ics Calendar Sync in Settings → Calendar Sync: paste private Google Calendar or Outlook .ics URLs to fetch and cache read-only events locally with periodic refresh, while Koshira-created tasks and events remain 100% Koshira-owned and clearly visually tagged.',
        'Removed all preloaded/prefilled wizard tasks and subtasks so new users start with a 100% clean workspace.',
        'Trimmed Morning Briefing (both Home card and spoken readout) to Weather + Tasks only — zero Focus session suggestions — with Quiet-Hour/Silent-DND awareness and a single synchronized Speak ↔ Stop toggle.',
        'Fixed the unstoppable "Speak" TTS bug using a monotonic speechEpoch cancellation token across SpeechManager and KokoroTtsService that clears queued sentences, halts audio immediately, and discards stale in-flight isolate synthesis results.',
        'Added On-Device Offline Whisper (tiny.en int8) speech recognition and a 5-prompt personalized "Hey Koshira" voice calibration flow (3× wake phrase + 2× sample commands) with local offline intents (add/complete task, start/stop focus, enable Hard Lock detox, today\'s tasks, morning briefing).',
        'Upgraded Kokoro Studio Voice (strict 2 voices: af_heart & am_michael, zero fallback) with NPU-first hardware execution providers (Pixel Tensor NNAPI, Snapdragon QNN/NNAPI, Snapdragon X Elite QNN/DirectML, Apple CoreML, CPU last resort), live Backend diagnostics, "hi" warmup, and parallel sentence streaming.',
        'Added 4 interactive native Android Home-Screen Widgets (Tasks, Calendar, Focus, Hard Lock Detox), Windows Ctrl+Shift+K floating Quick-Add popup, Smarter Focus Auto-Link + 5m/15m breaks + 1-tap reflections, fixed Android FileProvider APK installer, OEM Battery-Kill Guard, and expanded One-Tap Local Snapshot.',
      ],
    ),
    ChangelogEntry(
      version: '5.0.0',
      date: '2026-12-24',
      highlights: [
        'Completely removed Gemini Multimodal Live WebSocket voice code and replaced it with On-Demand Studio Voice (Kokoro) alongside lightweight OS/NPU Device Voice (default). Downloads only 2 voices (af_heart Female & am_michael Male) on demand with live progress & SHA-256 verification, preloads in a persistent isolate on startup for instant playback, and enforces ZERO silent fallback to Device Voice when Kokoro is selected.',
        'Radically decluttered the app shell to strictly 4 top-level tabs: Home (Live Weather, Morning Briefing card with instant Play button, tasks/meetings/habits), Tasks, Focus (unified Research Mode & Detox Hard Lock Mode side by side), and Settings.',
        'Fixed Focus / Research Mode actual elapsed-time bug: ending a session early (e.g., after 10 seconds) now saves ONLY the real active elapsed seconds/minutes across pause/resume and backgrounding — never the full planned duration.',
        'Fixed Android floating mini-window overlay permission flow: strictly gates foreground overlay service startup behind Settings.canDrawOverlays(context), launches ACTION_MANAGE_OVERLAY_PERMISSION with package URI, re-checks permissions automatically in MainActivity.onResume(), and guides Android 13+/14+ sideloaded Restricted Settings setup.',
        'Overhauled Detox Mode into Hard Lock Mode: allowlist-based locking (pick allowed apps, lock every other app on the device), unbreakable scheduled lock windows, and opt-in Android Device Administrator (BIND_DEVICE_ADMIN) + Accessibility anti-uninstall protection while Hard Lock is active.',
      ],
    ),
    ChangelogEntry(
      version: '4.6.2',
      date: '2026-12-22',
      highlights: [
        'Converted GeminiLiveService into a managed singleton session that silently pre-warms the wss:// setup/setupComplete handshake once in the foreground (only when a valid API key is saved and at least one speech toggle is enabled) and reuses the open socket across utterances for near-instant voice playback.',
        'Added automatic disconnected-state recovery on socket close/error, transparent reconnection on next foreground resume or speech trigger, and a fast 2-second first-audio timeout that falls back gracefully to Device Voice without hanging.',
        'Strictly enforced WidgetsBindingObserver lifecycle cleanup: paused/inactive/hidden/detached immediately stop FlutterTts + audio playback and close the Gemini Live WebSocket; resumed silently pre-warms again if eligible while keeping all granular Voice & Speech toggles respected.',
      ],
    ),
    ChangelogEntry(
      version: '4.6.0',
      date: '2026-12-22',
      highlights: [
        'Updated Gemini Live WebSocket setup to use models/gemini-live-1 with generationConfig.responseModalities: ["AUDIO"].',
        'Logged and surfaced exact WebSocket closeCode, closeReason, and any raw JSON error frames returned by BidiGenerateContent whenever no audio is received (selectable in Voice & Speech Settings).',
        'Enforced strict setupComplete gating before sending clientContent prompts so Device Voice fallback occurs only after turnComplete or an actual server error/close frame.',
      ],
    ),
    ChangelogEntry(
      version: '4.5.1',
      date: '2026-12-22',
      highlights: [
        'Fixed Gemini Live WebSocket URI to use wss:// (default port 443, no :0) with the exact official GenerativeService.BidiGenerateContent endpoint, sanitized saved/connected API keys (trimming whitespace & stripping trailing # fragments), and masked API keys (...XXXX) out of all user-facing error banners.',
        'Removed the AI tab from the bottom navigation bar and navigation rail, re-indexing Focus & Settings cleanly with clamped route guards and zero dead bottom-nav boilerplate.',
        'Added graceful Android 13+ / Google Play Protect Restricted Setting fallback for the optional floating Research timer (one-tap Open App Info instructions + "Continue without floating timer" option backed by standard notification & in-app timer).',
        'Improved UI responsiveness across phone, tablet, and desktop breakpoints by memoizing ThemeData, replacing broad Consumers with narrow Selectors in MaterialApp & HomeShell, caching tab screens, and adapting metric grids with LayoutBuilder.',
        'Stopped unsolicited auto-speaking by default (migrating legacy prefs to all toggles off), added granular Voice & Speech Settings toggles, added one-shot session announcement guards, and immediately stopped FlutterTts + Gemini Live playback on AppLifecycleState paused/inactive/hidden/detached and Windows minimize.',
      ],
    ),
    ChangelogEntry(
      version: '4.5.0',
      date: '2026-12-22',
      highlights: [
        'Dramatically reduced app size & eliminated startup lag by removing bundled Kokoro ONNX TTS, Sherpa-ONNX Streaming ASR, Sherpa-ONNX Keyword Spotter, and always-on wake-word mic listening.',
        'Added Gemini Multimodal Live API over WebSockets (push-to-talk / active session only, strictly BYOK stored in flutter_secure_storage) with an in-app Google AI Studio setup card and graceful HTTP 429 / connection fallback to Device Voice (flutter_tts + OS push-to-talk).',
        'Scoped the AI Assistant strictly to Koshira productivity actions (Tasks, Calendar, Reminders, Research Mode, and Detox Mode), removing general-purpose chat & extra provider clutter while keeping Gemini primary.',
        'Fixed the startup auto-speaking bug (e.g., speaking "Focus session started" on launch or reload) so TTS is strictly event-driven from fresh user actions only.',
        'Merged Focus Sessions & Research Mode into one unified Research Mode and built true OS-level always-on-top floating timer overlays (Android Foreground Service + SYSTEM_ALERT_WINDOW bubble; Windows frameless WS_EX_TOPMOST draggable corner timer).',
        'Hardened Detox Mode for background enforcement with 5-second auto-close (Android AccessibilityService/UsageStatsManager -> GLOBAL_ACTION_HOME; Windows foreground polling -> TerminateProcess) plus Scheduled Hard Lock that disables unlock/cancel/blocklist edits until the scheduled timeframe ends.',
      ],
    ),
    ChangelogEntry(
      version: '4.1.6',
      date: '2026-12-18',
      highlights: [
        'Fixed unexpected Device Voice fallback and duplicate overlapping speech with a centralized single-speaker SpeechManager (Play, Pause, Stop, Cancel, Queue, Interrupt) — when Kokoro is selected, ONLY Kokoro speaks, surfacing Retry / Switch to Device Voice on error.',
        'Eliminated Kokoro cold-start lag (~3.5s saved per reply) via asynchronous startup preloading in a persistent background isolate, warm-up inference, LRU WAV caching (<10ms cache hits), sentence pipelining, and OS lifecycle memory management.',
        'Replaced Google-dependent speech recognition with offline Sherpa-ONNX Streaming English ASR (live partial transcription + editable command confirmation) and a dedicated 5.2 MB offline Sherpa-ONNX Keyword Spotter ("Hey Koshira" + custom phrases) with playback echo suppression.',
        'Removed productivity-only AI restrictions: Koshira now supports full general-purpose Gemini conversations (gemini-2.5-flash with SSE streaming, multi-turn history, 429 flash-lite fallback & model availability checks) alongside 25 validated structured function calls and explicit destructive-action confirmations.',
        'Added a permanent First-Run Voice Selection step to the Welcome Setup Wizard explaining local offline AI voices and battery/memory trade-offs.',
      ],
    ),
    ChangelogEntry(
      version: '4.1.5',
      date: '2026-12-16',
      highlights: [
        'Fixed built-in Kokoro Offline AI Voices (af_heart & am_michael) falling back to Device/System voice on Android (Pixel 10 Pro / ARM64), Windows ARM64 (Snapdragon X Elite), Windows x64, macOS, iOS, and Linux.',
        'Replaced the external CLI stub with a real in-process sherpa-onnx neural TTS engine (kokoro-int8-multi-lang-v1_0, 24 kHz) bundled with native FFI libraries, custom "Koshira" pronunciation lexicon, and native OS WAV playback.',
        'Fixed Windows 11 System32 onnxruntime.dll (v1.17.1) shadowing by explicitly preloading the bundled onnxruntime.dll before initializing Kokoro inference in a background isolate.',
        'Added live Engine Status diagnostics in Voice Settings showing the exact active neural engine & latency (or exact fallback reason) while keeping lazy loading and immediate idle resource release.',
      ],
    ),
    ChangelogEntry(
      version: '4.1.4',
      date: '2026-12-15',
      highlights: [
        'Bundled built-in Kokoro Offline TTS (af_heart Female & am_michael Male) directly with Koshira alongside Device/System Voice (Default) — zero additional download required.',
        'Simplified Voice Settings to 3 instant radio options (Device/System Voice, Koshira Female Voice af_heart, Koshira Male Voice am_michael) with lazy loading on speech and automatic resource release when idle.',
        'Restructured the Focus tab into a single clean scrolling productivity dashboard (Focus Sessions → Research Mode → Detox Mode → Statistics → History) with zero sub-tabs or segmented selectors.',
        'Connected unified voice readouts across AI Responses, Morning Briefings, Task Reminders, Meeting Reminders, Focus Notifications, Research Mode Updates, and Detox Mode Messages.',
      ],
    ),
    ChangelogEntry(
      version: '4.1.3',
      date: '2026-12-15',
      highlights: [
        'Added optional Offline Natural AI Voice Packs powered by Kokoro TTS (Female: af_heart, Male: am_michael) while keeping all existing Online/System voices intact.',
        'Enforced on-demand single-voice installation: Kokoro engine and ONLY ONE selected voice pack download when you opt into Offline Natural Voice, keeping base app size small.',
        'Added Voice Mode selector (Online Voice default vs Offline Natural Voice) with install prompt, single-voice switching, and uninstall option in Voice Settings.',
        'Unified the selected voice across Morning Briefings, Reminders, AI Assistant Responses, Research Mode Announcements, Detox Mode Messages, and Focus Session Notifications — with automatic system-voice fallback if offline speech ever fails.',
      ],
    ),
    ChangelogEntry(
      version: '4.1.2',
      date: '2026-12-15',
      highlights: [
        'Fixed crowded Todo and Calendar headers by moving action buttons onto dedicated rows underneath each page title.',
        'Streamlined the AI tab to open cleanly with "Ask Koshira..." input, Push-to-Talk, and 5 suggested actions — revealing Executive Actions after interaction.',
        'Upgraded Voice Mode with native Android & Windows speech recognition, on-demand Microphone & Speech Recognition permissions, Push-to-Talk, and wake-phrase command execution.',
        'Moved Research Mode and Detox Mode into the unified Focus productivity center (Focus Sessions · Research Mode · Detox Mode · Statistics & History).',
        'Added dedicated Fullscreen Focus & Research session experiences with an always-visible minimized floating timer bubble, plus redesigned Detox Mode with a real Device App Picker and Soft Block (10s countdown) / Hard Block fullscreen enforcement.',
      ],
    ),
    ChangelogEntry(
      version: '4.1.0',
      date: '2026-12-15',
      highlights: [
        'Redesigned My Day and Calendar tabs with unified Material 3 spacing, crisp typography hierarchy, timeline event cards with source-color accents, and a Month / Week view switcher.',
        'Refined first-run notification permissions to request only Notifications, Reminder scheduling, and Alarm scheduling with clear explanations (task reminders, focus reminders, morning briefings, meeting alerts).',
        'Enforced strictly on-demand Microphone permission — never requested automatically; only prompted with a clear explanation when you opt into Voice Activation / Wake Phrases.',
        'Expanded Koshira Productivity Assistant into a full Personal Executive Assistant with direct Research actions (create research tasks, plan milestones, track progress), calendar scheduling suggestions, and live workspace context.',
      ],
    ),
    ChangelogEntry(
      version: '4.0.1',
      date: '2026-12-15',
      highlights: [
        'Restored the familiar v3.0 Home-first layout and navigation (My Day, To-Do, Calendar, AI, Focus, Settings) and removed the floating AI button so AI lives cleanly in its dedicated tab.',
        'Expanded the Home page into a scrollable central dashboard: Today\'s Overview → Upcoming Tasks → Calendar Overview → Research Mode Summary → Detox Mode Summary → Habits → Quick Actions → Morning Briefing Summary.',
        'Added Research Mode (current project, focus today/week, remaining research tasks, active session, streak, and Research Dashboard) and Detox Mode (status, live countdown, blocked apps/websites, focus goal, block list config & Detox Statistics) launched cleanly from Home without extra bottom tabs.',
        'Kept Morning Briefing, Alarms, AI, Voice/Assistant, and Notification settings neatly organized under Settings.',
      ],
    ),
    ChangelogEntry(
      version: '4.0.0',
      date: '2026-12-15',
      highlights: [
        'Simplified 5-tab interface (Calendar, Tasks, Habits, Focus, Settings) with a draggable floating purple AI button that remembers its position across launches.',
        'Moved Morning Briefing Settings, Alarm Settings, AI Preferences, Voice & Wake Word Settings, and Notification Preferences cleanly into Settings.',
        'Expanded AI Provider abstraction with Google Gemini (best free tier), OpenRouter, OpenAI, Ollama, and Local NPU / Foundry Local (Snapdragon X Elite / on-device).',
        'Reintroduced a simplified 2-voice system (Best Female Voice & Best Male Voice) with optional wake word activation ("Hey Koshira" / custom Assistant Name) and optional spoken Morning Briefings.',
        'Hardened Google OAuth with empty dart-define guards, standard prompt=consent, and granular/core scope support while keeping all user data strictly in user-owned Google accounts.',
      ],
    ),
    ChangelogEntry(
      version: '3.0.0',
      date: '2026-12-15',
      highlights: [
        'Completed full Koshira rebrand across executables (koshira.exe, ./koshira, Koshira.app), installers, MSIX manifests, metadata, and release packages.',
        'Fixed Google Sign-In across Desktop, Android, and iOS with RFC 8252 loopback OAuth, state verification, accurate error reporting, and unified zero-config sign-in.',
        'Removed the voice/TTS assistant and replaced it with Koshira Productivity Assistant — an action-first personal planner across Tasks, Calendar, Habits, Reminders & Focus.',
        'Upgraded Morning Briefing notifications (wake-up time, briefing time, days of operation, weather, meetings, tasks, habits, focus suggestions & overdue count), all 6 notification types, and a Minimal Permissions philosophy.',
      ],
    ),
    ChangelogEntry(
      version: '2.8.0',
      date: '2026-12-15',
      highlights: [
        'Completed full rebrand to Koshira (repository renamed to siwakotiutsav/koshira and all release packages named Koshira-*).',
        'Removed manual Google OAuth Client ID entry from the user interface — one-click Sign In with Google works immediately with embedded production credentials.',
        'Reinforced privacy-first client-only Google integration: Google Calendar, Google Tasks, and Drive backups stay strictly inside your own Google account.',
      ],
    ),
    ChangelogEntry(
      version: '2.7.0',
      date: '2026-12-15',
      highlights: [
        'Disabled public web hosting & GitHub Pages deployment to focus strictly on native Windows, Android, iOS, Linux, and macOS apps.',
        'Reinforced Privacy-First Local-First architecture with zero developer servers, zero telemetry, and local JSON backup export/import for any user-chosen storage provider.',
        'Refined Application Updates to query GitHub Releases only (Check on startup / Daily / Weekly / Monthly / Manual only).',
      ],
    ),
    ChangelogEntry(
      version: '2.6.0',
      date: '2026-12-15',
      highlights: [
        'Launched Koshira — Daily Todo & AI Companion (Plan. Focus. Achieve.) across all platforms, onboarding, About page, and native launchers.',
        'New Koshira app icon featuring a modern purple-gradient stylized "K" with integrated checkmark (Light & Dark variants + App Store assets).',
        'Preserved all existing Google OAuth credentials, Android package ID, iOS Bundle ID, and user data seamlessly.',
      ],
    ),
    ChangelogEntry(
      version: '2.5.0',
      date: '2026-12-15',
      highlights: [
        'Flutter Web + Progressive Web App (PWA) with automatic GitHub Pages deployment.',
        'Responsive desktop, tablet, and mobile browser layouts with offline UI caching.',
        'Full Application Update Manager in Settings → Updates (frequency, release notes, changelog, Skip Version, Remind Later, Windows/Linux downloads & Web refresh prompt).',
      ],
    ),
    ChangelogEntry(
      version: '2.4.0',
      date: '2026-12-14',
      highlights: [
        'AI Productivity Orchestrator focused on executable actions (time blocks, task triage, deadline prep, weekly planning).',
        'AI-Assisted Focus Mode with Pomodoro & Deep Work blocks, Notification Suppression, Break Reminders & task tracking.',
        'Wake Word Support ("Hey Aura", "Aura", custom phrases) with Wake Word → Listen → Execute → Confirm pipeline.',
      ],
    ),
    ChangelogEntry(
      version: '2.3.0',
      date: '2026-12-14',
      highlights: [
        'Removed automatic sample data so new users begin with a 100% clean workspace.',
        'Added swipeable 7-slide Interactive Product Tour with restart anytime from Settings.',
      ],
    ),
    ChangelogEntry(
      version: '2.2.0',
      date: '2026-12-14',
      highlights: [
        'Native-first OS voice redesign (Google/Gemini, Apple Siri, Windows Neural, Linux System TTS) with optional Kokoro/Piper fallback.',
      ],
    ),
    ChangelogEntry(
      version: '2.1.1',
      date: '2026-12-14',
      highlights: [
        'Zero-config one-click Google Sign-In across Windows, macOS, Linux, Android & iOS.',
      ],
    ),
  ];

  /// Compares two semantic versions (e.g. "2.5.0", "v2.5.1-beta.1").
  /// Returns > 0 if [a] is newer than [b], 0 if equal, < 0 if older.
  static int compareSemVer(String a, String b) {
    final cleanA = a.trim().replaceFirst(RegExp(r'^[vV]'), '');
    final cleanB = b.trim().replaceFirst(RegExp(r'^[vV]'), '');
    final partsA = cleanA.split('-');
    final partsB = cleanB.split('-');

    final numsA =
        partsA.first.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final numsB =
        partsB.first.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final len = numsA.length > numsB.length ? numsA.length : numsB.length;
    for (int i = 0; i < len; i++) {
      final va = i < numsA.length ? numsA[i] : 0;
      final vb = i < numsB.length ? numsB[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }

    // Stable (no prerelease suffix) > prerelease (e.g. 2.5.0 > 2.5.0-beta.1)
    final preA = partsA.length > 1 ? partsA.sublist(1).join('-') : '';
    final preB = partsB.length > 1 ? partsB.sublist(1).join('-') : '';
    if (preA.isEmpty && preB.isNotEmpty) return 1;
    if (preA.isNotEmpty && preB.isEmpty) return -1;
    return preA.compareTo(preB);
  }

  static bool isNewerVersion(String latest, String current) =>
      compareSemVer(latest, current) > 0;

  /// Determines whether an automatic update check should run now given the
  /// user's configured frequency and last check timestamp.
  static bool shouldAutoCheck(UpdatePreferences prefs, {DateTime? now}) {
    if (!prefs.autoCheckEnabled ||
        prefs.frequency == UpdateCheckFrequency.manualOnly) {
      return false;
    }
    if (prefs.frequency == UpdateCheckFrequency.everyLaunch) {
      return true;
    }
    if (prefs.lastCheckedAt == null) return true;
    final interval = prefs.frequency.interval;
    if (interval == null) return false;
    final current = now ?? DateTime.now();
    return current.difference(prefs.lastCheckedAt!) >= interval;
  }

  /// Determines whether the UI should surface an update prompt banner (respecting
  /// Skip Version and Remind Me Later snooze).
  static bool shouldPromptUser({
    required AppUpdateInfo? info,
    required UpdatePreferences prefs,
    DateTime? now,
  }) {
    if (info == null || !info.hasUpdate) return false;
    if (prefs.skippedVersion.isNotEmpty &&
        compareSemVer(info.latestVersion, prefs.skippedVersion) <= 0) {
      return false;
    }
    final current = now ?? DateTime.now();
    if (prefs.remindAfter != null && current.isBefore(prefs.remindAfter!)) {
      return false;
    }
    return true;
  }

  /// Selects the best GitHub Release asset matching the current OS & CPU arch.
  /// On Android, prefers an APK matching the device's primary ABI (e.g.
  /// `arm64-v8a` or `armeabi-v7a`) and falls back to the universal `.apk`.
  static ({String url, String name, int sizeBytes}) pickPlatformAsset(
    List<dynamic> rawAssets, {
    String? platformHint,
    List<String> androidAbis = const [],
  }) {
    final hint = (platformHint ?? detectPlatformAssetHint()).toLowerCase();
    final assets = rawAssets
        .whereType<Map<String, dynamic>>()
        .map(
          (a) => (
            name: a['name'] as String? ?? '',
            url: a['browser_download_url'] as String? ?? '',
            sizeBytes: (a['size'] as num?)?.toInt() ?? 0,
          ),
        )
        .where((a) => a.name.isNotEmpty && a.url.isNotEmpty)
        .toList();

    if (hint == 'android') {
      final apks =
          assets.where((a) => a.name.toLowerCase().endsWith('.apk')).toList();
      if (apks.isEmpty) return (url: '', name: '', sizeBytes: 0);

      // 1. Exact ABI match in priority order (e.g. arm64-v8a)
      for (final abi in androidAbis) {
        final abiLower = abi.toLowerCase();
        for (final apk in apks) {
          if (apk.name.toLowerCase().contains(abiLower)) {
            return apk;
          }
        }
      }
      // 2. Universal APK (no arch suffix or explicitly labeled universal)
      for (final apk in apks) {
        final l = apk.name.toLowerCase();
        if (l.contains('universal') ||
            (!l.contains('armeabi') &&
                !l.contains('x86') &&
                !l.contains('arm64-v8a'))) {
          return apk;
        }
      }
      return apks.first;
    }

    bool Function(String lower) matcher = switch (hint) {
      'windows-arm64' => (l) => l.contains('windows-arm64') && l.endsWith('.exe'),
      'windows-x64' => (l) => l.contains('windows-x64') && l.endsWith('.exe'),
      'linux-x64' => (l) => l.contains('ubuntu') && l.endsWith('.tar.gz'),
      'macos' => (l) => l.contains('macos') && l.endsWith('.zip'),
      'ios' => (l) => l.endsWith('.ipa'),
      _ => (_) => false,
    };

    for (final a in assets) {
      if (matcher(a.name.toLowerCase())) return a;
    }
    return (url: '', name: '', sizeBytes: 0);
  }

  /// Queries public GitHub Releases metadata only (version info & release assets).
  /// Sends no telemetry, requires no user account, and uses no central server.
  static Future<AppUpdateInfo?> checkForUpdate({
    String currentVersion = AppConfig.appVersion,
    UpdateChannel channel = UpdateChannel.stable,
  }) async {
    try {
      final path = channel == UpdateChannel.beta
          ? '/repos/${AppConfig.githubRepo}/releases'
          : '/repos/${AppConfig.githubRepo}/releases/latest';
      final uri = Uri.https('api.github.com', path);
      final resp = await http.get(
        uri,
        headers: {'Accept': 'application/vnd.github+json'},
      ).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200) return null;

      final decoded = jsonDecode(resp.body);
      Map<String, dynamic>? release;
      if (decoded is Map<String, dynamic>) {
        release = decoded;
      } else if (decoded is List<dynamic> && decoded.isNotEmpty) {
        release = decoded.first as Map<String, dynamic>;
      }
      if (release == null) return null;

      final tag = (release['tag_name'] as String? ?? '')
          .replaceFirst(RegExp(r'^[vV]'), '');
      if (tag.isEmpty) return null;

      final htmlUrl = release['html_url'] as String? ??
          'https://github.com/${AppConfig.githubRepo}/releases/latest';
      final body = release['body'] as String? ?? '';
      final publishedAt = release['published_at'] != null
          ? DateTime.tryParse(release['published_at'] as String)
          : null;
      final assets = release['assets'] as List<dynamic>? ?? const [];
      final abis = await DeviceBridge.getDeviceAbis();
      final picked = pickPlatformAsset(assets, androidAbis: abis);

      return AppUpdateInfo(
        latestVersion: tag,
        releaseUrl: htmlUrl,
        releaseNotes: body,
        hasUpdate: isNewerVersion(tag, currentVersion),
        assetDownloadUrl: picked.url,
        assetFileName: picked.name,
        assetSizeBytes: picked.sizeBytes,
        publishedAt: publishedAt,
        channel: channel,
        source: UpdateSourceType.githubReleases,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<DownloadVerifyResult> verifyApkFile(
    String filePath, {
    int expectedBytes = 0,
  }) =>
      verifyDownloadedApk(filePath, expectedBytes: expectedBytes);

  static Future<String?> downloadPlatformPackage({
    required AppUpdateInfo info,
    void Function(double progress)? onProgress,
  }) {
    if (info.assetDownloadUrl.isEmpty || info.assetFileName.isEmpty) {
      return Future.value(null);
    }
    return downloadUpdateFile(
      url: info.assetDownloadUrl,
      filename: info.assetFileName,
      onProgress: onProgress,
    );
  }

  static Future<bool> launchInstaller(String filePath) =>
      launchDownloadedInstaller(filePath);
}
