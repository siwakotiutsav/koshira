# Changelog

All notable changes to **Koshira** are documented here.

## [5.4.0] - 2026-12-28
### Color & Appearance Overhaul (`siwakotiutsav.com.np`), True-Black AMOLED Research Mode, Privacy-First Local & File Sync, Sync Onboarding Banners & Nepali Patro Redesign
- **Color & Appearance Overhaul (Inspired by `siwakotiutsav.com.np`):**
  - Added **Classic (Light)**, **Dark**, and **Follow System** theme modes plus 10 curated palettes inspired by `siwakotiutsav.com.np` (**Classic**, **Imperial**, **Prism**, **Nebula**, **Forest**, **Ember**, **Arctic**, **Amber**, **Aurora**, and **Sakura**), each with balanced light & dark surface tokens.
  - Added a dedicated **Appearance** studio in Settings featuring **live swatch preview cards** showing primary, accent, background, and text contrast (`Aa`) before applying, while retaining the selected palette when following system light/dark mode.
- **Renamed Focus Mode → Research Mode (with True AMOLED Battery-Saver):**
  - Renamed all Focus Mode labels, navigation tab (`Research`), screens, prompts, and home-screen widgets to **Research Mode**.
  - Fullscreen Research Mode now uses a pure **true-black (`#000000`)** canvas with dim, low-opacity typography so AMOLED pixels stay off during long sessions, auto-fades controls after **5 seconds of inactivity** (tap anywhere to reveal), and applies **subtle periodic pixel-shifting** to prevent OLED burn-in.
- **Removed Google Sign-In & Added Privacy-First Local + File Sync:**
  - Removed all **"Sign In with Google"** buttons and Google OAuth flows from Welcome, Profile, Calendar Wizard, and Settings → Sync (preserving zero-login Phone Calendar + `.ics` sync and local-first architecture).
  - **Same-Wi-Fi Auto-Sync:** Automatic LAN discovery via pure-Dart mDNS (`_koshira-sync._tcp.local`), one-time secure pairing via **QR code or 6-digit PIN** exchanging a 256-bit shared secret & SHA-256 device fingerprint stored in OS secure storage, authenticated-encrypted LAN payloads (HMAC-SHA256 + random nonce) with automatic rejection of unpaired devices (HTTP 401/403), and automatic UUID/timestamp-based conflict-free merging.
  - **OneDrive / Shared Folder Sync File:** Link a single `koshira-sync.json` file inside a local OneDrive or shared cloud folder with continuous watching, **atomic writes** (temp file + flush + rename) to prevent corruption, last-synced timestamp/status, and a manual **Sync Now** button.
- **Sync Onboarding Banners:**
  - Added clean, dismissible teaching banners on **Home** and **Settings → Sync** explaining how to pair two devices on the same Wi-Fi and how to link a OneDrive sync file, with a persisted **"Got it / Don't show again"** option.
- **Nepali Calendar (Patro) Redesign & Readability:**
  - Redesigned the monthly/weekly calendar grid with an authentic **Nepali Patro** aesthetic featuring crisp grid borders, a clean header displaying BS month/year prominently alongside AD, bold centered high-contrast primary dates with smaller corner secondary dates, and traditional muted-red accents for **Saturdays (`शनिवार`)** and **Nepal Rajpatra** public holidays/festivals.

## [5.3.0] - 2026-12-25
### Unified Calendar-to-Task Integration & Complete Nepali Bikram Sambat Calendar Support
- **Unified Calendar-to-Task Integration:**
  - Google Calendar, Microsoft Outlook, Android Phone Calendar, and `.ics` events automatically appear as linked native task cards in Koshira's existing Task List with subtle source badges (`Google Calendar`, `Outlook`, `Phone Calendar`), time range / All Day indicator, and location.
  - Deterministic identity & cross-source mirror deduplication (`CalendarTaskSyncEngine`) prevents duplicates across repeated syncs, updates rescheduled events in place, removes canceled events cleanly, and avoids duplicate reminders when external calendar reminders exist.
  - Local completion state, personal notes, priority, importance, and subtasks persist across syncs — marking a calendar-derived task complete NEVER deletes or modifies the original external calendar event.
  - Extended Task List filters (`All`, `Koshira Only`, `Calendar Events`, `Google Calendar`, `Outlook`, `Phone Calendar`, `Upcoming`, `Completed`, `Hide done`) plus a `"Show calendar events in task list"` toggle in Settings (keeping Schedule intact when disabled).
- **Complete Nepali Bikram Sambat (BS) Calendar Support:**
  - Accurate offline bidirectional AD ↔ BS conversion powered by `nepali_utils ^4.0.0` (MIT License, verified Nepal Panchanga variable month-length tables covering **BS 1969–2250** / ~AD 1912–2194).
  - Supports **Dual (AD + BS — default)**, **Gregorian Only**, and **Nepali Only** modes across Month, Week, and Day views, with English (`0–9`) or Nepali Devanagari (`०–९`) numerals and exact Nepali months (`बैशाख`–`चैत`) & weekdays.
  - Includes 25 source-verified **2083 BS** Nepali festivals & public holidays (*Nepal Rajpatra* Vol. 75, No. 67) with holiday classification badges, respectful cultural info cards, and strictly opt-in per-festival reminders.
  - Added Dual **AD / BS Date Picker** in To-Do Wizard, Task Details, and Add Event so users can create tasks with Bikram Sambat dates stored seamlessly in standard Gregorian `DateTime`.

## [5.2.0] - 2026-12-25
### Android Restricted Settings Guided Helper, Zero-Login Native Device Calendar Sync, SpanishLingo VAD + 1.2s Auto-Stop Whisper Pipeline & Widget Freshness
- **Android 13/14/15+ "Restricted Settings" Guided Helper (Overlay, Accessibility & Device Admin):**
  - Automatically detects denied/restricted states on `onResume()` / `AppLifecycleState.resumed` whenever returning from Android Settings for **Display over other apps**, **Accessibility (Hard Lock Detox)**, or **Device Admin (anti-uninstall)**.
  - Displays a clean 2-step dialog guiding the user through **App Info → (⋮) → Allow restricted settings** (confirm with PIN/fingerprint) with a one-tap **Open App Info** button (`ACTION_APPLICATION_DETAILS_SETTINGS`) and live permission refresh without restarting Koshira.
