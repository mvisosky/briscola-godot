# Briscola (Godot 4.7.2 / GDScript)

The classic Italian trick-taking card game, built in **Godot 4.7.2** (GDScript + `gl_compatibility` renderer).

## Features
- **AI Opponents (4 difficulties):**
  - **Easy — Nonna Rosa:** Mostly random play.
  - **Medium — Zio Beppe:** Solid rule-based play.
  - **Hard — Il Professore:** Monte Carlo determinization + exact minimax endgame search.
  - **Insane — Il Conte:** Time-budgeted (~1 s) Bayesian likelihood-weighted Monte Carlo + fast in-place endgame solver.
- **Reactive Personas & Humour Dialogue:** Illustrated vector portraits that blink, breathe, think, and shift expression smoothly as the points spread turns for or against them, with toggleable speech-bubble quips (`Q`).
- **Game Modes & Matches:** **1 vs 1** and **2 vs 2 with partners** (including open *briscola parlata* table talk), plus **Single game**, **Best of 3**, and **Best of 5**.
- **11 Regional Card Decks:** **Classico** (house deck, Planet Earth origin flag) plus 10 illustrated regional decks (**Napoletane**, **Piacentine**, **Trevisane**, **Bergamasche**, **Bresciane**, **Trentine**, **Triestine**, **Primiera Bolognese**, **Sarde**, and French-suited **Lombarde/Milanesi**). Regional suit and rank names propagate across the Briscola badge, Card Tracker, Table Talk, and card tooltips. Filter by country flag on the **Card Decks** screen or press `F2` anywhere for the 40-card gallery.
- **Card Tracker & Tooltips:** Press `C` (or tap the bottom-left panel on mobile) to track remaining counting cards, 0-point counts, points out, and briscole out. Enable **Show card rank tooltip** in **Options** to display each visible dealt/played card's suit, rank, and points rotated cleanly along the top edge of the card (and upright above the sideways Briscola trump card).
- **Options:** Platform-aware settings modal persisted to `user://options.cfg` — Music/SFX volume sliders, Deck selector with live 4-card fan preview & Browse Decks link, Card Tracker toggle, Opponent Quips toggle, and Card Rank Tooltip toggle, plus Window Size presets and Fullscreen/Windowed mode on Desktop (hidden on Android/iOS).
- **Procedural Audio:** 4 original "elevator music" songs synthesized live on a background thread (`MusicManager`) and procedural card sound effects (`shuffle`, `deal`, `play`, `sweep`).
- **Cross-Platform Responsive Layouts:** Tailored for Windows Desktop, Android Phone & Tablet (with minimal offline permissions), and future iOS iPhone/iPad export.

## Project Layout
- `src/core/` — Pure Briscola rules, AI solvers (`ai.gd`, `ai4.gd`), deck registry (`deck_styles.gd`), tracker, and table-talk logic.
- `src/autoload/` — Singletons (`AppSettings`, `DeckManager`, `LayoutMetrics`, `MusicManager`, `SfxManager`, `StatsManager`, `SteamBridge`).
- `src/scenes/` — `main`, `menu_scene`, `decks_scene`, `play_scene`, and `result_scene`.
- `src/ui/` — Shared widgets, overlays (`OptionsOverlay`, `DeckGalleryOverlay`, `HowToPlayOverlay`), `CardSprite`, `PortraitNode`, and `CardTrackerPanel`.
- `assets/decks/` — 11 imported deck folders (`45` PNGs per deck).
- `tools/` — Procedural `deck_generator.tscn` and Python deck-sheet pipeline (`uv` scripts); excluded from builds (`export_presets.cfg`).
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
# Headless unit tests, solver parity, 4p talk tests, and music synth benchmark
& "F:\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe" --headless --path "f:\Projects\briscola-godot" --script res://tests/test_runner.gd -- --games=40

# Regenerate procedural card decks (skips prebuilt illustrated decks) + app icon
& "F:\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe" --path "f:\Projects\briscola-godot" res://tools/deck_generator.tscn
```

### Runtime Verification CLI Flags
Pass these after `--` when running from Godot or `briscola.exe`:
- `--simulate-device=phone|tablet|desktop` — Preview responsive mobile/desktop layouts without changing saved window settings.
- `--verify-shots=<dir>` — Capture screenshots across Menu, Decks, Options, and 1v1/2v2 Gameplay into `<dir>`.
- `--verify-deck=<id>` — Temporarily override the active deck style for a verification run.
- `--verify-card-tooltip` — Temporarily enable card rank tooltips for a verification run without altering `user://options.cfg`.
- `--verify-window` — Exercise window resize presets and fullscreen toggle on Desktop.
- `--autoplay` / `--autoplay4` — Auto-play the human seat (1v1 or 2v2) at accelerated speed.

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
   - Keep `src/` free of any references to `tools/` (excluded from exports by `export_presets.cfg`).
   - Update `_deck_styles_tests()` in `tests/test_runner.gd` with the new count and ID.
   - Import the new PNGs into Godot before running tests or exporting:
     ```powershell
     & "F:\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe" --headless --path "f:\Projects\briscola-godot" --import --quit
     ```

## Exporting (Windows Local, Steam, Android, iOS)
Export templates for **Godot 4.7.2.stable** must be installed (`Editor -> Manage Export Templates` inside Godot).

`build.ps1` supports `-Target Local|Steam|Android|All`, `-SkipTests`, `-RegenerateDecks`, `-AndroidDebug`, and `-GodotPath`:

- **Windows Standalone:** `./build.ps1 -Target Local` -> `release/windows/briscola.exe` & `release/briscola-win64.zip`
- **Windows Steam Depot:** `./build.ps1 -Target Steam` -> `release/steam-depot/` & `release/steam-vdf/` (see [steam/README-STEAM.md](steam/README-STEAM.md))
- **Android (APK, minimal offline permissions):** Godot 4.7.2 uses ETC2/ASTC VRAM compression (`textures/vram_compression/import_etc2_astc=true`) and the prebuilt template's default SDK (`minSdk 24` / `targetSdk 36`, no Gradle override needed). Configure Android SDK & debug keystore paths in Godot (`Editor Settings -> Export -> Android`), then run `./build.ps1 -Target Android` -> `release/android/briscola.apk`. If no release keystore is configured, `build.ps1` automatically signs a sideloadable APK with Godot's debug keystore (configure `Keystore -> Release` in `Project -> Export -> Android` for Play Store releases).
- **iOS (iPhone & iPad):** Open `export_presets.cfg` preset `"iOS"` on macOS with Xcode & Apple signing configured.
