// Runs the web app's own scripts in Node with a tiny fake DOM and records
// what they compute, so the Flutter port can be checked against them.
//
//   node tool/web_parity/harness.js <path to CalculatorWeb-2024> test/fixtures/web_parity.json
//
// Then `flutter test test/web_parity_test.dart` compares the app with it.
const vm = require('vm');
const fs = require('fs');
const path = require('path');
const WEB = process.argv[2];
const OUT = process.argv[3];

function fakeEl(id = '') {
  const el = {
    id, textContent: '', value: '', dataset: {}, style: {}, hidden: false, disabled: false, checked: false,
    classList: { toggle() {}, add() {}, remove() {}, contains() { return false; } },
    setAttribute() {}, removeAttribute() {}, getAttribute() { return null; }, addEventListener() {},
    removeEventListener() {}, querySelector() { return fakeEl(); }, querySelectorAll() { return []; },
    append() {}, replaceChildren() {}, closest() { return null; }, focus() {}, contains() { return false; },
    add() {}, nextElementSibling: null,
  };
  el.nextElementSibling = { querySelector: () => fakeEl() };
  return el;
}

function makeContext(extra = {}) {
  const registry = new Map();
  const get = (sel) => { if (!registry.has(sel)) registry.set(sel, fakeEl(sel)); return registry.get(sel); };
  const document = {
    getElementById: (id) => get('#' + id),
    querySelector: (sel) => get(sel),
    querySelectorAll: () => [],
    addEventListener() {},
    createElement: () => fakeEl(),
    documentElement: { dataset: {} },
  };
  const history = [];
  const ctx = {
    document, window: { addEventListener() {} }, navigator: { onLine: true, clipboard: {} },
    localStorage: { getItem: () => null, setItem() {} },
    AppShell: { acceptsKey: () => false, register() {}, media: { wide: { matches: false } } },
    addToHistory: (expression, result) => history.unshift({ expression, result }),
    Intl, Math, Number, String, JSON, BigInt, Date, Map, Object, Array, RegExp, isFinite, parseFloat, parseInt,
    setTimeout, clearTimeout, console, Option: function () {}, AbortController,
    requestAnimationFrame: (f) => f(),
    history, __history: history, __get: get, ...extra,
  };
  ctx.globalThis = ctx;
  vm.createContext(ctx);
  return ctx;
}

function load(ctx, file) {
  vm.runInContext(fs.readFileSync(path.join(WEB, 'assets/js', file), 'utf8'), ctx, { filename: file });
}
const run = (ctx, code) => vm.runInContext(code, ctx);

const out = {};

// ── Standard and Scientific ──
function keypad(file, sequences, sci) {
  const results = [];
  for (const seq of sequences) {
    const ctx = makeContext();
    load(ctx, 'keypad.js');   // the shared keypad logic, then the page's own script
    load(ctx, file);
    for (const k of seq) {
      if (/^[0-9.]$/.test(k)) run(ctx, `addNumber(${JSON.stringify(k)})`);
      else if (['+', '-', '*', '/', '%'].includes(k)) run(ctx, `addOperator(${JSON.stringify(k)})`);
      else if (k === '=') run(ctx, 'calculate()');
      else if (k === 'C') run(ctx, 'clearAll()');
      else if (k === 'DEL') run(ctx, 'deleteLast()');
      else if (k === 'POW') run(ctx, 'addPowerOp()');
      else if (k === 'RAD') run(ctx, 'isDeg = false');
      else if (k === 'DEG') run(ctx, 'isDeg = true');
      else run(ctx, `applyFunction(${JSON.stringify(k)})`);
    }
    results.push({
      keys: seq,
      tokens: run(ctx, 'operation.join("")'),
      operation: run(ctx, 'prettyExpression()'),
      result: ctx.__get('#result').textContent || '0',
      history: ctx.__history.map((h) => h.result),
      historyExpressions: ctx.__history.map((h) => h.expression),
    });
  }
  return results;
}