- **Zero-Login Native Device Calendar Sync (Android `CalendarContract` alongside `.ics`):**
  - Grant calendar permission once in **Settings → Calendar Sync** to automatically discover and toggle all calendars already synced on your Android phone (Google, Outlook, Exchange, local) with zero fragile OAuth setup.
  - Coexists seamlessly with **Private `.ics` URL import** (cross-platform desktop + read-only feeds) and clearly labels **Device Calendar**, **Read-Only `.ics`**, and editable **Koshira Event** items.
- **SpanishLingo Offline Audio Pipeline for `"Hey Koshira"` (VAD + 1.2s Silence Auto-Stop):**
  - Added pure-Dart adaptive **Voice Activity Detection (`AutoVadController`)** + **1.2s silence auto-stop** with 320 ms pre-roll buffer feeding trimmed 16 kHz PCM audio directly into local **Whisper (`tiny.en` `int8`)** on a background `Isolate` — never hangs open or needs a manual stop tap.
  - Added a **Mic & Wake Sensitivity Slider** right next to the 5-prompt `"Hey Koshira"` voice calibration wizard (which auto-tunes sensitivity from ambient noise floor & speech peaks) plus a one-tap **Test VAD (1.2s Auto-Stop)** trigger.
- **Docs Alignment & Widget Freshness:**
  - Removed all leftover *"focus suggestions"* strings from Morning Briefing docs and notification fallbacks so everything consistently reflects **Weather + Tasks only**.
  - Added a subtle live `Synced h:mm a` freshness timestamp on the **Today's Agenda** Android home-screen widget.

## [5.1.0] - 2026-12-24
### Restored 5-Tab Shell, Zero-Login `.ics` Calendar Sync, Clean Wizards, Weather+Tasks Morning Briefing, Offline Whisper & "Hey Koshira" Calibration, Monotonic TTS Stop Fix, Widgets & NPU Kokoro
- **Clean 5-Tab Navigation Shell Restored:** Strictly 5 focused top-level tabs — **Home**, **Tasks**, **Calendar**, **Focus**, and **Settings**.
- **Zero-Login Calendar Sync (Private `.ics` URL Import + Koshira-Owned Items):**
  - Paste private Google Calendar (*Secret address in iCal format*) and/or Outlook (*Publish ICS*) URLs directly in **Settings → Calendar Sync** with zero forced OAuth login.
  - Periodically fetches, parses, and caches `.ics` events locally with stable non-duplicating IDs; clearly badges imported **Read-Only `.ics`** events vs. editable **Koshira Event** items (and keeps all Koshira-created tasks/subtasks/events strictly Koshira-owned).
- **Zero Preloaded / Prefilled Wizard Tasks & Subtasks:** Removed all hardcoded preset tasks and subtasks from `TodoWizardScreen` and `AuraProvider.wizardTemplates` so every new user begins with a completely clean workspace.
- **Morning Briefing — Weather + Tasks Only:** Trimmed both the Home Morning Briefing card and spoken voice script to cover **only today's live weather and today's to-do list/tasks** (zero Focus/Research session suggestions), with Quiet-Hour / Silent-DND suppression and a single synchronized **Speak ↔ Stop** toggle.
- **Fixed Unstoppable `"Speak"` TTS Bug (`speechEpoch` Cancellation Token):** Added a synchronous monotonic `speechEpoch` cancellation token across `SpeechManager` and `KokoroTtsService` so pressing **Stop**, calling `cancelAll()`, minimizing the app, or starting new speech immediately clears the queue, halts audio playback, and discards any stale in-flight isolate synthesis results.
- **Personalized `"Hey Koshira"` Voice Calibration + On-Device Offline Whisper STT:**
  - Added on-demand quantized `int8` **Offline Whisper (`tiny.en`)** via `sherpa_onnx` in a persistent background isolate (`~42 MB` on demand, zero base APK bloat).
  - Added a guided 5-prompt **Train `"Hey Koshira"` Voice** calibration flow (3× wake phrase normal/softer/faster + 2× sample commands `"add task"` & `"start focus mode"`) to personalize voice energy thresholds and mic gain while rejecting background TV/noise.
  - Added `"stop focus mode"` and `"what are my tasks today?"` to the local offline intent pipeline alongside add/complete task, start focus/detox, and Morning Briefing readouts.
- **Kokoro v5.1 — Strict 2 Voices, NPU-First Acceleration & Parallel Sentence Streaming:**
  - Keeps strictly 2 natural voices (`af_heart` Female & `am_michael` Male) with **zero silent fallback** to `flutter_tts`.
  - Automatically prioritizes hardware NPU execution providers (`NNAPI` on Pixel Tensor G5, `QNN` → `NNAPI` on Snapdragon Android, `QNN` → `DirectML` on Windows ARM64 Snapdragon X Elite, `DirectML` on Windows x64, `CoreML` on Apple Neural Engine, multi-threaded `CPU` last resort) and displays active `Backend: ...` diagnostics in **Settings → Voice**.
- **Android Home-Screen Widgets (Native Light/Dark Aware):** Interactive **Today's Tasks**, **Calendar**, **Focus / Research**, and **Hard Lock Detox** widgets synced automatically with local state.
- **Frictionless Capture, Smarter Focus, Fixed Android APK Installer, OEM Battery Guard & Local Snapshot:** Windows `Ctrl+Shift+K` native floating Quick-Add popup, Voice-to-Task Dump, Focus Auto-Link to Hard Lock Detox + 5m/15m breaks + 1-tap reflections, `FileProvider` APK installer with ABI matching & ZIP verification, OEM Battery-Kill Guard, and full JSON Local Snapshot (including `.ics` URLs and voice calibration).

## [5.0.0] - 2026-12-24
### Clean 4-Tab Shell, On-Demand Instant 2-Voice Kokoro (Zero Fallback), Hard Lock Mode, Accurate Focus Elapsed Timer & Android Overlay Fix
- **Removed Gemini Live Voice Completely & Added On-Demand Instant 2-Voice Kokoro:**
  - Deleted all Gemini Multimodal Live WebSocket voice code, pre-warmed session managers, HTTP 429 live-voice fallback logic, and Gemini Live UI settings.
  - Kept **OS/NPU Device Voice** (`flutter_tts`) as Voice Option 1 (default out of the box so installers & APKs remain lightweight).
  - Added **On-Demand Studio Voice (Kokoro)** as Voice Option 2 with **strictly 2 voices** (`af_heart` Female & `am_michael` Male) — downloaded on demand from **Settings → Voice** with live progress indicator and SHA-256 integrity verification.
  - **Preloaded & Instant Ready:** Initializes and warms up Kokoro in a dedicated persistent worker isolate on app startup (plus LRU WAV caching for instant cues).
  - **ZERO Silent Fallback:** Once Kokoro is selected, Koshira speaks exclusively with Kokoro and never silently falls back to `flutter_tts`.
