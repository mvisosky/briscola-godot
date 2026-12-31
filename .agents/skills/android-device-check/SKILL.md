---
name: android-device-check
description: Run the Briscola Android build on the phone and tablet emulators and drive it by touch - build and install the APK, tap and swipe through the screens, take screenshots, read the game's log and confirm the layout and orientation the device was given. Use this whenever a change could behave differently on a real Android device than in the desktop preview (touch input, scrolling, orientation, safe areas, LayoutMetrics, export settings), and whenever asked to test on an emulator, try the APK, or take or refresh device screenshots such as docs/screenshots. The desktop preview is driven by the mouse and cannot reproduce touch bugs, so touch or orientation work is not verified until it has been through this.
---

# Android device check

The desktop preview (`--simulate-device=phone`) shows the phone layout, but it is driven by the mouse and never rotates. Three things only show on Android: how touches are delivered, the orientation lock, and the real screen shape. Two touch bugs in this project (a toggle that fired twice, a list that barely scrolled) were invisible on the desktop and found within minutes on the emulator.

All paths below are relative to the project root.

## The two emulators

| AVD | Screen | The game should report | Orientation the game asks for |
| :--- | :--- | :--- | :--- |
| `medium_phone` | 1080x2400 | `phone layout, canvas 720x1600` | `SCREEN_ORIENTATION_PORTRAIT` |
| `medium_tablet` | 2560x1600 | `tablet layout, canvas 1280x800` | `SCREEN_ORIENTATION_USER_LANDSCAPE` |

A screen whose short side is under 600dp gets the phone layout. Check both emulators unless the change clearly cannot affect one of them: they run different layout code.

## Steps

### 1. Build the APK

```powershell
./build.ps1 -Target Android
```

The build runs the unit tests first, and those include a timing benchmark that fails when the PC is busy. If the game is open on an emulator, close it first (step 6), or the build stops at the tests. `-SkipTests` is fine when the tests already passed on this code.

### 2. Start the emulator, install, launch

```powershell
./emulator.ps1 -List                 # what exists and what is running
./emulator.ps1 medium_phone          # start if needed, install release\android\briscola.apk, launch
```

If the install is refused because the copy on the emulator was signed with a different key, `-Reinstall` fixes it by removing that copy, which also deletes its saved options and statistics. That data is not yours to discard: tell the user first, or back it up.

### 3. Load the helper and wait for the game

Each shell command starts from nothing, so begin every command by dot-sourcing the helper:

```powershell
. .agents/skills/android-device-check/scripts/device.ps1 -Avd medium_phone -OutDir C:\Temp\briscola-device\phone
Wait-Game
Get-DeviceState
```

`Wait-Game` returns once the game has printed its ready line, for example:

```
Briscola ready: phone layout, canvas 720x1600, bounds left=280 top=-400 right=1000 bottom=1200
```

Always wait for it. The first launch after an install sits on the engine's splash screen for up to 45 seconds on the phone emulator (later launches take a few seconds), and taps sent before the menu is drawn are lost without any error.

That line is the game stating which layout it chose, so compare it and `Get-DeviceState` with the table above:

- `GameInFront` is `True`.
- `Shape`, `RequestedOrientation` and the layout name match the table. `LayoutMetrics` classifies the device and locks the orientation at startup; a wrong value here means that logic is broken, whatever the screen looks like.
- `bounds` is the area the game lays out in, in playfield coordinates. On these emulators it equals the whole canvas (width `right - left`, height `bottom - top`). On a device with a camera cut-out it would be smaller.

Keep `-OutDir` outside the project folder. Godot imports every PNG it finds inside the project and packs it into builds.

### 4. Drive the game

The game cannot be asked where its buttons are, so work from screenshots:

```powershell
. .agents/skills/android-device-check/scripts/device.ps1 -Avd medium_phone -OutDir C:\Temp\briscola-device\phone
Save-Screenshot menu -Grid     # writes menu.png and menu.grid.png, returns the grid file's path
```

