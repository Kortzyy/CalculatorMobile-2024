# CalUno (Flutter)

CalUno is the mobile version of [CalculatorWeb-2024](https://github.com/Kortzyy/CalculatorWeb-2024), built with Flutter and Dart for Android and iOS. It has the same eight calculators, the same "Neo-Tactile" dark glass design and the same results as the web app.

| Standard | Scientific | Programmer | Currency | Menu |
|---|---|---|---|---|
| ![Standard](docs/screenshots/standard.jpg) | ![Scientific](docs/screenshots/scientific.jpg) | ![Programmer](docs/screenshots/programmer.jpg) | ![Currency](docs/screenshots/currency.jpg) | ![Menu](docs/screenshots/menu.jpg) |

| Temperature | BMI | Speed | Time | History |
|---|---|---|---|---|
| ![Temperature](docs/screenshots/temperature.jpg) | ![BMI](docs/screenshots/bmi.jpg) | ![Speed](docs/screenshots/speed.jpg) | ![Time](docs/screenshots/time.jpg) | ![History](docs/screenshots/history.jpg) |

## Features

- **Standard** calculator with full arithmetic and percentages
- **Scientific** calculator with trigonometry (DEG or RAD), powers, roots, logarithms, π, e and factorials
- **Programmer** calculator in HEX, DEC, OCT and BIN with 8 to 64-bit widths, bitwise operators, and a tap to copy each base
- **Currency** converter with the latest reference rates from the free [Frankfurter API](https://frankfurter.dev/) (no API key). Rates are real only: when the phone is offline it shows the last rate it got, with its date, marked as possibly outdated, and never a made-up one
- **Temperature** converter between Celsius, Fahrenheit and Kelvin, with the formula and the value in every unit
- **BMI** calculator in metric or US units, with the WHO adult category, a color scale and the healthy weight range for your height
- **Speed** converter between m/s, km/h, mph, ft/s, knots and Mach
- **Time** converter from microseconds to years
- **History** for each calculator; tap an entry to copy its result
- **Check for updates**, in the menu: compares the installed version with the newest [release](https://github.com/Kortzyy/CalculatorMobile-2024/releases) on GitHub. When the phone is behind, a **Download version** button downloads the new APK (on an iPhone, it opens the release's page)
- **About**, in the menu: the app's version and build number, who made it and where its exchange rates come from. Its button says whether you have the latest version, and downloads the new one when the phone is behind. The app only asks GitHub when you open About or Check for updates
- A side menu to switch calculators: tap the Menu button or the title, or swipe in from the left edge. The app opens on the one you used last
- Fits one screen without scrolling, from small phones (portrait and landscape) to tablets. On short screens the keys shrink down to 34 px. Large system text sizes are followed up to 1.3×
- The Standard, Scientific and Programmer calculators work with a hardware keyboard too: digits, operators, `Enter`, `Backspace`, and `Esc` to clear

## Run it

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50 or newer, and Android Studio (for Android) or Xcode on a Mac (for iOS).

```sh
flutter pub get
flutter run                 # on a connected phone or an emulator
flutter build apk --release # an installable Android APK in build/app/outputs/flutter-apk/
```

Before publishing to an app store, set your own signing key and application ID (`io.github.kortzyy.calculator_mobile`).

## Publish an update

Every patch raises both numbers of `version` in `pubspec.yaml`, for example from `1.1.0+2` to `1.2.0+3`. The app shows them under **About**: the version, and after the `+` the build number, which is the same as the patch's number (patch v2 is build 2).

**Check for updates** and **About** look at this repository's newest GitHub release, so publishing one is what makes phones see a new version:

1. Check that `version` in `pubspec.yaml` is higher than the last release's.
2. Run `flutter build apk --release`.
3. [Create a release](https://github.com/Kortzyy/CalculatorMobile-2024/releases/new) with that version as its tag, such as `v1.2.0`, and attach `build/app/outputs/flutter-apk/app-release.apk`. Attach only one APK: it is the file **Download version** downloads. With none, or with more than one, the button opens the release's page instead.

Drafts and pre-releases are ignored.

Android only installs an update signed with the same key as the installed app. Until you set up your own signing key, builds use the debug key of the computer that made them, so build every release on the same computer.

Google Play doesn't allow apps to update from anywhere else, so remove Check for updates, and the button in About, from a version you publish there.

## Tests

```sh
flutter analyze
flutter test
```

`test/web_parity_test.dart` checks the app against the web app itself: `test/fixtures/web_parity.json` holds what the web app's own JavaScript showed for the same key presses and inputs (made with `tool/web_parity/harness.js`). The other tests cover number formatting, the keypads, the Currency screen with a fake rate service (offline, errors, saved rates), Check for updates and About with a fake GitHub, and the screens on a phone.

The Standard and Scientific keypads follow the same rules as the web app's `keypad.js`: an operator after `=` continues from the result, a number next to π, e or a result multiplies it (`2π`), a negative number from `±` keeps its sign as a whole (`(−5)² = 25`), and √−1, log 0, tan 90° or 3.5! show Error at once. `test/logic_test.dart` has a test for each rule.

## Project structure

```
lib/
  main.dart            start-up: storage, last calculator, system bars
  app.dart             theme and app root
  app_state.dart       the app's name, the calculators list, History
  logic/               the calculators' logic, with no Flutter code: easy to test
  pages/               one screen per calculator
  shell/               header, side menu, History panel, Check for updates, About
  theme/tokens.dart    colors, type sizes, spacing, motion (from the web design system)
  widgets/             keys, buttons, display, sheets, Lucide icons
test/                  unit, web parity and widget tests
tool/web_parity/       makes the web parity fixture from the web app
```

## Credits

### APIs

- **Exchange rates: [Frankfurter](https://frankfurter.dev/)** by [Line of Flight](https://lineofflig.ht). The Currency converter gets its currencies and rates from this free API, which needs no key. It is [open source](https://github.com/lineofflight/frankfurter) under the [MIT License](https://frankfurter.dev/license/). The rates are reference rates published by [central banks and other official sources](https://frankfurter.dev/providers/), whose own terms apply to them
- **App updates: [GitHub REST API](https://docs.github.com/en/rest/releases/releases#get-the-latest-release)** by GitHub. Check for updates and About read this repository's newest release from it

This app is not affiliated with or endorsed by Frankfurter or GitHub.

### Fonts and icons

- Fonts: [Inter](https://rsms.me/inter/) and [JetBrains Mono](https://www.jetbrains.com/lp/mono/), SIL Open Font License (`assets/fonts/`)
- Icons: [Lucide](https://lucide.dev/), ISC License (`assets/LICENSE-Lucide.txt`)