- **Radical Declutter — Strictly 4 Top-Level Tabs:**
  - Simplified navigation to **Home**, **Tasks**, **Focus**, and **Settings**.
  - **Home:** Live Weather, Morning Briefing card with instant Play/Stop button, and a crisp overview of today's tasks, meetings (with on-demand Full Calendar view), and habits.
  - **Focus:** Unified **Research Mode** (timer + project/goal + task binding + milestones) and **Detox Hard Lock Mode** displayed side by side on tablet/desktop (cleanly stacked on mobile).
- **Fixed Focus / Research Mode Actual Elapsed Time Bug:**
  - Tracked real wall-clock start timestamps and accumulated active elapsed seconds across pause/resume and app backgrounding.
  - Ending a Focus/Research session early (e.g. after 10 seconds of a 25m/50m session) now records **only the actual elapsed duration** (`10s`) to history, daily/weekly stats, and streaks — never the full planned duration.
- **Fixed Android Floating Mini-Window / Overlay Permission Flow:**
  - Strictly checks `Settings.canDrawOverlays(context)` before starting `KoshiraOverlayService`, launches `ACTION_MANAGE_OVERLAY_PERMISSION` with `package:<applicationId>` URI, re-checks overlay/Accessibility/Device Admin permissions automatically in `MainActivity.onResume()`, and provides clear guided instructions for Android 13+/14+ sideloaded Restricted Settings.
- **Detox Mode Overhaul — Hard Lock Mode:**
  - Renamed all legacy scheduled lock terminology to **Hard Lock Mode**.
  - Added **Allowlist-Based Hard Lock**: pick which apps are allowed during Detox Mode and lock every other app on the device.
  - Enforced **Unbreakable Scheduled Hard Lock**: once a scheduled window starts, disabling Detox, cancelling/pausing, editing the allowlist, or changing the schedule are strictly locked until the end time.
  - Added **Android Anti-Uninstall Protection**: opt-in `KoshiraDeviceAdminReceiver` (`BIND_DEVICE_ADMIN`) + Accessibility anti-tamper guard blocking Koshira App Info / Uninstall / Device Admin disable screens while Hard Lock is active.

## [4.6.2] - 2026-12-22
### Managed Pre-Warmed Gemini Live Session, Fast First-Audio Fallback & Strict Lifecycle Cleanup
- **Singleton / Managed Persistent Gemini Live Session:** Pre-warms the `wss://` WebSocket and completes `setup` (`models/gemini-live-1`, `responseModalities: ["AUDIO"]`) → `setupComplete` once in the foreground (strictly gated on having a valid saved API key AND at least one Voice & Speech toggle enabled to respect Free Tier quota). Reuses the already-open session across Preview Voice, Morning Briefing, and Focus/Research prompts for near-instant speech start.
- **Clean Idle/Error Auto-Reconnect & 2-Second First-Audio Timeout:** Listens for socket close/error events to immediately reset to `disconnected`, reconnects transparently on the next foreground resume or speech trigger without blocking the UI, and enforces a fast 2-second first-audio timeout so cold sockets or HTTP 429 fall back cleanly to Device Voice without hanging.
- **Strict Lifecycle Teardown & Silent Foreground Resume:** `AppLifecycleState.paused`, `inactive`, `hidden`, `detached`, and Windows minimize immediately stop `flutterTts`, stop audio playback, and close the Gemini Live WebSocket. `AppLifecycleState.resumed` silently pre-warms the socket again if eligible — never auto-speaking unless the user's specific Voice & Speech toggle is enabled.

## [4.6.0] - 2026-12-22
### Gemini Live WebSocket Diagnostics (`gemini-live-1`, `setupComplete` Gate & Close/Error Telemetry)
- **Exact WebSocket Diagnostics on No-Audio / Failure:** Logs and surfaces exact WebSocket `closeCode`, `closeReason`, and any raw JSON error / `goAway` frame returned by `BidiGenerateContent` (all secret-masked and selectable in **Settings → Voice & Speech Settings**) instead of a generic `"Gemini Live returned no audio"` message.
- **`models/gemini-live-1` Setup Verification:** Updated `GeminiLiveService.defaultLiveModel` to `gemini-live-1`, sending `"model": "models/gemini-live-1"` and `"generationConfig": { "responseModalities": ["AUDIO"], ... }` via `GeminiLiveService.buildSetupPayload(...)`.
- **Strict `setupComplete` & `turnComplete` Protocol Gating:** Client strictly waits for a server `setupComplete` frame before transmitting `clientContent` prompt text; if the socket closes or emits a JSON error frame prior to `setupComplete`, `clientContent` is never sent and Device Voice fallback triggers cleanly with exact close/error details.

## [4.5.1] - 2026-12-22
### Gemini Live WebSocket Fix, Streamlined Navigation, Graceful Android 13+ Overlay Fallback, Responsiveness & Quiet-by-Default Voice
- **Fixed Gemini Live WebSocket Endpoint & API Key Sanitization:** Corrected the WebSocket endpoint to `wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key=<CLEAN_KEY>` using `Uri(scheme: 'wss', ...)` (default WSS port 443, never `https://` or `:0`). Added `GeminiLiveService.sanitizeApiKey` on both save and connect (trims whitespace/quotes and strips trailing `#` or URL fragments) and `maskApiKey` / `sanitizeErrorMessage` so raw keys are never exposed in UI banners or logs.
- **Removed AI Tab from Bottom Navigation:** Removed the AI tab and dead tab boilerplate from `HomeShell` (`NavigationBar` & `NavigationRail`), updated all tab indices (`Focus` → 3, `Settings` → 4) with clamped guards, and kept on-demand assistant access under `Settings → AI Preferences`.
- **Graceful Android 13+ / Play Protect Restricted Setting Fallback:** Focus/Research Mode is never hard-blocked if `SYSTEM_ALERT_WINDOW` is denied or restricted. Added one-tap **Open App Info** (`ACTION_APPLICATION_DETAILS_SETTINGS` for *App Info → ⋮ → Allow restricted settings*), **Enable Overlay**, and **Continue without floating timer** (persisted preference using standard ongoing countdown notification + in-app timer).
- **Major Responsiveness & Rebuild Optimization:** Memoized `AuraTheme.build()` to eliminate per-second GoogleFonts/ThemeData rebuilds, narrowed `AuraDayApp` and `HomeShell` to granular `Selector`s so 1-second timer ticks never rebuild `MaterialApp` or the navigation bar, cached tab widgets in `HomeShell`, and made metric/statistics grids adaptive across narrow phone, tablet, and desktop breakpoints via `LayoutBuilder`.
- **Quiet-by-Default Voice & Immediate Lifecycle Stop on Minimize:** Migrated voice speech preferences (`speechPolicyVersion = 2`) so all auto-speech toggles default to `off` under **Settings → Voice & Speech Settings** (*Morning Briefing*, *Focus / Research Session Start & Prompts*, *Task / Reminder Announcements*, *Meeting Reminders*, *AI Action Confirmations*, *Detox Mode Alerts*). Hooked `AppLifecycleState.paused`, `inactive`, `hidden`, `detached`, and Windows minimize to immediately call `flutterTts.stop()`, disconnect Gemini Live, stop WAV playback, and mute queued speech, plus added one-shot token guards so focus announcements never loop.

