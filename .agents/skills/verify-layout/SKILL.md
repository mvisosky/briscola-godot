---
name: verify-layout
description: Screenshot check for UI and layout changes in the Briscola Godot project. Captures every screen for desktop, tablet and phone, compares the result pixel by pixel with a capture taken before the change, and shows exactly what moved. Use this before and after any edit under src/scenes/ or src/ui/, to LayoutMetrics, or to anything else that draws or positions something on screen, even when the change "should only affect" one device class - and whenever asked to check, verify, screenshot or review how the game looks on desktop, tablet or phone. The unit tests do not cover the UI, so this is the only check that catches a shifted button or clipped text.
---

# Verify layout

The game has two layouts (landscape for desktop and tablet, portrait for phones) built in code from shared helpers. A change made for one device class can shift another, and the unit tests do not look at the screen. This skill captures every screen before and after a change, so "nothing else moved" is something you checked, not something you assumed.

All paths below are relative to the project root. Keep captures **outside the project folder**: Godot imports every PNG it finds inside the project and packs it into builds.

## Steps

### 1. Capture "before"

Do this before editing anything.

```powershell
./.agents/skills/verify-layout/scripts/capture-shots.ps1 -OutDir C:\Temp\briscola-shots\before
```

Each config opens a game window that walks through the screens by itself and closes, about 15 seconds each. By default it captures `desktop`, `tablet` and `phone`.

If the code is already changed, take the baseline from a second checkout of the last commit (git worktrees share the repository, so this does not disturb your working tree):

```powershell
git worktree add --detach ..\briscola-baseline HEAD
& "F:\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe" --headless --path ..\briscola-baseline --import --quit
./.agents/skills/verify-layout/scripts/capture-shots.ps1 -OutDir C:\Temp\briscola-shots\before -ProjectPath ..\briscola-baseline
git worktree remove --force ..\briscola-baseline
```

The import step is needed once per checkout and takes well under a minute: a fresh checkout has no imported card images.

A baseline from an older commit can lack screens or options that exist now. The comparison reports those as `ONLY IN AFTER` or `SIZE CHANGED`; that describes the history, not a fault in your change.

### 2. Make the change, then capture "after"

Use the same options as the "before" capture, or the two sets cannot be compared.

```powershell
./.agents/skills/verify-layout/scripts/capture-shots.ps1 -OutDir C:\Temp\briscola-shots\after
```

### 3. Compare

```powershell
./.agents/skills/verify-layout/scripts/compare-shots.ps1 -Before C:\Temp\briscola-shots\before -After C:\Temp\briscola-shots\after
```

It prints one row per screen and writes a difference picture for each screen that changed, into `C:\Temp\briscola-shots\diff`. A difference picture is the "after" screenshot dimmed, with every changed pixel in magenta.

### 4. Read the result

| Result | Meaning | What to do |
| :--- | :--- | :--- |
| `identical` | Not one pixel changed. | Nothing. |
| `CHANGED` | A **static** screen differs. These have no animation, so your change caused it. | Open the difference picture. Intended: say so in the report. Not intended: fix it. |
| `differs` | A screen with animation or random cards differs. It always will. | Judge by eye, as described below. |
| `SIZE CHANGED`, `ONLY IN ...` | The two captures are not comparable. | Recapture both with the same options. |

The static screens are Card Decks (`*_decks.png`), Options opened from the menu (`*_options.png`), and the Language Picker (`*_options_lang.png`), on every config. They are the firm signal: for a device class you did not mean to touch, they must come back `identical`.

The other screens show animated portraits, a random deal and random speech bubbles, so they differ between any two runs, usually by 5-25% of pixels in gameplay. To tell noise from a real change, open the difference picture:

- **Noise** is confined to things that move: portraits, cards, speech bubbles, score numbers, the status line.
- **A layout change** shows up in things that never move: the outline of a button or panel drawn twice a few pixels apart, a heading in magenta at two heights, magenta in the top bar or along the bottom row of buttons.

When a difference picture is not conclusive, open the before and after screenshots themselves and compare the element in question.

### 5. Look at the screens you changed

The comparison finds what moved. It cannot tell you whether the new layout is good, so open the "after" screenshots for the device class you worked on and check:

