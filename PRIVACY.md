# Privacy Policy for Briscola

**Effective date:** December 16, 2026

This Privacy Policy describes how **Briscola** handles information when you use the Android app (`com.mvisosky.briscola`) or the Windows desktop version.

## Information Collection and Use

Briscola's gameplay runs completely offline — there are no user accounts, no online multiplayer, and no advertising.

- **Windows Desktop:** Runs 100% offline with zero telemetry, no analytics, and no crash reporting.
- **Android (`com.mvisosky.briscola`):** Integrates **Firebase Crashlytics** and **Firebase Analytics** (provided by Google LLC) to help diagnose crashes and monitor app stability:
  - **Crash & diagnostic data:** Stack traces, crash-state breadcrumbs (such as active screen, layout mode, game mode, difficulty, and deck style), Crashlytics installation UUID, and device/OS metadata (device model, OS version, app version).
  - **Stability & session metrics:** Basic crash-free user/session counts and lightweight match-start events via Firebase Analytics.
  - **Network permissions:** The Android app requests `INTERNET` and `ACCESS_NETWORK_STATE` permissions solely to transmit crash reports and diagnostic telemetry to Firebase. It does not request location, camera, microphone, contacts, or external storage permissions.

## Local Data Storage

Briscola saves two kinds of data, and both are stored **locally on your device only**:

- **Game preferences:** audio volume and mute, deck style, Card Tracker, card tooltips, opponent quips, game mode (1 vs 1 or 2 vs 2), match length, and, on Windows, the window size and full-screen setting.
- **Game statistics:** your wins, losses, and draws for each difficulty and game mode.

Neither contains your name, an account, or anything that identifies you or your device.

You can clear this data at any time:

- **Android:** The data is kept in the app's private storage and is excluded from Android's cloud backup. Clear the app's storage in Android Settings, or uninstall the app.
- **Windows:** The data is kept in `%APPDATA%\Godot\app_userdata\Briscola`, together with a diagnostic log and a graphics cache written by the game engine. Delete that folder.

## Third-Party Services

The Windows desktop version does not integrate any third-party services that collect data.

The Android version uses **Google Firebase Crashlytics** and **Google Analytics for Firebase** (Google LLC) for crash reporting and app stability diagnostics. Their handling of diagnostic data is governed by the [Google Privacy Policy](https://policies.google.com/privacy) and [Firebase Privacy and Security](https://firebase.google.com/support/privacy).

The store you download Briscola from (such as Google Play) operates under its own privacy policy, which covers the download itself and any statistics the store gathers.

## Children's Privacy

Briscola does not require accounts or knowingly collect personal information such as names, email addresses, or contact details from children under 13 (or the applicable age in your region). Crash and stability diagnostics on Android are limited to technical app/device state.

## Changes to This Privacy Policy

If this Privacy Policy is updated in the future, the updated version will be posted here with a revised effective date.

## Contact

If you have questions about this Privacy Policy, you can open an issue at:
https://github.com/mvisosky/briscola-godot/issues