## [4.5.0] - 2026-12-22
### Lean Architecture, Gemini Multimodal Live (BYOK), Unified Research Mode, OS-Level Floating Timer & Hardened Detox
- **Removed Local ONNX Bloat & Always-On Wake Word:** Removed `sherpa_onnx`, bundled Kokoro TTS (`af_heart`, `am_michael`), Sherpa-ONNX Streaming ASR, the 5.2 MB Sherpa-ONNX Keyword Spotter (`"Hey Koshira"`), Android `KoshiraWakeWordService`, and all warm-up/LRU cache logic — cutting installer/APK bloat dramatically and eliminating startup/voice lag.
- **Gemini Multimodal Live API (BYOK) + Natural Device Voice Fallback:**
  - **Option 1 (Gemini Live — BYOK):** Streams push-to-talk audio over WebSockets (`BidiGenerateContent`) using the user's own free-tier Google AI Studio API key stored securely via `flutter_secure_storage` (zero hardcoded keys). Includes a concise in-app Google AI Studio setup & Free Tier privacy/HTTP 429 guide card with automatic fallback to Device Voice on quota or network errors.
  - **Option 2 (Default / Fallback):** Highest-quality natural OS voice (`flutter_tts` on Android & Windows SAPI) + native OS push-to-talk speech-to-text.
- **Scoped Productivity-Only AI Assistant:** Stripped general-purpose trivia/coding/exam chat and extra provider clutter (OpenAI/OpenRouter/Ollama/Local NPU). Koshira AI focuses strictly on Tasks, Calendar, Reminders, Research Mode, and Detox Mode using Google Gemini (BYOK) + built-in offline productivity actions.
- **Fixed Startup Auto-Speaking Bug:** Guarded provider hydration, pre-seeded already-past-due persisted reminders before starting the alarm ticker, and removed erroneous announcements on project/goal/milestone edits or app resume — TTS now speaks strictly on fresh user actions.
- **Unified Research Mode + True OS-Level Floating Timer Overlay:** Merged duplicate Focus Sessions and Research Mode into one unified **Research Mode** (timer, project/goal, task binding, optional checkable milestones). When Koshira is minimized/backgrounded during an active session:
  - **Android:** Foreground service (`KoshiraOverlayService`) + draggable `SYSTEM_ALERT_WINDOW` live countdown bubble over other apps; tap to restore Koshira.
  - **Windows:** Frameless, draggable, always-on-top Win32 (`WS_EX_TOPMOST`) corner timer window triggered automatically on `WM_SIZE (SIZE_MINIMIZED)`; click to restore.
- **Hardened Detox Mode (Background 5s Auto-Close + Scheduled Hard Lock):**
  - **Android:** `KoshiraDetoxAccessibilityService` (`TYPE_WINDOW_STATE_CHANGED`) + `UsageStatsManager` fallback detect blocked apps in the background, show a fullscreen system overlay with motivational coaching & **5-second countdown**, and return the user to Home (`GLOBAL_ACTION_HOME`).
  - **Windows:** Background `GetForegroundWindow` process polling displays a topmost fullscreen overlay with a **5-second countdown**, then terminates the blocked process.
  - **Scheduled Hard Lock:** Configure days + time window; while active, disabling Detox, pausing, cancelling, and editing the blocklist are locked until the timeframe ends.

## [4.1.6] - 2026-12-18
### Voice Intelligence, Preloaded Kokoro, Offline Sherpa-ONNX ASR/KWS & Unrestricted Gemini AI
- **Centralized Single-Speaker `SpeechManager` & Zero Silent Fallback:** Routed all speech requests through one serialized `SpeechManager` supporting **Play, Pause, Stop, Cancel, Queue, and Interrupt**. Fixed the race condition where cancelling or overlapping Kokoro triggered `FlutterTts` on the same message. When Kokoro (`af_heart` or `am_michael`) is selected, **ONLY Kokoro speaks**; errors display a clear banner with **Retry** and optional **Switch to Device Voice**. When Device Voice is selected, Kokoro is never initialized.
- **Preloaded Persistent Kokoro Engine + Audio Cache + Sentence Pipelining:** Preloads Kokoro asynchronously at startup in a persistent worker isolate with warm-up inference (eliminating ~3.5s cold load per response), LRU WAV caching (<10 ms repeat hits), sentence pipelining for faster time-to-first-audio, startup readiness indicator, and OS lifecycle resource management (Android/iOS background release; Desktop 0% idle-CPU sleep).
- **First-Run Voice Selection Wizard:** Added an onboarding step introducing **Device Voice (Default)**, **Koshira Female — Kokoro (`af_heart`)**, and **Koshira Male — Kokoro (`am_michael`)** with clear local-processing memory/battery guidance and permanent persistence.
- **Offline Sherpa-ONNX Speech Recognition & Dedicated Keyword Spotting:** Replaced Google Speech dependency with offline **`sherpa-onnx` Streaming English Zipformer ASR** (live partial transcripts + editable confirmation card before executing) and a dedicated 5.2 MB **`sherpa-onnx` Keyword Spotter** (`"Hey Koshira"` + custom wake phrases), cross-platform 16 kHz native mic capture (Win32 `winmm.dll` FFI on Windows ARM64/x64, Android `AudioRecord` + `AcousticEchoCanceler` + opt-in Foreground Microphone Service, iOS `AVAudioEngine`), and playback echo suppression so Koshira's voice never triggers the wake word.
- **General-Purpose Gemini AI + 25 Structured Function Calls + Streaming:** Removed productivity-only chat restrictions so Koshira answers any general question via **`gemini-2.5-flash`** (with SSE streaming, multi-turn history, automatic `429` fallback to `gemini-2.5-flash-lite`, model availability check, and scoped minimal privacy context) while preserving validated structured tool calling across Tasks, Calendar, Reminders, Focus, Research & Detox with explicit **Confirmation Gates** for destructive actions (e.g. *"Delete all my tasks"*).
- **Test & Benchmark Report:** Documented real Windows ARM64 latency, RAM, and 15-scenario test matrix results in `docs/VOICE_AI_TEST_REPORT_v4.1.6.md`.

