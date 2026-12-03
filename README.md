# Teleprompter

A Flutter teleprompter for **Windows** and **iPad**.

## Features
- Paste/type a script (saved automatically), full-screen black prompter view with a reading-line marker
- Adjustable scroll speed and text size
- Mirror mode: horizontal and vertical flip for beam-splitter glass
- Voice follow: speech recognition advances the script as you read it aloud (Windows speech / iOS Speech framework)

## Controls
| Key | Action | | Key | Action |
|---|---|---|---|---|
| Space | Play / pause | | M | Mirror horizontally |
| ↑ / ↓ | Speed ± | | V | Voice follow on/off |
| + / − | Text size ± | | Home | Restart |
| Esc | Back to editor | | Tap | Show/hide controls |

## Development
```bash
flutter pub get
flutter test
flutter run -d windows   # on Windows
```

## Releases
Every push to `main` (or a `v*` tag) runs CI (tests → Windows build → iPad build) and, if no release exists yet for the `pubspec.yaml` version, publishes one with:
- `Teleprompter-windows-x64.zip` (contains `teleprompter.exe`)
- `Teleprompter-iPad-unsigned.ipa` (unsigned; sideload or re-sign to install)
