<p align="center">
  <img src="docs/images/logo.png" width="96" alt="Time River logo">
</p>

<h1 align="center">Time River</h1>

<p align="center">
  <strong>English</strong> · <a href="README.zh-CN.md">简体中文</a>
</p>

Time River is an offline-first time-tracking and review app for iPhone, iPad and Android, built with Flutter. Start a timer when you begin something, see where the day went, and look back on how your time is distributed across days, weeks and months.

No account, no sync, no network: every record stays in a local file on your device.

## Features

**Record**

- Start and stop a timer in one tap. Only one record can be running at a time.
- Backfill a past record or edit the start and end time of any record.
- Ten built-in categories with subcategories; add or rename your own.
- Finish a running timer from the iOS Lock Screen / Dynamic Island or from Android 16 Live Updates / notifications.

**Review**

- Day, week and month views with total recorded time and a category breakdown.
- Drill into subcategories and the underlying records, or focus the daily trend on one category.
- A free-form note for each day, week or month, saved as you type.
- Optional goals: attach records to a goal and review the time invested. Goals are never required to use the app.

**Make it yours**

- Light, dark or system appearance, ten accent colors and three glass levels.
- Simplified Chinese or English interface, or follow the system language.
- The home river rises with today's records and settles while idle. It is scenery only and never changes the data.
- Adaptive layouts for iPad split view and foldable devices.

## Screenshots

| Time flow | Review | Settings |
| :---: | :---: | :---: |
| <img src="docs/images/en/iphone-home.png" width="240" alt="Time flow"> | <img src="docs/images/en/iphone-review.png" width="240" alt="Review"> | <img src="docs/images/en/iphone-settings.png" width="240" alt="Settings"> |

| iPad | Dark appearance |
| :---: | :---: |
| <img src="docs/images/en/ipad-home.png" width="520" alt="Time River on iPad"> | <img src="docs/images/en/iphone-home-dark.png" width="200" alt="Dark appearance"> |

## Project status

v0.1.0 is the first public preview, covering iOS and Android from the same Flutter project. The data model and on-device storage are stable enough for everyday use; product details are still evolving.

## Tech stack

- Flutter 3.50.1 / Dart 3.14.0
- [`prism_ui 0.1.3`](https://pub.dev/packages/prism_ui) for the glass surfaces, navigation dock and motion
- iOS 17+ with a WidgetKit Live Activity; Android 16 Live Updates and system timer notification
- Local JSON storage — no account, no server, no network access

## Getting started

The project is pinned with [fvm](https://fvm.app) (`.fvmrc`).

```sh
cd flutter_app
fvm use
fvm flutter pub get
fvm flutter devices
fvm flutter run -d <device-id>
```

Checks and builds:

```sh
fvm flutter analyze
fvm flutter test
fvm flutter build apk --debug
fvm flutter build ios --simulator
```

iOS builds open `ios/Runner.xcworkspace`, which contains both the Runner and the `TimeRiverWidget` extension. Running on a physical device requires signing for both targets.

## Project structure

```
flutter_app/   Flutter app for iOS and Android
docs/          Product, requirements and UI notes (Chinese)
```

## Versioning and releases

Versions follow `0.x.y` and are tagged `v0.1.0`, `v0.2.0`, and so on. The Flutter build number after `+` in `flutter_app/pubspec.yaml` increases with every release.

## License

The source in this repository is released under the MIT License; see [LICENSE](LICENSE).

The app currently depends on `prism_ui 0.1.3`, which is GPL-3.0. Any distributed binary must comply with that license as well.