## [4.1.5] - 2026-12-16
### Real In-Process Kokoro ONNX Neural Voice Engine Fix (Android ARM64, Windows ARM64/x64, macOS, iOS & Linux)
- **Fixed Kokoro Falling Back to OS Voice:** Replaced the broken external `kokoro-tts` CLI call with a genuine in-process **`sherpa_onnx` (`kokoro-int8-multi-lang-v1_0`)** ONNX Runtime inference engine producing native **24 kHz neural audio** for **Koshira Female Voice (`af_heart`, sid=3)** and **Koshira Male Voice (`am_michael`, sid=16)** with zero external binaries or runtime downloads.
- **Verified Cross-Platform Native Playback & Windows 11 ARM64 Fix:** Preloads the bundled `onnxruntime.dll` on Windows 11 (x64 & Snapdragon X Elite ARM64) so `C:\Windows\System32\onnxruntime.dll` cannot shadow it, extracts bundled Kokoro assets once into app cache, plays WAV natively (`MediaPlayer` on Android, `AVAudioPlayer` on iOS, Win32 `PlaySoundW` on Windows, `afplay` on macOS, `paplay`/`aplay` on Linux), and releases `OfflineTts` immediately after every utterance.
- **Custom Pronunciation Lexicon & Honest Engine Diagnostics:** Bundled `lexicon-koshira.txt` so Kokoro pronounces *"Koshira"*, *"Pomodoro"*, *"Detox"*, and *"Subtasks"* naturally, and added a live **Engine Status** indicator in **Settings → Voice & Wake Word Settings**.

## [4.1.4] - 2026-12-15
### Built-In Kokoro Offline Voice + Single-Scrolling Focus Productivity Center
- **Built-In Kokoro Offline TTS (`af_heart` & `am_michael`):** Bundled the Kokoro engine and both `af_heart` (Female) and `am_michael` (Male) voices automatically with Koshira — zero extra download required — while keeping **Device/System Voice** as the default.
- **3-Option Voice Type Selector & Lazy Resource Lifecycle:** Replaced download prompts with 3 instant radio options (*Device/System Voice (Default)*, *Koshira Female Voice (af_heart)*, *Koshira Male Voice (am_michael)*). Kokoro loads strictly during speech generation and releases resources immediately when idle to minimize CPU & battery usage, with automatic Device/System fallback.
- **Unified Voice Across 7 Areas:** Selected voice powers **AI Responses**, **Morning Briefings**, **Task Reminders**, **Meeting Reminders**, **Focus Notifications**, **Research Mode Updates**, and **Detox Mode Messages**.
- **Single-Scrolling Focus Productivity Center:** Removed internal sub-tabs and segmented panel selectors from the **Focus** tab in favor of a single clean scrolling page: **Focus Sessions → Research Mode → Detox Mode → Statistics → History**, matching the spacing and typography of Tasks, Habits, and Settings.

## [4.1.3] - 2026-12-15
### Voice System Rework — Optional Kokoro TTS Offline Natural AI Voice Packs
- **Preserved Online/System Voice (Default):** All existing OS natural/neural voice functionality (*Best Female Voice* / *Best Male Voice*) remains untouched as the lightweight default with zero extra downloads.
- **Optional Kokoro TTS Offline Natural Voice Packs:** Added **Voice Mode** (`Online Voice` vs `Offline Natural Voice`) in **Settings → Voice & Wake Word Settings**, supporting **Female (`af_heart`)** and **Male (`am_michael`)** Kokoro TTS neural voices.
- **Strict Single-Voice On-Demand Install:** Prompted only when the user selects **Offline Natural Voice** — installs the Kokoro engine + **ONLY ONE** chosen voice (automatically deleting the previous voice pack when switching so both are never downloaded together and the base app installer stays small).
- **Unified Voice Across All 6 App Features + Automatic Fallback:** Uses the selected voice across **Morning Briefings**, **Reminders**, **AI Assistant Responses**, **Research Mode Announcements**, **Detox Mode Messages**, and **Focus Session Notifications**, falling back seamlessly to the system voice if offline speech ever fails.

## [4.1.2] - 2026-12-15
### UI Refinement, Unified Focus Productivity Center, Fullscreen Sessions & Detox Enforcement
- **Todo & Calendar Header Fixes:** Placed each page title cleanly on its own top row with dedicated action button rows underneath (*To-Do Wizard / New List / Briefing / Reminders / Account* on Todo; *Sync / Wizards / Add Event / Read Agenda* on Calendar).
- **Assistant-First AI Tab:** Replaced the dense workflow menu at the top with a clean **"Ask Koshira..."** input experience, Push-to-Talk button, and 5 **Suggested Actions** (*Plan my week*, *Review my day*, *Create reminder*, *Create research task*, *Start focus session*); **Koshira Executive Actions** appear cleanly after interaction.
- **Voice Mode & Live Permissions Upgrade:** Added native speech capture (Android `SpeechRecognizer` + Windows `System.Speech`) with on-demand Microphone, Speech Recognition, and Notification permission requests, Push-to-Talk, and zero-setup wake-phrase command support (*"Hey Koshira, create a task"*, *"Hey Koshira, plan my week"*, *"Hey Koshira, mark task complete"*).
- **Focus Productivity Center (Research & Detox Moved from Home):** Removed Research Mode & Detox Mode from Home and consolidated them into the **Focus** tab organized into **Focus Sessions**, **Research Mode**, **Detox Mode**, and **Statistics** (**Focus History**, **Research History**, **Detox History**).
- **Fullscreen Focus & Research + Floating Minimized Timer:** Starting Focus Mode or Research Mode expands into a dedicated fullscreen view (timer, task/project, goals, and interactive research milestones). Minimizing displays a compact always-visible floating timer bubble across Koshira.
- **Detox Mode Redesign & Soft/Hard Block Enforcement:** Added a real **Device App Picker** (scanning installed apps on Windows, Android, macOS, and Linux) + manual website entry, plus **Soft Block Mode** (10-second mindful countdown + motivational messages before allowing continuation) and **Hard Block Mode** (supportive fullscreen lock displaying remaining time, goal, and current session without immediate bypass).