Open the `.grid.png`. It has a line every 100 pixels, labelled every 200, in real screen pixels. Read tap coordinates from those labels: large screenshots are displayed scaled down, so a position measured on the displayed image is wrong.

Then tap, wait for the animation, and take another screenshot to confirm what happened:

```powershell
. .agents/skills/android-device-check/scripts/device.ps1 -Avd medium_phone -OutDir C:\Temp\briscola-device\phone
Send-Tap 408 2250; Start-Sleep 2; Save-Screenshot after-tap
```

One action, one look, until a sequence is known to work; then it can be chained. A chain of blind taps is how a run ends up three screens away from where you think it is.

| Function | Use |
| :--- | :--- |
| `Send-Tap x y` | Tap. Coordinates are screen pixels, the same as in a screenshot. |
| `Send-Swipe x1 y1 x2 y2 [ms]` | Drag, for scrolling. Keep it at 400 ms or more: a fast flick can be read as a tap. |
| `Send-Hold x y [ms]` | Press and hold. On the empty table it speeds the game up, which shortens a full game a lot. |
| `Send-PlayfieldTap x y` | Tap a point given in the game's playfield coordinates, for a position computed from the layout code. |
| `Save-Screenshot name [-Grid]` | Screenshot into `-OutDir`. |
| `Get-GameLog [-ErrorsOnly]` | The game's log for this run: prints, script errors, engine errors. |
| `Invoke-DeviceAdb ...` | Any other adb command against this emulator, with a time limit. |

Timing: the deal at the start of a game takes several seconds, and each opponent thinks before playing. Wait, then look, instead of capturing mid-animation. To catch a moment that passes quickly (cards on the table, a speech bubble), take a burst of screenshots half a second apart and keep the best frame.

Playing a whole game by taps:

- A tap just left of the centre of the hand row hits a card whether three, two or one are held, so one coordinate plays the whole game. Allow about 6 seconds per trick.
- At 61 points the game stops and asks "End now" or "Play it out". Nothing else responds until one is tapped.
- The game's `--autoplay` option cannot be switched on here: parameters passed to the launcher activity are ignored. A game played by blind taps takes about 2.5 minutes and is a coin flip even against the Easy opponent, so a winning result screen can take more than one game.

### 5. What to check

Pick what applies to the change. For a release candidate, do all of it on both emulators.

- **Launch:** the ready line and orientation match the table, and the menu fills the screen edge to edge with no bars.
- **Single taps fire once:** tap the card tracker (the chip above the hand on the phone, the bottom-left panel on the tablet). It must open on one tap and close on the next. Do the same with the mode buttons on the menu. A toggle that appears to do nothing is usually firing twice.
- **Scrolling follows the finger:** on Card Decks, take a screenshot, swipe up 800 pixels, take another. The list must have moved about 800 pixels (a few less: a drag travels a short way before it starts scrolling), and swiping back must return it. Repeat in the 40-card gallery on the phone.
- **Play:** tap a card in the hand and confirm it is played. Hold the empty table and confirm the game speeds up.
- **Overlays:** Options, How to play, the pause menu and (in 2 vs 2) Talk open, respond to taps and close.
- **Language picker & non-Latin fonts:** In Options, tap the Language value pill to open the 36-language picker, swipe up/down to verify smooth finger scrolling, and switch live to non-Latin / RTL locales (`ar`, `hi`, `zh_CN`, `ja`) to confirm native Android glyph rendering (zero missing-glyph boxes) and clean wrapping.
- **Log:** `Get-GameLog -ErrorsOnly` returns nothing.
- **Firebase Crashlytics (when `google-services.test.json` is present):** `adb logcat -s godot FirebaseCrashlytics` shows `CrashReporter: BriscolaCrashlytics singleton active` and `Initializing Firebase Crashlytics`. On `-AndroidDebug` builds, a test crash can be triggered via `Invoke-DeviceAdb shell am start -n com.mvisosky.briscola/com.godot.game.GodotAppLauncher --ez briscola_test_crash true`.

