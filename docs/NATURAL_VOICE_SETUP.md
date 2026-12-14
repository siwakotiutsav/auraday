# AuraDay Natural Voice System & Privacy Guide

AuraDay uses a **single unified assistant voice engine** (`VoiceBriefingService.speakUnified`) across Morning Briefings, AI Assistant Responses, Calendar Announcements, Reminders, Weather Summaries, and Voice Command Confirmations.

## 1. AuraDay Voice Profiles
| Profile | Style | Kokoro Voice ID | Piper ONNX Model |
| :--- | :--- | :--- | :--- |
| **Sita** *(Default)* | Female Warm | `af_heart` | `en_US-amy-medium` |
| **Rabina** | Female Professional | `af_bella` | `en_US-lessac-medium` |
| **Utsav** | Male Professional | `am_michael` | `en_US-ryan-medium` |
| **Ram** | Male Friendly | `am_adam` | `en_US-joe-medium` |

Switch voices or click **Preview Voice** anytime in **Sync → Voice & Privacy Studio** (or from the **Briefing** and **AI** tabs).

## 2. Synthesis Engine Priority (Offline-First)
1. **Kokoro TTS (Primary):** Ultra-natural 82M neural speech via any local OpenAI-compatible Kokoro server (default `http://127.0.0.1:8880/v1/audio/speech`, e.g., `kokoro-fastapi`). Synthesized WAV clips are cached by SHA-256 hash for instant offline replay.
2. **Piper TTS (Secondary):** Fast offline ONNX neural TTS via the local `piper` CLI binary and downloaded `.onnx` voice models.
3. **Device Neural Voice (Automatic Fallback):** Automatically selects the best installed OS neural voice matching your chosen profile's gender and tone on Android, iOS, Windows, macOS, and Ubuntu Linux.

## 3. Privacy & Execution Modes
- **Local Only:** Keeps TTS, speech recognition, and AI planning strictly on-device (Kokoro / Piper / OS voice + Ollama / Offline Smart Planner). Blocks outbound cloud LLM calls.
- **Hybrid *(Recommended)*:** Runs natural voice synthesis and audio caching locally while using Cloud AI (Gemini Free Tier / OpenAI / OpenRouter) when an API key is configured.
- **Cloud Enhanced:** Enables full cloud AI capability for maximum planning quality.
