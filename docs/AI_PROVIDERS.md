# Koshira AI Provider Evaluation & Configuration

Koshira's AI Productivity Assistant uses a provider abstraction layer (`AiProviderClient` in `lib/services/ai_assistant_service.dart`) so you can switch AI models or run 100% locally without changing any app UI.

## Provider Comparison (2026)

| Provider | Best Free / Low-Cost Model | Free Tier | Privacy / Offline | Recommendation |
| :--- | :--- | :--- | :--- | :--- |
| **Google Gemini** *(Default)* | `gemini-2.5-flash` | Generous free tier via [Google AI Studio](https://aistudio.google.com/) | Cloud | **Best Default:** Fastest, highest quality free-tier reasoning & JSON/task planning |
| **OpenRouter** | `google/gemini-2.0-flash-exp:free`, `meta-llama/llama-3.3-70b-instruct:free`, `deepseek/deepseek-r1:free` | Multiple `:free` models | Cloud | Great multi-model fallback with one API key |
| **OpenAI** | `gpt-4o-mini` / `gpt-4.1-mini` | Paid per-token (low cost) | Cloud | Optional for users who already have an OpenAI API key |
| **Ollama** | `llama3.2`, `qwen2.5:7b`, `gemma3` | 100% Free Forever | **100% Local / Offline** | Best for maximum privacy on Windows, macOS, and Ubuntu Linux |

## Offline Smart Planner Fallback
Even before you enter any API key or launch Ollama, all 7+ AI actions (*Plan my week*, *Break project into tasks*, *Generate study schedule*, *Summarize tomorrow's agenda*, *Suggest priorities*, *Suggest habit improvements*, *Create task list*, and *AI Recurrence Suggestion*) work out-of-the-box using Koshira's built-in smart local planner.
