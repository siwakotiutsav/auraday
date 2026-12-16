# Koshira AI Provider Strategy & Local NPU Evaluation

Koshira's **Productivity Assistant** uses a clean provider abstraction layer (`AiProviderClient` in `lib/services/ai_assistant_service.dart`) so providers and models can be switched in **Settings → AI Preferences** without changing any UI code.

---

## 1. Free & Low-Cost Cloud Provider Evaluation (Priority #1)

| Provider | Recommended Model | Cost Tier | Strengths | Verdict |
| :--- | :--- | :--- | :--- | :--- |
| **Google Gemini** *(Default)* | `gemini-2.5-flash` | Generous Free Tier ([Google AI Studio](https://aistudio.google.com/)) | Fast, strong reasoning, structured scheduling & task breakdowns | **Best Free Online Default** |
| **OpenRouter** | `google/gemini-2.0-flash-exp:free`, `meta-llama/llama-3.3-70b-instruct:free`, `deepseek/deepseek-r1:free` | Multiple `:free` models | One API key across dozens of free & paid models | **Best Free Multi-Model Fallback** |
| **OpenAI** | `gpt-4o-mini`, `gpt-4.1-mini` | Low-cost pay-as-you-go | Reliable instruction following for users who already hold an OpenAI key | Optional Paid Cloud |
| **Ollama** | `llama3.2`, `qwen2.5:7b`, `gemma3` | 100% Free Forever | Fully offline local LLM server on Windows, macOS & Linux | **Best Local Desktop Offline** |
| **Local NPU / Foundry Local** | `phi-4-mini`, `qwen2.5-7b-instruct`, `llama-3.2-3b-instruct` | 100% Free Forever | Hardware-accelerated NPU execution via OpenAI-compatible local endpoint (`http://127.0.0.1:5272/v1`) | **Best for Snapdragon X Elite / Copilot+ PCs** |

---

## 2. Optional Offline & NPU AI Evaluation

### Snapdragon X Elite (45 TOPS Hexagon NPU) & Desktop NPU/GPU
- **Practicality:** **Practical and supported today.** Running 3B–7B quantized models (`phi-4-mini`, `llama-3.2-3b-instruct`, `qwen2.5-7b-instruct`) via **Windows AI Foundry Local** (ONNX Runtime GenAI NPU execution) or **Ollama** delivers fast offline daily summaries, task breakdowns, and private schedule planning with zero cloud calls.
- **How to use in Koshira:** Go to **Settings → AI Preferences**, select **Local NPU / Foundry Local** (or **Ollama**), verify your local URL (`http://127.0.0.1:5272/v1` or `http://127.0.0.1:11434`), and optionally set Privacy Mode to **Local Only**.

### AI-Enabled Phones (Android / iOS NPUs)
- **Practicality:** Bundling 2–4 GB quantized weights directly inside the Koshira APK/IPA is **not practical by default** (bloats app downloads, heats devices, and hurts battery life).
- **Koshira's 3-Tier Strategy:**
  1. **Tier 1 (Default):** Best free online model (`Google Gemini 2.5 Flash` / `OpenRouter :free`).
  2. **Tier 2 (Optional Local NPU / Ollama):** Offload to local desktop/NPU models when available.
  3. **Tier 3 (Always-On Instant Offline Engine):** Built-in deterministic **Koshira Productivity Engine** (0 MB extra download) handles task creation, editing, rescheduling, overdue summaries, focus block generation, and day/week plans completely offline.
