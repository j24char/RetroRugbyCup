# ADR 0001: Godot Embedding for Expo

- Status: Accepted fallback for M0
- Date: 2026-12-01

## Context

The app shell is Expo/React Native and the match engine is Godot 4. The project requires a native or WebView embedding proof, iOS-first evaluation, Android follow-up, typed JSON bridge messages, and a development build.

## Options evaluated

1. `react-native-godot` (npm `0.0.13`) — native React Native package reported in npm metadata as `UNLICENSED`. It was not available for a trustworthy native proof in this Windows environment, and using an unlicensed package is incompatible with the project’s permissive-license requirement.
2. Godot HTML5/WASM exported build inside `react-native-webview` — viable as a development-build proof and keeps the same JSON bridge contract.
3. Custom native embedding — potentially viable but not implementable and untestable in this Windows-only environment.

## Decision

Use the Godot HTML5/WASM WebView fallback for M0. The Expo screen uses `react-native-webview`, locks landscape, sends typed JSON envelopes with `GodotBridge`, and receives `engine.ready` and `match.stats` events.

Native `react-native-godot` remains a later validation target, not a dependency in M0.

## Godot content updates

The M0 WebView host is an HTML placeholder, so no `.pck` hot-update workflow exists yet. Once an actual Godot HTML5 export is produced, a re-exported build will require replacing the bundled web artifact and restarting/reloading Metro; it should not require Expo native prebuild unless a native dependency changes. A native `react-native-godot` integration would require a dev-client/native rebuild for library or `.pck` changes, and the exact rebuild is to be recorded when that integration is attempted.

## Build steps

```bash
cd app
npm install
npx expo prebuild
npx expo run:android
npx expo run:ios
npm run web
```

Godot HTML5 export must be placed in a WebView-accessible bundle before replacing the M0 placeholder. For this proof, the WebView hosts the same bridge contract in an HTML page while the actual Godot project remains in `godot/`.

## Known risks

- WebView JavaScript/WebAssembly performance may differ from native.
- iOS WebView and WASM support must be verified on the target browser/runtime.
- Native events, haptics, file access, and performance need separate native validation.
- The HTML proof is not a substitute for an actual Godot HTML5 export.

## Switch trigger

Switch back to native embedding when an iOS native proof passes on a macOS build environment, Android passes the same bridge round trip, and the native package is permissively licensed or replaced by an in-repo native integration. A native switch may be rejected if latency or bridge overhead breaks NFR-01.