## [4.1.0] - 2026-12-15
### UI Polish, Strict On-Demand Permissions & Executive AI Research Actions
- **My Day Tab Redesign:** Unified Material 3 spacing (`20px` outer, `24px` section rhythm, `16px` cards), consistent section headers across all 8 Home sections, refined purple overview hero with compact inline weather pill and 3-stat strip, equal-width 2×2 metric grids in Research Mode & Detox Mode summaries, and aligned task/timeline cards matching Tasks, Habits, and Settings.
- **Calendar Tab Redesign:** Added a **Month / Week** `SegmentedButton` switcher with a clean horizontal 7-day Week strip, crisp left-aligned month/year hierarchy with a `Today` button, custom-colored source filter chips, and modern timeline event cards with 4px source-color accent bars.
- **Minimal First-Run Notification Permissions:** First-run onboarding requests only **Notifications**, **Reminder Scheduling**, and **Alarm Scheduling** with clear explanations (*Task reminders*, *Focus session reminders*, *Morning briefings*, *Meeting alerts*).
- **Strict On-Demand Microphone Permission:** Microphone access is **never requested automatically** — an explicit **Allow Microphone Access?** confirmation dialog is triggered only when the user opts into **Voice Activation / Wake Phrases**, with one-tap revocation anytime.
- **Executive AI System & Research Controller:** Added direct Research actions (`Create research task`, `Plan research milestones`, `Track research progress`), calendar scheduling suggestions (`Suggest scheduling`), smart `"Move this task to Friday"` task resolution, `"What's my top priority today?"`, and live workspace context pills in the **AI** tab while preserving the provider abstraction (Gemini Free Tier default, OpenRouter, OpenAI, Ollama, Local NPU).

## [4.0.1] - 2026-12-15
### UI Corrections & Home Dashboard Expansion
- **Restored Familiar v3.0 Layout & Navigation:** Restored the `v3.0` Home-first layout (`My Day`, `To-Do`, `Calendar`, dedicated `AI` tab, `Focus`, `Settings`) and completely removed the floating draggable AI button.
- **Settings Hub Cleanliness:** Kept **Morning Briefing**, **Alarms**, **AI Preferences**, **Voice & Wake Word**, and **Notification Preferences** neatly under **Settings**.
- **Scrollable Central Home Dashboard:** Added ordered Home sections: **Today's Overview**, **Upcoming Tasks**, **Calendar Overview**, **Research Mode Summary**, **Detox Mode Summary**, **Habits**, **Quick Actions**, and **Morning Briefing Summary**.
- **Research Mode (Launched from Home):** Shows current research project, focus time today & this week, research tasks remaining, active focus session, and research streak — with quick actions (*Start Focus Session*, *Create Research Task*, *Continue Previous Session*, *Open Research Dashboard*).
- **Detox Mode (Launched from Home):** Shows detox status, live time remaining, blocked apps count, blocked websites count, and current focus goal — with quick actions (*Start Detox Session*, *Configure Block List*, *Resume Existing Session*, *View Detox Statistics*).

## [4.0.0] - 2026-12-15
### Major Product Update (UX Simplification, Draggable AI, Local NPU AI, 2-Voice System & OAuth Hardening)
- **Simplified 5-Tab Navigation & Draggable Floating Purple AI Button:** Removed the dedicated AI and Briefing bottom tabs to keep navigation laser-focused on **Calendar · Tasks · Habits · Focus · Settings**. The glowing purple AI button can be dragged anywhere on screen, remembers its position between launches, and serves as the primary **Koshira Productivity Assistant** entry point from every screen.
- **Reorganized Settings / Preferences Hub:** Moved **Morning Briefing & Alarm Settings**, **AI Preferences**, **Voice & Wake Word Settings**, and **Notification & Reminder Preferences** cleanly into **Settings**.
- **AI Provider Strategy & Local NPU Evaluation:** Added `Local NPU / Foundry Local` (`http://127.0.0.1:5272/v1`) for Snapdragon X Elite / Copilot+ PCs alongside **Google Gemini Free Tier** (default), **OpenRouter (:free)**, **OpenAI**, and **Ollama**, backed by Koshira's instant offline productivity engine (`docs/AI_PROVIDERS.md`).
- **Redesigned Simplified 2-Voice System & Optional Wake Word:** Clean 2-voice selection (**Best Female Voice** / **Best Male Voice**) auto-ranking OS neural/natural voices for optional spoken Morning Briefings, reminders, schedules, and plans, plus strictly optional voice activation (**Assistant Name** + **Wake Phrase**, e.g. `"Hey Koshira"`).
- **Google OAuth Hardening & Diagnostics:** Guarded bundled Client IDs against empty `--dart-define` overrides, switched to clean `prompt=consent`, added core/granular scope support, and documented the exact Google Cloud Console `Error 403: access_denied` checklist (`docs/GOOGLE_OAUTH_ALL_PLATFORMS.md`).

## [3.0.0] - 2026-12-15
### Changed, Added & Removed (Final Cleanup, Productivity Assistant & Notifications)
- **Complete Koshira Binary & Installer Rebrand:** Renamed Windows executable to `koshira.exe`, Linux executable to `./koshira`, macOS app bundle to `Koshira.app`, Windows installer script to `koshira-setup.iss` (`Program Files\Koshira`), and updated MSIX `AppxManifest.xml` (`Id="Koshira"`, `Executable="koshira.exe"`).
- **Google Sign-In Audit & Fixes:** Upgraded desktop loopback OAuth to RFC 8252 `http://127.0.0.1:<port>` (skipping stray `/favicon.ico` requests), added CSRF `state` verification, unified `connectGoogleAccount()` with `signInWithGmailDetailed()` (fixing missing `client_secret` and invalid mobile redirects), and added accurate `error`/`error_description` parsing across Desktop, Android, and iOS.
- **Removed Voice Assistant & TTS Completely:** Removed all voice profiles, wake words, speech-to-text, text-to-speech (`flutter_tts`), voice studio UI, and audio playback dependencies.
- **Koshira Productivity Assistant:** Replaced the voice assistant with a dedicated, action-first text productivity coordinator interacting directly with Tasks (create/edit/delete/complete/reschedule/prioritize/overdue), Calendar (create/move/delete/review/summarize tomorrow), Habits (create/track/pause/resume/improve), Reminders (create/modify/delete/manage), Focus (create sessions/deep work blocks/protect focus time), and Planning.
- **Morning Briefing Notification, 6 Notification Types & Minimal Permissions:** Added configurable wake-up time, briefing time, and days of operation for Morning Briefing notifications (weather, meetings, tasks, high-priority reminders, habits, focus suggestions & pending/overdue counts), added Focus Session Start and Daily Planning reminder types plus Reschedule actions, and enforced a Minimal Permissions philosophy across Android/iOS/Desktop manifests and onboarding.

