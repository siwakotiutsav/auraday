# Koshira Privacy Policy

**Effective Date:** December 14, 2026  
**Publisher:** Utsav Siwakoti (`https://github.com/siwakotiutsav/auraday`)

Koshira *(formerly AuraDay)* is designed with a privacy-first, zero-third-party-backend architecture.

## 1. Data Stored Locally on Your Device
Tasks, subtasks, custom lists, alarms, habits, theme preferences, and morning briefing settings are stored locally on your device using platform standard preferences storage.

## 2. Optional Google (Gmail) Sign-In & Google Drive Sync
If you choose to sign in with Google:
- **Profile (`openid email profile`):** Used only to display your name, email address, and avatar inside AuraDay and personalize your Morning Voice Briefing greeting.
- **Google Drive App Data (`drive.appdata`):** Used strictly to store and sync your own private `auraday_cloud_state.json` backup across your devices. AuraDay cannot see or access any other files in your Google Drive.
- **Google Calendar & Tasks (`calendar.readonly`, `tasks.readonly`):** Used strictly to display your events and scheduled to-dos inside AuraDay.
- AuraDay does **not** run any intermediary backend server and never sells, shares, or transfers your Google user data to third parties. Its use of information received from Google APIs adheres to the [Google API Services User Data Policy](https://developers.google.com/terms/api-services-user-data-policy), including Limited Use requirements.

## 3. Optional Microsoft Outlook Calendar & To Do Sync
If you connect a Microsoft account, AuraDay communicates directly with Microsoft Graph (`Calendars.Read`, `Tasks.Read`, `User.Read`) from your device to display your Outlook schedule and tasks.

## 4. Weather Forecast Data
AuraDay queries [Open-Meteo](https://open-meteo.com/) directly using only the city coordinates you select to display local weather forecasts and clothing/umbrella tips. No personal identifiers are sent.

## 5. Deleting Your Data
You can sign out at any time from **Profile → Sign Out**, revoke AuraDay access from your Google Account or Microsoft Account permissions page, and uninstall AuraDay to remove local data.

## 6. Contact
For privacy questions or requests, open an issue at https://github.com/siwakotiutsav/auraday/issues.