out.standard = keypad('calculator.js', [
  ['1', '+', '2', '='], ['7', '/', '2', '='], ['0', '.', '1', '+', '0', '.', '2', '='], ['5', '0', '%', '='],
  ['2', '0', '0', '*', '1', '5', '%', '='], ['1', '/', '0', '='], ['-', '5', '*', '3', '='], ['5', '+', '*', '2', '='],
  ['.', '5', '+', '1', '='], ['1', '.', '.', '5', '='], ['9', '9', '9', '9', '9', '9', '9', '*', '9', '9', '9', '9', '9', '9', '9', '='],
  ['1', '2', '3', 'DEL', 'DEL', '='], ['5', '+', '='], ['1', '0', '0', '0', '0', '0', '0', '0', '0', '0', '*', '1', '0', '0', '0', '0', '0', '0', '0', '0', '0', '0', '0', '0', '='],
  ['1', '+', '2', '=', 'C'], ['2', '-', '3', '*', '4', '='], ['5', '%', '%', '='], ['1', '/', '3', '='], ['0', '.', '0', '0', '0', '0', '0', '0', '0', '1', '*', '1', '='],
  // Continuing from the result, leading zeros, and a minus at the start
  ['5', '+', '3', '=', '+', '2', '='], ['5', '+', '3', '=', '-', '2', '=', '*', '3', '='], ['1', '/', '3', '=', '*', '3', '='],
  ['5', '=', '7', '+', '1', '='], ['1', '/', '0', '=', '+', '2', '='], ['1', '+', '1', '=', 'C', '-', '4', '='],
  ['0', '1', '0', '+', '1', '='], ['0', '0', '.', '5', '='], ['-', '*', '5', '='], ['-', '-', '5', '='], ['5', '%', '3', '='],
  ['2', '+', '3', '=', '%', '='], ['9', '=', 'DEL', '+', '1', '='],
], false);

out.scientific = keypad('scientific.js', [
  ['9', '0', 'sin', '='], ['RAD', '3', 'cos', '='], ['3', '0', 'sin'], ['2', 'POW', '1', '0', '='], ['2', 'sqrt', '='],
  ['1', '0', '0', 'log', '='], ['e', 'ln', '='], ['5', 'fact', '='], ['2', '0', 'fact', '='], ['1', '7', '1', 'fact', '='],
  ['4', 'inv', '='], ['7', 'sign', '='], ['pi', '*', '2', '='], ['3', 'sq', '+', '1', '='], ['-', '1', 'sqrt', '='],
  ['4', '5', 'tan', '='], ['2', '+', '3', '=', 'sq', '='], ['0', 'log', '='], ['2', 'POW', '0', '.', '5', '='],
  // Function keys on computed numbers, constants next to numbers, negative numbers, powers
  ['2', '+', 'pi', 'sq', '='], ['1', '2', '+', 'e', 'ln', '='], ['1', '+', '5', 'sq', 'sq', '='], ['2', 'pi', '='], ['pi', '2', '='],
  ['e', 'pi', '='], ['2', 'sq', '5', '='], ['2', 'sq', '+', 'DEL', '3', '='], ['3', '-', '0', '.', '5', 'sign', '='],
  ['5', 'sign', 'POW', '2', '='], ['-', '5', 'POW', '2', '='], ['2', 'POW', 'POW', '3', '='], ['2', 'POW', '*', '3', '='],
  ['2', 'POW', '-', '3', '='], ['2', 'POW', '-', '*', '3', '='], ['5', '+', 'POW', '2', '='], ['2', '+', '3', '=', 'POW', '2', '='],
  ['2', '+', '3', '=', '+', '1', '='], ['5', '+', 'sin', '='], ['5', '=', 'sign', '='],
  // Math errors show at once, and nothing is left to continue from
  ['9', '0', 'tan'], ['2', '7', '0', 'tan', '='], ['RAD', '9', '0', 'tan', '='], ['-', '1', 'sqrt'], ['1', 'sign', 'sqrt'],
  ['0', 'ln'], ['1', '7', '1', 'fact'], ['1', '7', '0', 'fact', '='], ['3', '.', '5', 'fact'], ['4', 'sign', 'fact', '+', '1', '='],
  ['0', 'inv', '+', '2', '='], ['0', '1', '0', '='],
], true);