## [2.8.0] - 2026-12-15
### Changed (Full Koshira Rebrand & Seamless Google Auth)
- **Complete Koshira Rebrand & Repository Rename:** Migrated repository to `siwakotiutsav/koshira`, renamed all release installers and packages to `Koshira-*` (`Koshira-Setup-Windows-arm64.exe`, `Koshira-Setup-Windows-x64.exe`, `Koshira-Windows-*.msix`, `Koshira-Android.apk`, `Koshira-Ubuntu-x64.tar.gz`, `Koshira-macOS.zip`, `Koshira-iOS-unsigned.ipa`), updated in-app branding, update dialogs, documentation, and removed legacy icon assets while keeping full migration compatibility for existing user data and app identifiers.
- **Removed Manual Google Client ID UI:** Completely removed all manual Google OAuth Client ID text fields and technical setup prompts from Settings, Calendar Wizard, and Sign-In dialogs. Users click **"Sign In with Google"** and authenticate immediately using the embedded production OAuth configuration.
- **Privacy-First Google Integration:** Kept existing Google OAuth credentials intact without regeneration; Google Calendar, Google Tasks, and Google Drive backups remain strictly inside the user's own Google account with zero developer-controlled servers or data collection.

## [2.7.0] - 2026-12-15
### Changed & Removed (Privacy-First Native Focus)
- **Removed Public Web Deployment:** Disabled GitHub Pages and removed `.github/workflows/deploy-web-pages.yml` and web publishing pipelines. Koshira focuses strictly on native **Windows, Android, iOS, Linux, and macOS** builds with zero hosted web instances.
- **Privacy-First Local-First Architecture:** Added an in-app **Privacy-First Local Architecture** section in Settings with **Export Local Backup (JSON)** and **Import Backup** so users can keep backups in any chosen storage provider with zero developer-controlled servers or telemetry, and expanded `PRIVACY.md`.
- **GitHub Releases-Only Application Updates:** Restricted update checks strictly to public **GitHub Releases** version metadata & assets (*Check on startup*, *Daily*, *Weekly*, *Monthly*, *Manual only*) — no telemetry, no user account, and no central application server.

## [2.6.0] - 2026-12-15
### Changed (Branding & Icon Refresh)
- **Rebranded to Koshira — Daily Todo & AI Companion** (*Plan. Focus. Achieve.* / *Your AI Productivity Companion.*): Updated app display names across Android, iOS, macOS, Windows, Linux, and Web PWA, splash screen, 7-slide Interactive Product Tour, 8-step Setup Wizard, dedicated **About Koshira** dialog in Settings, GitHub Pages metadata, and documentation.
- **New Koshira App Icon:** Designed a clean, modern purple-gradient stylized **"K"** with an integrated checkmark in primary/dark-compatible (`assets/icon/koshira_icon.png`) and light-mode (`assets/icon/koshira_icon_light.png`) variants, regenerated all Android (including adaptive), iOS, Windows, macOS, and Web PWA favicon/icons, and added App Store / Play Store / Microsoft Store assets under `assets/store/`.
- **Zero-Breakage Technical Preservation:** Kept all Google OAuth credentials, OAuth Client IDs, Android package name (`com.auraday.auraday`), iOS Bundle ID (`com.auraday.auraday`), API keys, local storage keys, and GitHub repository identifiers completely intact.

## [2.5.0] - 2026-12-15
### Added
- **Flutter Web + Automatic GitHub Pages Deployment:** Enabled installable Flutter Web PWA (`web/manifest.json`, branded purple splash & metadata in `web/index.html`, `web/version.json`, offline UI caching) with responsive Desktop (`>=1120px`), Tablet (`680–1119px`), and Mobile (`<680px`) layouts and automatic GitHub Actions deployment to `https://siwakotiutsav.github.io/auraday/` on every push to `main` (`.github/workflows/deploy-web-pages.yml` & `docs/WEB_DEPLOYMENT_AND_PAGES.md`).
- **Application Update Manager (`Settings → Updates`):** Complete cross-platform update manager powered by GitHub Releases & Web deployment detection (`version.json`), featuring configurable update frequencies (*On every app launch*, *Daily*, *Weekly*, *Monthly*, *Manual only*), disable-auto-check switch, semantic version comparison, **Release Notes**, in-app **Changelog**, **Check Now**, **Update Now**, **Remind Me Later**, and **Skip Version**, plus Windows installer download + prompt, Linux package download + install workflow, Android release link, and Web refresh prompt.

## [2.4.0] - 2026-12-14
### Added
- **AI Productivity Orchestrator:** Action-focused AI orchestrator targeting schedule planning, time blocking, focus sessions, task management, habit tracking, deadline management, and calendar optimization. Supports natural commands (*"Plan my week."*, *"What's most important today?"*, *"Move low priority tasks."*, *"Create a study schedule."*, *"Generate focus blocks."*, *"Prepare for my deadline."*) with one-tap executable actions (add tasks, schedule calendar focus blocks, defer low-priority tasks, and launch recommended focus sessions).
- **AI-Assisted Focus Mode:** Upgraded Focus Mode with **Pomodoro Mode (25m)** and **Deep Work Blocks (50m / 90m)**, **AI Focus Coach recommendations**, **Notification Suppression shield** during active focus blocks, automatic **Break Reminders** (with optional spoken AuraDay voice prompt), and live **Task Completion Tracking** + session history.
- **Wake Word Support (`Hey Aura`, `Aura`, Custom Phrases):** Implemented the **Wake Word → Listen → Execute → Confirm** voice workflow with built-in `"Hey Aura"` / `"Aura"` wake phrases, user-managed custom wake phrases, Hands-Free Wake Standby toggle, and direct voice execution of reminders, tasks, Focus Mode, and AI Productivity Orchestrator actions (e.g., *"Hey Aura, remind me to submit my paper Friday."* → *"Done. Reminder created for Friday..."*).

## [2.3.0] - 2026-12-14
### Changed & Added
- **Clean Workspace by Default (Sample Data Removed):** New users now start with a 100% clean workspace—zero auto-created example tasks, habits, projects/lists, reminders, alarms, or demo calendar entries—paired with welcoming, actionable empty states on every screen.
- **Interactive 7-Slide Product Tour:** Replaced pre-seeded sample data with a modern purple-themed, swipeable first-run Product Tour covering **AuraDay Overview**, **Calendar Integration**, **Task Management**, **Habits and Reminders**, **AI Assistant**, **Voice Assistant**, and **Getting Started**, featuring custom UI illustrations, touch & desktop mouse/keyboard navigation, a Skip button, and one-tap restart anytime from **Settings → Restart Interactive Product Tour**.

