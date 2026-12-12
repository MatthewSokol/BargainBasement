// Checks a release zip before upload: one top-level BargainBasement/ folder, LICENSE, every file the .toc lists,
// the .toc version filled in (no @project-version@), and no dev files.
// Usage: node tools/verify-zip.js [dist/BargainBasement-<version>.zip] [--version X.Y.Z]   (default: the newest zip
// in dist/; --version also checks the .toc says vX.Y.Z). Works on Windows (its own tar.exe) and Linux (unzip).
const fs = require("fs");
const path = require("path");
const { execFileSync } = require("child_process");

const ADDON = "BargainBasement";
const dist = path.join(__dirname, "..", "dist");
const args = process.argv.slice(2);
const vAt = args.indexOf("--version");
const want = vAt >= 0 ? args[vAt + 1] : null;
let zip = args.find((a, i) => !a.startsWith("--") && !(vAt >= 0 && i === vAt + 1));
if (!zip) {
  const zips = fs.existsSync(dist) ? fs.readdirSync(dist).filter((n) => n.endsWith(".zip")) : [];
  zips.sort((a, b) => fs.statSync(path.join(dist, b)).mtimeMs - fs.statSync(path.join(dist, a)).mtimeMs);
  if (!zips.length) { console.log("no zip in dist/"); process.exit(1); }
  zip = path.join(dist, zips[0]);
}

// Windows' own tar.exe (bsdtar) reads zips; Git Bash's GNU tar, often first on the PATH, doesn't, and neither does
// Linux's: there, unzip.
const sysTar = path.join(process.env.SystemRoot || "C:\\Windows", "System32", "tar.exe");
const WIN = process.platform === "win32" && fs.existsSync(sysTar);
const list = () => WIN ? execFileSync(sysTar, ["-tf", zip], { encoding: "utf8" }) : execFileSync("unzip", ["-Z1", zip], { encoding: "utf8" });
const read = (name) => WIN ? execFileSync(sysTar, ["-xOf", zip, name], { encoding: "utf8" }) : execFileSync("unzip", ["-p", zip, name], { encoding: "utf8" });
const entries = list().split(/\r?\n/).filter(Boolean);
const files = entries.filter((e) => !e.endsWith("/"));
const problems = [];

const tops = new Set(files.map((e) => e.split("/")[0]));
if (tops.size !== 1 || !tops.has(ADDON)) problems.push(`top-level folders: ${[...tops].join(", ")} (want only ${ADDON}/)`);
if (files.some((e) => e.includes("\\"))) problems.push("backslashes in entry names");
if (!files.includes(`${ADDON}/LICENSE`)) problems.push("LICENSE missing");

const tocName = `${ADDON}/${ADDON}.toc`;
if (!files.includes(tocName)) problems.push(`${tocName} missing`);
else {
  const toc = read(tocName);
  const version = (toc.match(/^## Version:\s*(.+)$/m) || [])[1];
  if (!version || version.includes("@project-version@")) problems.push(`.toc version not filled in: ${version}`);
  else console.log(`.toc version: ${version.trim()}`);
  if (version && want && version.trim() !== "v" + want) problems.push(`.toc version ${version.trim()}, want v${want}`);
  if (/do-not-package|DemoShots/.test(toc)) problems.push(".toc still has the dev-only #@do-not-package@ block (DemoShots.lua)");
  for (const line of toc.split(/\r?\n/)) {
    const f = line.trim();
    if (!f || f.startsWith("#")) continue;
    if (!files.includes(`${ADDON}/${f.replace(/\\/g, "/")}`)) problems.push(`listed in the .toc but missing: ${f}`);
  }
}

const dev = /(^|\/)(DemoShots\.lua|tools|docs|dist|\.devroutine|\.git[^/]*|CLAUDE\.md|BACKLOG\.md|TESTING\.md|install\.ps1|package\.ps1)(\/|$)/;
for (const e of files) if (dev.test(e.slice(ADDON.length + 1))) problems.push(`dev file in the zip: ${e}`);

console.log(`${path.basename(zip)}: ${files.length} files`);
for (const p of problems) console.log("  FAIL " + p);
console.log(problems.length ? "NOT OK" : "OK");
process.exit(problems.length ? 1 : 0);
