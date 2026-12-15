# Koshira Privacy Policy & Privacy-First Architecture

**Effective Date:** December 15, 2026  
**Publisher:** Utsav Siwakoti (`https://github.com/siwakotiutsav/koshira`)

**Koshira** is built on a **local-first, privacy-first architecture** with zero developer-controlled servers or databases. Koshira operates strictly as a client application—your productivity data always stays under your ownership.

## Core Privacy Commitments
- **No Koshira cloud database.**
- **No developer-controlled calendar, task, reminder, or productivity storage.**
- **No public hosted web application instances** (no hosting on GitHub Pages, personal websites, or third-party servers).
- **Your Google Calendar, Google Tasks, and Google Drive backups stay strictly in your own Google account.**
- **Your Microsoft Outlook Calendar and To Do data stay strictly in your own Microsoft account.**
- **Your local backups stay strictly in your own chosen storage provider** (exported local JSON backups or your own Google Drive `appDataFolder`).
- **The developer never automatically receives, collects, stores, tracks, or accesses any user productivity data.**

## 1. Local-First Data Storage
Tasks, subtasks, custom projects/lists, alarms, habits, focus history, theme preferences, and voice/briefing settings are stored locally on your device. You can export or import your own local JSON backup anytime from **Settings → Privacy-First Local Architecture**.

## 2. Optional Google Sign-In & User-Owned Sync
If you optionally sign in with Google:
- **Profile (`openid email profile`):** Used only locally inside Koshira to display your name/avatar and personalize your Morning Voice Briefing.
- **Google Drive App Data (`drive.appdata`):** Used strictly to sync your private backup file inside *your own* Google Drive. Koshira cannot see any other files in your Drive, and no developer server ever proxies or touches your backup.
- **Google Calendar & Tasks (`calendar.readonly`, `tasks.readonly`):** Communicates directly from your device to Google APIs to show your events and tasks inside Koshira. Adheres to the [Google API Services User Data Policy](https://developers.google.com/terms/api-services-user-data-policy), including Limited Use requirements.

## 3. Optional Microsoft Outlook Calendar & To Do Sync
If you optionally connect a Microsoft account, Koshira communicates directly from your device with Microsoft Graph (`Calendars.Read`, `Tasks.Read`, `User.Read`).

## 4. Weather Forecast Data
Koshira queries [Open-Meteo](https://open-meteo.com/) directly using only the city coordinates you choose to display local weather forecasts. No personal identifiers are transmitted.

## 5. Application Updates (GitHub Releases Only)
Update checks query only public GitHub Releases metadata (`api.github.com/repos/siwakotiutsav/koshira/releases`) for version numbers and release assets.
- **No telemetry** is sent.
- **No user account** is required.
- **No central application server** is used.
- You can set update frequency to *Check on startup*, *Daily*, *Weekly*, *Monthly*, or *Manual only* (disabling automatic checks completely).

## 6. Deleting Your Data
Sign out anytime from **Profile → Sign Out**, revoke app access from your Google or Microsoft account security settings, and uninstall Koshira to remove all local device data.

## 7. Contact
For privacy questions, open an issue at https://github.com/siwakotiutsav/koshira/issues.
