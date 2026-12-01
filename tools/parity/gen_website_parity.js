// Generates test/fixtures/website_parity.json by running the WEBSITE's own calculation engine
// (extracted verbatim from its index.html) on pseudo-random inputs.
//   node tools/parity/gen_website_parity.js <path to website>/index.html
// Re-run it whenever the website's calculator changes, then run `flutter test test/website_parity_test.dart`.
const fs = require('fs');
const path = require('path');
const html = fs.readFileSync(process.argv[2], 'utf8');
const a = html.indexOf('const DAY_MS = 1000 * 60 * 60 * 24;');
const b = html.indexOf('/* ======================= end calculation engine');
if (a < 0 || b < 0) throw new Error('calculation engine markers not found in website source');
let engine = html.slice(a, b);
// The page's nzToday() reads the clock; the harness pins it so results are reproducible.
engine = engine.replace(/function nzToday\(\) \{[\s\S]*?\n  \}\n/, 'function nzToday() { return new Date(FIXED.y, FIXED.m - 1, FIXED.d); }\n');
const bb = html.indexOf('function blocksOnDate');
const be = html.indexOf('/* ---------- Date fields');
const blocksFn = html.slice(bb, be).replace(/isoFromNum/g, 'isoFromNum');
const ea = html.indexOf('function explainText(){');
const eb = html.indexOf('/* Printed report');
const explainSrc = html.slice(ea, eb);
const factory = new Function('FIXED', 'let state = null;\n' + engine + '\nfunction isoFromNum(n){return new Date(n*DAY_MS).toISOString().slice(0,10);}\n' + blocksFn + '\n' + explainSrc +
  '\nreturn {calculateEligibilityDate, calculateCurrentProgress, blocksOnDate, localDay, nzToday, explain: (st) => { state = st; return explainText(); }};');

let seed = 20261201;
const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };
const ri = (lo, hi) => lo + Math.floor(rnd() * (hi - lo + 1));
const DAY = 864e5;
const iso = (n) => new Date(n * DAY).toISOString().slice(0, 10);
const num = (s) => Math.floor(new Date(s).getTime() / DAY);
const localISO = (d) => d.getFullYear() + '-' + String(d.getMonth() + 1).padStart(2, '0') + '-' + String(d.getDate()).padStart(2, '0');

const todays = ['2026-12-01', '2024-02-29', '2028-03-01', '2027-02-28', '2026-06-15', '2025-01-01'];
const cases = [];
for (let i = 0; i < 480; i++) {
  const today = todays[i % todays.length];
  const [ty, tm, td] = today.split('-').map(Number);
  const E = factory({ y: ty, m: tm, d: td });
  const todayN = num(today);
  let visaN;
  const kind = i % 8;
  if (kind === 0) visaN = ri(num('1995-01-01'), todayN);
  else if (kind === 1) visaN = todayN - ri(0, 400);
  else if (kind === 2) visaN = todayN - ri(1500, 1700);
  else if (kind === 3) visaN = num(['2020-02-29', '2016-02-29', '2012-02-29', '2019-03-01', '2019-02-28'][ri(0, 4)]);
  else if (kind >= 6) visaN = todayN - ri(1500, 3200);
  else visaN = todayN - ri(0, 2500);
  if (visaN > todayN) visaN = todayN;
  const entered = [];
  let cursor = visaN - (rnd() < 0.15 ? ri(10, 200) : 0); // some trips start before the visa
  const nTrips = kind === 4 ? ri(5, 8) : kind >= 6 ? ri(2, 5) : (rnd() < 0.2 ? 0 : ri(1, 8));
  for (let t = 0; t < nTrips; t++) {
    cursor += kind === 4 ? ri(240, 270) : ri(2, 400);
    const len = kind === 4 ? ri(90, 125) : kind >= 6 ? ri(150, 500) : (rnd() < 0.15 ? ri(120, 400) : ri(1, 60));
    const dep = cursor, ret = cursor + len;
    if (dep > todayN + 1096) break;
    entered.push({ departure: iso(dep), return: iso(ret) });
    cursor = ret + ri(1, 3);   // never overlapping or touching
  }
  // What the website's form does before it calls the engine (collect()).
  const visa = visaN;
  const trips = [];
  for (const t of entered) {
    const on = num(t.departure), bn = num(t.return);
    if (bn < visa) continue;
    trips.push({ departure: iso(Math.max(on, visa - 1)), return: iso(bn) });
  }
  const residency = new Date(iso(visa));
  const found = E.calculateEligibilityDate(residency, trips);
  const foundIso = localISO(found);
  const cur = E.calculateCurrentProgress(residency, trips);
  const at = E.blocksOnDate(iso(visa), trips, found);
  const eligibleNow = foundIso <= today;
  const minus1 = (d) => { const x = new Date(d); x.setDate(x.getDate() - 1); return localISO(x); };
  const text = E.explain({ v: iso(visa), trips, found, eligibleNow });
  const reason = /already|You meet the 1,350/.test(text) ? 'eligibleNow' : /4 years and 8 months point/.test(text) ? 'oldestBlock' : /reach the 1,350 day total/.test(text) ? 'total' : /short of 240/.test(text) ? 'blocks' : 'UNKNOWN';
  cases.push({
    today, visa: iso(visa), trips: entered,
    timeline: {
      reason,
      atEarliest: at.blocks.map((b) => ({ start: localISO(b.start), end: minus1(b.end), days: b.daysInNZ, past: b.pastDays, notYet: b.residenceStartsAfterPeriod })),
      today: cur.yearlyPeriods.slice().reverse().map((b) => ({ start: localISO(b.start), end: minus1(b.end), days: b.daysInNZ, notYet: b.residenceStartsAfterPeriod })),
    },
    expect: {
      earliest: foundIso,
      eligibleNow: foundIso <= today,
      totalToday: cur.totalDaysInNZ,
      blocksToday: cur.yearlyPeriods.map((p) => p.daysInNZ),
      totalAtEarliest: at.totalDaysInNZ,
      blocksAtEarliest: at.blocks.map((x) => x.daysInNZ).reverse(),
    },
  });
}
const out = path.join(__dirname, '..', '..', 'test', 'fixtures', 'website_parity.json');
fs.writeFileSync(out, JSON.stringify({ source: 'citizenshipnz index.html calculation engine', cases }));
console.log('wrote', cases.length, 'cases to', out);
