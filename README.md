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
- **Android Home-Screen Widgets (Wallpaper Widgets):** Four interactive, light/dark-aware native Android widgets — **Today's Tasks** (one-tap checkboxes + `+` quick-add), **Today's Agenda** (Google + Outlook events), **Research Focus** (live countdown + Start/Pause), and **Hard Lock Detox** (armed/active countdown + Start Lock).
- **Kokoro v5.1 — Strict 2 Voices, NPU-First Acceleration & Sentence Streaming:** Lightweight base installer using your OS/NPU natural **Device Voice** (`flutter_tts`) by default, plus optional **On-Demand Studio Voice (Kokoro)** with **strictly 2 voices** (`af_heart` Female & `am_michael` Male), **NPU-first execution providers** (`NNAPI` on Pixel Tensor, `QNN`/`NNAPI` on Snapdragon Android, `QNN`/`DirectML` on Snapdragon X Elite Windows, `CoreML` on Apple Neural Engine, `CPU` last resort), `"hi"` startup warmup, parallel sentence-level streaming for Morning Briefings, live backend diagnostics, and **strictly zero silent fallback**.
- **Hands-Free Wake Word (`"Hey Koshira"`) & Offline Voice Commands:** Opt-in, 100% on-device wake phrase listener (with custom phrase support, transparent Android foreground notification, phone-call yield, and Quiet-Hour respect) supporting local offline commands to add/complete tasks, start Focus/Research or Hard Lock Detox, check next task, or read your Morning Briefing.
- **Frictionless Capture (Zero-App-Open):** Press **`Ctrl+Shift+K`** anywhere on Windows to summon a sleek floating Quick-Add popup without raising the main window, plus a one-tap **Voice-to-Task Dump** mic button in Quick Add.
- **Clean 4-Tab Navigation (`Home` · `Tasks` · `Focus` · `Settings`):** Radically decluttered workspace — **Home** (Live Weather, **Morning Briefing 2.0** with instant Play, Quiet-Hour/Silent-DND awareness & actionable `Start Top Task` / `Reschedule Overdue` / `Start Focus` chips), **Tasks**, **Focus** (unified **Research Mode** + **Hard Lock Detox** side by side with **Auto-Link to Detox**, **5m/15m Adaptive Breaks**, **1-Tap Session Reflections** & Peak Focus Hours), and **Settings**.
- **Fixed Android In-App Updater APK Installer & OEM Battery-Kill Guard:** In-app GitHub Releases updater downloads ABI-matched APKs into `FileProvider`-backed cache, verifies byte-size & ZIP integrity, guides the user through Android's **Install unknown apps** toggle with automatic resume continuation, and installs via `content://` URI. Includes a guided **OEM Battery-Kill Guard** (Pixel, Samsung, Xiaomi, OnePlus) and **One-Tap Local Snapshot** JSON backup/restore.
- **Morning Briefing Notification & Smart Alarms (`Settings → Morning Briefing & Alarm Settings`):** Configure **wake-up time**, **briefing time**, and **days of operation** to receive (and optionally hear) today's weather, meetings, tasks, high-priority reminders, habit reminders, focus suggestions, and pending/overdue task counts.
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
git tag v5.1.0
git push origin v5.1.0
```
