// Prints one version's CHANGELOG.md entry (without its heading), for the CurseForge upload's changelog.
//   node tools/changelog-section.js 0.1.1 > dist/BargainBasement-0.1.1-changelog.md
// Exit 1 if CHANGELOG.md has no "## [X.Y.Z]" entry, so a tag can't ship without its notes.
const fs = require("fs"), path = require("path");
const v = process.argv[2];
if (!v) { console.error("usage: node tools/changelog-section.js X.Y.Z"); process.exit(1); }
const md = fs.readFileSync(path.join(__dirname, "..", "CHANGELOG.md"), "utf8").replace(/\r\n/g, "\n");
const esc = v.replace(/\./g, "\\.");
const m = md.match(new RegExp(`^## \\[${esc}\\][^\\n]*\\n([\\s\\S]*?)(?=^## \\[|(?![\\s\\S]))`, "m"));
if (!m || !m[1].trim()) { console.error(`CHANGELOG.md has no entry for [${v}]`); process.exit(1); }
process.stdout.write(m[1].trim() + "\n");
