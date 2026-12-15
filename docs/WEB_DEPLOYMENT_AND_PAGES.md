# Koshira Flutter Web & GitHub Pages Automatic Deployment

**Koshira — Daily Todo & AI Companion** ships as an installable **Progressive Web App (PWA)** deployed automatically to **GitHub Pages** whenever code is pushed to `main`.

- **Live URL:** https://siwakotiutsav.github.io/auraday/
- **Workflow:** `.github/workflows/deploy-web-pages.yml`

---

## 1. Automatic Deployment Pipeline

Every push to `main` runs `.github/workflows/deploy-web-pages.yml`:

1. Checks out `main` and installs stable Flutter.
2. Runs `flutter build web --release --base-href "/auraday/"` (or `"/"` if `CUSTOM_DOMAIN` is set).
3. Stamps `build/web/version.json` with the semantic version from `pubspec.yaml`, short commit SHA, and UTC timestamp so open web sessions automatically detect new deployments.
4. Adds `404.html` SPA fallback and `.nojekyll`.
5. Publishes `build/web` directly via `actions/deploy-pages@v4` with zero manual intervention.

---

## 2. PWA & Offline Support

- **Manifest:** `web/manifest.json` configures Koshira's purple theme (`#7C3AED` / `#130824`), standalone installability, and maskable 192×192 / 512×512 stylized "K" checkmark icons.
- **Favicon & Metadata:** `web/index.html` includes branded favicon, Apple Touch icon, Open Graph tags, mobile viewport-fit support, and a purple splash screen.
- **Offline Caching:** Flutter Web's generated service worker caches core UI assets for fast repeat loads and offline startup.
- **Web Update Prompt:** `Settings → Updates` fetches `version.json` (cache-busted) to detect new GitHub Pages deployments and prompts the user to click **Update Now / Refresh Now**, invoking `window.auradayReloadForUpdate()` to refresh caches cleanly.

---

## 3. Responsive Layout Breakpoints

AuraDay adapts cleanly across all browser sizes (`lib/screens/home_shell.dart`):

| Viewport | Navigation | Layout |
| :--- | :--- | :--- |
| **Desktop (`>= 1120px`)** | Extended left `NavigationRail` with brand header | Centered max-width (`1080px`) readable stage |
| **Tablet (`680px – 1119px`)** | Compact left `NavigationRail` | Adaptive width with centered cards |
| **Mobile (`< 680px`)** | Bottom `NavigationBar` | Full-bleed touch-friendly layout |

---

## 4. Future Support: Custom Domain

To host AuraDay Web on a custom domain (e.g., `app.auraday.org`):

1. Add a GitHub Repository Variable named **`CUSTOM_DOMAIN`** set to `app.auraday.org` (*Settings → Secrets and variables → Actions → Variables*).
2. Create a DNS `CNAME` record pointing `app.auraday.org` to `siwakotiutsav.github.io`.
3. Enable **Enforce HTTPS** in *Repository Settings → Pages*.
4. Push to `main` (or trigger the workflow manually): the workflow automatically switches `--base-href` to `/` and writes `build/web/CNAME`.

---

## 5. Future Support: Web OAuth Integration

To enable Google Sign-In directly on the Web deployment:

1. In [Google Cloud Console](https://console.cloud.google.com/apis/credentials), create an **OAuth 2.0 Web Application** client.
2. Add **Authorized JavaScript origins**:
   - `https://siwakotiutsav.github.io`
   - Your custom domain (if configured), e.g., `https://app.auraday.org`
3. Add **Authorized redirect URIs**:
   - `https://siwakotiutsav.github.io/auraday/`
4. Save the Web Client ID as GitHub Actions Secret **`GOOGLE_CLIENT_ID_WEB`**. The Pages workflow automatically injects `--dart-define=GOOGLE_CLIENT_ID_WEB=...` during builds.

---

## 6. Local Web Development & Testing

```bash
flutter run -d chrome
# Production build test:
flutter build web --release --base-href "/auraday/"
```