- Nothing is cut off at the screen edges, and nothing sits under another element.
- Text fits its button, pill or panel. Long deck and suit names are the usual offenders.
- Phone: text is readable (nothing under 20 units, which is 15 px in these 540-wide captures) and buttons are finger-sized.
- The pause menu, the 61-point prompt, the Talk menu and the card tracker do not cover the controls needed to dismiss them.

`contact-sheet.ps1 -Folder <capture>\phone` builds one image of all the screens in a folder for a first pass. Use it to decide what to open, not to judge text size.

### 6. Report

State which configs were captured, how many screens were identical, which static screens changed and why, and which screens you looked at by eye. If a check was skipped, say so.

## When to widen the capture

- **Portrait layout changed:** add `-AllPhoneShapes`. It adds a 16:9 phone (shortest canvas, where content is most cramped) and a 21:9 phone (tallest, where gaps stretch). Portrait code scales with canvas height, so a layout that fits the default 19.5:9 phone can still overflow at 16:9.
- **Play screen changed:** capture once more with `-Tooltip On` into a separate folder pair. Card rank tooltips reserve extra space in the portrait play screen, which changes the layout.
- **Text or card art changed:** try another deck with `-Deck <id>`, such as `primiera_bolognese` or `milanesi`. Regional decks have longer names and different suit names. The ids are in `DeckStyles.get_all_styles()` in `src/core/deck_styles.gd`.
- **Localization or text layout changed:** capture additional locales with `-Lang <code>` — e.g. `-Lang de` or `-Lang ru` for long-string expansion, `-Lang ar` for RTL/BiDi, `-Lang zh_CN` / `-Lang ja` for CJK glyph rendering and space-free wrapping, `-Lang hi` for Devanagari, and `-Lang it` to confirm redundant suit glosses are hidden.

## What is captured

File names are `<device>_<screen>.png`, in a folder per config.

| Screen | Shows | Configs |
| :--- | :--- | :--- |
| `menu` | Main menu | all |
| `menu2v2` | Main menu with 2 vs 2 selected | phone |
| `rules` | How to play | desktop, phone |
| `gallery` | 40-card gallery | desktop, phone |
| `decks` | Card Decks (static) | all |
| `options` | Options from the menu (static) | all |
| `options_lang` | 36-language picker sub-modal (static) | all |
| `play1v1`, `play1v1_tracker` | 1 vs 1 game, without and with the card tracker | all |
| `play1v1_pause`, `play1v1_prompt` | Pause menu, 61-point prompt | all |
| `play2v2`, `play2v2_turn` | 2 vs 2 game, and the player's turn | all |
| `play2v2_talk`, `play2v2_bubble` | Talk menu, the player's speech bubble | all |
| `play1v1_options`, `play2v2_options` | Options opened during a game | desktop |
| `result` | Result screen | all |

Desktop gives 17 screens, tablet 13, phone 16. The list lives in `_run_verify_shots()` in `src/scenes/main.gd`; a new screen or overlay should get a shot there, or this check will never see it.

## How the captures are kept comparable

`capture-shots.ps1` pins the window size, the deck (`classico`), the language (`en`) and the tooltip option (off). During a capture the game's buttons ignore mouse hover (`StyledButton.hover_enabled`), so the real mouse pointer resting over the window cannot highlight one. The player's saved options are not written.

Two things are not pinned. The menu shows the player's saved mode and match length, so do not change those in the game between the two captures. And in the play screens a card in the hand still lifts if the mouse pointer happens to rest on it; that is noise, not a layout change.

## Problems

- **A config reports FAILED:** read `godot.log` in that config's folder. A script error leaves the window open until the time limit; the log names the line. The line `ERROR: 1 resources still in use at exit` appears in every run and is harmless.
- **Fewer screens than expected:** the 2 vs 2 turn, talk and bubble shots are skipped if the player's turn never comes within the wait. Capture again.
- **The window was the wrong size:** something resized it, or the screen is too small. Phone windows are shrunk automatically on a short screen; the summary shows the size actually captured.
- **Not covered here:** touch input, the orientation lock and real device screens. Those need the `android-device-check` skill.
