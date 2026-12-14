# Google OAuth & Sign-In Configuration Guide (All Platforms)

AuraDay uses **OAuth 2.0 with PKCE** to authenticate users with their Gmail account, sync **Google Calendar** and **Google Tasks**, and privately sync cross-device data via Google Drive's hidden `appDataFolder`.

---

## 1. Enable Required APIs in Google Cloud Console
1. Open [Google Cloud Console](https://console.cloud.google.com/) and create/select your **AuraDay** project.
2. Go to **APIs & Services → Library** and enable:
   - **Google Calendar API**
   - **Google Tasks API**
   - **Google Drive API** *(for hidden `appDataFolder` multi-device sync)*
3. Configure **APIs & Services → OAuth consent screen**:
   - User Type: **External**
   - App Name: `AuraDay`
   - Privacy Policy URL: `https://github.com/siwakotiutsav/auraday/blob/main/PRIVACY.md`
   - Required Scopes:
     - `openid`
     - `email`
     - `profile`
     - `https://www.googleapis.com/auth/drive.appdata`
     - `https://www.googleapis.com/auth/calendar.readonly`
     - `https://www.googleapis.com/auth/tasks.readonly`

---

## 2. Create OAuth Credentials per Platform

| Platform | Google Cloud Credential Type | Required Redirect URI / Identifier | Environment Variable (`--dart-define`) |
| :--- | :--- | :--- | :--- |
| **Windows / macOS / Linux** | **Desktop app** | `http://127.0.0.1` *(automatic loopback port)* | `GOOGLE_CLIENT_ID_DESKTOP` (or `GOOGLE_CLIENT_ID`) + `GOOGLE_CLIENT_SECRET` |
| **Android** | **Android** | Package `com.auraday.auraday` + SHA-1 fingerprint + scheme `com.auraday.app:/oauthredirect` | `GOOGLE_CLIENT_ID_ANDROID` |
| **iOS** | **iOS** | Bundle ID `com.auraday.auraday` + URL Scheme `com.auraday.app` | `GOOGLE_CLIENT_ID_IOS` |
| **Web** | **Web application** | `https://siwakotiutsav.github.io/auraday/auth/callback` & `http://localhost` | `GOOGLE_CLIENT_ID_WEB` |

> **Tip:** If you set `GOOGLE_CLIENT_ID` (Desktop app type), AuraDay automatically uses it as the default fallback across desktop platforms if a platform-specific variable is omitted.

---

## 3. Configure Environment Variables (Local Builds & GitHub Actions)

### Local Build Example
```bash
flutter run \
  --dart-define=GOOGLE_CLIENT_ID=your-desktop-id.apps.googleusercontent.com \
  --dart-define=GOOGLE_CLIENT_SECRET=your-desktop-secret \
  --dart-define=GOOGLE_CLIENT_ID_ANDROID=your-android-id.apps.googleusercontent.com \
  --dart-define=GOOGLE_CLIENT_ID_IOS=your-ios-id.apps.googleusercontent.com \
  --dart-define=OUTLOOK_CLIENT_ID=your-azure-app-id
```

### GitHub Actions Secrets
In your GitHub repository (**Settings → Secrets and variables → Actions**), add:
- `GOOGLE_CLIENT_ID` *(fallback & desktop)*
- `GOOGLE_CLIENT_SECRET` *(desktop OAuth exchange)*
- `GOOGLE_CLIENT_ID_ANDROID` *(optional Android-specific)*
- `GOOGLE_CLIENT_ID_IOS` *(optional iOS-specific)*
- `GOOGLE_CLIENT_ID_DESKTOP` *(optional Desktop-specific)*
- `OUTLOOK_CLIENT_ID` *(optional Microsoft Entra App ID)*

---

## 4. Verifying Calendar & Tasks Access
Immediately after signing in, AuraDay calls `GoogleCloudSyncService.verifyGoogleAccess()` to confirm live connectivity to:
1. **Google Calendar API** (`calendarList`)
2. **Google Tasks API** (`users/@me/lists`)
3. **Google Drive AppData** (`spaces=appDataFolder`)

You can re-run this verification anytime from **Calendar → Calendar Wizard → Validate Sync**.
