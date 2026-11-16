// Reads what Mechanic and BugGrabber saved (at the last /reload or logout) and prints a report for one addon:
// self-test results, its console lines, and Lua errors that mention it. No Mechanic desktop needed.
//
// Usage: node tools/mechanic-report.js [AddonName] [WoW folder]
//   AddonName defaults to BargainBasement; the WoW folder to the _forever_ client.
// Exit code: 0 = green (every test passed, no errors from this session), 1 = not green, 2 = no data.
// Prints no character or account names.
const fs = require("fs");
const path = require("path");

const ADDON = process.argv[2] || "BargainBasement";
const { DEFAULT_WOW, parseLuaAssignments, arr, newest: newestIn } = require("./sv");
const WOW = process.argv[3] || DEFAULT_WOW;
const strip = (s) => String(s).replace(/\|c[0-9a-fA-F]{8}|\|r/g, "");
const newest = (file) => newestIn(file, WOW); // newest account's copy

const mech = newest("!Mechanic.lua");
if (!mech) {
  console.log("No Mechanic data yet: Mechanic writes it on /reload or logout. (A newly installed addon is only");
  console.log("picked up when the game starts, so restart WoW once after installing Mechanic.)");
  process.exit(2);
}
const db = parseLuaAssignments(fs.readFileSync(mech.p, "latin1")).MechanicDB || {};
console.log(`Mechanic data saved ${mech.t.toLocaleString()}`);

// AceDB: data lives under profiles[<name>]; take the one with this addon's data saved most recently.
let data = null;
for (const prof of Object.values(db.profiles || {})) {
  const d = prof && prof.addonData && prof.addonData[ADDON];
  if (d && (!data || (prof.lastSync || 0) >= (data.sync || 0))) data = { d, sync: prof.lastSync || 0, prof };
}
let green = true;
if (!data) {
  console.log(`\n${ADDON} isn't in Mechanic's data: it didn't register (is the addon enabled, and does it load?).`);
  green = false;
} else {
  const d = data.d;
  console.log(`\n== ${ADDON} ${d.version || "?"}`);

  // Tests
  const tests = Object.entries(d.tests || {});
  if (!tests.length) {
    console.log("\nTests: no results saved (none were run before the last /reload).");
    green = false;
  } else {
    const byCat = {};
    for (const [id, r] of tests) (byCat[r.category || "General"] ||= []).push([id, r]);
    const passed = tests.filter(([, r]) => r.passed === true).length;
    console.log(`\nTests: ${passed}/${tests.length} passed`);
    for (const [cat, list] of Object.entries(byCat)) {
      console.log(`  ${cat}`);
      for (const [id, r] of list.sort()) {
        const mark = r.passed === true ? "PASS" : r.passed === false ? "FAIL" : "----";
        console.log(`    ${mark}  ${r.name || id}${r.message ? "  -  " + strip(r.message) : ""}`);
        for (const row of arr(r.details)) {
          if (row.status === "fail" || row.status === "warn") {
            console.log(`          ${row.status === "fail" ? "x" : "!"} ${strip(row.label)}: ${strip(row.value)}`);
          }
        }
      }
    }
    if (passed !== tests.length) green = false;
  }

  // Console
  const logs = arr(d.logs);
  console.log(`\nConsole (last ${logs.length} lines):`);
  for (const l of logs) console.log("  " + strip(typeof l === "object" ? (l.msg || l.message || JSON.stringify(l)) : l));
}

// Mechanic's own health log
const health = arr(data && data.prof && data.prof.healthLog).filter((h) => h.level !== "INFO");
if (health.length) {
  console.log("\nMechanic health log (warnings and errors):");
  for (const h of health.slice(-10)) console.log(`  ${h.timestamp} ${h.level} ${h.source}: ${strip(h.message)}`);
}

// Lua errors (BugGrabber) that mention the addon
const bg = newest("!BugGrabber.lua");
if (bg) {
  const bdb = parseLuaAssignments(fs.readFileSync(bg.p, "latin1")).BugGrabberDB || {};
  const all = arr(bdb.errors);
  const mine = all.filter((e) => (e.message + "\n" + (e.stack || "")).includes(ADDON));
  const session = bdb.session;
  const now = mine.filter((e) => e.session === session);
  console.log(`\nLua errors mentioning ${ADDON}: ${mine.length} saved, ${now.length} from the last session`);
  for (const e of mine.slice(-8)) {
    const where = String(e.message).split("\n")[0].replace(/^.*Interface[\\/]AddOns[\\/]/, "");
    const when = typeof e.time === "number" ? new Date(e.time * 1000).toLocaleString() : e.time || "";
    console.log(`  [${e.session === session ? "last session" : "session " + e.session}] x${e.counter || 1} ${when}  ${strip(where)}`);
  }
  if (now.length) green = false;
} else {
  console.log("\nBugGrabber: no saved errors file.");
}

console.log(`\n${green ? "GREEN" : "NOT GREEN"}`);
process.exit(green ? 0 : 1);
