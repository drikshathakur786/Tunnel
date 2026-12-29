# Tunnel

Keep the signal. Cut the feed.

Tunnel is a native iOS + AI focus browser built to stop algorithmic scrolling without locking you out of the things you actually need.

Instead of blocking YouTube, Instagram, Reddit, or X completely, Tunnel lets you open them only after stating a short **intent** (like watching a Swift lecture or replying to a DM) inside a feed-stripped view where Home feeds, Shorts, Reels, Explore, Comments, and Autoplay are removed.

## Core Features

- **Intent-Gated Safe Browser (`WKWebView` + Content Rules):** Strips Home feeds, Shorts, Reels, Explore, comments, and autoplay across YouTube, Instagram, Reddit, and X.
- **AI Intent Gate & Drift Freeze:** Structured JSON classifier checks page titles against your declared intent, pauses playback on off-topic entertainment, and guides you back to search.
- **Study Notes Vault:** Automatically saves 3 crisp bullet takeaways and 2 recall flashcards into SwiftData after purposeful focus sessions.
- **Native Apple Extensions:** Dynamic Island & Lock Screen countdowns (`ActivityKit` + `WidgetKit`), Siri & Shortcuts (`AppIntents`), Safari Web Extension, and FamilyControls Screen Time Shield templates.
- **Strict Mode Buddy Key & Cloud Sync:** Keychain-backed Auth + pure-Swift Supabase PostgreSQL & Realtime client (`URLSession` + `URLSessionWebSocketTask`) for session sync and 6-digit friend unlock approvals, plus `Swift Charts` relapse window heatmaps.

## Stack

- **iOS:** Swift 6, SwiftUI, SwiftData, WebKit, Swift Charts, ActivityKit, WidgetKit, AppIntents, SafariServices, FamilyControls
- **AI & Evals:** Groq / Gemini / OpenAI structured JSON classifier + fast on-device fallback + 100-case benchmark (`evals/`)
- **Cloud & Auth:** Pure-Swift Supabase REST & Realtime client + iOS Keychain (`supabase/schema.sql`)

## Local Setup

1. Copy `Config/Secrets.example.xcconfig` to `Config/Secrets.xcconfig` and fill in `TUNNEL_LLM_API_KEY` (and optionally `TUNNEL_SUPABASE_URL` / `TUNNEL_SUPABASE_ANON_KEY`).
2. Run `supabase/schema.sql` in your Supabase SQL Editor if enabling cloud sync and Buddy Key Realtime.
3. Open `Tunnel.xcodeproj` in Xcode and run (`Cmd + R`) or execute tests (`Cmd + U`).
4. Run the 100-case intent classifier benchmark:
   ```bash
   python3 evals/run_intent_eval.py
   ```
