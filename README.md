<p align="center">
  <img src="assets/store/koshira_rounded_512.png" alt="Koshira Icon" width="112" height="112" />
</p>

# Koshira

**Daily Todo & AI Companion** · *Plan. Focus. Achieve.* · *Your AI Productivity Companion.*

**Koshira** is a privacy-first, local-first purple-themed cross-platform Daily Todo, Unified Calendar, Focus Mode, AI Productivity Orchestrator, Live Weather, and Natural Voice Assistant built with Flutter for **Windows, Android, iOS, Linux, and macOS**.

## Download Koshira (Latest GitHub Release)

Visit the [GitHub Releases Page](https://github.com/siwakotiutsav/koshira/releases/latest) or download directly for your platform:

| Platform | Direct Download | How to Install |
| :--- | :--- | :--- |
| **Windows ARM64 (Installer)** | [Download Koshira-Setup-Windows-arm64.exe](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-Setup-Windows-arm64.exe) | Traditional Windows installer (`Program Files`, Start Menu, optional Desktop shortcut & Uninstaller) for Snapdragon/ARM64 PCs |
| **Windows x64 (Installer)** | [Download Koshira-Setup-Windows-x64.exe](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-Setup-Windows-x64.exe) | Traditional Windows installer for Intel / AMD PCs |
| **Windows MSIX (Store-Ready)** | [x64 .msix](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-Windows-x64.msix) · [ARM64 .msix](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-Windows-arm64.msix) | Microsoft Store / MSIX package format |
| **Windows Portable ZIP** | [x64 .zip](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-Windows-x64.zip) · [ARM64 .zip](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-Windows-arm64.zip) | Unzip and run Koshira without installing |
| **Android (APK)** | [Download Koshira-Android.apk](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-Android.apk) | Tap the `.apk` on Android and allow "Install unknown apps" |
| **Ubuntu Linux (x64)** | [Download Koshira-Ubuntu-x64.tar.gz](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-Ubuntu-x64.tar.gz) | Extract (`tar -xzf Koshira-Ubuntu-x64.tar.gz`) and run `./auraday` *(install `speech-dispatcher` or `espeak-ng` for voice briefing)* |
| **macOS** | [Download Koshira-macOS.zip](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-macOS.zip) | Unzip, drag Koshira to Applications (right-click → Open on first launch) |
| **iOS** | [Download Koshira-iOS-unsigned.ipa](https://github.com/siwakotiutsav/koshira/releases/latest/download/Koshira-iOS-unsigned.ipa) | Sign with your Apple Developer account (AltStore / Sideloadly / Xcode / TestFlight) |

## Highlights
- **Privacy-First Local-First Architecture:** Koshira acts purely as a client application. Zero developer-controlled cloud databases, zero central servers, zero telemetry, and no hosted public web instances. Your calendars, tasks, and backups stay strictly in your own Google or Microsoft accounts (or local JSON backups). See [PRIVACY.md](PRIVACY.md).
- **One-Click Sign In with Google (Zero Manual Configuration):** Click **"Sign In with Google"** to authenticate immediately—no OAuth Client IDs or developer setup required. Sync your **Google Calendar**, **Google Tasks**, and private **Google Drive `appDataFolder` backups** directly across **Windows, Android, iOS, macOS & Ubuntu**, with full offline guest mode also supported.
- **GitHub Releases-Only Application Update Manager (`Settings → Updates`):** Checks only public GitHub Releases version metadata and assets—no telemetry, no user account, and no central server—with configurable frequency (*Check on startup / Daily / Weekly / Monthly / Manual only*), Release Notes, Changelog, *Skip Version*, *Remind Me Later*, and platform installer downloads.
- **AI Productivity Orchestrator:** Action-first AI focused strictly on schedule planning, time blocking, focus sessions, task management, habit tracking, deadline management, and calendar optimization (*"Plan my week"*, *"What's most important today?"*, *"Move low priority tasks"*, *"Generate focus blocks"*, *"Prepare for my deadline"*) with one-tap execution.
- **AI-Assisted Focus Mode:** Switch between **Pomodoro Mode (25m)** and **Deep Work Blocks (50m / 90m)** with **Notification Suppression**, automatic **Break Reminders**, **AI Focus recommendations**, and live **Task Completion Tracking**.
- **Wake Word Support (`Hey Aura`, `Aura`, Custom Phrases):** Hands-free **Wake Word → Listen → Execute → Confirm** voice pipeline (e.g., *"Hey Aura, remind me to submit my paper Friday."* → *"Done. Reminder created for Friday."*), customizable with your own wake phrases in Voice Studio.
- **Clean Workspace & Interactive 7-Slide Product Tour:** New users start with zero example clutter—no pre-created tasks, habits, projects, reminders, or calendar entries—guided instead by a modern purple-themed, swipeable Product Tour across desktop and mobile that can be skipped or replayed anytime from **Settings**.
- **Native OS Premium Voice & Profiles (Sita, Rabina, Utsav, Ram):** Uses your device's highest-quality native voice out of the box with zero extra downloads—**Google Speech / Gemini** (Android), **Apple Siri** (iOS/macOS), **Windows Neural Voices** (Windows), and **System TTS** (Linux)—respecting OS accessibility settings, with optional **Kokoro → Piper** fallback only if native voices are unavailable ([docs/NATURAL_VOICE_SETUP.md](docs/NATURAL_VOICE_SETUP.md)).
- **Spoken Voice Assistant & AI Voice Integration:** Speak commands like *"Create a task to finish my physics report tomorrow"*, *"Remind me to call Rabina at 6 PM"*, *"Move my dentist appointment to Friday"*, or *"Plan my week"*—with Text-Only vs Voice-Enabled AI modes and **Local Only / Hybrid / Cloud Enhanced** privacy modes.
- **Dynamic Purple Atmosphere:** Shifts smoothly across *Dawn Lavender*, *Royal Violet*, *Twilight Orchid*, and *Midnight Amethyst* (plus full Light & Dark modes) with `Plus Jakarta Sans` + `Inter` typography.
- **Morning Voice Briefing Alarm:** Wake up to a gentle alarm with optional **Math Puzzle** or **Purple Sequence Tap** wake-up challenges, then automatically hear *"Good morning..."*, today's live weather + umbrella/coat tip, your Outlook & Google Calendar highlights, and today's to-do items.
- **MS To Do–Style Task Power + To-Do Wizards:**
  - Smart lists (**My Day**, **Important**, **Planned**, **From Outlook & Google**, plus custom lists)
  - Expandable tickable **Subtasks** with live progress bars
  - Interactive 4-step **To-Do Wizards** (*Project Kickoff*, *Morning Power Routine*, *Deep Study Sprint*, *Travel Packing*, or *Blank Custom Wizard*)
  - **Natural-Language Quick-Add** (e.g., `"Gym tomorrow 7am !high #Health every day"`)
- **Unified Outlook + Google Calendar Sync:**
  - Real **Google Calendar v3 / Google Tasks** and **Microsoft Graph (Outlook Calendar / MS To Do)** OAuth 2.0 PKCE integration
  - Built-in **Calendar Setup Wizard** with `.ics` file import, custom calendar colors, and sync diagnostics
- **Live Weather (Open-Meteo):** Free real-time weather & hourly forecast for any city worldwide (zero API key needed) + weather-aware outfit/umbrella advice.
- **Built-In Pomodoro Focus Timer & Habit Streaks:** Link any task to a focus session, track 7-day habit streaks, and watch your daily completion ring fill up.

## Connecting Your Google & Microsoft Accounts
1. **Google (Calendar, Tasks & Drive Backups):** Simply click **Sign In with Google** on the Welcome screen, in **Profile**, or under **Settings → Sync**. Google opens in your browser, you approve access, and you return straight to Koshira—zero manual configuration needed. All data remains in your own Google account.
2. **Microsoft Outlook & To Do:** Register a public client app in [Microsoft Entra / Azure Portal](https://portal.azure.com/), add `http://127.0.0.1` as a Mobile & Desktop redirect URI, grant `Calendars.Read` and `Tasks.Read` delegated permissions, paste the Application Client ID in **Koshira → Settings → Sync**, and click **Sign in with Microsoft**.

*(Maintainers building custom forks can see [docs/GOOGLE_OAUTH_ALL_PLATFORMS.md](docs/GOOGLE_OAUTH_ALL_PLATFORMS.md) for CI/CD environment variable details.)*

## License, Anti-Theft & Security
- **License:** [GNU General Public License v3.0 (GPL-3.0)](LICENSE) — Free to download and use directly from GitHub. Copyright belongs to **Utsav Siwakoti**. Under GPL-3.0, it is unlawful to copy this work into closed-source/proprietary apps or strip author copyright notices; any derivative work must also remain open-source under GPL-3.0.
- **Branding & Store Notice:** See [NOTICE](NOTICE) — The **Koshira** name and its stylized purple "K" checkmark icons (`assets/icon/koshira_icon.png` / `assets/icon/koshira_icon_light.png`) are reserved; re-uploading or impersonating Koshira on Google Play or other app stores is prohibited.
- **Privacy Policy:** [PRIVACY.md](PRIVACY.md)
- **Build Verification:** Every release includes `SHA256SUMS.txt` ([SECURITY.md](SECURITY.md))
- **Windows SmartScreen / Code Signing:** Unsigned GitHub `.exe` downloads trigger Windows Defender SmartScreen until signed with an Authenticode certificate or distributed via the Microsoft Store. See [docs/WINDOWS_SIGNING_AND_STORE.md](docs/WINDOWS_SIGNING_AND_STORE.md).

## Local Development & Releasing New Versions
```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

To automatically build and publish a new release for all 5 platforms on GitHub:
```bash
git tag v2.8.0
git push origin v2.8.0
```
