// The release gate: reads what the game saved after a test pass and says GREEN or not. Run it after the
// game exits (wow-mod-dev's `wow-env.js watch -- node tools/release-check.js` does that by itself).
//
// It checks that:
//   1. the installed BargainBasement matches the repo (the .toc's Version line aside), unless --no-match
//      (testing a release zip instead);
//   2. BargainBasement saved data after that install (a /reload, logout or exit happened);
//   3. the test journal (BargainBasementDB.journal, written by Journal.lua) proves each required TESTING.md step
//      for the installed version, after the install, with no failed entries;
//   4. BugGrabber has no Lua errors mentioning BargainBasement since the install.
//
// Usage: node tools/release-check.js [--smoke] [--require a,b] [--no-match] [--wow <client folder>]
//   --smoke     only the smoke steps (self-test at login)
//   --require   the step ids to require (default: every required acceptance step below)
// Exit code: 0 = GREEN, 1 = not green, 2 = nothing to read. Prints no character or account names.
const fs = require("fs");
const path = require("path");
const { DEFAULT_WOW, arr, newest, load } = require("./sv");

const ADDON = "BargainBasement";
// Step ids match TESTING.md. Optional steps are reported when proven but never required by default.
const STEPS = {
  "smoke-selftest": { text: "Self-tests pass at login", smoke: true, required: true },
  "sm-chatlog": { text: "Chat logging is at the build's default or a level you chose", smoke: true, required: true },
  "sm-help": { text: "/basement help listed the commands" },
  "acc-scan": { text: "A scan finished", required: true },
  "acc-lookups": { text: "Listing look-ups finished", required: true },
  "acc-buy": { text: "A purchase went through (one click each)", required: true },
  "acc-repeat": { text: "Repeat started a scan by itself" },
  "acc-repeat-idle": { text: "Repeat stopped after the idle minutes (try /basement repeat idle 1)" },
};

const argv = process.argv.slice(2);
const opt = (name) => { const i = argv.indexOf(name); return i >= 0 ? argv[i + 1] : undefined; };
const WOW = opt("--wow") || DEFAULT_WOW;
const required = opt("--require") ? opt("--require").split(",")
  : Object.keys(STEPS).filter((id) => STEPS[id].required && (!argv.includes("--smoke") || STEPS[id].smoke));

let green = true;
const fail = (msg) => { green = false; console.log("  FAIL " + msg); };

// 1. Installed copy
const repo = path.join(__dirname, "..", ADDON);
const inst = path.join(WOW, "Interface", "AddOns", ADDON);
if (!fs.existsSync(inst)) { console.log(`${ADDON} isn't installed in ${WOW}`); process.exit(2); }
const norm = (p) => fs.readFileSync(p, "utf8").replace(/\r\n/g, "\n").replace(/^## Version:.*$/m, "");
let installedAt = 0;
console.log("Installed copy");
for (const name of fs.readdirSync(inst)) {
  const p = path.join(inst, name);
  if (!fs.statSync(p).isFile()) continue;
  // A release zip dates every file 00:00 UTC, so the modified time says little about when it was installed;
  // the creation time (set when wow-env or install.js writes the file) does. That 00:00 UTC can even be later
  // than now (a zip built on the next UTC day than yours), so a modified time in the future is ignored.
  const st = fs.statSync(p);
  const modified = st.mtimeMs <= Date.now() ? st.mtimeMs : 0;
  installedAt = Math.max(installedAt, modified, st.birthtimeMs || 0);
  if (argv.includes("--no-match")) continue;
  const r = path.join(repo, name);
  if (!fs.existsSync(r)) console.log(`  note: ${name} is only in the installed copy`);
  else if (norm(r) !== norm(p)) fail(`${name} differs from the repo: run install.ps1`);
}
if (!argv.includes("--no-match")) {
  for (const name of fs.readdirSync(repo)) if (!fs.existsSync(path.join(inst, name))) fail(`${name} isn't installed`);
}
const version = ((fs.readFileSync(path.join(inst, ADDON + ".toc"), "utf8").match(/^## Version:\s*(.+)$/m) || [])[1] || "").trim();
console.log(`  version ${version || "?"}, installed ${new Date(installedAt).toLocaleString()}`);
if (!version || version.includes("@project-version@")) fail("the installed .toc has no version");

// 2. Saved since the install
const sv = newest(ADDON + ".lua", WOW);
console.log("\nSaved data");
if (!sv || sv.t.getTime() < installedAt) {
  fail("nothing saved since the install: /reload, log out or exit the game first");
} else console.log(`  saved ${sv.t.toLocaleString()}`);

// 3. Test journal
const since = installedAt / 1000 - 5;
const journal = sv ? arr((load(sv.p).BargainBasementDB || {}).journal) : [];
const mine = journal.filter((e) => e.v === version && e.t >= since);
console.log(`\nTest journal: ${mine.length} entries for ${version || "?"} since the install (${journal.length} in all)`);
for (const id of Object.keys(STEPS)) {
  const ok = mine.filter((e) => e.step === id && e.ok), bad = mine.filter((e) => e.step === id && !e.ok);
  const need = required.includes(id);
  const n = (list) => list.reduce((s, e) => s + (e.n || 1), 0);
  // The latest result wins: a pass after an earlier failure (a fix reinstalled under the same version) counts.
  const last = (list) => list.reduce((m, e) => (!m || e.t > m.t ? e : m), null);
  const lastOk = last(ok), lastBad = last(bad);
  if (lastBad && lastOk && lastOk.t > lastBad.t) {
    console.log(`  ok   ${id}  ${STEPS[id].text} x${n(ok)}  (${lastOk.info || ""}; failed earlier x${n(bad)})`);
  } else if (bad.length) fail(`${id}  ${STEPS[id].text}: failed x${n(bad)} (${bad[bad.length - 1].info || ""})`);
  else if (ok.length) console.log(`  ok   ${id}  ${STEPS[id].text} x${n(ok)}${ok[ok.length - 1].info ? "  (" + ok[ok.length - 1].info + ")" : ""}`);
  else if (need) fail(`${id}  ${STEPS[id].text}: not proven yet`);
  else console.log(`  --   ${id}  ${STEPS[id].text}: not proven (optional)`);
}
for (const id of required) if (!STEPS[id]) fail(`unknown step id: ${id}`);

// 4. Lua errors since the install
const bg = newest("!BugGrabber.lua", WOW);
console.log("\nLua errors");
if (bg) {
  const errs = arr((load(bg.p).BugGrabberDB || {}).errors).filter((e) =>
    (e.message + "\n" + (e.stack || "")).includes(ADDON) && (typeof e.time !== "number" || e.time >= since));
  for (const e of errs.slice(-8)) {
    fail(`x${e.counter || 1} ${String(e.message).split("\n")[0].replace(/^.*Interface[\\/]AddOns[\\/]/, "")}`);
  }
  if (!errs.length) console.log(`  none mentioning ${ADDON} since the install`);
} else console.log("  BugGrabber isn't saving errors here (install BugSack to check them)");

console.log(`\n${green ? "GREEN" : "NOT GREEN"}`);
process.exit(green ? 0 : 1);
