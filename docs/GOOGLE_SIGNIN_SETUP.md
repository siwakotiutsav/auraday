# Enabling One-Click Gmail Sign-In & Multi-Device Cloud Sync

AuraDay syncs user profiles, tasks, subtasks, custom lists, alarms, habits, morning briefing settings, and theme across **Android, iOS, Windows, macOS, and Ubuntu Linux** using each user's own private **Google Drive `appDataFolder`** (\$0 server cost).

To enable one-click **"Continue with Google (Gmail)"** for everyone who downloads your GitHub Releases:

## 1. Create a Free Google Cloud OAuth Client (3 minutes)
1. Open [Google Cloud Console](https://console.cloud.google.com/) and create a project named **AuraDay**.
2. Go to **APIs & Services → Library** and enable:
   - **Google Drive API** *(used for hidden private `appDataFolder` multi-device sync)*
   - **Google Calendar API**
   - **Google Tasks API**
3. Go to **APIs & Services → OAuth consent screen**:
   - Choose **External**, fill in App Name (`AuraDay`) and your support email.
   - Add scopes: `openid`, `email`, `profile`, `https://www.googleapis.com/auth/drive.appdata`, `https://www.googleapis.com/auth/calendar.readonly`, `https://www.googleapis.com/auth/tasks.readonly`.
4. Go to **APIs & Services → Credentials → Create Credentials → OAuth Client ID**:
   - Application type: **Desktop app** (automatically allows `http://127.0.0.1` loopback on Windows, macOS & Ubuntu).
   - Copy the **Client ID** and **Client Secret**.

## 2. Add Them as GitHub Repository Secrets
In your GitHub repo (**Settings → Secrets and variables → Actions → New repository secret**), add:
- `GOOGLE_CLIENT_ID` — your Google OAuth Client ID
- `GOOGLE_CLIENT_SECRET` — your Google OAuth Client Secret
- *(Optional)* `OUTLOOK_CLIENT_ID` — your Microsoft Entra (Azure) Application Client ID

## 3. Publish a Release Tag
```bash
git tag v1.1.1
git push origin v1.1.1
```
GitHub Actions automatically bakes those IDs into the **Android, Windows, Ubuntu, macOS, and iOS** installers so end-users just tap **"Continue with Google (Gmail)"**!
