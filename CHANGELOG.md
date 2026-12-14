# Changelog

All notable changes to **AuraDay** are documented here.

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
