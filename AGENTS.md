# AGENTS.md

Guidance for coding agents working on this repository. `README.md` covers features, controls, the deck pipeline and export setup in full; this file is the short list of things you need to change the code safely.

## Project

Briscola, an Italian trick-taking card game. Godot **4.7.2**, GDScript only, `gl_compatibility` renderer. Ships for Windows desktop and Android (phone and tablet). There is an iOS preset, but it can only be exported on macOS, so the phone layout is untested on iOS.

## Environment

- Windows, PowerShell 7. Godot is not on `PATH`. On the development machine it is at `F:\Godot_v4.7.2-stable_win64\`; `build.ps1` takes `-GodotPath` for other locations.
- Use `Godot_v4.7.2-stable_win64_console.exe` for anything scripted. The other exe is a GUI program: PowerShell does not wait for it or capture its output.
- There is no `python` on the machine. The Python tools in `tools/` run through `uv run`.
- The Android SDK is found through `ANDROID_HOME`. `adb` and `emulator` are not on `PATH`; use `emulator.ps1`.

## Commands

```powershell
$godot = "F:\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe"

# Unit tests (exit code 1 on any failure)
& $godot --headless --path . --script res://tests/test_runner.gd -- --games=20

# Run the game; preview another device class in a desktop window
& $godot --path .
& $godot --path . -- --simulate-device=phone      # phone | tablet | desktop
& $godot --path . -- --simulate-device=phone --simulate-size=540x960

# Screenshot every screen into a folder, then exit
& $godot --path . -- --simulate-device=phone --verify-shots=C:\some\folder
& $godot --path . -- --simulate-device=phone --verify-lang=it --verify-shots=C:\some\folder

# Validate all 36 Gettext .po locale files (keys, plurals, placeholders)
uv run tools/i18n/validate_po.py

# Re-import assets after adding or changing files under assets/
& $godot --headless --path . --import --quit

# Builds (run the tests first unless -SkipTests)
./build.ps1 -Target Local                         # release/windows/briscola.exe + zip
./build.ps1 -Target Android                       # release/android/briscola.apk (Firebase: test)
./build.ps1 -Target AndroidBundle                 # release/android-bundle/briscola.aab (Firebase: prod, needs release key)
./build.ps1 -Target AndroidBundle -FirebaseEnv test # release-signed internal-test AAB (Firebase: test)

