<div align="center">

# PIXODO

**A pixel-art todo for people who procrastinate — built around the psychology of starting.**

Web demo: **https://xiaheduofanshi.github.io/pixodo/** · Android APK: **[pixodo-android-arm64.apk](pixodo-android-arm64.apk)** (19 MB, arm64)

</div>

![PIXODO — TODAY](docs/screenshots/preview-app-today.png)

PIXODO is a small pixel-art todo app for people who keep putting things off. Instead of a
list of guilt, it is built around one idea: **make the first step so small that starting is
easier than not starting**. Every completed thing drops a coin in a glass jar, and the coins
buy furniture for a little 3D voxel room that grows with your effort.

It ships as two apps that share the same rules and state model:

| | |
| --- | --- |
| **Web (PWA)** | A single `index.html` — works in any modern browser, installable, offline-ready via a service worker. Open `index.html?demo=1` for a sample state. |
| **Android (Flutter + Rust)** | A real Flutter app whose rules, economy, catalog and state live in a Rust core (`pixodo_core`) called over FFI. Prebuilt APK in this repo. |

## What's inside

- **2-minute starts** — a task can begin with a tiny first action, so the brain stops
  treating it as a threat (TMT / Zeigarnik — see [PSYCHOLOGY.md](PSYCHOLOGY.md)).
- **If-then plans, micro-steps, gentle restarts** — "carried 3 days — still fine" instead of
  overdue red marks.
- **A glass coin jar** — every calm minute drops a pixel coin. Coins are the only currency.
- **A 3D voxel room** — 20 recolourable furniture pieces (6 colourways each) bought with coins.
  The room is a progress bar you actually want to look at.
- **4 animated pixel backgrounds** — HILLS, SEA, CITY, DESERT — plus 4 room lighting scenes.
- **11 themes** — TOKYO NIGHT / DAY, GAME BOY, AMBER CRT, NEON ARCADE, SAKURA, MOSS,
  MATCHA LATTE, SAKURA FUBUKI, INK & CINNABAR, DOS BLUE. Each recolours the whole app.
- **A farm-and-harvest focus page** — plant a pixel crop for a 10 / 25 / 45 / 60 min focus
  session; leaving wilts it, finishing harvests it.
- **Strong focus mode** — a full-screen centred session that locks the phone, blocks tab
  switching and needs a long-press to force-unlock.
- **Task reminders** — pick a date and time; the alarm still fires with the app closed.
- **Background keep-alive** — a low-priority foreground service, a 4-hour heartbeat and a
  boot receiver re-arm the reminders. Settings → *Background & reminders*.
- **WebDAV sync** (Android) and a **copy / paste sync code** (no server) for moving state
  between devices.
- **English / 中文** — every screen, item, theme and notification is translated.
- **8-bit sounds and haptics** — all generated as tiny WAVs, all switchable.

<table>
  <tr>
    <td><img src="docs/screenshots/preview-app-room.png" width="220" alt="ROOM: voxel room and shop"></td>
    <td><img src="docs/screenshots/preview-app-calm.png" width="220" alt="CALM: coin jar breathing session"></td>
    <td><img src="docs/screenshots/preview-app-focus.png" width="220" alt="FOCUS: farm page"></td>
    <td><img src="docs/screenshots/preview-app-themes.png" width="220" alt="11 themes"></td>
  </tr>
  <tr>
    <td align="center">ROOM</td>
    <td align="center">CALM</td>
    <td align="center">FOCUS</td>
    <td align="center">THEMES</td>
  </tr>
</table>

More screens in [`docs/screenshots`](docs/screenshots).

## Repository layout

```
index.html            the web app (this is also the GitHub Pages site)
sw.js  icons/  fonts/ service worker + icons + compressed pixel font (WOFF)
docs/screenshots/     preview images rendered by the Flutter widget tests
android-flutter/      the Android app: Flutter UI (lib/), tests (test/), Rust core (rust/)
PSYCHOLOGY.md         the research notes behind every feature
```

- `android-flutter/lib/main.dart` — app shell, pages (TODAY / CALM / FOCUS / ROOM), settings,
  reminder and keep-alive bridges (`MethodChannel('pixodo/notify')`, `pixodo/system`).
- `android-flutter/lib/scene.dart` — `LandscapePainter` (4 backgrounds), `JarPainter` (glass
  jar + block coin heap), `TreePainter`, confetti.
- `android-flutter/lib/room3d.dart` — isometric voxel room renderer (one `drawVertices` call
  per frame, anti-aliasing off for crisp pixels).
- `android-flutter/lib/core.dart` — `dart:ffi` binding (`pixodo_new`, `pixodo_dispatch`,
  `pixodo_catalog`, `pixodo_demo`, `pixodo_free`).
- `android-flutter/rust/pixodo_core/src/lib.rs` — the rules: state, coins, calm settlement,
  recall schedule, catalog of 20 items and 11 themes, room scene, tints, `keepAlive` flag.
- `android-flutter/android/app/src/main/kotlin/...` — Kotlin: `PixodoNotify` (AlarmManager
  notifications), `ReminderReceiver`, `KeepAliveService` (foreground service),
  `HeartbeatReceiver`, `BootReceiver`, `PixodoReplan` (re-arm reminders from the saved state).

## Build the Android app

Needs Rust + `cargo-ndk` + Android NDK, Flutter (tested with Flutter 3.50.4 / Dart 3.14.4),
Android SDK 36.

```bash
cd android-flutter
flutter pub get
flutter test            # widget tests need the host lib:
                        # cp rust/pixodo_core/target/release/pixodo_core.dll libpixodo_core.so
flutter build apk --release
flutter build apk --release --split-per-abi
```

The APK bundles `libpixodo_core.so` for the three ABIs; the Dart side opens it with
`DynamicLibrary.open('libpixodo_core.so')`.

## Tests

- Rust: `cargo test` in `android-flutter/rust/pixodo_core` — 15 unit tests.
- Flutter: `flutter test` in `android-flutter` — 28 tests (widgets, reminders, sync, keep-alive,
  perf benchmarks and screenshot rendering).

## Web shortcuts

- `/` focus add box · `s` start 2:00 · `d` done · `Enter` add
- the room canvas: drag to turn, double-click to reset

## License

[MIT](LICENSE)