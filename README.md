# Ludo Royale

> **The Royal Horse Race.** An offline 3D Ludo game built with Flutter, where horses replace the traditional pawns.

![Flutter](https://img.shields.io/badge/Flutter-3.27.3-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.6.1-0175C2?logo=dart&logoColor=white)
![Platforms](https://img.shields.io/badge/Platforms-Android%20%7C%20iOS%20%7C%20Web-16133A)

## Table of Contents

- [Project Name](#project-name)
- [Overview](#overview)
- [Project Objectives](#project-objectives)
- [Features](#features)
- [Technologies Used](#technologies-used)
- [UI/UX Design](#uiux-design)
- [Project Architecture](#project-architecture)
- [Installation](#installation)
- [Getting Started](#getting-started)
- [Project Structure](#project-structure)
- [Configuration](#configuration)
- [Screenshots & Preview](#screenshots--preview)
- [Video Presentation](#video-presentation)
- [Performance & Optimization](#performance--optimization)
- [Responsive Design](#responsive-design)
- [Security](#security)
- [Future Improvements](#future-improvements)
- [Author](#author)
- [License](#license)

## Project Name

**Ludo Royale** (package `ludo_royale`, version `1.0.0+1`)

## Overview

Ludo Royale brings the classic board game to a tilted 3D board. Each player races four cartoon horses around a 52-square track and into the central finish, against the computer or with friends sharing one device.

The game needs no server, account or connection to play. Horses, board and die are drawn in code by a custom renderer, and every sound is synthesised at runtime. No 3D models, in-game images or audio recordings are bundled.

## Project Objectives

- **Quick to play:** roll with one tap, see which horses can move, and tap one to move it.
- **Playable offline:** keep every match and setting on the device.
- **Reliable rules:** isolate the game logic in pure Dart and cover it with automated tests.
- **Self-contained visuals and audio:** generate them in code instead of shipping media files.
- **Consistent design:** define colours, typography, spacing and motion in one place.

## Features

### Game modes

| Mode | Description |
| --- | --- |
| **Vs Computer** | One human player against one to three computer opponents |
| **Local Play** | Two to four seats on a shared device, taking turns |
| **Quick Mode** | Option: each player starts with one horse out, and the first to bring two home wins |
| **Play on for all places** | Option: the match continues after the first winner to decide the next places |

### Computer opponents

| Level | Behaviour |
| --- | --- |
| **Easy** | Picks a random valid move |
| **Medium** | Follows a fixed priority: capture, reach home, leave the stable, reach a safe square, advance the lead horse |
| **Hard** | Scores every move by capture value, risk, progress and safety |

### Gameplay

- Four colours, sixteen animated horses and an animated 3D die
- Eight star squares where captures are not possible
- Galloping, capture and arrival animations
- Optional 15-second turn timer and automatic play of a single possible move
- Automatic saving, with the option to resume from the main menu
- Automatic pause when the app goes to the background
- Victory podium with confetti and a rematch button

<details>
<summary><strong>Rules of the game</strong></summary>

1. Each player has four horses in their stable.
2. A 6 is needed to bring a horse out onto its starting square.
3. A 6 grants an extra roll, but three consecutive 6s lose the turn.
4. Horses move clockwise by the number rolled.
5. Landing on an opponent sends that horse back to its stable and grants an extra roll.
6. Horses on star squares cannot be captured.
7. Bringing a horse home grants an extra roll.
8. The finish must be reached with an exact roll.
9. If no move is possible, the turn passes automatically.
10. The first player to bring all four horses home wins.

</details>

## Technologies Used

| Technology | Version | Purpose |
| --- | --- | --- |
| [Flutter](https://flutter.dev) | 3.27.3 | Application framework and interface |
| [Dart](https://dart.dev) | 3.6.1 | Programming language |
| [provider](https://pub.dev/packages/provider) | ^6.1.5+1 | State management |
| [shared_preferences](https://pub.dev/packages/shared_preferences) | ^2.5.3 | Local settings and saved match |
| [audioplayers](https://pub.dev/packages/audioplayers) | ^6.1.0 | Playback of synthesised sounds |
| [vector_math](https://pub.dev/packages/vector_math) | ^2.1.4 | Vectors and matrices for 3D rendering |
| flutter_test, [flutter_lints](https://pub.dev/packages/flutter_lints) | SDK, ^5.0.0 | Automated tests and static analysis |

Flutter and Dart versions are those used for development. `pubspec.yaml` requires Dart `^3.6.1`.

## UI/UX Design

The interface is in English and uses a flat, gradient-free style: solid colours on chunky buttons and cards with a darker bottom edge.

| Role | Colour |
| --- | --- |
| Background | `#16133A` royal indigo |
| Surface | `#242058` |
| Accent | `#FFC233` royal gold |
| Players | `#FF5A5F` red, `#2FC57A` green, `#FFD23F` yellow, `#4A8BFF` blue |

- **Typography:** Fredoka for titles, buttons and labels; the platform font for body text
- **Layout:** spacing based on an 8 px grid, with rounded corners
- **Feedback:** button press and release motion, sounds and optional vibration
- **Accessibility:** toolbar controls sized at 48 dp and a **Reduce animations** option

All design tokens live in [`lib/theme/app_theme.dart`](lib/theme/app_theme.dart).

## Project Architecture

The rules engine knows nothing about Flutter. A controller connects it to the interface, the 3D scene, audio and storage.

```mermaid
flowchart TD
    UI["UI screens<br/>lib/ui"] --> State["AppState and GameController<br/>lib/state"]
    Theme["Design tokens<br/>lib/theme"] --> UI
    Theme --> Render
    State --> Game["Rules engine and AI<br/>lib/game"]
    State --> Render["Scene and 3D renderer<br/>lib/render"]
    State --> Audio["Sound synthesis<br/>lib/audio"]
    State --> Storage["Local storage<br/>lib/persistence"]
```

- **Engine:** `LudoEngine` holds the players, horses, die and turn phase. `getValidMoves` serves both human players and the AI.
- **Controller:** `GameController` sequences turns, animations, sounds and saving.
- **Renderer:** meshes are projected, flat shaded, depth sorted and drawn with Flutter's `Canvas.drawVertices`.
- **Game loop:** one ticker drives the match, so pausing freezes the whole scene.

## Installation

### Prerequisites

- Flutter SDK with Dart 3.6.1 or a compatible later 3.x version
- **Android:** Android SDK and a device or emulator
- **iOS:** macOS with Xcode and CocoaPods
- **Web:** a modern browser such as Chrome

### Setup

From the project root, check your environment and install the dependencies:

```bash
flutter doctor
flutter pub get
```

## Getting Started

List the available devices, then run the app on one of them:

```bash
flutter devices
flutter run -d <device-id>
```

To run it in Chrome:

```bash
flutter run -d chrome
```

### Quality checks

```bash
flutter analyze
flutter test
```

The suite contains 24 tests covering the board, rules, AI, saving, match flow and screen layouts.

### Production builds

| Target | Command | Output |
| --- | --- | --- |
| Android APK | `flutter build apk --release` | `build/app/outputs/flutter-apk/` |
| Android App Bundle | `flutter build appbundle --release` | `build/app/outputs/bundle/release/` |
| iOS (macOS only) | `flutter build ios --release` | `build/ios/iphoneos/` |
| Web | `flutter build web --release` | `build/web/` |

> [!IMPORTANT]
> Android release builds currently use the debug signing key. Set up your own signing configuration in `android/app/build.gradle` before publishing.

## Project Structure

```text
ludo_royale/
├── android/               # Android project
├── ios/                   # iOS project
├── web/                   # Web entry point, manifest and icons
├── assets/fonts/          # Fredoka font and its licence
├── lib/
│   ├── audio/             # Sound synthesis and playback
│   ├── game/              # Rules engine, board layout and AI (pure Dart)
│   ├── persistence/       # Settings and saved match
│   ├── render/            # 3D renderer, meshes, horses, board and die
│   ├── state/             # AppState and GameController
│   ├── theme/             # Design tokens and application theme
│   ├── ui/                # Screens and interface text
│   │   └── widgets/       # Reusable widgets, effects and dialogs
│   └── main.dart          # Application entry point
├── test/                  # Engine, controller and screen tests
├── analysis_options.yaml  # Static analysis rules
└── pubspec.yaml           # Dependencies and assets
```

## Configuration

No environment variables, API keys or external services are required.

### Player settings

| Setting | Default | Effect |
| --- | --- | --- |
| Sound | On | Game and interface sounds |
| Vibration | On | Haptic feedback on supported devices |
| Auto-play a single possible move | On | Plays the move when there is only one option |
| Turn timer | Off | Limits each human turn to 15 seconds |
| Reduce animations | Off | Calms decorative motion and effects |

### Developer settings

| To change | Edit |
| --- | --- |
| Colours, typography, spacing and motion | `lib/theme/app_theme.dart` |
| Interface text | `lib/ui/strings.dart` |
| Board and rule constants | `lib/game/constants.dart` |
| App version and dependencies | `pubspec.yaml` |
| Android application ID and signing | `android/app/build.gradle` |

## Screenshots & Preview

No screenshots are included in the repository yet. To preview every screen, run the app locally:

```bash
flutter run -d chrome
```

| Screen | What it shows |
| --- | --- |
| **Splash and home** | Animated crown logo, galloping horses and the main menu |
| **Match setup** | Player count, seats, AI levels and match options |
| **Game** | 3D board, player cards, die and turn status |
| **Victory** | Animated podium, confetti and rematch button |

## Video Presentation

No video presentation is available yet.

## Performance & Optimization

- **Batched drawing:** triangles accumulate in a shared buffer to limit draw calls.
- **Preallocated buffers:** the renderer reuses its geometry buffers to limit per-frame allocations.
- **Cached scenery:** board artwork is recorded once, and static meshes are redrawn only when the camera or viewport changes.
- **Less geometry:** back-facing triangles are discarded before drawing.
- **Isolated repaints:** the game scene is painted separately from the surrounding interface.
- **Non-blocking audio:** audio setup does not delay the first screen.

The target is 60 fps on mid-range phones. It has not yet been measured on physical devices.

## Responsive Design

- **Orientation:** portrait and landscape layouts on phones
- **Camera:** distance adapts to keep the board in view around the player cards
- **Safe areas:** the interface respects notches and system bars
- **Tested sizes:** automated layout tests at 360 × 740 and 800 × 380

## Security

- **Local data only:** settings and matches stay on the device, without accounts, analytics or advertising.
- **Minimal permissions:** the main Android manifest requests none.
- **Safe loading:** unreadable saves are discarded instead of crashing the game.
- **No secrets:** the application code contains no API keys or credentials.

Saved data is not encrypted, as it contains only game state and preferences.

## Future Improvements

- Profile and tune performance on physical Android and iOS devices
- Configure production signing for Android and iOS
- Replace the default application icons and web metadata
- Add screenshots and a gameplay video
- Support additional languages

## Author

**Dhia Saied**

## License

No licence has been specified for this project yet, so default copyright rules apply.

The bundled Fredoka font is distributed under the [SIL Open Font License 1.1](assets/fonts/OFL.txt).