# Android emulator: start, install the APK, launch
./emulator.ps1 medium_phone         # portrait phone layout
./emulator.ps1 medium_tablet        # landscape tablet layout
```

The remaining flags (`--verify-deck`, `--verify-lang`, `--verify-card-tooltip`, `--verify-window`, `--autoplay`) are listed in `README.md`.

## Architecture

- `src/core/` — rules, AI, deck registry, locales (`locales.gd`), tracker, table talk. Plain `RefCounted` classes with `class_name`. They use no autoloads, scene tree or display calls (only `TranslationServer`, which is a built-in engine singleton), which is what lets the tests run headless. Keep it that way.
- `src/autoload/` — eight singletons, registered in `project.godot`: `LayoutMetrics`, `AppSettings`, `StatsManager`, `DeckManager`, `SfxManager`, `MusicManager`, `SteamBridge`, `CrashReporter`.
- `src/scenes/` — `main.tscn` is the root shell: felt background, the active scene, the options and gallery overlays, global hotkeys and the verification runners. `main.switch_scene(name, params)` instantiates `menu`, `decks`, `play` or `result` and calls its `enter(main, params)`.
- `src/ui/` — shared widgets and overlays (`StyledButton`, `CardSprite`, `PortraitNode`, `CardTrackerPanel`, `DrawUtils`, and the options, gallery and how-to-play overlays).
- `assets/locale/` — Gettext translation template (`messages.pot`) and all 36 `.po` files registered in `project.godot`.
- `assets/fonts/` — bundled Noto Sans fonts (`NotoSans-Regular`, `NotoSansArabicUI`, `NotoSansHebrew`, `NotoSansDevanagari`), combined with a locale-prioritized CJK `SystemFont` fallback in `DrawUtils.ui_font()`.
- `tests/` and `tools/` are excluded from every export preset (`exclude_filter="tools/*,tests/*,google-services*.json,skills-lock.json"`). Nothing under `src/` may reference them.

**All UI is built in code.** The `.tscn` files other than `main.tscn` are a single node with a script. Each screen computes positions in `_make_layout()`, creates controls in `_build()` and paints in `_draw_*()`. To move or resize something, edit those functions, not a scene file.

## Layout rules

There are three device classes and two layouts:

| Class | Decided by | Layout |
| :--- | :--- | :--- |
| Desktop | not a mobile OS | Landscape, 1280×800 playfield |
| Tablet | short side ≥ 600dp | Landscape, 1280×800 playfield |
| Phone | short side < 600dp | Portrait, canvas 720 wide and 1240–1700 tall |

- Phone code lives in branches gated on `LayoutMetrics.is_portrait` (`_make_layout_portrait()`, `_build_portrait()`, `_draw_hud_portrait()` and so on). A phone change must not alter the landscape path, and the reverse.
- `(640, 400)` is the screen centre in both layouts. `LayoutMetrics.left`, `right`, `top` and `bottom` are the visible bounds, already inset for notches and gesture bars. Landscape code may assume 0–1280 × 0–800. Portrait code must anchor to those four bounds, because the canvas height varies by device.
- Portrait targets: no text under 20 units, main buttons about 84 units tall (1 unit is roughly 0.55dp on a typical phone).
- Text that can run long (deck names, regional suit and rank names) goes through `DrawUtils.fit_font_size`, `draw_text_fit` or `draw_text_wrapped`. On `StyledButton`, set `fit_text`.
- Modal dimming rectangles come from `LayoutMetrics.dim_rect()`, so they cover the notch and gesture strips.
- Leave `display/window/handheld/orientation` on Sensor (6). `LayoutMetrics` locks phones to portrait and tablets to landscape at startup; pinning the project setting stops one of them from rotating into its layout.

## Localization & text rules

The app supports **36 languages** (`Locales.ALL` in `src/core/locales.gd`), including Latin, Cyrillic, Greek, Arabic/Hebrew (RTL), Devanagari, and CJK/Hangul scripts.

- **Always use `DrawUtils.ui_font()`** instead of `ThemeDB.fallback_font` so non-Latin scripts never render missing-glyph boxes. Never mutate a live `SystemFont.font_names` at runtime (rebuilding a `SystemFont` attached to a `FontVariation` crashes Godot's `TextServer` on Android), and keep bundled fonts on UI-matched vertical metrics (e.g. `NotoSansArabicUI`, not standard `NotoSansArabic`) so `get_height()`/`get_ascent()` stay identical across all languages. If adding a new font, also update `TERMS.md` and `assets/fonts/OFL.txt`.
- **RTL control positioning:** On any custom-positioned `Control`, set `layout_direction = Control.LAYOUT_DIRECTION_LTR` in `_init()` (or *before* assigning `.position`/`.size`, and `layout_direction = 2` in `.tscn` files). Setting `layout_direction` after `.position` under an RTL locale (`ar`/`he`) negates the X offset and pushes controls off-screen.
- **Always wrap text through `DrawUtils`** (`draw_paragraph`, `draw_text_wrapped`, `measure_wrapped`, backed by `TextParagraph`). Never split prose on `" "` — Chinese and Japanese do not use spaces between words.
- **Route all new user-facing copy through `Locales.t(key)` or `Locales.tn(singular, plural, n)`**, add the key to `assets/locale/en.po` + all other 35 `.po` files, regenerate `messages.pot` with `uv run tools/i18n/validate_po.py --update-pot`, and verify `uv run tools/i18n/validate_po.py` exits 0. Never use `%1$s` positional placeholders — GDScript `%` only supports sequential `%s`/`%d`.
- **Keep canonical telemetry & hooks untranslated:** `CrashReporter` keys/breadcrumbs/events and the `Briscola ready:` log line must stay in English.
- **Authentic card terms & personas:** Keep deck-origin suit/rank names (`Coppe`, `Cavallo`, `Donna`, etc.) and Italian persona names (`Nonna Rosa`, `Zio Beppe`, `Il Professore`, `Il Conte`). Use `DeckManager.suit_name_gloss()` for secondary suit glosses (automatically suppressed in Italian).
- **Live switching & expansion headroom:** Scenes and overlays must connect to `AppSettings.language_changed` to refresh immediately without restart. Keep `StyledButton.fit_text = true` (default) and fit/wrap labels so 30–60% longer translations (German, Finnish, Russian) never clip; respect `Locales.is_rtl()` / `DrawUtils.text_dir()` for directional layouts.

## Touch input

`input_devices/pointing/emulate_mouse_from_touch` is **off**. Controls handle `InputEventMouseButton` and `InputEventScreenTouch` separately. Turning emulation back on makes Android deliver every touch twice, so toggles fire twice and cancel out.

- A new interactive control needs both branches, or it will work on desktop and not on a phone (or the reverse).
- When scrolling content under a finger, use the drag event's `relative`, not its `position` inside the control that is moving.
- Inside `_gui_input` / `gui_input` callbacks, call `accept_event()` *before* emitting signals or closing overlays, and defer modal teardown or control rebuilds with `call_deferred(...)` so controls are never freed mid-event on Android.

## Verifying a change

1. Run the unit tests (`tests/test_runner.gd`, which also validates all 36 locales) and `uv run tools/i18n/validate_po.py` after any text/locale edit.
2. For any UI change, follow the `verify-layout` skill: capture every screen for `desktop`, `tablet` and `phone` before the change, capture again after, and compare. The Card Decks, Options, and Language Picker screens are static and must match pixel for pixel on any device class you did not mean to touch; gameplay screens differ by deal and animation and are judged by eye. For portrait work, include the 16:9 and 21:9 phone shapes; for localization/text work, also spot-check `-Lang de`, `-Lang ar`, `-Lang zh_CN`, `-Lang hi`, and `-Lang it`.
3. Touch, orientation and safe-area behaviour only show on Android. Follow the `android-device-check` skill: build the APK and drive it on both emulators.

Two traps:

- The test suite includes a timing benchmark for the music synth. It fails when the machine is busy, for example while an emulator is running the game. Re-run on an idle machine before treating it as a regression.
- Desktop simulation uses the mouse, so it cannot reproduce touch bugs.

## Skills

Step-by-step procedures with their scripts, under `.agents/skills/`. Read the `SKILL.md` before starting the task it covers.

- `verify-layout` — screenshot capture and pixel comparison across device classes (`capture-shots.ps1`, `compare-shots.ps1`, `contact-sheet.ps1`).
- `android-device-check` — install and drive the game on the emulators: taps, swipes, screenshots, log, orientation (`device.ps1`).
- **Firebase agent skills** (`firebase-basics`, `firebase-crashlytics`, `firebase-analytics`, etc.) — installed at the **project level only** under `.agents/skills/` (never globally). Always use these for Firebase tasks; update locally via `npx -y skills update --agent antigravity --yes`.

Two hooks in the game exist for these checks. During a `--verify-shots` run, buttons ignore mouse hover (`StyledButton.hover_enabled`), so the real mouse pointer cannot change a screenshot. And once the menu is on screen the game prints one line, `Briscola ready: <layout> layout, canvas WxH, bounds ...`, which the emulator helper waits for and which states the layout the device was given.

## Android builds

- Use `build.ps1`. A hand-run CLI export through Gradle never returns unless the Gradle daemon is disabled (`GRADLE_OPTS=-Dorg.gradle.daemon=false -Dkotlin.compiler.execution.strategy=in-process`); the script sets this.
- Two presets: `"Android"` (APK, for emulators and sideloading) and `"Android Play Store"` (AAB). Each holds its own package name, `version/code` and `version/name`. Change both; `build.ps1` warns when they differ.
- `android/` is the Gradle build template, generated from Godot's export templates and git-ignored. `build.ps1` reinstalls it when missing and applies `tools/android_firebase/apply_overlay.ps1` using `google-services.test.json` (default for `-Target Android`, adds `-test` `versionNameSuffix`) or `google-services.prod.json` (required by default for `-Target AndroidBundle`, no suffix; override with `-FirebaseEnv test|prod`). Do not edit or commit `android/`.
- `apply_overlay.ps1` also strips `com.google.android.gms.permission.AD_ID` (`tools:node="remove"`) and sets `google_analytics_adid_collection_enabled=false` in `android/build/src/main/AndroidManifest.xml` so Play Console's "No advertising ID" declaration stays valid.
- `tools/i18n/apply_android_locales.ps1` runs on every Android export (independent of Firebase) to generate `android/build/src/main/res/xml/locales_config.xml` from `src/core/locales.gd` and wire `android:localeConfig="@xml/locales_config"` into `AndroidManifest.xml` for Android 13+ per-app language settings.
- `emulator.ps1 <avd> -Action Stop` waits for the emulator to exit. Starting one again before it has finished saving state can freeze it.

## Files to handle with care

- **Secrets & Firebase configs:** `keystore.properties`, `*.jks`, `.godot/export_credentials.cfg`, and `google-services*.json` (`google-services.test.json`, `google-services.prod.json`) are git-ignored (and excluded from `.pck` exports). Never print their secret values, copy them into other files, or commit them.
- `export_presets.cfg` is rewritten by the Godot editor. Make targeted edits and keep diffs small.
- `release/` is build output and git-ignored.
- `decks/` and `docs/` each contain a `.gdignore`. Keep it: without it Godot imports the images there and packs them into every build.
- `*.import` and `*.uid` sidecar files are tracked. Commit the ones Godot generates for new assets and scripts, and move them together with the file they belong to.
- Player data is in `user://options.cfg` and `user://stats.cfg`. `--verify-deck`, `--verify-lang`, and `--verify-card-tooltip` override a setting for one run without saving it.

## Code style

- Tabs for indentation. Static types on variables, parameters and return values.
- `class_name` on anything shared; a `##` doc comment under `extends` saying what the file is for.
- `snake_case` functions and variables, a leading `_` on private members, `UPPER_SNAKE` constants.
- Layout values travel as a `Dictionary` built once per layout pass (`_L` in `play_scene.gd`); add a key there before adding a new member variable.
- Comment the reason for a non-obvious number or workaround, not what the line does.

## Adding a deck

Follow "Adding New Card Decks" in `README.md`. In short: 45 PNGs under `assets/decks/<style_id>/`, register the deck in `DeckStyles.get_all_styles()`, add its `DECK_BLURB_<ID>` translation key to `assets/locale/en.po` + all 35 other `.po` files (validate with `uv run tools/i18n/validate_po.py --update-pot`), update the count and ID in `_deck_styles_tests()` in `tests/test_runner.gd`, then re-import.
