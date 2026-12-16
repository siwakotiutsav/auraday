# Google OAuth & Sign-In Configuration Guide (Maintainer Reference)

Koshira uses **OAuth 2.0 with PKCE** to authenticate users with their Google account, sync **Google Calendar** and **Google Tasks**, and privately sync cross-device backups inside each user's own Google Drive hidden `appDataFolder`.

> **End Users:** You never need to configure or enter an OAuth Client ID. Official Koshira releases embed production OAuth configuration so clicking **"Sign In with Google"** works immediately out of the box.

> **Compatibility Note:** Existing Google Cloud OAuth credentials, Android package ID (`com.auraday.auraday`), iOS Bundle ID (`com.auraday.auraday`), and custom redirect scheme (`com.auraday.app`) are preserved intentionally so existing users and Google authentication continue working seamlessly without regenerating credentials.

---

## 1. Enabled APIs & Scopes in Google Cloud Console
1. Open [Google Cloud Console](https://console.cloud.google.com/) and select your existing Koshira OAuth project (do not recreate if already configured).
2. Ensure these APIs are enabled under **APIs & Services → Library**:
   - **Google Calendar API**
   - **Google Tasks API**
   - **Google Drive API** *(for private user-owned `appDataFolder` multi-device backup)*
3. Under **APIs & Services → OAuth consent screen**:
   - User Type: **External**
   - App Name: `Koshira`
   - Privacy Policy URL: `https://github.com/siwakotiutsav/koshira/blob/main/PRIVACY.md`
   - Required Scopes:
     - `openid`
     - `email`
     - `profile`
     - `https://www.googleapis.com/auth/drive.appdata`
     - `https://www.googleapis.com/auth/calendar.readonly`
     - `https://www.googleapis.com/auth/tasks.readonly`

---

## 2. Platform OAuth Credentials

| Platform | Google Cloud Credential Type | Required Redirect URI / Identifier | Environment Variable (`--dart-define`) |
| :--- | :--- | :--- | :--- |
| **Windows / macOS / Linux** | **Desktop app** | `http://127.0.0.1` *(automatic loopback port)* | `GOOGLE_CLIENT_ID_DESKTOP` (or `GOOGLE_CLIENT_ID`) + `GOOGLE_CLIENT_SECRET` |
| **Android** | **Android** | Package `com.auraday.auraday` + SHA-1 fingerprint + reversed client ID scheme | `GOOGLE_CLIENT_ID_ANDROID` |
| **iOS** | **iOS** | Bundle ID `com.auraday.auraday` + reversed client ID URL scheme | `GOOGLE_CLIENT_ID_IOS` |

> **Tip:** Production builds embed the configured Desktop, Android, and iOS client IDs automatically via `lib/config/app_config.dart` and GitHub Actions Secrets so end users never see OAuth configuration prompts.

---

## 3. Environment Variables (Local Maintainer Builds & GitHub Actions)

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
In your GitHub repository (**Settings → Secrets and variables → Actions**), keep:
- `GOOGLE_CLIENT_ID` *(fallback & desktop)*
- `GOOGLE_CLIENT_SECRET` *(desktop OAuth exchange)*
- `GOOGLE_CLIENT_ID_ANDROID` *(Android client)*
- `GOOGLE_CLIENT_ID_IOS` *(iOS client)*
- `GOOGLE_CLIENT_ID_DESKTOP` *(Desktop client)*
- `OUTLOOK_CLIENT_ID` *(optional Microsoft Entra App ID)*

---

## 4. Verifying Calendar, Tasks & Drive Access
Immediately after signing in, Koshira calls `GoogleCloudSyncService.verifyGoogleAccess()` to confirm live connectivity to:
1. **Google Calendar API** (`calendarList`)
2. **Google Tasks API** (`users/@me/lists`)
3. **Google Drive AppData** (`spaces=appDataFolder`)

All data stays strictly inside the user's own Google account. You can re-run verification anytime from **Calendar → Calendar Wizard → Validate Sync**.

---

## 5. Fixing `Error 403: access_denied` in Google Cloud Console
If the Google login window opens and Google displays **"Access blocked / Error 403: access_denied"** before returning to Koshira:
1. Open [Google Cloud Console](https://console.cloud.google.com/) → **Google Auth Platform → Audience** (OAuth consent screen).
2. Check **Publishing status**:
   - If set to **Testing**, Google blocks every Google account not explicitly listed under **Test users** with `Error 403: access_denied`.
   - Click **Publish App** (or add your Google account email under **Test users** while testing).
3. Under **APIs & Services → Library**, verify **Google Calendar API**, **Google Tasks API**, and **Google Drive API** are all **Enabled**.
4. For **Android**, under **Credentials → your Android OAuth client → Advanced settings**, ensure **Enable custom URI scheme** is turned ON.
5. **Do NOT regenerate OAuth Client IDs** — the existing Desktop, Android, and iOS Client IDs are already embedded in official Koshira builds.
