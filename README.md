# Calculator (Flutter)

The mobile version of [CalculatorWeb-2024](https://github.com/Kortzyy/CalculatorWeb-2024), built with Flutter and Dart for Android and iOS. It has the same eight calculators, the same "Neo-Tactile" dark glass design and the same results as the web app.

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
- A side menu to switch calculators; the app opens on the one you used last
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

## Tests

```sh
flutter analyze
flutter test
```

`test/web_parity_test.dart` checks the app against the web app itself: `test/fixtures/web_parity.json` holds what the web app's own JavaScript showed for the same key presses and inputs (made with `tool/web_parity/harness.js`). The other tests cover number formatting, the keypads, the Currency screen with a fake rate service (offline, errors, saved rates) and the screens on a phone.

The app fixes two web app bugs in the Scientific calculator, and has tests for them: `3 − 0.5 ± =` gives 3.5 (the web shows Error), and a function key after π or e keeps the rest of the sum (`2 + π x² =` gives 11.8696044011, where the web gives 9.8696044011).

## Project structure

```
lib/
  main.dart            start-up: storage, last calculator, system bars
  app.dart             theme and app root
  app_state.dart       the calculators list, History
  logic/               the calculators' logic, with no Flutter code: easy to test
  pages/               one screen per calculator
  shell/               header, side menu, History panel
  theme/tokens.dart    colors, type sizes, spacing, motion (from the web design system)
  widgets/             keys, buttons, display, sheets, Lucide icons
test/                  unit, web parity and widget tests
tool/web_parity/       makes the web parity fixture from the web app
```

## Credits

- Fonts: [Inter](https://rsms.me/inter/) and [JetBrains Mono](https://www.jetbrains.com/lp/mono/), SIL Open Font License (`assets/fonts/`)
- Icons: [Lucide](https://lucide.dev/), ISC License (`assets/LICENSE-Lucide.txt`)
- Exchange rates: [Frankfurter](https://frankfurter.dev/), from central bank reference rates
