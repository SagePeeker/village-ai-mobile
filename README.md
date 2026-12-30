# Village AI Mobile (Android, Offline) — v0.3.0

Private, offline Android AI assistant built around the **Village AI** architecture — tuned to run smoothly on **6 GB RAM phones and up**, with a minimalist Jarvis-inspired HUD cockpit.

## What's new in v0.3.0
- **Minimalist Jarvis Cockpit UI:** Obsidian canvas (`#060A10`), whisper-thin hairlines, luminous arc-cyan accents, tabular monospace telemetry readouts, and an animated concentric **Arc Core Orb** (`JarvisOrb`) that shifts color and speed by state (Idle, Free Helper, Fast, Smart, Mid-Chat Switch) and pauses automatically when hidden.
- **New `Pulse` Performance HUD tab:** Custom-painted zero-dependency charts powered by **real on-device turns** (persisted up to 60 turns):
  - **RAM Headroom Arc Gauge** (live free/total GB, thermal status, Safe Cap, and one-tap **Release RAM**)
  - **Speed Trend (`tok/s`)** glowing line/area chart with violet swap rings
  - **First-Word Wait (`ms`)** color-coded vertical bars (Free vs Fast vs Smart)
  - **Energy & Routing Split Donut** showing how often Village AI stayed on free helpers
  - **Model Speed Comparison** toggle between **Phone** (your device's real runs) and **Lab** (exact Linux `llama-server v1.2.0` baseline)
- **Upgraded Chat UX:**
  - Persistent local chat history (last 30 completed messages restored on reopen)
  - One-tap **`AUTO` / `FAST` / `SMART`** relay mode pill right in the top HUD bar
  - Live ticking elapsed-time pill during generation
  - Lightweight Markdown with **fenced code blocks** (scrollable monospace box + Copy button), inline code, bullets, and **Copy reply** action
  - Subtle haptic feedback across navigation, send, copy, and feedback chips
  - Guarded `tok/s` measurement to prevent single-chunk spikes from distorting charts

## What's in v0.2.0
- **20 verified public Hugging Face GGUF models** organized by real phone RAM (`6 GB Eco Safe`, `8 GB+ Balanced`, `12 GB+ Pro`), with live search and a collapsible **Advanced** section for larger models.
- **Loci-style Models screen:** **Your models** (`In use` badge, quick **Use** button, delete/options menu), **Recommended relay pair**, **Import model file (GGUF)** with 4-byte `GGUF` header validation, and a segmented **Phone storage** bar with **Free up…**.
- **Fast direct replies by default (`Deep Thinking Mode` off):** Real testing showed `Bonsai 2` and `LFM3` turn on hidden `<think>` reasoning by default, burning tokens before showing text. Disabling thinking by default delivers crisp replies in **1.4–9.5s** (you can still turn **Deep Thinking Mode** back on in Settings).
- **Per-model sampling defaults + live `tok/s` badge** in the X-Ray Speed & Memory row.

## Real measured checks (`llama-server v1.2.0-dev`, build 13368, `-c 2048 -t 4 --jinja`)
| Model | File Size | Peak RAM (RSS) | Speed | Direct Easy Reply | Logic Puzzle |
|---|---:|---:|---:|---|---|
| **Bonsai 2 2B (`Q2_0`)** | 522 MB | ~811 MB | 15.2 tok/s | 1.87s (best paired with Birds wheel) | 4.57s |
| **LFM3 1.7B (`Q4_K_M`)** | 1.02 GB | ~1,867 MB | 18.2 tok/s | 1.38s (fastest prefill: 624 ms) | 29.68s (verbose) |
| **Bonsai 2 4B (`Q2_0`)** | 1.13 GB | ~1,722 MB | 7.0–7.2 tok/s | 4.52s (**"penguin"** ✓) | 9.48s (**"mixed box"** ✓) |

*Note:* Measured on the bundled `llama.cpp v1.2.0` engine inside this Linux VM (not yet booted on a physical 6 GB Android handset).

## How it stays smooth on 6 GB RAM phones
- **Real device check:** Reads your phone’s actual RAM, free/total storage, CPU cores, and temperature (`MainActivity.kt`) and recommends only models that fit safely.
- **Strict single-model `mmap` Relay Switch (`RelayEngine`):** Unloads the previous model before loading the next so two models never cram into RAM at the same time.
- **Compressed conversation memory:** Uses `Q8` KV cache (half RAM) by default on 6 GB / 8 GB phones (or `Q4` = quarter RAM) with Flash Attention.
- **Smooth UI + cool battery:** Caps CPU threads (`min(4, max(2, cores - 2))`) and throttles down automatically if Android reports warmth.
- **Low-memory safety (`onTrimMemory`):** Frees idle model weights if Android asks for RAM instead of crashing.
- **Zero-disruption mid-chat switching:** Unified chat history + compact rolling memory recap carries context seamlessly when swapping between Fast and Smart Brains inside the same chat.
- **Instant free helpers (zero RAM / zero battery):** Safe math & percentage calculator + exact checklist helper + 5 local Topic Wheels (`Animals`, `Birds`, `Fish`, `Plants`, `My Notes`).
- **Self-improving router:** Tap **Right brain**, **Need Smart**, or **Fast was enough** under any reply to teach the router permanently on-device.

## Model catalog (20 public, ungated Hugging Face GGUF repos)
- **6 GB Eco Safe (9):** `Bonsai 2 2B` (**recommended Fast**), `Bonsai 2 4B` (**recommended Smart**), `LFM3 1.7B`, `MiniCPM5 2B`, `Qwen3 1.7B`, `Qwen2.5 1.5B`, `Qwen2.5 0.5B`, `Qwen3 0.6B`, `SmolLM2 360M`.
- **8 GB+ Balanced (7):** `Phi-4 Mini 3.8B` (**recommended Smart**), `Gemma 4 E2B Mobile`, `Qwen2.5 3B`, `NeoHorse-1 4B`, `Qwen3.8 4B (Empero)`, `Nemotron 3 Nano 4B`, `K2 Horizon 3.7B`.
- **12 GB+ Pro (4):** `Qwen3.5 4B` (**recommended Smart**), `Gemma 4 E4B Mobile`, `Nemotron 3.5 Bolt E4B`, `Qwen3 4B`.
- **Bring your own:** Import any local `.gguf` file from phone storage.

## Build from source
```bash
flutter pub get
flutter test
flutter build apk --release --target-platform android-arm64
```

Companion core architecture repo: https://github.com/SagePeeker/village-ai


