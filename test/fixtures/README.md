`web_parity.json` is what the web app (CalculatorWeb-2024) showed for a set of key presses and inputs: Standard, Scientific and Programmer key sequences, every Speed and Time unit pair, Temperature, BMI, and the Currency formatting and error messages. It was made by running the web app's own JavaScript in Node:

```sh
node tool/web_parity/harness.js ../CalculatorWeb-2024 test/fixtures/web_parity.json
```

`test/web_parity_test.dart` checks that the app gives the same results. Make the file again after changing the web app's logic.
