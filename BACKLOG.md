# Backlog

Work to pick from. One line per item: `- [ ] **Title:** what and why (source; level)`.

## Inbox

- [ ] P3 **Slow AH frames after the browse:** 3 frames of 50-143 ms (LagLens), likely Recheck checking every candidate in one frame (and a queue merge that widens it to all), or SkillUp re-plans while its page is hidden; measure, then slice (docs/plans/laglens-recheck.md) (LagLens review, 2026-12-20; patch; P3 proposed, yours to set; Perf Tuning owns the plan, measuring in #50 first; step 1.7, no hidden SkillUp reloads, is #51)
- [ ] P3 **Upload sets relations:** tools/cf-upload.js marks SkillUp Forever, ItemTree, Pawn, LootOptimizer Forever, Forever Leveling BiS and LagLens (project 1888231, once #50 is merged) as optional dependencies on each uploaded file, so they aren't set by hand every release (screenshot audit, 2026-12-16; none)
- [ ] P3 **SkillUp list: buy by route step:** an on/off setting, "Split and order purchases by route step". With it on, each reagent is split into one row per route step that needs it, in route order, with a break bar between steps: e.g. "Thick Leather: 100 for 20× <recipe>, step 3" instead of one 700 row. The chunks add up to the same total, so buying every row still buys it all; you can stop after any step (not enough gold, or only doing one step). SkillUp Forever's `Professions()` already lists each route's steps, with an acquire step (item, count) before each craft (user, 2026-12-16; minor)
- [ ] P3 **Empty page shows Buy buttons:** for a moment before rows load (the tour GIF caught it: "No bargains under your cap right now" with a Buy button on every empty row); check that empty rows hide their Buy buttons (screenshot audit, 2026-12-18; patch)
- [ ] P2 **SkillUp list: the limit follows the AH price:** once live prices are shared with SkillUp Forever (on by default), its price becomes the live price, so "SkillUp's price + 10%" moves up with an overpriced listing. Repair: remember SkillUp's own price per item before sharing ours, use it for the limit and "vs plan", and keep it until logout. Then 2.2.27.2, 2.2.28.3, 2.2.30.4 and 2.2.30.6 can pass with sharing on (Perf Tuning, 2026-12-30; patch; the user decides whether it's intended)
- [ ] P3 **Re-plan never turns gold:** `local _, pct = q and ns.SkillUpVsPlan(...)` in SkillUpUI.lua keeps only the first result, so pct is always nil. Compare the live price per unit (ns.SkillUpLivePrice) with the row's price instead, and leave out what Re-plan can't change: recipe rows, and vendor-only rows while the AH is dearer than the vendor. Do it after the limit repair above (Perf Tuning, 2026-12-30; patch)
- [ ] P3 **"In the mail" count drifts:** Settle compares bag counts, so reagents used or gained elsewhere before the mail is taken leave it wrong for up to a week, and a purchase isn't counted when the AH closes between Confirm and its answer (Perf Tuning, 2026-12-30; patch)
- [ ] P3 **Scrolls without a limit take one press:** with "Rescan without limit" on, one press of Buy next buys a recipe scroll at any price, with no Confirm and no price on the button. Show the price on the button and ask for a second press (Perf Tuning, 2026-12-30; patch; the user decides)
- [ ] P4 **Vendor reagents option text:** the tooltip (Options.lua) and row 2.2.31.1 say "vendor price plus your margin", but a vendor-only reagent shows only when the AH is cheaper than the vendor (Perf Tuning, 2026-12-30; patch)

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