// ── Programmer ──
{
  const results = [];
  const seqs = [
    ['HEX', 'F', 'F'], ['F', 'F', '1'], ['DEC', '2', '5', '5', 'HEX'], ['1', '2', '+', '3', '*', '4', '='], ['1', '<<', '4', '|', '1', '='],
    ['7', '/', '2', '='], ['7', '-', '1', '0', '='], ['NOT'], ['W8', '2', '0', '0'], ['W8', '1', '2', '7', '+', '1', '='],
    ['W64', '1', '<<', '6', '3', '='], ['W64', 'NOT', 'BIN'], ['1', '/', '0', '='], ['5', '&', '3', '^', '1', '='],
    ['HEX', 'F', 'F', 'F', 'F', 'DEL', 'OCT'], ['-', '3', '='], ['1', '0', 'W8', 'BIN'], ['W16', '9', '9', '9', '9', '9', '='],
    ['1', '6', '>>', '2', '='], ['2', '5', '5', 'W8'], ['9', '+', '=', '+', '1', '='],
    // Typed numbers stay within the bit width; no leading zeros
    ['W8', '3', '0', '0'], ['W8', '1', '2', '8'], ['W8', 'HEX', '1', 'F', 'F'], ['W8', 'BIN', '1', '1', '1', '1', '1', '1', '1', '1', '1'],
    ['W16', '6', '5', '5', '3', '6', '='], ['W64', '9', '2', '2', '3', '3', '7', '2', '0', '3', '6', '8', '5', '4', '7', '7', '5', '8', '0', '8'],
    ['NOT', '1'], ['0', '0', '7'], ['HEX', '0', '0', 'F'],
  ];
  for (const seq of seqs) {
    const ctx = makeContext();
    load(ctx, 'programmer.js');
    for (const k of seq) {
      if (/^[0-9A-F]$/.test(k)) {
        // The web disables digit keys the current base can't use
        if (parseInt(k, 16) < run(ctx, 'RADIX[base]')) run(ctx, `addDigit(${JSON.stringify(k)})`);
      }
      else if (['+', '-', '*', '/', '&', '|', '^', '<<', '>>'].includes(k)) run(ctx, `addOp(${JSON.stringify(k)})`);
      else if (k === '=') run(ctx, 'calculate()');
      else if (k === 'DEL') run(ctx, 'backspace()');
      else if (k === 'NOT') run(ctx, 'setValue(wrap(~current()))');
      else if (['HEX', 'DEC', 'OCT', 'BIN'].includes(k) || k.startsWith('W')) {
        const isW = k.startsWith('W');
        run(ctx, `{ const prev = base; ${isW ? `width = ${k.slice(1)}` : `base = "${k}"`};
          lastValue = wrap(lastValue); tokens = tokens.map((t) => (isOp(t) ? t : fmt(wrap(parse(t, prev))))); }`);
      }
      run(ctx, 'hasError = hasError');
    }
    run(ctx, 'render()');
    results.push({
      keys: seq,
      result: ctx.__get('#result').textContent,
      operation: ctx.__get('#operation').textContent,
      readouts: Object.fromEntries(['HEX', 'DEC', 'OCT', 'BIN'].map((b) => [b, ctx.__get(`#${b.toLowerCase()}Display`).textContent])),
      history: ctx.__history,
    });
  }
  out.programmer = results;
}

