<p align="center">
  <img src="assets/store/koshira_rounded_512.png" alt="Koshira Icon" width="112" height="112" />
</p>

# Koshira

**Daily Todo & AI Companion** · *Plan. Focus. Achieve.* · *Your AI Productivity Companion.*

**Koshira** is a privacy-first, local-first purple-themed cross-platform **Daily Todo Manager**, **Koshira Productivity Assistant**, **Unified Calendar Coordinator**, **Focus Session Manager**, and **Morning Briefing** app built with Flutter for **Windows, Android, iOS, Linux, and macOS**.

## Download Koshira (Latest GitHub Release)

Visit the [GitHub Releases Page](https://github.com/siwakotiutsav/koshira/releases/latest) or download directly for your platform:

| Platform | Direct Download | How to Install |
| :--- | :--- | :--- |
| **Windows ARM64 (Installer)** | [Download Koshira-Setup-Windows-arm64.exe](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-Setup-Windows-arm64.exe) | Traditional Windows installer (`Program Files\Koshira`, Start Menu, optional Desktop shortcut & Uninstaller) for Snapdragon/ARM64 PCs |
| **Windows x64 (Installer)** | [Download Koshira-Setup-Windows-x64.exe](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-Setup-Windows-x64.exe) | Traditional Windows installer for Intel / AMD PCs |
| **Windows MSIX (Store-Ready)** | [x64 .msix](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-Windows-x64.msix) · [ARM64 .msix](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-Windows-arm64.msix) | Microsoft Store / MSIX package format (`koshira.exe`) |
| **Windows Portable ZIP** | [x64 .zip](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-Windows-x64.zip) · [ARM64 .zip](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-Windows-arm64.zip) | Unzip and run `koshira.exe` without installing |
| **Android (APK)** | [Download Koshira-Android.apk](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-Android.apk) | Tap the `.apk` on Android and allow "Install unknown apps" |
| **Ubuntu Linux (x64)** | [Download Koshira-Ubuntu-x64.tar.gz](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-Ubuntu-x64.tar.gz) | Extract (`tar -xzf Koshira-Ubuntu-x64.tar.gz`) and run `./koshira` |
| **macOS** | [Download Koshira-macOS.zip](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-macOS.zip) | Unzip and drag `Koshira.app` to Applications |
| **iOS** | [Download Koshira-iOS-unsigned.ipa](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-iOS-unsigned.ipa) | Sign with your Apple Developer account (AltStore / Sideloadly / Xcode / TestFlight) |

## Highlights
- **Clean 5-Tab Navigation (`Home` · `Tasks` · `Calendar` · `Focus` · `Settings`):** Focused, uncluttered workspace — **Home** (Live Weather, **Weather + Tasks Morning Briefing** with instant **Speak ↔ Stop** toggle & Quiet-Hour/Silent-DND awareness, and today's overview), **Tasks** (100% Koshira-owned with zero preloaded wizard tasks), **Calendar** (Koshira events + zero-login native Device Calendars + read-only `.ics` feeds), **Focus** (unified **Research Mode** + **Hard Lock Detox** with Auto-Link, 5m/15m breaks, 1-tap reflections & **Android Restricted Settings Guided Helper**), and **Settings**.
- **Zero-Login Calendar Sync + Unified Calendar-to-Task Integration:** On Android, grant calendar permission once in **Settings → Calendar Sync** to toggle Google, Outlook, Exchange, and local phone calendars directly with zero OAuth login, or paste private Google/Outlook `.ics` URLs on any platform. Connected calendar events automatically appear as linked native tasks in Koshira's Task List (with source filters, cross-source deduplication, local completion state that never modifies external events, and a toggle to hide them from Tasks while keeping Schedule intact).
- **Complete Nepali Bikram Sambat (BS) Calendar & Festivals:** Accurate offline AD ↔ BS conversion (`nepali_utils`, BS 1969–2250), **Dual (AD + BS)** / Gregorian-only / Nepali-only views, Nepali Devanagari numerals (`०–९`), BS date pickers for task creation, source-verified 2083 BS Nepali festivals & public holidays (*Nepal Rajpatra*), and opt-in festival reminders.
- **Kokoro v5.1+ (Strict 2 Voices, NPU-First) & Instant Monotonic Stop:** Lightweight base installer using OS/NPU **Device Voice** (`flutter_tts`) by default, plus optional **On-Demand Studio Voice (Kokoro)** with **strictly 2 voices** (`af_heart` Female & `am_michael` Male), **NPU-first providers** (`NNAPI`, `QNN`, `DirectML`, `CoreML`, `CPU` last resort), parallel sentence streaming, **strictly zero silent fallback**, and a monotonic `speechEpoch` cancellation token so pressing **Stop** halts playback immediately and discards in-flight synthesis.
- **SpanishLingo Offline Audio Pipeline for `"Hey Koshira"` (VAD + 1.2s Auto-Stop + Whisper `tiny.en` `int8`):** Adaptive Voice Activity Detection streams 16 kHz audio, auto-stops after ~1.2s of silence, and decodes offline on a background Whisper isolate — paired with 5-prompt voice calibration and a **Mic & Wake Sensitivity Slider** to reject TV/background chatter while respecting Quiet Hours and yielding to phone calls.
- **Android Home-Screen Widgets (Wallpaper Widgets):** Four interactive, light/dark-aware native Android widgets — **Today's Tasks** (one-tap checkboxes + `+` quick-add), **Today's Agenda** (Device + `.ics` events with live `Synced` timestamp), **Research Focus** (live countdown + Start/Pause), and **Hard Lock Detox** (armed/active countdown + Start Lock).
- **Android 13/14/15+ Restricted Settings Guided Helper:** Automatically detects blocked/restricted **Overlay**, **Accessibility**, or **Device Admin** toggles on sideloaded GitHub APKs, walks through **App Info → (⋮) → Allow restricted settings** with one-tap **Open App Info**, and refreshes status live on resume.
- **Frictionless Capture (Zero-App-Open):** Press **`Ctrl+Shift+K`** anywhere on Windows to summon a sleek floating Quick-Add popup without raising the main window, plus a one-tap **Voice-to-Task Dump** mic button in Quick Add.
- **Fixed Android In-App Updater APK Installer & OEM Battery-Kill Guard:** In-app GitHub Releases updater downloads ABI-matched APKs into `FileProvider`-backed cache, verifies byte-size & ZIP integrity, guides Android's **Install unknown apps** toggle with automatic resume continuation, and installs via `content://` URI. Includes a guided **OEM Battery-Kill Guard** (Pixel, Samsung, Xiaomi, OnePlus) and **One-Tap Local Snapshot** JSON backup/restore.
- **Morning Briefing Notification & Smart Alarms (`Settings → Morning Briefing & Alarm Settings`):** Configure **wake-up time**, **briefing time**, and **days of operation** to receive (and optionally hear) **today's live weather and today's to-do list/tasks only** (Quiet-Hour & Silent/DND aware).
- **6 Notification Types & Actions:** Supports **Task reminders**, **Meeting reminders**, **Habit reminders**, **Focus session start reminders**, **Morning briefing notifications**, and **Daily planning reminders** — complete with **Snooze**, **Mark Complete**, **Reschedule**, and **Quiet Hours**.
- **Minimal Permissions & Strict On-Demand Microphone:** On first run, requests only genuinely required productivity permissions (*Notifications*, *Reminder Scheduling*, *Alarm Scheduling*) with clear explanations. **Microphone is never requested automatically** — it is only requested on-demand if you explicitly enable Voice Activation / Wake Phrases. Never requests full file system access or broad storage permissions.
- **Privacy-First Local-First Architecture:** Zero developer-controlled cloud databases, zero central servers, zero telemetry, and no hosted public web instances. Your calendars, tasks, and Drive backups stay strictly inside your own Google/Microsoft accounts (plus local JSON export/import). See [PRIVACY.md](PRIVACY.md).
- **One-Click Sign In with Google (Zero Manual Configuration):** Click **"Sign In with Google"** to authenticate immediately using embedded production OAuth credentials—users are never asked for an OAuth Client ID.
- **GitHub Releases-Only Application Update Manager (`Settings → Updates`):** Checks only public GitHub Releases version metadata and assets (*Check on startup / Daily / Weekly / Monthly / Manual only*) with *Release Notes*, *Changelog*, *Skip Version*, and *Remind Me Later*.
- **AI-Assisted Focus Mode & Habit Streaks:** Switch between **Pomodoro Mode (25m)** and **Deep Work Blocks (50m / 90m)** with **Notification Suppression**, automatic **Break Reminders**, **7-day Habit Streaks**, and live **Task Completion Tracking**.
- **Clean Workspace & Interactive 7-Slide Product Tour:** New users start with zero example clutter—guided by a swipeable purple-themed Product Tour and an 8-step Setup Wizard.
- **MS To Do–Style Task Power + Smart To-Do Wizards & Advanced Recurrence:** Smart lists (**My Day**, **Important**, **Planned**, **From Outlook & Google**), expandable subtasks, natural-language quick-add, and flexible custom recurrence rules.
- **Unified Outlook + Google Calendar Sync:** Real **Google Calendar v3 / Google Tasks** and **Microsoft Graph** sync, plus `.ics` import and custom calendar colors.

## Connecting Your Google & Microsoft Accounts
1. **Google (Calendar, Tasks & Drive Backups):** Simply click **Sign In with Google** on the Welcome screen, in **Profile**, or under **Settings → Sync**. Google opens in your browser, you approve access, and you return straight to Koshira—zero manual configuration required. All data stays strictly in your own Google account.
2. **Microsoft Outlook & To Do:** Register a public client app in [Microsoft Entra / Azure Portal](https://portal.azure.com/), add `http://127.0.0.1` as a Mobile & Desktop redirect URI, grant `Calendars.Read` and `Tasks.Read` delegated permissions, paste the Application Client ID in **Koshira → Settings → Sync**, and click **Sign in with Microsoft**.

*(Maintainers building custom forks can see [docs/GOOGLE_OAUTH_ALL_PLATFORMS.md](docs/GOOGLE_OAUTH_ALL_PLATFORMS.md).)*

## License, Anti-Theft & Security
- **License:** [GNU General Public License v3.0 (GPL-3.0)](LICENSE) — Free to download and use directly from GitHub. Copyright belongs to **Utsav Siwakoti**.
- **Branding & Store Notice:** See [NOTICE](NOTICE) — The **Koshira** name and stylized purple "K" checkmark icons are reserved.
- **Privacy Policy:** [PRIVACY.md](PRIVACY.md)
- **Build Verification:** Every release includes `SHA256SUMS.txt` ([SECURITY.md](SECURITY.md))
- **Windows SmartScreen / Code Signing:** See [docs/WINDOWS_SIGNING_AND_STORE.md](docs/WINDOWS_SIGNING_AND_STORE.md).

## Local Development & Releasing New Versions
```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

To automatically build and publish a new release on GitHub:
```bash
git tag v5.3.0
git push origin v5.3.0
```
