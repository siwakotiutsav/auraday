# Security & Build Integrity Policy

## Verifying Official Downloads
All official **Koshira** releases are built publicly from source via GitHub Actions (`.github/workflows/build-and-release.yml`) and published with SHA-256 checksums (`SHA256SUMS.txt`) at:
https://github.com/siwakotiutsav/koshira/releases

To verify a downloaded file on Windows PowerShell:
```powershell
Get-FileHash .\Koshira-Windows-arm64.zip -Algorithm SHA256
```
Compare the output against the matching entry in `SHA256SUMS.txt`.

## Reporting a Security Vulnerability
Please report security issues privately via GitHub Security Advisories at:
https://github.com/siwakotiutsav/koshira/security/advisories/new
