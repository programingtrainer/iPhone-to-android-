# Nexa — iOS

Native iPhone client for Nexa cross-platform private messaging.

## Stack
- Swift 5.9+
- SwiftUI
- Native spring and matched-geometry transitions
- Shared REST/WebSocket contract documented in `docs/API_CONTRACT.md`

## Build
Open `Nexa.xcodeproj` in Xcode on macOS and run the `Nexa` scheme. An iOS build/signing pipeline requires macOS and Xcode.

## Current phase
Premium UI foundation: animated pairing flow, one-time pairing code generation/input, and a polished conversation screen. Cloud backend integration is a separate next phase; local preview interactions are not yet real cross-device messaging.


## Shared backend
Both native apps use the same Cloudflare API: `https://android-to-iphone.programingtrainer2.workers.dev`. The endpoint is defined in `Nexa/APIConfig.swift`. The first backend milestone supports device registration, one-time pairing, and text messages; the UI is not yet wired to these endpoints.
