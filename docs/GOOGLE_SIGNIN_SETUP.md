# One-Click Google Sign-In & Multi-Device Sync (Maintainer Guide)

Koshira syncs user profiles, tasks, subtasks, custom lists, alarms, habits, morning briefing settings, and theme across **Windows, Android, iOS, macOS, and Ubuntu Linux** directly inside each user's own private **Google Drive `appDataFolder`**—with zero developer servers and zero developer data collection.

Official builds from `https://github.com/siwakotiutsav/koshira/releases` embed the configured OAuth credentials automatically, so end users simply click **"Sign In with Google"** and never enter any Client ID.

## For Maintainers Building Custom Forks

### 1. Google Cloud OAuth Client
1. Open [Google Cloud Console](https://console.cloud.google.com/) and select your project (keep your existing project if already set up).
2. Under **APIs & Services → Library**, ensure these APIs are enabled:
   - **Google Drive API** *(hidden private `appDataFolder` sync)*
   - **Google Calendar API**
   - **Google Tasks API**
3. Under **APIs & Services → OAuth consent screen**:
   - Set App Name to `Koshira` and Privacy Policy URL to `https://github.com/siwakotiutsav/koshira/blob/main/PRIVACY.md`.
   - Include scopes: `openid`, `email`, `profile`, `https://www.googleapis.com/auth/drive.appdata`, `https://www.googleapis.com/auth/calendar.readonly`, `https://www.googleapis.com/auth/tasks.readonly`.
4. Under **APIs & Services → Credentials**, keep/create your **Desktop**, **Android**, and **iOS** OAuth Client IDs.

### 2. GitHub Repository Secrets
In **Settings → Secrets and variables → Actions**, ensure these secrets are set:
- `GOOGLE_CLIENT_ID` & `GOOGLE_CLIENT_ID_DESKTOP`
- `GOOGLE_CLIENT_SECRET`
- `GOOGLE_CLIENT_ID_ANDROID`
- `GOOGLE_CLIENT_ID_IOS`
- *(Optional)* `OUTLOOK_CLIENT_ID`

### 3. Publish a Release Tag
```bash
git tag v2.8.0
git push origin v2.8.0
```
GitHub Actions embeds these credentials into the **Windows, Android, Ubuntu, macOS, and iOS** builds so users simply click **"Sign In with Google"**.
