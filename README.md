# Tunnel

Keep the signal. Cut the feed.

Tunnel is a native iOS app I'm currently building to stop mindless scrolling without locking you out of the things you actually need.

Instead of blocking YouTube, Instagram, Reddit, or X completely, Tunnel lets you open them with a clear intent (like watching a specific tutorial or checking DMs) inside a stripped-down view where algorithmic traps—Home feeds, Shorts, Reels, Explore, and Autoplay—are removed.

> **Status:** Currently in active development. WebKit feed-stripping browser, AI intent-drift detector, automatic study notes + flashcards, and a 100-case eval benchmark are implemented; working on iOS system extensions (Live Activities, Safari Web Extension, Screen Time shield) next.

## Stack

- **iOS:** Swift 6, SwiftUI, SwiftData, WebKit, Swift Charts
- **AI & Evals:** Structured JSON intent alignment classifier (Gemini / Groq / OpenAI + fast on-device fallback) and a 100-case precision/recall/latency benchmark (`evals/`)
- **Structure:** `TunnelApp` (UI + WebKit browser), `TunnelKit` (shared models, AI services, theme, rules, persistence), `TunnelTests`, `evals/`

## Local Setup & Running Evals

1. Copy `Config/Secrets.example.xcconfig` to `Config/Secrets.xcconfig` (optionally add `TUNNEL_LLM_API_KEY` for live LLM classification).
2. Open `Tunnel.xcodeproj` in Xcode and run (`Cmd + R`) or execute unit tests (`Cmd + U`).
3. Run the 100-case intent classifier benchmark:
   ```bash
   python3 evals/run_intent_eval.py
   ```
