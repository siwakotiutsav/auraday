# Removing Windows Defender SmartScreen Warnings Legitimately

When any freshly built Windows `.exe` is downloaded from GitHub without a trusted **Authenticode Code Signing Certificate**, Windows Defender SmartScreen displays *"Windows protected your PC — Unknown publisher"*. This is normal Windows security behavior for unsigned software, even when the code is 100% open-source and clean.

Here are the **official, legal Microsoft-sanctioned ways** to make **Koshira** install cleanly with zero SmartScreen warnings:

---

## Option 1: Publish to the Microsoft Store (Lowest Cost — ~$19 One-Time)
Microsoft reviews your app and **signs it with Microsoft's own trusted certificate** automatically. Users install via the Microsoft Store with zero warnings and automatic updates.
1. Register an individual developer account at [Microsoft Partner Center](https://partner.microsoft.com/dashboard) (~$19 one-time fee).
2. Upload the generated `.msix` packages (`Koshira-Windows-x64.msix` / `Koshira-Windows-arm64.msix`) with your `PRIVACY.md` link (`https://github.com/siwakotiutsav/koshira/blob/main/PRIVACY.md`).
3. Both **Windows x64** and **Windows ARM64** are supported natively on the Microsoft Store.

---

## Option 2: Sign Direct GitHub Downloads with Authenticode (Already Wired in CI/CD!)
Our `.github/workflows/build-and-release.yml` automatically signs both **Windows x64** and **Windows ARM64** executables and installers with `signtool.exe` + an RFC 3161 DigiCert timestamp as soon as you add a code-signing certificate to GitHub Secrets:

- **Microsoft Trusted Signing (Azure):** ~$9.99/month, issues short-lived Microsoft-trusted certificates with instant SmartScreen reputation.
- **Standard / EV Code Signing Certificate:** From a trusted CA (DigiCert, Sectigo, SSL.com, Certum Open Source).

### Adding a `.pfx` Certificate to GitHub Secrets
1. Base64-encode your `.pfx` certificate locally:
   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("your-cert.pfx")) | Set-Clipboard
   ```
2. In GitHub → **Settings → Secrets and variables → Actions**, add:
   - `WINDOWS_CERT_BASE64` — the Base64 string of your `.pfx` certificate
   - `WINDOWS_CERT_PASSWORD` — your certificate password
3. Push a new tag (e.g., `git tag v2.8.0` and `git push origin v2.8.0`). All `Koshira-*Windows*` installers and ZIPs will be digitally signed automatically!

---

## Option 3: Free Microsoft Defender Developer Submission
Before purchasing a certificate or publishing to the Microsoft Store, you can submit your release installer directly to Microsoft Security Intelligence so Defender analyzes and verifies it:
1. Visit https://www.microsoft.com/en-us/wdsi/filesubmission
2. Sign in and select **Software developer**.
3. Upload `Koshira-Setup-Windows-arm64.exe` / `Koshira-Setup-Windows-x64.exe` (and include your public GitHub repo URL `https://github.com/siwakotiutsav/koshira`) to clear any false-positive Defender detections.

---

## Running Your Own Build Locally While Testing
Because Windows adds a *Mark of the Web* (`Zone.Identifier`) to any unsigned download from a browser:
1. Verify the file hash against `SHA256SUMS.txt` on the GitHub Release page.
2. Right-click `Koshira-Setup-Windows-arm64.exe` (or `Koshira-Windows-arm64.zip`) → **Properties** → check **Unblock** → **Apply** → then run it.
   *(Or on the SmartScreen dialog, click **More info** → **Run anyway**.)*
