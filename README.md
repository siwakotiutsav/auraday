# AuraDay

**AuraDay** is a modern, purple-themed cross-platform Calendar, To-Do Wizard, Live Weather, and Voice Morning Briefing Alarm app built with Flutter for **Android, iOS, Windows, macOS, and Ubuntu Linux**.

## Highlights
- **Dynamic Purple Atmosphere:** Shifts smoothly across *Dawn Lavender*, *Royal Violet*, *Twilight Orchid*, and *Midnight Amethyst* (plus full Light & Dark modes) with `Plus Jakarta Sans` + `Inter` typography.
- **Morning Voice Briefing Alarm:** Wake up to a gentle alarm with optional **Math Puzzle** or **Purple Sequence Tap** wake-up challenges, then automatically hear *"Good morning..."*, today's live weather + umbrella/coat tip, your Outlook & Google Calendar highlights, and today's to-do items.
- **MS To Do–Style Task Power + To-Do Wizards:**
  - Smart lists (**My Day**, **Important**, **Planned**, **From Outlook & Google**, plus custom lists)
  - Expandable tickable **Subtasks** with live progress bars
  - Interactive 4-step **To-Do Wizards** (*Project Kickoff*, *Morning Power Routine*, *Deep Study Sprint*, *Travel Packing*, or *Blank Custom Wizard*)
  - **Natural-Language Quick-Add** (e.g., `"Gym tomorrow 7am !high #Health every day"`)
- **Unified Outlook + Google Calendar Sync:**
  - Real **Google Calendar v3 / Google Tasks** and **Microsoft Graph (Outlook Calendar / MS To Do)** OAuth 2.0 PKCE integration
  - Built-in **Demo Mode** so every feature works right away before adding API client IDs
- **Live Weather (Open-Meteo):** Free real-time weather & hourly forecast for any city worldwide (zero API key needed) + weather-aware outfit/umbrella advice.
- **Built-In Pomodoro Focus Timer & Habit Streaks:** Link any task to a focus session, track 7-day habit streaks, and watch your daily completion ring fill up.

## Downloads (GitHub Releases)
Push a version tag (e.g. `git tag v1.0.0 && git push origin v1.0.0`) and the included GitHub Actions workflow (`.github/workflows/build-and-release.yml`) automatically builds and attaches installers/packages for all 5 platforms to your GitHub Release:
- **Android:** `AuraDay-Android.apk` (direct install) & `AuraDay-Android-PlayStore.aab` (Google Play)
- **Windows:** `AuraDay-Windows-x64.zip`
- **Ubuntu Linux:** `AuraDay-Ubuntu-x64.tar.gz` *(install `speech-dispatcher` or `espeak-ng` for native voice briefing on Linux)*
- **macOS:** `AuraDay-macOS.zip`
- **iOS:** `AuraDay-iOS-unsigned.ipa` (ready for Xcode/App Store signing)

## Connecting Real Google & Outlook Accounts
1. **Google Calendar & Tasks:** Create an OAuth 2.0 Desktop/Mobile Client ID in [Google Cloud Console](https://console.cloud.google.com/), enable **Google Calendar API** and **Google Tasks API**, paste the Client ID in **AuraDay → Sync**, and click **Sign in with Google**.
2. **Microsoft Outlook & To Do:** Register a public client app in [Microsoft Entra / Azure Portal](https://portal.azure.com/), add `http://127.0.0.1` as a Mobile & Desktop redirect URI, grant `Calendars.Read` and `Tasks.Read` delegated permissions, paste the Application Client ID in **AuraDay → Sync**, and click **Sign in with Microsoft**.

## Local Development
```bash
flutter pub get
flutter analyze
flutter test
flutter run
```