## [2.2.0] - 2026-12-14
### Changed
- **Native-First OS Voice System Redesign:** Switched default voice synthesis to the operating system's highest-quality native voice with **zero extra downloads required**—automatically detecting & prioritizing **Google Speech Services / Gemini voices** on Android, **Apple Siri voices** on iOS & macOS, **Windows Neural Voices / Speech Platform** on Windows, and **System TTS** on Linux.
- **Accessibility & User System Voice Respect:** Added default-on **Prefer User's System Voice** and **Respect OS Accessibility Voice Settings** controls plus an installed native voice selector in Voice Studio.
- **Optional Fallback Only:** Moved **Kokoro TTS → Piper TTS** to an optional fallback tier used only when native platform voices are unavailable.

## [2.1.1] - 2026-12-14
### Added & Fixed
- **Zero-Config Google Sign-In Across All Platforms:** Bundled official Desktop, Android, and iOS Google OAuth Client IDs in `AppConfig` and GitHub Actions secrets; regular users simply tap **"Sign in with Google"** with zero manual OAuth configuration.
- **Native Android & iOS OAuth PKCE Callbacks:** Added reversed-client-ID URL schemes in `AndroidManifest.xml` & `ios/Runner/Info.plist` plus native redirect channel handlers in `MainActivity.kt` & `AppDelegate.swift` so mobile Google Sign-In completes end-to-end.
- **Persistent Android Release Keystore Signing:** Configured Gradle & CI/CD release signing matching the registered Google Cloud Android SHA-1 fingerprint.

## [2.1.0] - 2026-12-14
### Added
- **Natural Voice System (Kokoro TTS + Piper TTS + OS Neural Fallback):** Offline-first synthesis pipeline with SHA-256 WAV audio caching, speed & volume sliders, voice preview, and cross-platform playback (`docs/NATURAL_VOICE_SETUP.md`).
- **AuraDay Voice Profiles:** Added **Sita** *(Female Warm, Default)*, **Rabina** *(Female Professional)*, **Utsav** *(Male Professional)*, and **Ram** *(Male Friendly)* with descriptions, preview buttons, and one-tap switching.
- **Unified Assistant Voice:** Single voice engine now powers Morning Briefings, AI Assistant responses, Calendar announcements, Meeting/Task/Habit reminders, Weather summaries, and Notification readouts.
- **Voice Assistant Actions (STT → Intent → Execute → Confirm):** Global floating microphone button & Voice Command Engine supporting Tasks, Calendar (move/create/delete/view), Habits (create/complete/pause/resume/progress), Reminders, and AI Planning with spoken confirmations.
- **AI Voice Integration:** Text-only vs Voice-enabled AI mode toggle, Mute control, Listen/Replay buttons, and spoken AI prompts using the active AuraDay voice profile.
- **Privacy & Execution Modes:** Clear **Local Only**, **Hybrid**, and **Cloud Enhanced** execution modes enforcing local-only AI/voice when selected.

## [2.0.0] - 2026-12-14
### Added
- **All-Platform Google OAuth Fix:** Platform-aware Client IDs (`Android`, `iOS`, `Windows`, `macOS`, `Linux`, `Web`), friendly guided setup modal (no raw technical errors), Android/iOS custom URL redirect schemes (`com.auraday.app:/oauthredirect`), post-auth Google Calendar/Tasks/Drive verification, and full setup guide (`docs/GOOGLE_OAUTH_ALL_PLATFORMS.md`).
- **Windows Traditional Installers & MSIX:** Inno Setup installers (`AuraDay-Setup-Windows-x64.exe` & `AuraDay-Setup-Windows-arm64.exe` installing into `Program Files`, Start Menu, optional Desktop shortcut, and Windows Uninstaller), native `.msix` Store-ready packages (`x64` & `arm64`), and built-in GitHub Releases Auto-Update checker.
- **8-Step Resumable First-Run Setup Wizard:** Welcome → Select Services → Connect Accounts → Weather Location → Morning Briefing → Notifications & Quiet Hours → Theme Picker → Finish, with progress bar, skip options, and saved progress resume.
- **Calendar Setup Wizard:** RFC 5545 `.ics` calendar import, Google/Outlook connect, live Sync Validation diagnostics, custom calendar color management, and interactive Troubleshooting Assistant.
- **Upgraded Smart To-Do Wizard:** Categories (*Personal*, *Work*, *School/University*, *Habit*, *Project*), *"What do you want to accomplish?"* auto-generator (*Finish research paper*, *Plan vacation*, *Study for exam*, *Organize project*, or custom goals) creating subtasks, deadlines, priorities, reminders, and custom recurrence.
- **Cross-Platform Reminder System:** Upcoming Task, Meeting, Habit, and Morning Briefing reminders with Notification Center, Snooze, Mark Complete, Smart Scheduling, and Quiet Hours.
- **Multi-Provider AI Productivity Assistant:** Provider abstraction supporting **Google Gemini** (free-tier default), **OpenAI**, **OpenRouter**, **Local Ollama**, and offline smart planner fallback with all 7 productivity actions + AI Settings & token/request usage tracking.
- **Advanced Recurring Tasks:** Daily, weekdays, weekly, specific weekdays, Nth weekday of month (*First Monday of every month*), custom Every N days/weeks/months, occurrence limits, end dates, natural language recurrence parsing, and auto-spawning next occurrence on completion.

## [1.1.1] - 2026-12-14
- Added native Windows ARM64 (`windows-11-arm`) release builds, `SHA256SUMS.txt`, Authenticode CI signing hook, GNU GPL v3.0 license, `NOTICE`, `PRIVACY.md`, and `SECURITY.md`.
- Removed Google Play `.aab` distribution to keep official builds free on GitHub.

## [1.1.0] - 2026-12-14
- Added Gmail Sign-In, User Profile drawer, and private cross-device cloud sync via Google Drive `appDataFolder`.

## [1.0.0] - 2026-12-14
- Initial release with Dynamic Purple Atmosphere, MS To Do–style subtasks & wizard, Outlook + Google Calendar sync, Open-Meteo live weather, Smart Wake-Up Alarm with math/tap challenges, Voice Morning Briefing, Pomodoro Focus Timer, and Habit Streaks.
