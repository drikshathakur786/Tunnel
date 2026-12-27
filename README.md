# Tunnel

Keep the signal. Cut the feed.

Tunnel is a native iOS app I'm currently building to stop mindless scrolling without locking you out of the things you actually need.

Instead of blocking YouTube, Instagram, Reddit, or X completely, Tunnel lets you open them with a clear intent (like watching a specific tutorial or checking DMs) inside a stripped-down view where algorithmic traps—Home feeds, Shorts, Reels, Explore, and Autoplay—are removed.

> **Status:** Currently in active development. Intent launcher, WebKit feed-stripping rules, and live Tunnel browser HUD are working; AI drift verification and Apple extensions are up next.

## Stack

- **iOS:** Swift 6, SwiftUI, SwiftData, WebKit, ActivityKit, Screen Time APIs (`FamilyControls` / `ManagedSettings`)
- **Structure:** `TunnelApp` (UI shell), `TunnelKit` (shared models, theme, persistence), `TunnelTests`

## Local Setup

1. Copy `Config/Secrets.example.xcconfig` to `Config/Secrets.xcconfig`.
2. Open `Tunnel.xcodeproj` in Xcode and run (`Cmd + R`) or run unit tests (`Cmd + U`).
