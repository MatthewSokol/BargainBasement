# Backlog

Work to pick from. One line per item: `- [ ] **Title:** what and why (source; level)`.

## Inbox

- [ ] P3 **Slow AH frames after the browse:** 3 frames of 50-143 ms (LagLens), likely Recheck checking every candidate in one frame (and a queue merge that widens it to all), or SkillUp re-plans while its page is hidden; measure, then slice (docs/plans/laglens-recheck.md) (LagLens review, 2026-12-20; patch; P3 proposed, yours to set)
- [ ] P3 **Upload sets relations:** tools/cf-upload.js marks SkillUp Forever, ItemTree, Pawn, LootOptimizer Forever and Forever Leveling BiS as optional dependencies on each uploaded file, so they aren't set by hand every release. The 5 project-level relations saved 2026-12-19 don't show on the public page (Dependencies 0, seen 2026-12-30), probably because it reads them from the files (screenshot audit, 2026-12-16; none)
- [ ] P3 **SkillUp list: buy by route step:** an on/off setting, "Split and order purchases by route step". With it on, each reagent is split into one row per route step that needs it, in route order, with a break bar between steps: e.g. "Thick Leather: 100 for 20× <recipe>, step 3" instead of one 700 row. The chunks add up to the same total, so buying every row still buys it all; you can stop after any step (not enough gold, or only doing one step). SkillUp Forever's `Professions()` already lists each route's steps, with an acquire step (item, count) before each craft (user, 2026-12-16; minor)
- [ ] P3 **Empty page shows Buy buttons:** for a moment before rows load (the tour GIF caught it: "No bargains under your cap right now" with a Buy button on every empty row); check that empty rows hide their Buy buttons (screenshot audit, 2026-12-18; patch)

- [ ] P3 **Listing audit: be found for "auction house upgrades"** #listing-audit: 110 downloads and not in CurseForge's top 20 for that search, where 20+ addons have "Auction House Upgrades" in their names. Lead with the real difference, cheap (near vendor price) upgrades (CurseForge SEO audit, 2026-12-21; patch). Plan, in order:
  - [ ] P3 1 Repo, one PR (code: TOC only; level patch): `## Title: Bargain Basement: Cheap AH Gear Upgrades` (40 chars) and the same name in README and docs/listing.md; `## Notes:` = the new summary below; add `## Category: Auctions` plus the localized `## Category-xxXX` lines (wow-mod-seo); rerun `feature-status.js --write` and `tools/cf-description.js`; lint with wow-mod-seo's listing lint. The slug stays `bargain-basement`. Ships in the next candidate
  - [ ] P3 2 Summary (≈115 chars, one sentence): "Finds gear upgrades on the Auction House listed at or near vendor price, judged by Pawn or your leveling BiS list." The SkillUp reagent shopping moves into the description
  - [ ] P3 3 Description: the live page got the 1.2.0 text on 2026-12-19 (docs/curseforge-audit.md), so only the SkillUp wording and the footer change: add a "More by ViperXpyro" footer linking TipTrim and Standing Orders
  - [ ] P3 4 Gallery: keep the best 6 of the 9 images (pick with the #screenshot-retake list: drop the ones waiting for a retake first)
  - [ ] P3 5 CurseForge name, summary, description and gallery go through the user's approval checklist page (back up, one mod, validate after, docs/curseforge-audit.md), together with the relations (LagLens etc.) if #50 is merged by then
  - [ ] P4 6 GitHub topics `auction-economy`, `wow-forever` (the repo is public since 2026-12-20 and has no topics)
  - [ ] P4 7 Later: list on Wago and WoWInterface (not there yet)

## Next

- [ ] P3 **AH tab:** Bargain Basement as a tab in the Auction House, like other addons' tabs, not an always-open window docked beside it (user, 2026-11-29; patch)

## Later

- [ ] P4 **Screenshot retakes** #screenshot-retake: 7 minor shots from the 2026-12-18 listing sweep. Do them while working on this mod, or in the next broad screenshot sweep (screenshot sweep 2026-12-18; level: none)
  - [ ] P4 Shared setup: Frost mage against a dark wall (away from the AH except skillup-buy); addons Bargain Basement + ItemTree + SkillUp Forever on; `/reload`; `/basement bags` until chat says "Bags are scanned" (the saved scanBags is normally off). For each demo shot, `/basement demo <step>` then `/basement demo shots` (hides the DEMO marker). Crop like `bags.png`: the whole frame with all four borders and corners, a 4 px 0x0d0b0a margin, world (also behind tooltips and title bars) painted 0x0d0b0a, cursor off text. Afterwards: `/basement demo off`, `/basement bags` once to turn Bags back off, put the usual addons back
  - [ ] P4 `docs/screenshots/results.png`: bottom border cut, world above and left of the frame, Bags unticked while bag rows show. Staging: `/basement demo results`; 14 rows, Woolen Boots first, Bags ticked, ItemTree, Auto: Frost, close X
  - [ ] P4 `docs/screenshots/tooltip.png`: bottom border cut, world margins, the AH's "Search"/"Available" shows through the tooltip. Staging: `/basement demo results`, hover the Woolen Boots row with the tooltip over the dark wall
  - [ ] P4 `docs/screenshots/source-menu.png`: bottom border cut, world margins. Staging: `/basement demo source`, click the BiS source dropdown open (ItemTree, Pawn, LootOptimizer Forever, Forever Leveling BiS)
  - [ ] P4 `docs/screenshots/spec-menu.png`: bottom border cut, world margins. Staging: `/basement demo source`, click the Spec dropdown open (Auto first)
  - [x] `docs/screenshots/options.png`: dropped from the gallery 2026-12-18 (was: world above and through the title bar; taken on another character, Auto: Combat). Staging: `/basement demo options`, the whole options window with Auto: Frost and Chat log: Basic
  - [ ] P4 `docs/screenshots/skillup-list.png`: bottom border cut, world strip above the top corners. Staging: `/basement demo skillup`; 6 reagents, Heavy Leather first, "Buy next: Medium Leather"
  - [ ] P4 `docs/screenshots/skillup-tooltip.png`: bottom border cut, the AH's Search box shows through the tooltip. Staging: `/basement demo skillup`, hover the Medium Leather row with the tooltip over the dark wall
  - [ ] P4 `docs/screenshots/skillup-buy.png`: bottom border cut, world on the top and right edges. Staging (real data): `/basement demo off`, open the AH and the SkillUp list with a Tailoring route tracked in SkillUp Forever, click Buy on Silk Cloth ONCE (it only fetches the price), shoot the Confirm state, never click Confirm, then close; crop the SkillUp window only

## Done
