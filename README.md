<p align="center">
  <img src="assets/store/koshira_rounded_512.png" alt="Koshira Icon" width="112" height="112" />
</p>

# Koshira

**Daily Todo & AI Companion** · *Plan. Focus. Achieve.* · *Your AI Productivity Companion.*

**Koshira** is a privacy-first, local-first cross-platform **Daily Todo Manager**, **Koshira Productivity Assistant**, **Unified Calendar & Nepali Patro Coordinator**, **True-Black AMOLED Research Mode**, and **Morning Briefing** app built with Flutter for **Windows, Android, iOS, Linux, and macOS**.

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
- **Clean 5-Tab Navigation (`Home` · `Tasks` · `Calendar` · `Research` · `Settings`):** Focused, uncluttered workspace — **Home** (Live Weather, **Weather + Tasks Morning Briefing** with instant **Speak ↔ Stop** toggle, dismissible Sync onboarding banner, and today's overview), **Tasks** (100% Koshira-owned with zero preloaded wizard tasks), **Calendar** (authentic **Nepali Patro** grid + zero-login native Device Calendars + read-only `.ics` feeds), **Research** (true-black **AMOLED Research Mode** + **Hard Lock Detox** with Auto-Link, 5m/15m breaks, 1-tap reflections & **Android Restricted Settings Guided Helper**), and **Settings**.
- **Color & Appearance Overhaul (Inspired by `siwakotiutsav.com.np`):** Choose **Classic (Light)**, **Dark**, or **Follow System** plus 10 curated palettes (**Classic**, **Imperial**, **Prism**, **Nebula**, **Forest**, **Ember**, **Arctic**, **Amber**, **Aurora**, and **Sakura**) with **live swatch preview cards** showing primary, accent, background, and text contrast (`Aa`) before applying.
- **True-Black AMOLED Research Mode:** Fullscreen Research Mode renders on pure `#000000` with dim low-opacity typography, auto-fades controls after **5 seconds of inactivity** (tap anywhere to reveal), and applies **subtle periodic pixel-shifting** to prevent OLED burn-in.
- **Privacy-First Local & File Sync (Zero Google Sign-In Required):** Removed Google Sign-In / OAuth login walls completely. Sync privately via **Same-Wi-Fi Auto-Sync** (mDNS local discovery + one-time **QR code / 6-digit PIN** pairing + OS secure key storage + authenticated-encrypted payloads + automatic rejection of unpaired devices + UUID/timestamp merge) and/or a **OneDrive / Shared Folder Sync File** (`koshira-sync.json`) with continuous watching, **atomic temp+rename writes**, last-synced status, and manual **Sync Now**.
- **Authentic Nepali Bikram Sambat (Patro) Calendar & Festivals:** Crisp Patro grid borders, BS month/year prominently alongside AD, bold centered high-contrast primary dates with smaller corner secondary dates, traditional muted-red accents for **Saturdays (`शनिवार`)** and **Nepal Rajpatra** public holidays/festivals, accurate offline AD ↔ BS conversion (`nepali_utils`, BS 1969–2250), Nepali Devanagari numerals (`०–९`), BS date pickers, and opt-in festival reminders.
- **Kokoro v5.1+ (Strict 2 Voices, NPU-First) & Instant Monotonic Stop:** Lightweight base installer using OS/NPU **Device Voice** (`flutter_tts`) by default, plus optional **On-Demand Studio Voice (Kokoro)** with **strictly 2 voices** (`af_heart` Female & `am_michael` Male), **NPU-first providers** (`NNAPI`, `QNN`, `DirectML`, `CoreML`, `CPU` last resort), parallel sentence streaming, **strictly zero silent fallback**, and a monotonic `speechEpoch` cancellation token so pressing **Stop** halts playback immediately and discards in-flight synthesis.
- **SpanishLingo Offline Audio Pipeline for `"Hey Koshira"` (VAD + 1.2s Auto-Stop + Whisper `tiny.en` `int8`):** Adaptive Voice Activity Detection streams 16 kHz audio, auto-stops after ~1.2s of silence, and decodes offline on a background Whisper isolate — paired with 5-prompt voice calibration and a **Mic & Wake Sensitivity Slider** to reject TV/background chatter while respecting Quiet Hours and yielding to phone calls.
- **Android Home-Screen Widgets (Wallpaper Widgets):** Four interactive, light/dark-aware native Android widgets — **Today's Tasks** (one-tap checkboxes + `+` quick-add), **Today's Agenda** (Device + `.ics` events with live `Synced` timestamp), **Research Focus** (live countdown + Start/Pause), and **Hard Lock Detox** (armed/active countdown + Start Lock).
- **Android 13/14/15+ Restricted Settings Guided Helper:** Automatically detects blocked/restricted **Overlay**, **Accessibility**, or **Device Admin** toggles on sideloaded GitHub APKs, walks through **App Info → (⋮) → Allow restricted settings** with one-tap **Open App Info**, and refreshes status live on resume.
- **Frictionless Capture (Zero-App-Open):** Press **`Ctrl+Shift+K`** anywhere on Windows to summon a sleek floating Quick-Add popup without raising the main window, plus a one-tap **Voice-to-Task Dump** mic button in Quick Add.
- **Fixed Android In-App Updater APK Installer & OEM Battery-Kill Guard:** In-app GitHub Releases updater downloads ABI-matched APKs into `FileProvider`-backed cache, verifies byte-size & ZIP integrity, guides Android's **Install unknown apps** toggle with automatic resume continuation, and installs via `content://` URI. Includes a guided **OEM Battery-Kill Guard** (Pixel, Samsung, Xiaomi, OnePlus) and **One-Tap Local Snapshot** JSON backup/restore.
- **Morning Briefing Notification & Smart Alarms (`Settings → Morning Briefing & Alarm Settings`):** Configure **wake-up time**, **briefing time**, and **days of operation** to receive (and optionally hear) **today's live weather and today's to-do list/tasks only** (Quiet-Hour & Silent/DND aware).
- **6 Notification Types & Actions:** Supports **Task reminders**, **Meeting reminders**, **Habit reminders**, **Focus session start reminders**, **Morning briefing notifications**, and **Daily planning reminders** — complete with **Snooze**, **Mark Complete**, **Reschedule**, and **Quiet Hours**.
- **Minimal Permissions & Strict On-Demand Microphone:** On first run, requests only genuinely required productivity permissions (*Notifications*, *Reminder Scheduling*, *Alarm Scheduling*) with clear explanations. **Microphone is never requested automatically** — it is only requested on-demand if you explicitly enable Voice Activation / Wake Phrases. Never requests full file system access or broad storage permissions.
- **Privacy-First Local-First Architecture:** Zero developer-controlled cloud databases, zero central servers, zero telemetry, zero Google/cloud login required, and no hosted public web instances. See [PRIVACY.md](PRIVACY.md).
- **GitHub Releases-Only Application Update Manager (`Settings → Updates`):** Checks only public GitHub Releases version metadata and assets (*Check on startup / Daily / Weekly / Monthly / Manual only*) with *Release Notes*, *Changelog*, *Skip Version*, and *Remind Me Later*.
- **Clean Workspace & Interactive 7-Slide Product Tour:** New users start with zero example clutter—guided by a swipeable Product Tour and Setup Wizard.
- **MS To Do–Style Task Power + Smart To-Do Wizards & Advanced Recurrence:** Smart lists (**My Day**, **Important**, **Planned**, **Calendar Events**), expandable subtasks, natural-language quick-add, and flexible custom recurrence rules.

## Privacy-First Sync Across Devices
1. **Same-Wi-Fi Auto-Sync:** Open **Settings → Sync** on both devices, tap **Show QR / 6-Digit PIN** on one device and **Enter PIN / QR** on the other. Koshira exchanges a 256-bit shared secret stored in OS secure storage, encrypts all LAN sync payloads, automatically rejects unpaired devices, and merges changes by UUID/timestamp whenever paired devices share Wi-Fi.
2. **OneDrive / Shared Folder Sync File:** Open **Settings → Sync** and link a single `koshira-sync.json` file inside your local OneDrive (or Dropbox/Syncthing) folder. Koshira watches for updates continuously and performs atomic temp-file-and-rename writes so sync files never corrupt.
3. **Zero-Login Calendars:** Connect Android Phone Calendars directly or paste private Google Calendar / Outlook `.ics` URLs in **Settings → Calendar Sync** — events automatically appear in both **Calendar** and **Tasks**.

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
git tag v5.4.0
git push origin v5.4.0
```
