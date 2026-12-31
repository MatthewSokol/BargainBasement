# Release testing checklist

A standing checklist, like a CI pipeline: each stage is a gate, and nothing ships unless every gate is green
on the **same build**. Each unit of work adds its own group under 2.2 when it starts, so it always holds
everything the next release needs tested. To tick items, open a GitHub issue with this list as its body.

**Waiting since the last release** (1.2.0): **6 changes, 24 rows**. 1.2.0 shipped on the user's go-ahead before its rows were played; its 23 [beta]/[release] rows moved to [backlog] and are queued in Mod Todo.

**Build under test:** `<commit>` (`git describe --tags`), stamped `<date>`. A fix sends the build back to
stage 1: restamp it, untick stage 1, the smoke rows and every row the fix touches.

## Who runs and ticks a row

Every row starts with an outline id (`1.2`, `2.2.1.3`).

- **`auto executed · <trigger>`**: Claude runs the row as soon as the trigger is met, and ticks it when it succeeds.
- **`auto validated`**: a check proves the row (`node tools/release-check.js` reads the test journal and BugGrabber). Only Claude ticks it; if the proof can't pass, only you can **Override** it with a known-issue note.
- **Untagged:** your rows, done in game (layout, text, matching Pawn's arrows).

**Tiers** (a tag after each row's id):
- **`[beta]`** (about 5 rows): the bar for a CurseForge Beta: clean install, upgrade from the last release, one quick
  test of the core feature, one of a new feature, screenshots when the change shows in them. A Beta ships once these pass with no
  blocking bug.
- **`[release]`** (about 3 to 8 rows): the bar for promoting that Beta to Release (your go-ahead): the new features'
  main rows, and upgrade rows only for a major that changes saved data, with no open problem and a few days in Beta without a new bug.
- **`[backlog]`**: everything else (edge cases, long-running behavior). It never blocks; a failure becomes a fix in
  the next Beta. Rows that need another player, or can't be tested yet, go here too. The automated rows (stage 1,
  self-tests, Lua errors) still run on every candidate: `pipeline.js loop` and the gate (2.3.1) cover them.

Feature ideas aren't test rows: they live in [BACKLOG.md](BACKLOG.md).

A problem you note on a row is a failed test: it blocks the release unless you say "not this release".
Test environments use wow-mod-dev's `wow-env.js` and need the game closed.

<details open>
<summary><b>1 Stage 1: automated</b> · 0 / 3</summary>

- [ ] 1.1 [backlog] [P3] `pipeline.js loop` passes (bracket and pipe checks, install, installed copy verified) `auto executed · after each change` `auto validated`
- [ ] 1.2 [backlog] [P3] Mechanic, if installed: `addon.validate` (TOC), `addon.lint`, `addon.deprecations` are clean `auto executed · before smoke` `auto validated`
- [ ] 1.3 [backlog] [P3] `package.ps1 -Version <v>` and `node tools/verify-zip.js` pass `auto executed · release prep` `auto validated`

</details>

<details open>
<summary><b>2 Stage 2: in game (_forever_)</b> · 2 / 81</summary>

<details open>
<summary><b>2.1 Smoke</b> · 0 / 8</summary>

- [ ] 2.1.1 [backlog] [P3] Self-tests pass at login (journal `smoke-selftest`) `auto validated`
- [ ] 2.1.2 [backlog] [P3] No Lua errors from Bargain Basement in BugGrabber `auto validated`
- [ ] 2.1.4 [backlog] [P3] Chat logging: the Chat log dropdown (bottom right) shows your saved level (basic, kept from before; a fresh install shows Off) and offers Off, Basic, Verbose (dev build); at Basic a scan prints "Scanning gear for levels ..." and "Scan done: ..."; Off silences those but not purchases or warnings; `/basement log` names the level (journal `sm-chatlog`) `auto validated`
- [ ] 2.1.5 [backlog] [P3] Bare command and help: `/basement` opens the Bargain Basement page with the AH open, a 3-line quick start with it closed; `/basement help` and `/bbase ?` list the commands; `/basement foo` prints one "Unknown command" line (journal `sm-help`)
- [ ] 2.1.6 [backlog] [P3] Clean install (`wow-env.js profile clean --addon BargainBasement`): loads with no errors, defaults shown in the options (chat logging Off, ItemTree or the first installed source, Bags off) (was [beta]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.1.7 [backlog] [P3] Upgrade from 0.1.0 (`wow-env.js profile upgrade --addon BargainBasement --from v0.1.0`): your saved settings, spec choice and chat logging level are kept (was [beta]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.1.8 [backlog] [P3] Core: Scan finds results and one Buy click buys the top row (journal `acc-scan`, `acc-lookups`, `acc-buy`; needs some gold) `auto validated` (was [beta]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.1.3 [backlog] [P3] `/basement settings`, `options` and `config` (and `/bbase settings`) open the options window; `/basement settings list` lists every setting with the command that changes it

</details>

<details open>
<summary><b>2.2 Changes since the last release</b> · 2 / 72</summary>

<details open>
<summary><b>2.2.1 Bargain Basement as an AH side tab (#15)</b> · 2 / 6</summary>

- [ ] 2.2.1.1 [backlog] [P4] Opening the AH doesn't open Bargain Basement; its icon sits on the AH's right edge (below ATT's, when it's installed), with a "Bargain Basement" tooltip
- [x] 2.2.1.2 [release] Clicking the icon opens the page docked to the right of the AH, and the side icons move to its right edge; clicking again closes it (you, 2026-11-30)
- [x] 2.2.1.3 [release] With ATT: opening Bargain Basement closes ATT's list, and opening ATT's closes Bargain Basement (you, 2026-11-30)
- [ ] 2.2.1.4 [backlog] [P4] `/basement` (or `show`), `hide`, `toggle` and the "Open or close Bargain Basement" key open and close it; `/basement autoopen` on opens it with the AH, off (the default) doesn't
- [ ] 2.2.1.5 [backlog] [P4] A scan keeps running while the page is closed; opening it again shows the results; Repeat waits while it's closed
- [ ] 2.2.1.6 [backlog] [P4] Inside the AH nothing is cut off or overlapping: both dropdowns, the warning line, Buy top, Chat log

</details>

<details open>
<summary><b>2.2.2 Chat logging: fresh installs, /basement debug (#16)</b> · 0 / 2</summary>

- [ ] 2.2.2.1 [backlog] [P4] `/basement debug` turns verbose on; typing it again goes back to the level you had (basic stays basic, off stays off) · auto validated (self-test logic.chatlog)
- [ ] 2.2.2.2 [backlog] [P4] Your saved chat logging level is unchanged after installing this build (Chat log dropdown shows it)

</details>

<details open>
<summary><b>2.2.3 Options window (#17)</b> · 0 / 6</summary>

- [ ] 2.2.3.1 [backlog] [P3] The cog at the top right of the Bargain Basement page opens the options window and the AH stays open; Esc or X closes it (was [beta]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.3.2 [backlog] [P3] `/basement config`, `settings` and `options` open the same window; Options > AddOns > Bargain Basement shows the same options (was [release]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.3.3 [backlog] [P4] Every option shows your saved value, nothing is cut off or overlapping, and each control's tooltip makes sense
- [ ] 2.2.3.4 [backlog] [P3] With results showing: a lower price cap or turning Bags off changes the list at once; a wider level range shows up at the next scan (was [release]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.3.5 [backlog] [P4] Changing Bags, Repeat, BiS source or Spec in the page shows in the options, and the other way round
- [ ] 2.2.3.6 [backlog] [P4] `/basement test` passes, including "Options page registered"

</details>

<details open>
<summary><b>2.2.26 SkillUp list: side tab and list (#26)</b> · 0 / 4</summary>

- [ ] 2.2.26.1 [backlog] [P3] With SkillUp Forever and a tracked route: a second side tab (SkillUp's icon) opens "Bargain Basement: SkillUp list" beside the AH, listing the route's AH reagents with Missing, SkillUp price and Cost of what's missing; opening it closes the gear page and the other way round (was [beta]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.26.2 [backlog] [P3] Missing matches SkillUp Forever's own shopping list, less what your alts hold; hovering a row shows the item, the professions, your bags and bank count and which alts hold how many; unticking "Count what your alts hold" in Options adds them back at once (was [release]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.26.3 [backlog] [P4] No tracked route: the page says to track one in SkillUp Forever; without SkillUp Forever there is no second tab and `/basement skillup` says it's needed
- [ ] 2.2.26.4 [backlog] [P4] Tracking or untracking a route in SkillUp Forever updates the open list: a tracked route's rows come within about a minute ("still planning" or "updating its plan" until then), an untracked one's go at once

</details>

<details open>
<summary><b>2.2.27 SkillUp list: live AH prices and the cap (#27)</b> · 0 / 3</summary>

- [ ] 2.2.27.1 [backlog] [P3] Opening the SkillUp list looks up each reagent: "checking..." turns into an AH price and the cost of what's missing, matching what the AH's own Buy tab shows for the cheapest units (was [release]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.27.2 [backlog] [P3] (first untick "Share live prices with SkillUp Forever", `/reload`, and don't press Re-plan: see BACKLOG "the limit follows the AH price") A reagent listed above SkillUp's price + 10% shows "N of M" or "none under your limit"; `/basement margin 50` (or the Options box) changes that at once; hovering shows the cap and how many are listed (was [release]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.27.3 [backlog] [P4] A reagent sold as separate auctions (not a commodity) is priced too, by whole auctions; "Re-check" looks everything up again

</details>

<details open>
<summary><b>2.2.28 SkillUp list: buying (#28)</b> · 0 / 4</summary>

- [ ] 2.2.28.1 [backlog] [P3] Buy on a commodity reagent: the first click turns the button into Confirm (Buy next shows the quantity and total); the second click buys; chat says "Bought N x ... It comes by mail."; nothing is bought without the second click (was [beta]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.28.2 [backlog] [P3] A reagent sold as separate auctions: one click buys the cheapest auction under your cap (the whole stack) (was [release]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.28.3 [backlog] [P4] (first untick "Share live prices with SkillUp Forever", `/reload`, and don't press Re-plan: see BACKLOG "the limit follows the AH price") With `/basement margin 0` and a reagent whose cheapest units cost more than SkillUp's price: Buy is greyed or the quote is cancelled with "over your cap ... Not bought"
- [ ] 2.2.28.4 [backlog] [P4] The "Buy top listing" key and Buy next act on the SkillUp list while it's open (one action per press); leaving a Confirm for 10 seconds or closing the AH cancels it

</details>

<details open>
<summary><b>2.2.29 SkillUp list: mail delay and recipe scrolls (#29)</b> · 0 / 3</summary>

- [ ] 2.2.29.1 [backlog] [P3] After buying a reagent, its row says "(N in the mail)" and Missing drops by N; once you take the mail, the note goes away and SkillUp's own count takes over (no double counting) (was [release]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.29.2 [backlog] [P4] A recipe scroll your tracked route plans to buy shows as a row (tooltip: "A recipe your SkillUp route plans to buy") when the AH lists it, and not when it doesn't
- [ ] 2.2.29.3 [backlog] [P4] Relog or /reload with items still in the mail: the "(N in the mail)" notes are still there

</details>

<details open>
<summary><b>2.2.30 SkillUp list: Professions menu, Re-check, without-limit rescan, settings cog (#30)</b> · 0 / 6</summary>

- [ ] 2.2.30.1 [backlog] [P3] With two tracked professions: the Professions menu lists All and each one; picking one shows only its reagents (and recipe scrolls), All shows both; the choice is kept after /reload (was [release]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.30.2 [backlog] [P4] Re-check looks every price up (it's off while the list says "still planning"); switching profession prices the new rows without a click
- [ ] 2.2.30.3 [backlog] [P4] Taking reagents from the mail updates the open list within a second or two, crafting with them within about a minute; no Re-check needed
- [ ] 2.2.30.4 [backlog] [P3] (first untick "Share live prices with SkillUp Forever", `/reload`, and don't press Re-plan: see BACKLOG "the limit follows the AH price") With `/basement margin 0` and reagents listed above SkillUp's price: Buy next says "N items found above your limit" (never just "nothing to buy"); "Rescan without limit" appears, and after it the rows show what the rest costs and Buy works (Confirm still shows the AH's price); "Back to your limit" returns; when your limit covers the whole list the button isn't there (was [release]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.30.6 [backlog] [P4] (first untick "Share live prices with SkillUp Forever", `/reload`, and don't press Re-plan: see BACKLOG "the limit follows the AH price") "vs plan" shows +/- against SkillUp's price for the buyable units (red dearer, green cheaper, a stronger colour at 25%+); the tooltip gives the percentage
- [ ] 2.2.30.5 [backlog] [P4] The cog on the SkillUp page opens the options window with "SkillUp list" highlighted for a moment

</details>

<details open>
<summary><b>2.2.31 SkillUp list: vendor and gathered reagents (#31)</b> · 0 / 2</summary>

- [ ] 2.2.31.1 [backlog] [P3] A reagent SkillUp plans only from a vendor shows as a row (tooltip: "SkillUp plans these from a vendor"), capped at the vendor price + your margin: buyable when the AH is about as cheap, "none under your limit" otherwise (Empty Vials) (was [release]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.31.2 [backlog] [P4] Unticking "Also vendor and gathered reagents" in Options removes those rows at once

</details>

<details open>
<summary><b>2.2.37 SkillUp list: grouped auctions cost one auction (#37)</b> · 0 / 2</summary>

- [ ] 2.2.37.1 [backlog] [P3] A recipe pattern (or other item) you're missing 1 of, listed several times at one price: the SkillUp list's cost is one auction's price, not that price times the number listed (Leatherworking: "Pattern: Raptor Hide Harness") (was [beta]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.37.2 [backlog] [P3] Buy (or Buy next) on a row for an item the AH lists several times at one price, missing 1, buys one: chat says "Bought 1 x ...", you're charged one auction's price, and the row drops off (the Raptor Hide Harness pattern needs about 18g; any such item will do) (was [release]; not played before 1.2.0, moved to the testing backlog)

</details>

<details open>
<summary><b>2.2.38 Demo tour and What's new popups (#38-#41)</b> · 0 / 5</summary>

- [ ] 2.2.38.1 [backlog] [P3] Anywhere (no AH needed), `/basement demo` runs every step: each shows its page with a DEMO marker and the tour panel beside it (draggable); hovering a row shows a plain tooltip (name, slot, vendor price, "a made-up demo listing"); Buy, Buy top, Buy next and Scan are refused ("Not in the demo"); End tour (or Done) closes the pages and brings back your real settings. Started at the AH, the pages show beside it instead (was [beta]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.38.2 [backlog] [P3] After installing the 1.2.0 candidate, the What's new popup shows once a few seconds after login with 1.2.0's highlights; Take the tour starts the tour; it doesn't show again after `/reload` (was [beta]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.38.3 [backlog] [P3] `/basement test` passes "Demo: nothing is bought or looked up while it runs" and "What's new: highlights table and version order" (the login self-test, journal step smoke-selftest) `auto validated` (was [release]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.38.4 [backlog] [P4] Change a setting in the tour's options step, then End tour: your own setting is back, and still after `/reload`
- [ ] 2.2.38.5 [backlog] [P4] A fresh install (clean profile) shows the Welcome popup once; its Take the tour starts the tour

</details>

<details open>
<summary><b>2.2.23 Level range defaults: 1 above, 5 below (#23)</b> · 0 / 2</summary>

- [ ] 2.2.23.1 [backlog] [P3] With no level range saved (a clean install), `/basement settings list` shows "your level down to 5 lower, up to 1 higher", and a scan lists gear in that range; gear you can't wear yet shows "(lvl N)" (was [release]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.23.2 [backlog] [P4] A range you set before (`/basement below` or `ahead`, or "any level") is kept after installing this build

</details>

<details open>
<summary><b>2.2.32 SkillUp list: live prices to SkillUp Forever, Re-plan (#32)</b> · 0 / 3</summary>

- [ ] 2.2.32.1 [backlog] [P3] With a SkillUp Forever that has API 1.19+: once the SkillUp list is priced, SkillUp's own costs for those reagents move to the live AH prices; the Re-plan button appears (it never turns gold yet: BACKLOG "Re-plan never turns gold") and re-plans the chosen profession (chat: "SkillUp Forever is re-planning with N live prices. The list comes back when it's done."), the list following (was [release]; not played before 1.2.0, moved to the testing backlog)
- [ ] 2.2.32.2 [backlog] [P4] With SkillUp Forever 1.21.1 (API 1.18): no Re-plan button, nothing shared, no errors; /basement test warns "older than API 1.19"
- [ ] 2.2.32.3 [backlog] [P4] Unticking "Share live prices with SkillUp Forever" stops the automatic sharing; Re-plan still shares and re-plans when clicked

</details>

<details open>
<summary><b>2.2.50 LagLens reports (#50)</b> · 0 / 3</summary>

- [ ] 2.2.50.1 [beta] [P1] With LagLens on: open the AH, Scan, wait for "Done"; `/laglens api` lists Bargain Basement with scanning, pages, groups and lookupsDone, and `/laglens` shows its browsePage, lookup and check counts in the seconds of the scan; no Lua errors
- [ ] 2.2.50.2 [release] [P2] With LagLens disabled: Bargain Basement loads and scans as before, and `/basement test` passes "LagLens report: small and plain" ("No LagLens")
- [ ] 2.2.50.3 [backlog] [P3] A LagLens watch snapshot over 50 ms that names Bargain Basement carries a "recheck <why> n=… ms" or "skillup reload … ms" mark naming the path (docs/plans/laglens-recheck.md 1.1)

</details>

<details open>
<summary><b>2.2.51 SkillUp list: no reload while hidden (#51)</b> · 0 / 4</summary>

- [ ] 2.2.51.1 [beta] [P1] With SkillUp Forever on: visit the AH once, close it, `/laglens watch BargainBasement`, fly across 2-3 zones (e.g. Orgrimmar to Splintertree Post), snapshot after landing: skillupReload doesn't rise while skillupSkip does; no "skillup reload" mark; BB's over-50/over-100 counts unchanged; no Lua errors
- [ ] 2.2.51.2 [beta] [P1] Open the AH and the SkillUp tab after that flight: the list is current (the AH reagents match SkillUp Forever's shopping list); no freeze; it may say "still planning" first, for up to about a minute once no scan is running
- [ ] 2.2.51.3 [release] [P2] `/basement test` passes "SkillUp list: no reload while its page is hidden" `auto validated`
- [ ] 2.2.51.4 [backlog] [P3] `/basement demo skillup` away from the AH, then End tour; open the AH and the SkillUp tab: real reagents show, none of the made-up ones

</details>

<details open>
<summary><b>2.2.52 SkillUp list: no freeze at the AH (#52)</b> · 0 / 6</summary>

Restart the game completely after installing (new file). Use a character with a long route tracked in SkillUp Forever, and no long route in a profession it doesn't track.

- [ ] 2.2.52.1 [beta] [P1] Two or three minutes after login, open the AH, let a price scan run, and open the SkillUp list during it or right after: no freeze, and the rows come by themselves within about a minute after the scan. Don't press Read now
- [ ] 2.2.52.2 [beta] [P1] Buy one reagent and keep the list open for a minute: no freeze, the row drops by what you bought, the other rows get their prices
- [ ] 2.2.52.3 [beta] [P1] Press Re-plan: the old rows go at once, the new list comes within about a minute, no freeze
- [ ] 2.2.52.4 [release] [P2] A LagLens snapshot after 2.2.52.1-3 (no gear scan that session): Bargain Basement's count of frames over 100 ms is 0 `skillupAskMaxMs` is under 100, and there's no `skillupForced` (Read now wasn't pressed)
- [ ] 2.2.52.5 [release] [P2] Once the "updating its plan" note is gone, the reagents SkillUp Forever plans to buy on the AH and their Missing counts match its own shopping list, less what your alts hold and what's still in the mail (vendor and gathered ones show only when the AH is cheap enough; scrolls come on top)
- [ ] 2.2.52.6 [release] [P2] `/basement test` passes "SkillUp list: SkillUp is asked only while it's idle" `auto validated`

</details>

<details open>
<summary><b>2.2.53 SkillUp list: patterns have a price limit (#53)</b> · 0 / 4</summary>

- [ ] 2.2.53.1 [beta] [P1] A recipe scroll on the SkillUp list shows a SkillUp price, and hovering it shows a limit and the profession that needs it. Listed above that limit, it says "none under your limit" and Buy next skips it. No scroll on the list: `/basement test` passing 2.2.53.2 is enough
- [ ] 2.2.53.2 [beta] [P1] `/basement test` passes "SkillUp list: a recipe scroll has a price limit", with no "Test scroll" note `auto validated`
- [ ] 2.2.53.3 [backlog] [P3] At the AH, with a profession SkillUp Forever doesn't track: open the SkillUp list and wait for its rows, then `/basement demo skillup`. Picking the entry marked "not tracked" says "Not in the demo", and SkillUp Forever still doesn't track it afterwards
- [ ] 2.2.53.4 [backlog] [P3] Starting the tour while the SkillUp list still says "checking..." gives no Lua error

</details>

<details open>
<summary><b>2.2.54 SkillUp list: Re-check waits for the first list (#54)</b> · 0 / 3</summary>

- [ ] 2.2.54.1 [beta] [P2] Open the AH and the SkillUp list within a minute or two of a login, with a long route tracked: while it says "still planning", Re-check is greyed out, its tooltip says why, and the seconds count up. The list then comes by itself, without a freeze, and Re-check works again
- [ ] 2.2.54.2 [release] [P2] A LagLens snapshot after that shows `skillupWaitS`, `skillupAskMaxMs` under 100 and no `skillupForced`
- [ ] 2.2.54.3 [backlog] [P4] After 30 seconds without a list the button says "Read now", and its tooltip warns that the game stops. Pressing it brings the list after one freeze of a few seconds, and the button says Re-check again

</details>

<details open>
<summary><b>2.2.55 Pawn as the upgrade addon (#55)</b> · 0 / 4</summary>

- [ ] 2.2.55.1 [beta] [P1] `/basement provider pawn`, then Scan at the AH: the checks finish, nothing stays at "Pawn is starting", and the listed items have Pawn's green arrow in their tooltip or bag. Then `/basement provider auto`
- [ ] 2.2.55.2 [beta] [P1] `/basement test` passes "Pawn: asked once it's ready, and its answer is used" `auto validated`
- [ ] 2.2.55.3 [release] [P2] With ItemTree judging and Pawn installed, Scan: upgrades show a %, now mostly Pawn's, and the game runs about as smoothly as before during the checks
- [ ] 2.2.55.4 [release] [P2] A LagLens snapshot after 2.2.55.1 or 2.2.55.3 shows the time spent asking Pawn: sent to Perf Tuning

</details>

<details open>
<summary><b>2.3 Gate</b> · 0 / 1</summary>

- [ ] 2.3.1 [release] [P3] `node tools/release-check.js` is GREEN after the game exits `auto executed · game exit` `auto validated`

</details>

</details>

<details open>
<summary><b>3 Stage 3: release</b> · 0 / 3</summary>

- [ ] 3.1 [beta] [P3] Screenshots in `docs/screenshots/` show the Bargain Basement side tab (retake: 0.1.1 added it) and no character, player or seller names
- [ ] 3.3 [backlog] [P3] README "What makes Bargain Basement different": every bullet still true against the most-used gear-upgrade addons (re-check, no names, no "the only"); `lint-listing.js docs/listing.md --readme README.md` has no differences warning
- [ ] 3.2 [release] [P3] Tag `v<version>` pushed as a CurseForge Beta once the beta rows pass (standing OK); promoting it to Release needs your go-ahead; CurseForge upload checked

</details>
