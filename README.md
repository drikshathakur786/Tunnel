<div align="center">
  <h1>Tunnel</h1>
  <p><strong>Keep the signal. Cut the feed.</strong></p>
  <p>An intent-gated iOS focus browser that strips algorithmic feeds without locking you out of useful content.</p>
  <br />
  <img src="./assets/tunnel-before-after.gif" alt="Before Tunnel vs After Tunnel — Keep the signal, cut the feed" width="100%" />
</div>

<br />

## Why Tunnel Exists

Screen-time blockers fail because they are **binary**: they lock all of YouTube or Instagram even when you genuinely need a lecture or an urgent message. Once you tap *"Ignore Limit"*, Home feeds, Shorts, Reels, and Autoplay hijack your attention.

**Tunnel solves this surgically:**
1. **State an Intent first** (e.g. *"Swift Concurrency actors"* or *"Reply to client DM"*).
2. **Browse without feeds** — YouTube Home/Shorts/Comments, Instagram Reels/Explore, Reddit Popular, and X For You timelines are stripped before render (`WKContentRuleList` + DOM mutation stripper).
3. **Real-Time AI Drift Gate** — Evaluates page metadata against your declared intent (`<250 ms` on Groq `openai/gpt-oss-20b` + instant on-device fallback) and freezes playback if you drift off-topic.
4. **Retain What You Learned** — Automatically extracts 3 crisp takeaways and 2 recall flashcards into your local Study Notes vault.
5. **Strict Buddy Key & Apple System Integration** — Dynamic Island countdowns (`ActivityKit`), Siri & Shortcuts (`AppIntents`), Safari Web Extension, `Swift Charts` relapse heatmaps, Keychain Auth, and Supabase Realtime 6-digit friend unlock approvals.

---

## Tech Stack

| Layer | Technology |
| --- | --- |
| **App & UI** | Swift 6, SwiftUI, Liquid Glass (`iOS 26` + `iOS 18` material fallback), `Swift Charts` |
| **Local Persistence** | `SwiftData`, iOS `Keychain` (`Security`), Shared `UserDefaults` |
| **Browser Engine** | `WKWebView`, `WKContentRuleList`, SPA `MutationObserver` DOM stripper |
| **AI & Evals** | Groq / Gemini / OpenAI structured JSON + 100-case precision/recall eval (`evals/`) |
| **Apple Extensions** | `ActivityKit` & `WidgetKit`, `AppIntents`, `SafariServices`, `FamilyControls` / `ManagedSettings` |
| **Cloud & Realtime** | Pure-Swift Supabase PostgreSQL REST + `URLSessionWebSocketTask` Realtime (`supabase/schema.sql`) |

---

## Quick Setup

1. Copy `Config/Secrets.example.xcconfig` → `Config/Secrets.xcconfig` and add your `TUNNEL_LLM_API_KEY` (and optional `TUNNEL_SUPABASE_URL` / `TUNNEL_SUPABASE_ANON_KEY`).
2. *(Optional)* Run `supabase/schema.sql` in Supabase SQL Editor for cloud session sync & Realtime Buddy Keys.
3. Open `Tunnel.xcodeproj` in Xcode and press **Cmd + R** (run) or **Cmd + U** (tests).
4. Run the 100-case intent classifier benchmark:
   ```bash
   python3 evals/run_intent_eval.py
   ```
