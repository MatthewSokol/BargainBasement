// Promotes an uploaded CurseForge file to Release: the same file and version, no rebuild. Used by
// .github/workflows/promote.yml:
//   node tools/cf-promote.js --file-id <id> --version <X.Y.Z> [--dry-run]
// It also renames the file to "Bargain Basement X.Y.Z": a Beta upload is named "... (Beta)", and changing the
// type alone keeps that name. (From Waterboy Reimagined's cf-promote.js.)
// Env: CF_API_KEY (a GitHub secret). --dry-run only checks the token and uploads nothing.
// CurseForge's upload API: POST /api/projects/<project>/update-file with a multipart "metadata" field.
const fs = require("fs"), path = require("path");
const args = process.argv.slice(2);
const opt = (k) => { const i = args.indexOf(k); return i >= 0 ? args[i + 1] : undefined; };
const fail = (m) => { console.error("cf-promote: " + m); process.exit(1); };
const fileId = Number(opt("--file-id")), dry = args.includes("--dry-run");
const version = (opt("--version") || "").replace(/^v/, "");
if (!Number.isInteger(fileId) || fileId <= 0 || !/^\d+\.\d+\.\d+$/.test(version))
  fail("usage: node tools/cf-promote.js --file-id <id> --version <X.Y.Z> [--dry-run]");
const displayName = `Bargain Basement ${version}`;
const toc = fs.readFileSync(path.join(__dirname, "..", "BargainBasement", "BargainBasement.toc"), "utf8");
const project = (process.env.CF_PROJECT_ID || "").trim() || (toc.match(/^## X-Curse-Project-ID:\s*(\d+)/m) || [])[1];
if (!project) fail("no project: the TOC has no ## X-Curse-Project-ID and CF_PROJECT_ID is not set");
const token = process.env.CF_API_KEY;
if (!token) fail("CF_API_KEY is not set (GitHub: Settings > Secrets and variables > Actions > Secrets)");
const API = "https://wow.curseforge.com/api", headers = { "X-Api-Token": token };

(async () => {
  const r = await fetch(API + "/game/version-types", { headers });
  if (!r.ok) fail(`the token doesn't work: ${r.status} ${(await r.text()).slice(0, 300)}`);
  console.log(`Project ${project}, CurseForge file ${fileId}: token OK. Release name: ${displayName}`);
  if (dry) { console.log("Dry run: nothing changed."); return; }
  const form = new FormData();
  form.append("metadata", JSON.stringify({ fileID: fileId, releaseType: "release", displayName }));
  const u = await fetch(`${API}/projects/${project}/update-file`, { method: "POST", headers, body: form });
  const body = await u.text();
  if (!u.ok) fail(`update-file: ${u.status} ${body.slice(0, 500)}`);
  console.log(`CurseForge file ${fileId} is now a Release named "${displayName}". ${body.trim().slice(0, 200)}`);
})().catch((e) => fail(e.stack || String(e)));
