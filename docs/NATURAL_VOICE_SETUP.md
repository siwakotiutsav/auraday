# Koshira Native-First Voice System & Privacy Guide

Koshira uses a **single unified assistant voice engine** (`VoiceBriefingService.speakUnified`) across Morning Briefings, AI Assistant Responses, Calendar Announcements, Reminders, Weather Summaries, and Voice Command Confirmations—**with zero bundled AI voice model downloads required**.

## 1. Native Platform Voice Priority (Default)
Koshira automatically detects and selects your operating system's highest-quality installed voice while respecting your OS accessibility & voice preferences:

| Platform | Automatic Native Voice Priority |
| :--- | :--- |
| **Android** | 1. Google Speech Services (`com.google.android.tts`) & Gemini-integrated / Neural voices |
| **iOS** | 1. Apple Siri voices (Premium / Enhanced) |
| **macOS** | 1. Apple Siri voices (Premium / Enhanced) |
| **Windows** | 1. Windows Neural Voices (`Aria`, `Jenny`, `Guy`, `Davis`, etc.) → 2. Windows Speech Platform |
| **Linux** | 1. Native System TTS (`speech-dispatcher` / `spd-say` / `espeak-ng`) |

## 2. Koshira Voice Profiles
- **Sita** *(Female Warm · Default)*
- **Rabina** *(Female Professional)*
- **Utsav** *(Male Professional)*
- **Ram** *(Male Friendly)*

Each profile automatically maps to the highest-quality matching native voice already on your device, or you can keep **Prefer User's System Voice** & **Respect OS Accessibility Voice Settings** enabled (default).

## 3. Optional Offline Fallback (Only if Native Voice Is Unavailable)
If a platform has no suitable native system voice (or you opt in under **Voice Studio → Optional Fallback Engines**), Koshira can automatically fall back in order to:
1. **Kokoro TTS** (local endpoint e.g. `http://127.0.0.1:8880/v1/audio/speech`)
2. **Piper TTS** (local offline ONNX CLI)

## 4. Privacy & Execution Modes
- **Local Only:** Native on-device TTS + local STT + local Ollama / offline smart planner (blocks cloud LLM calls).
- **Hybrid *(Recommended)*:** Native on-device voice + Cloud AI (Gemini Free Tier / OpenAI / OpenRouter) when configured.
- **Cloud Enhanced:** Full cloud AI capability alongside your device's best native voice.
