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

## Update 2026-12-16 (M9): real Godot web export embedded

- The Godot project now exports to HTML5/WASM with the `Web` preset in `godot/export_presets.cfg` (no threads, so no cross-origin isolation is needed). Output goes to `app/assets/godot/` and is not committed.
- `app/plugins/withGodotWebAssets.js` copies that folder into `android/app/src/main/assets/godot` during `npx expo prebuild`. Android's WebView loads `file:///android_asset/godot/index.html` with file access allowed.
- The export's `head_include` adds a `fetch()` replacement for `file://` URLs (the WebView cannot `fetch` local files) and queues bridge commands until the engine is ready.
- Godot's `WebTransport.gd` talks to the page through `JavaScriptBridge`: `window.receiveCommand(json)` in, `window.ReactNativeWebView.postMessage(json)` out. The JSON envelopes are unchanged.
- **Content updates:** after changing Godot code or assets, re-export, then run `npx expo prebuild --platform android --clean` (or copy the folder into `android/app/src/main/assets/godot` by hand) and rebuild with `npx expo run:android`. Metro reload alone does not pick up a new export.
- iOS and web still use the stand-in. Bundling the export for iOS is a later step.

## Update 2026-12-22: iOS bundles the export too; EAS uploads it

- `withGodotWebAssets.js` now also copies the export into `ios/<App>/godot` and adds it to the Xcode project as a folder reference in Copy Bundle Resources, so the app bundle holds `<App>.app/godot/index.html`.
- On iOS the match screen opens that file from `Paths.bundle` (`expo-file-system`) with `allowingReadAccessToURL` set to the whole `godot/` folder, so WKWebView can read the .js, .wasm and .pck next to it. The same `fetch()` polyfill loads them over `file://`.
- EAS only uploads what `.gitignore` allows, and the export is git-ignored. The repository-root `.easignore` replaces every `.gitignore` for EAS uploads: it mirrors them but keeps `app/assets/godot/`, and leaves out `godot/` and `art/`, which the app build does not need. Export before every EAS build.
- Not yet verified on an iPhone: WebGL2 and WASM in WKWebView, audio, touch and frame rate.

