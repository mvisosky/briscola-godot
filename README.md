# Briscola (Godot 4.7.2 / GDScript)

The classic Italian trick-taking card game, built in **Godot 4.7.2** (GDScript + `gl_compatibility` renderer).

2026-12-20 - Now on Google Play Store for Android. [Play Store Listing (external link)](https://play.google.com/store/apps/details?id=com.mvisosky.briscola "Briscola")

## Features
- **AI Opponents (4 difficulties):**
  - **Easy — Nonna Rosa:** Mostly random play.
  - **Medium — Zio Beppe:** Solid rule-based play.
  - **Hard — Il Professore:** Monte Carlo determinization + exact minimax endgame search.
  - **Insane — Il Conte:** Time-budgeted (~1 s) Bayesian likelihood-weighted Monte Carlo + fast in-place endgame solver.
- **Reactive Personas & Humour Dialogue:** Illustrated vector portraits that blink, breathe, think, and shift expression smoothly as the points spread turns for or against them, with toggleable speech-bubble quips (`Q`).
- **Game Modes & Matches:** **1 vs 1** and **2 vs 2 with partners** (including open *briscola parlata* table talk), plus **Single game**, **Best of 3**, and **Best of 5**.
- **11 Regional Card Decks:** **Classico** (house deck, Planet Earth origin flag) plus 10 illustrated regional decks (**Napoletane**, **Piacentine**, **Trevisane**, **Bergamasche**, **Bresciane**, **Trentine**, **Triestine**, **Primiera Bolognese**, **Sarde**, and French-suited **Lombarde/Milanesi**). Regional suit and rank names propagate across the Briscola badge, Card Tracker, Table Talk, and card tooltips. Filter by country flag on the **Card Decks** screen or press `F2` anywhere for the 40-card gallery.
- **Card Tracker & Tooltips:** Press `C` (or tap the bottom-left panel on tablets, or the **Card tracker** chip above your hand on phones) to track remaining counting cards, 0-point counts, points out, and briscole out. Enable **Show card rank tooltip** in **Options** to display each visible dealt/played card's suit, rank, and points rotated cleanly along the top edge of the card (and upright above the sideways Briscola trump card).
- **36 Languages:** Full multi-lingual UI, rules, deck descriptions, table talk, and persona quips across 36 languages (Latin, Cyrillic, Greek, Arabic/Hebrew RTL, Devanagari, and CJK/Hangul), with automatic OS language detection on first launch, Android 13+ per-app language support (`locales_config.xml`), and an instant in-app **Language** selector in **Options**. Authentic regional deck suit/rank names and Italian character names are preserved, with localized suit glosses (automatically hidden in Italian).
- **Options:** Platform-aware settings modal persisted to `user://options.cfg` — Music/SFX volume sliders, Language selector with 36-language scrollable picker, Deck selector with live 4-card fan preview & Browse Decks link, Card Tracker toggle, Opponent Quips toggle, and Card Rank Tooltip toggle, plus Window Size presets and Fullscreen/Windowed mode on Desktop (hidden on Android/iOS).
- **Procedural Audio:** 4 original "elevator music" songs synthesized live on a background thread (`MusicManager`) and procedural card sound effects (`shuffle`, `deal`, `play`, `sweep`).
- **Cross-Platform Responsive Layouts:** Tailored for Windows Desktop, Android Phone & Tablet (offline gameplay; Android requests only `INTERNET` and `ACCESS_NETWORK_STATE` for Firebase Crashlytics & Analytics, while Windows runs 100% offline), and future iOS iPhone/iPad export. Desktop and tablets use a 1280×800 landscape playfield; phones (short side under 600dp) are locked to **portrait** with their own layout on a 720-wide canvas — larger cards and text, full-width controls, and scrolling deck lists.

## Project Layout
- `src/core/` — Pure Briscola rules, AI solvers (`ai.gd`, `ai4.gd`), deck registry (`deck_styles.gd`), locale registry (`locales.gd`), tracker, and table-talk logic.
- `src/autoload/` — Singletons (`AppSettings`, `CrashReporter`, `DeckManager`, `LayoutMetrics`, `MusicManager`, `SfxManager`, `StatsManager`, `SteamBridge`).
- `src/scenes/` — `main`, `menu_scene`, `decks_scene`, `play_scene`, and `result_scene`.
- `src/ui/` — Shared widgets, overlays (`OptionsOverlay`, `DeckGalleryOverlay`, `HowToPlayOverlay`), `CardSprite`, `PortraitNode`, and `CardTrackerPanel`.
- `assets/decks/` — 11 imported deck folders (`45` PNGs per deck).
- `assets/fonts/` — Bundled Google Noto Sans fonts (`NotoSans-Regular`, `NotoSansArabicUI`, `NotoSansHebrew`, `NotoSansDevanagari`, plus `OFL.txt`).
- `assets/locale/` — Gettext translation template (`messages.pot`) and all 36 `.po` catalogs registered in `project.godot`.
- `tools/` — Procedural `deck_generator.tscn`, Python deck-sheet pipeline (`uv` scripts), `tools/i18n/` (`validate_po.py`, `apply_android_locales.ps1`), and `tools/android_firebase/` (Firebase Crashlytics & Analytics Gradle overlay + Godot Android plugin); excluded from builds (`export_presets.cfg`).
- `tests/` — Headless test suite (`test_runner.gd`); excluded from builds (`export_presets.cfg`).
- `decks/` — Local raw deck sprite sheets and staging/resized directories (ignored by Godot via `decks/.gdignore`).
- `steam/` — SteamPipe VDF templates and Steam deployment guide.

## Running Locally
Open `f:\Projects\briscola-godot` in Godot 4.7.2, or run from PowerShell:
```powershell
& "F:\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64.exe" --path "f:\Projects\briscola-godot"
```

### Controls
- **Click / Tap** a card (or press `1`–`3`) to play it.
- Hold **Space** (or hold the empty table on mobile) to speed up animations.
- `Esc` / **Menu** pauses; `F11` toggles fullscreen (desktop); `F2` opens the 40-card gallery.
- `C` (or tap the bottom-left panel) toggles the Card Tracker.
- `T` (or **Talk to partner**) opens table talk in 2 vs 2 (`1`–`7` to speak).
- `M` mutes/unmutes all sound; `N` toggles background music; `Q` toggles opponent quips.

## Tests, Verification & Deck Regeneration
```powershell
# Headless unit tests, solver parity, 4p talk tests, 36-locale checks, and music synth benchmark
& "F:\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe" --headless --path "f:\Projects\briscola-godot" --script res://tests/test_runner.gd -- --games=40

# Validate all 36 Gettext .po locale files (key coverage, plurals, and %s/%d placeholder parity)
uv run tools/i18n/validate_po.py

# Regenerate procedural card decks (skips prebuilt illustrated decks) + app icon
& "F:\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe" --path "f:\Projects\briscola-godot" res://tools/deck_generator.tscn
```

### Runtime Verification CLI Flags
Pass these after `--` when running from Godot or `briscola.exe`:
- `--simulate-device=phone|tablet|desktop` — Preview responsive mobile/desktop layouts without changing saved window settings. `phone` opens a portrait window (19.5:9 by default) with the phone layout.
- `--simulate-size=WxH` — Window size for the simulated device, e.g. `540x960` (16:9) or `480x1120` (21:9) to check other phone shapes.
- `--verify-shots=<dir>` — Capture screenshots across Menu, Decks, Options, 1v1/2v2 Gameplay (including the pause menu, the 61-point prompt, and table talk), and the Result screen into `<dir>`. Desktop and phone runs also capture How to play and the 40-card gallery.
- `--verify-deck=<id>` — Temporarily override the active deck style for a verification run.
- `--verify-lang=<code>` — Temporarily override the active UI locale (e.g. `en`, `it`, `de`, `ar`, `zh_CN`, `ja`, `hi`) for a verification run without altering `user://options.cfg`.
- `--verify-card-tooltip` / `--verify-no-card-tooltip` — Temporarily force card rank tooltips on or off for a verification run without altering `user://options.cfg`.
- `--verify-window` — Exercise window resize presets and fullscreen toggle on Desktop.
- `--autoplay` / `--autoplay4` — Auto-play the human seat (1v1 or 2v2) at accelerated speed.

## Localization & Translations

Briscola ships with **36 languages** registered in `Locales.ALL` (`src/core/locales.gd`) and `project.godot`: English (`en`), Italian (`it`), Arabic (`ar`, RTL), Bulgarian (`bg`), Catalan (`ca`), Simplified Chinese (`zh_CN`), Croatian (`hr`), Czech (`cs`), Danish (`da`), Dutch (`nl`), Estonian (`et`), Finnish (`fi`), French (`fr`), German (`de`), Greek (`el`), Hebrew (`he`, RTL), Hindi (`hi`), Hungarian (`hu`), Icelandic (`is`), Japanese (`ja`), Korean (`ko`), Latvian (`lv`), Lithuanian (`lt`), Norwegian Bokmål (`nb`), Polish (`pl`), Portuguese (`pt`), Romanian (`ro`), Russian (`ru`), Slovak (`sk`), Slovenian (`sl`), Spanish (`es`), Swedish (`sv`), Turkish (`tr`), Ukrainian (`uk`), Vietnamese (`vi`), and Zulu (`zu`).

- **OS Detection & Regional Fallback:** First launch defaults to `"auto"`, mapping the OS locale via `Locales.resolve_os_locale()`. Regional subtags fall back to their base language (`fr-CA` → `fr`, `pt-BR` → `pt`, `es-MX` → `es`, `de-AT` → `de`, `ar-EG` → `ar`, etc.), with explicit aliases for `no`/`nb`/`nn` → `nb`, legacy Android `iw` → `he`, `jp` → `ja`, and all `zh-*` variants → `zh_CN`. Users can switch languages live at any time from **Options → Language** (or its 36-language picker modal).
- **Fonts & Script Shaping:** `DrawUtils.ui_font()` combines bundled Google Noto Sans fonts (`NotoSans-Regular`, `NotoSansArabicUI`, `NotoSansHebrew`, `NotoSansDevanagari` under `assets/fonts/`, SIL OFL 1.1) with a locale-prioritized CJK `SystemFont` fallback. All four bundled Noto fonts share identical vertical metrics (`ascent`/`descent`/`height`), and multi-line prose wraps through `TextParagraph` (ICU word/CJK breaking and BiDi shaping).
- **Adding or Updating Strings:** Route user-facing copy through `Locales.t(key)` or `Locales.tn(singular, plural, n)` using sequential `%s`/`%d` placeholders (never POSIX `%1$s`), update `assets/locale/en.po` plus all 35 other `.po` files, regenerate the template, and validate:
  ```powershell
  uv run tools/i18n/validate_po.py --update-pot
  uv run tools/i18n/validate_po.py
  ```
  Spot-check layouts visually with `--verify-lang=<code>` (e.g. `de`, `ar`, `zh_CN`, `hi`, `it`).

## Adding New Card Decks

Each deck lives under `assets/decks/<style_id>/` and contains **45 PNG files**:

- `card_01.png` – `card_40.png` — `256×416` RGBA (`240×400` visible card centered inside an `8px` transparent anti-aliasing margin).
- `back.png` — `256×416` RGBA card back with the same `8px` transparent margin.
- `suit_1.png` – `suit_4.png` — `128×128` RGBA suit icons (used in the Briscola badge, Card Tracker, and card rank tooltips).

All textures under `assets/decks/` must be imported with `mipmaps/generate=true` (enabled by default in `project.godot`).

### Card Numbering & Suit Mapping

Face filenames follow `card_id = (suit - 1) * 10 + rank` (`card_01.png` .. `card_40.png`), where `suit` is `1..4` and `rank` is `1..10`:

| Suit (`1..4`) | Files in `assets/decks/<id>/` | Suit Icon | `latin` (Italian/Spanish) | `french` (Milanesi) | `german` (Salisburghesi-style) |
| :---: | :--- | :--- | :--- | :--- | :--- |
| **1** | `card_01.png` – `card_10.png` | `suit_1.png` | **Coppe** (Cups) | **Picche** (Pikes) | **Cuori** (Hearts) |
| **2** | `card_11.png` – `card_20.png` | `suit_2.png` | **Denari** (Coins) | **Fiore** (Flowers) | **Campane** (Bells) |
| **3** | `card_21.png` – `card_30.png` | `suit_3.png` | **Spade** (Swords) | **Quadri** (Squares) | **Foglie** (Leaves) |
| **4** | `card_31.png` – `card_40.png` | `suit_4.png` | **Bastoni** (Clubs) | **Cuori** (Hearts) | **Ghiande** (Acorns) |

### Rank Offsets Within Each Suit (`1..10`)

When staging cards inside `decks/deck-<name>/suit_<1..4>/`, name each rank file `card_01.png` through `card_10.png` according to this mapping:

| Rank (`card_XX`) | `latin` Rank | `french` Rank | `german` Rank | Briscola Points | Trick Strength (`10` = highest) |
| :---: | :--- | :--- | :--- | :---: | :---: |
| `card_01` (**1**) | Asso (`1`) | Asso (`A`) | Daus (`A`) | **11** | 10 |
| `card_02` (**2**) | Due (`2`) | Due (`2`) | Due (`2`) | 0 | 1 |
| `card_03` (**3**) | Tre (`3`) | Tre (`3`) | Tre (`3`) | **10** | 9 |
| `card_04` (**4**) | Quattro (`4`) | Quattro (`4`) | Quattro (`4`) | 0 | 2 |
| `card_05` (**5**) | Cinque (`5`) | Cinque (`5`) | Cinque (`5`) | 0 | 3 |
| `card_06` (**6**) | Sei (`6`) | Sei (`6`) | Sei (`6`) | 0 | 4 |
| `card_07` (**7**) | Sette (`7`) | Sette (`7`) | Sette (`7`) | 0 | 5 |
| `card_08` (**8**) | Fante (`8`) | Fante (`J`) | Unter (`U`) | **2** | 6 |
| `card_09` (**9**) | Cavallo (`9`) | Donna (`Q`) | Ober (`O`) | **3** | 7 |
| `card_10` (**10**) | Re (`10`) | Re (`K`) | Konig (`K`) | **4** | 8 |

### Workflow for Adding a Deck From a Sprite Sheet

The Python deck scripts in `tools/` (`extract_deck_cards.py`, `resize_deck_cards.py`, `install_resized_decks.py`, `generate_milanesi_assets.py`) declare PEP 723 dependencies and run via `uv run`. The `decks/` workspace folder has a `.gdignore` file so raw sheets and staging directories are excluded from Godot imports and game builds.

1. **Extract cards from a transparent sheet PNG** into `decks/deck-<name>/line_1..line_4/`:
   ```powershell
   uv run tools/extract_deck_cards.py -i decks/deck-<name>.png
   ```
2. **Organize suits & ranks** into `decks/deck-<name>/suit_1/` .. `suit_4/` with each card named `card_01.png` .. `card_10.png` matching the suit and rank tables above.
3. **Resize & pad** `decks/deck-*/suit_*/*.png` into sibling `decks/deck-<name>-resized/` folders (`256×416` RGBA with `8px` transparent padding):
   ```powershell
   # Batch-process all decks/deck-* folders (skips existing *-resized)
   uv run tools/resize_deck_cards.py

   # Or resize a single deck (optional: --fit-mode stretch|contain)
   uv run tools/resize_deck_cards.py -i decks/deck-<name>
   ```
4. **Install into `assets/decks/<style_id>/`**: add the mapping to `DECK_MAPPINGS` in `tools/install_resized_decks.py` and run:
   ```powershell
   uv run tools/install_resized_decks.py
   ```
   Ensure `back.png` (`256×416` with `8px` padding) and `suit_1.png` – `suit_4.png` (`128×128`) are present in `assets/decks/<style_id>/`. For decks with custom backs or dark-colored suits, see `tools/generate_milanesi_assets.py` for generating supersampled `back.png` and rim-outlined `suit_1..4.png` icons legible on dark green UI.
5. **Register the deck & import into Godot**:
   - Add the deck dictionary to `DeckStyles.get_all_styles()` in `src/core/deck_styles.gd` with `"prebuilt": true`, `"country"` (`"EARTH"`, `"IT"`, `"ES"`, `"FR"`, or `"DE"`), `"family"` (use `"house"` for `"EARTH"`), and `"suit_system"` (`"latin"`, `"french"`, or `"german"`). Keep `"blurb"` concise without an `"Illustrated <deck>:"` prefix.
   - Add its `DECK_BLURB_<ID>` translation key to `assets/locale/en.po` and all 35 other `.po` files, then regenerate `messages.pot` and validate with `uv run tools/i18n/validate_po.py --update-pot`.
   - Keep `src/` free of any references to `tools/` (excluded from exports by `export_presets.cfg`).
   - Update `_deck_styles_tests()` in `tests/test_runner.gd` with the new count and ID.
   - Import the new PNGs into Godot before running tests or exporting:
     ```powershell
     & "F:\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe" --headless --path "f:\Projects\briscola-godot" --import --quit
     ```

## Exporting (Windows Local, Steam, Android, iOS)
Export templates for **Godot 4.7.2.stable** must be installed (`Editor -> Manage Export Templates` inside Godot).

`build.ps1` supports `-Target Local|Steam|Android|AndroidBundle|All`, `-FirebaseEnv test|prod`, `-SkipTests`, `-RegenerateDecks`, `-AndroidDebug`, and `-GodotPath`:

- **Windows Standalone:** `./build.ps1 -Target Local` -> `release/windows/briscola.exe` & `release/briscola-win64.zip`
- **Windows Steam Depot:** `./build.ps1 -Target Steam` -> `release/steam-depot/` & `release/steam-vdf/` (see [steam/README-STEAM.md](steam/README-STEAM.md))
- **Android APK (emulators & sideloading):** `./build.ps1 -Target Android` -> `release/android/briscola.apk`, from the `"Android"` export preset. Install it with `adb install -r release/android/briscola.apk` or by dragging it onto a running emulator. Without a release keystore (or with `-AndroidDebug`) the APK is signed with Godot's debug keystore.
- **Android App Bundle (Play Console upload):** `./build.ps1 -Target AndroidBundle` -> `release/android-bundle/briscola.aab`, from the `"Android Play Store"` export preset. A bundle cannot be installed on a device directly, and Play Console only accepts a release-signed one, so this target stops if no release keystore is available.
- **Android setup, locales, Firebase & signing:** Godot 4.7.2 uses ETC2/ASTC VRAM compression (`textures/vram_compression/import_etc2_astc=true`) and the template's default SDK (`minSdk 24` / `targetSdk 36`); both presets build through the Gradle template in `android/`. That folder is git-ignored — Godot generates it from its export templates — so on a fresh clone `build.ps1` installs it automatically during the first Android export. On every Android export, `build.ps1` runs `tools/i18n/apply_android_locales.ps1` (independent of Firebase) to generate `android/build/src/main/res/xml/locales_config.xml` from `src/core/locales.gd` and wire `android:localeConfig="@xml/locales_config"` into `AndroidManifest.xml` for Android 13+ per-app language settings, and applies the tracked Firebase Crashlytics + Analytics overlay (`tools/android_firebase/apply_overlay.ps1`) using `google-services.test.json` (default for `-Target Android`, automatically appending `-test` to `versionName`) or `google-services.prod.json` (required by default for `-Target AndroidBundle`, no suffix; override with `-FirebaseEnv test|prod`, all `google-services*.json` are git-ignored). Configure the Android SDK path in Godot (`Editor Settings -> Export -> Android`). For release signing, `build.ps1` reads `keystore.properties` in the project root (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`; git-ignored) and hands it to Godot for that export only; if the file is absent it uses the keystore set on the preset (`Project -> Export -> Android -> Keystore`). The two presets hold their own copies of the package name and version, so change `version/code` and `version/name` in both — `build.ps1` warns when they differ.
- **iOS (iPhone & iPad):** Open `export_presets.cfg` preset `"iOS"` on macOS with Xcode & Apple signing configured.

### Running on an Android Emulator
`emulator.ps1` starts a virtual device, installs `release/android/briscola.apk` on it, and launches the game. It finds the Android SDK through `ANDROID_HOME`, so `adb` and `emulator` do not need to be on `PATH`.

```powershell
./emulator.ps1 -List                              # virtual devices and whether they are running
./emulator.ps1 medium_phone                       # start if needed, install the APK, launch the game
./emulator.ps1 medium_tablet -Action Start        # one step at a time: Start | Install | Launch | Stop
./emulator.ps1 medium_phone -Action Install -Reinstall   # replace a copy signed with another key (wipes its saved data)
./emulator.ps1 medium_phone -Action Stop -Force   # end an emulator that has frozen
```

A device whose short side is under 600dp (e.g. `medium_phone`) gets the portrait phone layout; a larger one (e.g. `medium_tablet`) gets the landscape tablet layout. Once its menu is on screen the game logs one line stating which it chose (`Briscola ready: phone layout, canvas 720x1600, bounds ...`), visible with `adb logcat -s godot`. `-Action Stop` waits until the emulator has fully exited: it saves its state on the way out, and restarting it before that finishes can freeze it.

### Screen Orientation (Android & iOS)
`display/window/handheld/orientation` is set to **Sensor** so the exported manifest / plist allows both orientations. `LayoutMetrics` then locks the device at startup: **portrait** on phones, **sensor-landscape** on tablets (`DisplayServer.screen_set_orientation`). Keep the project setting on Sensor — pinning it to landscape or portrait would stop one of the two device classes from rotating into its layout.

### Layout Code Conventions
All screens are positioned in code. `LayoutMetrics.left/right/top/bottom` are the visible (safe-area) bounds in playfield coordinates, and `(640, 400)` is always the screen centre. Landscape code may assume the 1280×800 playfield; portrait code (gated on `LayoutMetrics.is_portrait`) must anchor to those bounds, because a phone's canvas is 720 wide and 1240–1700 tall depending on the device.

Touch input: every control handles `InputEventScreenTouch` / `InputEventScreenDrag` itself, so `input_devices/pointing/emulate_mouse_from_touch` is switched **off** in `project.godot`. With it on, Android delivers each touch twice (as a touch and as an imitation mouse event) and toggles fire twice. When scrolling content under the finger, use the drag's `relative` movement, not its `position` inside the moving control.
