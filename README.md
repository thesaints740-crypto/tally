# tally

<img src="assets/icon.png" alt="Tally app icon" width="96">

**Tally** is a simple, private habit tracker built with Flutter and SQLite. Create daily habits, count progress toward a goal, choose which days they repeat, and review completion trends over time.

## Features

- Track habits as a simple check-off or as a daily count
- Schedule habits every day, on selected weekdays, or a set number of times per week
- Review progress in a calendar and swipe through habit cards
- View 30-day completion summaries, weekly rhythm, strongest days, streaks, and per-habit charts
- Browse and update habits for any selected date
- Switch between dark and light themes
- Store habits and check-ins locally with SQLite
- Load sample data or clear all local data from the app

## Platform support

Tally includes Flutter targets for Android, iOS, and web.

## Getting started

### Prerequisites

- [Flutter](https://docs.flutter.dev/get-started/install) 3.19 or newer
- The platform tools required for your target (Android Studio, Xcode, or Chrome)

### Install and run

```bash
git clone https://github.com/thesaints740-crypto/tally.git
cd tally
flutter pub get
flutter run
```

To choose a specific target:

```bash
flutter run -d chrome
flutter run -d android
flutter run -d ios
```

## Development

Run the app with:

```bash
flutter run
```

Run the analyzer:

```bash
flutter analyze
```

## Tech stack

- Flutter and Dart
- Material 3
- SQLite via `sqflite`
- `path` package for database file paths
- Pixel-inspired custom UI and charts

## Data

Tally keeps its data on the device in a local SQLite database named `tally.db`. It stores habits, daily check-ins, and the selected theme.