### 6. Leave the emulator as you found it

```powershell
. .agents/skills/android-device-check/scripts/device.ps1 -Avd medium_phone
Invoke-DeviceAdb shell am force-stop $DevicePackage
```

Close the game when done: left running, it uses enough CPU to fail the benchmark in the next build. The game saves options as they are changed, so put back any setting you changed (language, mode, match length, deck, tracker). Only shut down an emulator that you started. If you do, `./emulator.ps1 <avd> -Action Stop` waits until it has fully exited; starting it again before that can freeze it.

## Things that go wrong

- **A command reports that the emulator did not answer:** the emulator is frozen. `./emulator.ps1 <avd> -Action Stop -Force`, then start it again.
- **Taps seem to do nothing, or the screen shows the result of the previous tap:** the emulator is short of memory and thrashing, which happens after it has been up for hours. Screenshots then take 3-4 seconds instead of under one, and a tap takes about 10 seconds to show. Check `Get-DeviceLoad`: a 1-minute load far above 4, or little free memory, confirms it. Reboot Android inside the emulator with `Invoke-DeviceAdb reboot`, then `./emulator.ps1 <avd> -Action Start` to wait for it. Do not work around it with longer waits, and do not conclude that coordinates are wrong.
- **`Wait-Game` warns that there is no ready line:** take a screenshot. A splash screen means the game is stuck loading, so read `Get-GameLog`. A normal menu means the APK is older than the ready line; rebuild it.
- **Nothing happens on a tap:** take a grid screenshot and re-read the coordinates before deciding the game is at fault. A wrong coordinate is the usual cause.
- **A white bar at the top centre of a tablet screenshot:** that is Android's own window handle, drawn over the game. Relaunch the game (`./emulator.ps1 medium_tablet -Action Launch`) and retake the shot.
- **Notches:** neither emulator has a camera cut-out, so safe-area handling cannot be confirmed here. Say so in the report instead of implying it was checked.

## Refreshing docs/screenshots

`docs/screenshots/phone` and `docs/screenshots/tablet` each hold the same ten shots, taken with this procedure at the emulator's full resolution:

`01-menu`, `02-how-to-play`, `03-card-decks`, `04-deck-gallery`, `05-options`, `06-game-1v1`, `07-card-tracker`, `08-game-2v2`, `09-table-talk`, `10-result`

Capture into a folder outside the project, check every image, then copy the set over the old files. `docs/` has a `.gdignore`, so its images are not packed into builds; keep that file. The result screen needs a complete game.

### Play Store set (9:16)

`docs/screenshots/phone-9x16` holds the same ten shots at 1080x1920, for the Play listing, which wants phone screenshots at 9:16 as JPEG or 24-bit PNG without alpha. The phone emulator's own screen is 9:20, so make it act as a 9:16 one for the capture:

```powershell
. .agents/skills/android-device-check/scripts/device.ps1 -Avd medium_phone -OutDir C:\Temp\briscola-device\store
Set-DeviceDisplaySize 1080x1920
./emulator.ps1 medium_phone -Action Launch
Wait-Game                      # should now report: phone layout, canvas 720x1280
# ... drive and capture as usual; screenshots and tap coordinates are both in 1080x1920 ...
Reset-DeviceDisplaySize        # always: the override outlives a restart of the emulator
```

Then convert each kept shot with `ConvertTo-StorePng <shot> docs\screenshots\phone-9x16\<name>.png`. This is also the shortest phone canvas the game supports, so anything cramped shows here first: look at each shot before keeping it.

## Reporting

Say which emulators and which build were used (the APK's time stamp), list what was checked and what was seen, and name what was not covered. Point to the screenshots that show a finding.