// ── Speed and Time ──
{
  const ctx = makeContext();
  load(ctx, 'converter.js');
  const values = [1, 1234.5, 0.0000123, 3.2e-11, 62.13711922373339, 1.6093440000000001, 1e15, 2.5e20, 0.5, 100, 0.000001, 999999.9999999, 12345678.123456789, 1 / 3];
  out.converterFormat = values.map((v) => ({ value: v, text: run(ctx, `formatNumber(${v})`) }));
  // Reading the box and the results, through the page script with the real unit lists
  const conv = [];
  for (const [file, units] of [['speed.js', 'speed'], ['time.js', 'time']]) {
    const c = makeContext();
    load(c, 'converter.js');
    // Capture the config instead of starting the page
    run(c, 'var __cfg; startConverter = (cfg) => { __cfg = cfg; }');
    load(c, file);
    run(c, `var __units = __cfg.units, __ids = Object.keys(__units);
      var __convert = (v, a, b) => (a === b ? v : v * __units[a].size / __units[b].size);
      var __with = (text, id) => (__units[id].prefix ? __units[id].symbol + "\\u00a0" + text : text + "\\u00a0" + __units[id].symbol);`);
    const ids = run(c, '__ids');
    for (const v of [100, 1, 0.5, 90, 1e15, 0.001, 123456.789]) {
      for (const a of ids) {
        for (const b of ids) {
          conv.push({ set: units, value: v, from: a, to: b, text: run(c, `__with(formatNumber(__convert(${v}, "${a}", "${b}")), "${b}")`) });
        }
      }
    }
  }
  out.converter = conv;
  // readValue and formulaText live inside startConverter: re-create them from its source
  const src = fs.readFileSync(path.join(WEB, 'assets/js/converter.js'), 'utf8');
  const readSrc = src.slice(src.indexOf('    function readValue()'), src.indexOf('    /** "km/h = mph'));
  const formulaSrc = src.slice(src.indexOf('    function formulaText()'), src.indexOf('    /** Adds the conversion'));
  const reads = [];
  for (const [file, noun] of [['speed.js', 'speed'], ['time.js', 'time']]) {
    const c = makeContext();
    load(c, 'converter.js');
    run(c, 'var __cfg; startConverter = (cfg) => { __cfg = cfg; }');
    load(c, file);
    run(c, `var units = __cfg.units, noun = __cfg.noun, example = __cfg.example, valueInput = { value: "" }, fromUnit, toUnit;
      ${readSrc}
      ${formulaSrc}
      var __read = (t) => { valueInput.value = t; return readValue(); };
      var __formula = (a, b) => { fromUnit = a; toUnit = b; return formulaText(); };`);
    for (const t of ['', ' ', '.', '-', '+', '-5', '−5', 'abc', '1,250.5', '1,25', '12.', '.5', '+7', '1e3', '1000000000000000', '1000000000000001', '0']) {
      reads.push({ set: noun, input: t, out: run(c, `__read(${JSON.stringify(t)})`) });
    }
    const ids = run(c, 'Object.keys(units)');
    for (const a of ids) for (const b of ids) reads.push({ set: noun, from: a, to: b, formula: run(c, `__formula("${a}", "${b}")`) });
  }
  out.converterReads = reads;
}

// ── Temperature ──
{
  const ctx = makeContext();
  ctx.__get('input[name="fromUnit"]:checked').value = 'C';
  ctx.__get('input[name="toUnit"]:checked').value = 'F';
  load(ctx, 'temperature.js');
  const rows = [];
  for (const from of ['C', 'F', 'K']) {
    for (const input of ['25', '-40', '−40', '-273.15', '-273.16', '-459.67', '0', '98.6', '1,250.5', '1e3', '', '-', '.', '1000000000000', '1000000000001', '0.00001', '-0.00001', '12,34', '300.123456789']) {
      run(ctx, `fromUnit = "${from}"; tempInput.value = ${JSON.stringify(input)};`);
      const read = run(ctx, 'JSON.stringify(readTemperature())');
      for (const to of ['C', 'F', 'K']) {
        const r = JSON.parse(read);
        rows.push({
          from, to, input, read: r,
          expression: r.value === undefined ? null : run(ctx, `withUnit(${r.value}, "${from}", inputFmt)`),
          result: r.value === undefined ? null : run(ctx, `withUnit(convert(${r.value}, "${from}", "${to}"), "${to}")`),
        });
      }
    }
  }
  out.temperature = rows;
}

