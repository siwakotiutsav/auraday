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
- **Clean Navigation & Single-Scrolling Focus Productivity Center:** Uncluttered **My Day · To-Do · Calendar · AI · Focus · Settings** tabs with clean two-row headers on Todo and Calendar, an assistant-first **Ask Koshira...** AI screen, and a single-scrolling **Focus** dashboard (**Focus Sessions → Research Mode → Detox Mode → Statistics → History**) with zero sub-tab clutter.
- **Fullscreen Focus & Research + Minimized Floating Timer:** Starting a Focus or Research session launches an immersive fullscreen view with active timer, task/project, goals, and checkable research milestones — minimizing seamlessly into an always-visible floating timer bubble.
- **Detox Mode Anti-Distraction Enforcement:** Pick real installed applications directly from your device and add websites manually, then enforce focus with **Soft Block Mode** (10-second mindful countdown + motivational coaching) or **Hard Block Mode** (firm, supportive fullscreen lock showing remaining time, goal, and active session).
- **Koshira Productivity Assistant (Personal Executive Assistant, Not a Generic Chatbot):** Directly controls your **Tasks** (create, edit, complete, delete, reschedule, prioritize, show overdue), **Calendar** (create/update events, suggest scheduling, review schedule, summarize tomorrow), **Reminders** (create, modify, complete), **Habits** (create, track, pause/resume, improve), **Focus** (create sessions, deep work blocks, protect focus time), and **Research** (create research tasks, plan structured milestones, track progress). Supports **Google Gemini Free Tier** (default), **OpenRouter (:free)**, **OpenAI**, **Ollama**, and **Local NPU / Foundry Local** (Snapdragon X Elite / Copilot+ PCs) — see [docs/AI_PROVIDERS.md](docs/AI_PROVIDERS.md).
- **Device/System Voice + Built-In Kokoro Offline Voices (`af_heart` & `am_michael`):** Keeps **Device/System Voice** as default and bundles an in-process **`sherpa-onnx` Kokoro neural TTS engine** (`Koshira Female Voice (af_heart)` and `Koshira Male Voice (am_michael)`, 24 kHz) with zero extra downloads — loading lazily in a background isolate only during speech and releasing resources immediately when idle — across AI Responses, Morning Briefings, Task & Meeting Reminders, Focus Notifications, Research Updates, and Detox Messages. Plus strictly optional voice activation (`Hey Koshira`) in **Settings → Voice & Wake Word Settings**.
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
git tag v4.1.5
git push origin v4.1.5
```
