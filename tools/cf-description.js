// Writes docs/curseforge-description.md: the README as CurseForge's description editor wants it.
//   node tools/cf-description.js           write it
//   node tools/cf-description.js --check   exit 1 if it's out of date with the README (the Checks workflow)
// CurseForge shows the name as the page title and the logo as the avatar, so both go. The repo is private, so
// GitHub image links wouldn't load there: the Screenshots section and any other image go too (the screenshots
// belong on the project's Images tab, with the captions from docs/listing.md).
const fs = require("fs"), path = require("path");
const root = path.join(__dirname, "..");

let md = fs.readFileSync(path.join(root, "README.md"), "utf8").replace(/\r\n/g, "\n");
md = md.replace(/^# .*\n+/, "");                                   // the page title
md = md.replace(/^<img\b[^>]*>\n*/gm, "");                           // the logo (CurseForge shows it as the avatar)
md = md.replace(/\n## Screenshots\n[\s\S]*?(?=\n## |$)/, "\n");     // the Images tab has them
md = md.replace(/^!\[[^\]]*\]\([^)]*\)\n(\*[^\n]*\*\n)?/gm, "");    // any other image, with its caption line
md = md.replace(/\[([^\]]+)\]\((?!https?:)[^)]*\)/g, "$1");          // repo-relative and in-page links
md = md.replace(/\n{3,}/g, "\n\n").trim() + "\n";

const header = "<!-- Generated from README.md by tools/cf-description.js: paste everything below this line into CurseForge\n"
  + "     (project 1840874, Description, Markdown). Regenerate after a README change; don't edit by hand. -->\n\n";
const out = path.join(root, "docs", "curseforge-description.md");
if (process.argv.includes("--check")) {
  const now = fs.existsSync(out) ? fs.readFileSync(out, "utf8").replace(/\r\n/g, "\n") : "";
  if (now === header + md) { console.log("docs/curseforge-description.md is up to date with the README"); process.exit(0); }
  console.log("docs/curseforge-description.md is out of date with the README: run node tools/cf-description.js and commit it");
  process.exit(1);
}
fs.writeFileSync(out, header + md);
const left = [...md.replace(/`[^`\n]*`/g, "").matchAll(/!\[|\]\(|\\\||<(?!!--)[a-z]/g)].length;
console.log(`docs/curseforge-description.md: ${md.length} characters` + (left ? `, ${left} images, links, escaped pipes or tags left: check them` : ""));