// ── BMI ──
{
  const rows = [];
  const cases = [
    { system: 'metric', cm: '170', weight: '65' }, { system: 'metric', cm: '180', weight: '100' },
    { system: 'metric', cm: '160', weight: '45' }, { system: 'metric', cm: '150', weight: '95' },
    { system: 'metric', cm: '175.5', weight: '72.3' }, { system: 'metric', cm: '', weight: '' },
    { system: 'metric', cm: '30', weight: '65' }, { system: 'metric', cm: '170', weight: '-5' },
    { system: 'metric', cm: '.', weight: '70' }, { system: 'metric', cm: '170', weight: '1,000' },
    { system: 'us', ft: '5', in: '7', weight: '143' }, { system: 'us', ft: '6', in: '12', weight: '200' },
    { system: 'us', ft: '', in: '70', weight: '160' }, { system: 'us', ft: '0', in: '19', weight: '50' },
    { system: 'us', ft: '', in: '', weight: '150' }, { system: 'us', ft: '5', in: '', weight: '120' },
    { system: 'metric', cm: '200', weight: '160' }, { system: 'metric', cm: '165', weight: '60.6' },
  ];
  for (const c of cases) {
    const ctx = makeContext();
    ctx.__get('input[name="units"]:checked').value = c.system;
    load(ctx, 'bmi.js');
    run(ctx, `system = "${c.system}"; inputs.cm.value = ${JSON.stringify(c.cm ?? '')}; inputs.ft.value = ${JSON.stringify(c.ft ?? '')};
      inputs.in.value = ${JSON.stringify(c.in ?? '')}; inputs.weight.value = ${JSON.stringify(c.weight)}; render(); logBmi();`);
    const g = (s) => ctx.__get(s);
    rows.push({
      case: c,
      result: g('#result').textContent, operation: g('#operation').textContent, category: g('#category').textContent,
      range: g('#rangeText').textContent, heightMsg: g('#heightMsg').textContent, weightMsg: g('#weightMsg').textContent,
      marker: g('#marker').style.left ?? null, history: ctx.__history,
    });
  }
  out.bmi = rows;
  // Switching units copies the values across
  const sw = [];
  for (const c of [{ cm: '170', weight: '65' }, { cm: '183.4', weight: '81.7' }, { cm: '', weight: '70' }]) {
    const ctx = makeContext();
    ctx.__get('input[name="units"]:checked').value = 'metric';
    load(ctx, 'bmi.js');
    run(ctx, `inputs.cm.value = ${JSON.stringify(c.cm)}; inputs.weight.value = ${JSON.stringify(c.weight)}; edited = true; switchSystem("us");`);
    const us = { ft: ctx.__get('#heightFt').value, in: ctx.__get('#heightIn').value, weight: ctx.__get('#weight').value };
    run(ctx, 'edited = true; switchSystem("metric")');
    const back = { cm: ctx.__get('#heightCm').value, weight: ctx.__get('#weight').value };
    sw.push({ case: c, us, back });
  }
  out.bmiSwitch = sw;
}

// ── Currency (pure parts) ──
{
  const ctx = makeContext({ fetch: () => Promise.reject(new Error('offline in harness')) });
  load(ctx, 'currency.js');
  const money = [];
  for (const code of ['USD', 'PHP', 'JPY', 'KRW', 'KWD', 'BHD', 'EUR', 'IDR', 'HUF', 'CLP', 'ISK', 'VND', 'TWD', 'XAF', 'MGA', 'IQD', 'TND', 'UGX', 'COP', 'PYG']) {
    for (const v of [1, 58.712, 1234567.891, 0.004, 0.0000123, 0.5, 1e15 * 58.7]) {
      money.push({ code, value: v, text: run(ctx, `formatMoney(${v}, "${code}")`) });
    }
  }
  out.money = money;
  const amounts = [];
  for (const t of ['', '1', '-1', '0', '1,500.75', '1,50', 'abc', '.5', '12.', '1000000000000000', '1000000000000001', ' 2 ']) {
    run(ctx, `amountInput.value = ${JSON.stringify(t)}`);
    amounts.push({ input: t, out: run(ctx, 'readAmount()') });
  }
  out.amounts = amounts;
  out.numberFmt = [58.712, 1234.5, 0.000000001, 1e15, 1 / 3].map((v) => ({ value: v, text: run(ctx, `numberFmt.format(${v})`) }));
  out.rateDates = ['2026-12-04', '2026-01-01', '2024-02-29'].map((d) => ({ iso: d, text: run(ctx, `formatRateDate("${d}")`) }));
  const errors = [];
  for (const e of [['offline'], ['network'], ['timeout'], ['format'], ['empty', 0, 'No exchange rate was returned for USD → XYZ.'],
    ['http', 404, ''], ['http', 422, 'invalid currency: xyz'], ['http', 429, ''], ['http', 503, ''], ['http', 400, '']]) {
    errors.push({ error: e, text: run(ctx, `describeError(new ApiError(${e.map((x) => JSON.stringify(x)).join(',')}), "USD", "PHP")`) });
  }
  out.errors = errors;
}

fs.writeFileSync(OUT, JSON.stringify(out, null, 1));
console.log(Object.fromEntries(Object.entries(out).map(([k, v]) => [k, v.length])));
