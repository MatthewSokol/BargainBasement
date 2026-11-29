# Release testing checklist

A standing checklist, like a CI pipeline: each stage is a gate, and nothing ships unless every gate is green
on the **same build**. Each unit of work adds its own group under 2.2 when it starts, so it always holds
everything the next release needs tested. To tick items, open a GitHub issue with this list as its body.

**Waiting since the last release** (none yet: the first will be 0.1.0): **1 change, 34 rows** (under 2.2).

**Build under test:** `<commit>` (`git describe --tags`), stamped `<date>`. A fix sends the build back to
stage 1: restamp it, untick stage 1, the smoke rows and every row the fix touches.

## Who runs and ticks a row

Every row starts with an outline id (`1.2`, `2.2.1.3`).

- **`auto executed · <trigger>`**: Claude runs the row as soon as the trigger is met, and ticks it when it succeeds.
- **`auto validated`**: a check proves the row (`node tools/release-check.js` reads the test journal and BugGrabber). Only Claude ticks it; if the proof can't pass, only you can **Override** it with a known-issue note.
- **Untagged:** your rows, done in game (layout, text, matching Pawn's arrows).

A problem you note on a row is a failed test: it blocks the release unless you say "not this release".
Test environments use wow-mod-dev's `wow-env.js` and need the game closed.

<details open>
<summary><b>1 Stage 1: automated</b> · 0 / 3</summary>

- [ ] 1.1 `pipeline.js loop` passes (bracket and pipe checks, install, installed copy verified) `auto executed · after each change` `auto validated`
- [ ] 1.2 Mechanic, if installed: `addon.validate` (TOC), `addon.lint`, `addon.deprecations` are clean `auto executed · before smoke` `auto validated`
- [ ] 1.3 `package.ps1 -Version <v>` and `node tools/verify-zip.js` pass `auto executed · release prep` `auto validated`

</details>

<details open>
<summary><b>2 Stage 2: in game (_forever_)</b> · 0 / 40</summary>

<details open>
<summary><b>2.1 Smoke</b> · 0 / 5</summary>

- [ ] 2.1.1 Self-tests pass at login (journal `smoke-selftest`) `auto validated`
- [ ] 2.1.2 No Lua errors from Bargain Basement in BugGrabber `auto validated`
- [ ] 2.1.4 Chat logging: the Chat log dropdown (bottom right) shows your saved level (basic, kept from before; a fresh install shows Off) and offers Off, Basic, Verbose (dev build); at Basic a scan prints "Scanning gear for levels ..." and "Scan done: ..."; Off silences those but not purchases or warnings; `/basement log` names the level (journal `sm-chatlog`) `auto validated`
- [ ] 2.1.5 Bare command and help: `/basement` shows the window with the AH open, a 3-line quick start with it closed; `/basement help` and `/bbase ?` list the commands; `/basement foo` prints one "Unknown command" line (journal `sm-help`)
- [ ] 2.1.3 `/basement settings` and `/basement options` (and `/bbase settings`) list every setting with the command that changes it

</details>

<details open>
<summary><b>2.2 Changes since the last release</b> · 0 / 34</summary>

<details open>
<summary><b>2.2.1 First version: cheap gear upgrades on the AH (#1)</b> · 0 / 34</summary>

- [ ] 2.2.1.1 Opening the AH shows the Bargain Basement window to its right, and the toggle button above the AH; after closing it with X, it opens again the next time you open the AH
- [ ] 2.2.1.2 Scan finishes: status shows "Done: N gear groups" (journal `acc-scan`) `auto validated`
- [ ] 2.2.1.3 Listing look-ups finish: "Checking listings" counts up and ends (journal `acc-lookups`) `auto validated`
- [ ] 2.2.1.4 Every listed price is at most the cap shown in the status line (default vendor × 1.5)
- [ ] 2.2.1.5 With Pawn: listed upgrades match Pawn's green arrow / "upgrade" tooltip line for the same items
- [ ] 2.2.1.6 With only LootOptimizer Forever (`/basement provider lof`): listed upgrades match its Upgrade Advisor
- [ ] 2.2.1.13 With `/basement provider flb`: the status line says "Forever Leveling BiS", and listed upgrades match its green tooltip gain
- [ ] 2.2.1.14 The source dropdown (top right of the window) shows Auto, Pawn, LootOptimizer Forever, Forever Leveling BiS and None, with each installed addon's icon; missing ones are greyed "(not installed)"; picking one re-judges the rows and `/basement provider` changes it too
- [ ] 2.2.1.29 With `/basement provider itemtree` (or the BiS source dropdown): ItemTree shows with its icon; after a scan, listed rows say "upgrade" or "empty slot" and match ItemTree's tooltip ("Upgrade for your ..." naming your spec); no row stays at "..."
- [ ] 2.2.1.30 Columns read AH price, Vendor, Net cost (green "free" or "-N" when the vendor pays back more) and Upgrade %, none cut off; empty slots read "empty slot", not a %; with ItemTree as source, upgrade rows show a % (lighter green) and their tooltip says which addon sized it; the Spec dropdown reads "[icon] Auto: <spec>" without being cut off
- [ ] 2.2.1.31 "N found, best value first": free upgrades on top, then most upgrade % per net cost; with Bags ticked, bags after gear, cheapest per extra slot first
- [ ] 2.2.1.32 Buy one piece: the other rows for that slot disappear and stay gone through rescans until the AH is closed and opened again; `/basement hidebought` off keeps them
- [ ] 2.2.1.33 Auto picks ItemTree; in the BiS source menu an addon that isn't installed or is disabled is greyed with the reason and can't be picked (also `/basement provider <it>`)
- [ ] 2.2.1.34 Random-suffix rows show their full name once checked ("Willow Pants of the Owl"), "Willow Pants of ..." before; no look-alike duplicate rows
- [ ] 2.2.1.7 With none (`/basement provider none`): the status line says "No upgrade check" and rows say "unchecked"
- [ ] 2.2.1.8 Nothing listed you can't wear (level, class, armor or weapon skill)
- [ ] 2.2.1.9 Buy: "Check" then "Buy" (or one "Buy" when fresh) buys exactly one item per click (journal `acc-buy`) `auto validated`
- [ ] 2.2.1.11 Gear rows only need your level or one below (`/basement below all` lists lower gear after a rescan); `/basement debug` shows "pass gear: levels N-M"
- [ ] 2.2.1.12 With **Bags** ticked, bags of any level are listed when bigger than your smallest bag (`+N slots`), or `empty slot` with a free bag slot; special bags never are
- [ ] 2.2.1.15 **Bags** starts unticked on a fresh install; unticking it hides bag rows at once and the next scan has no bag pass (`/basement debug`: no "pass bags"); ticking it and scanning brings them back; `/basement bags` toggles the box too
- [ ] 2.2.1.16 Buy, way 2: **Buy top** names the first listed upgrade; one press buys (or only checks) that one listing
- [ ] 2.2.1.17 Buy, way 3: a key bound to "Buy top listing" (Key Bindings > AddOns) does the same as one Buy top press
- [ ] 2.2.1.18 Buy, way 4: a macro with `/click BargainBasementBuyButton` does the same as one Buy top press
- [ ] 2.2.1.19 Buy, way 5: right-click a row > Buy (or Check the listing) acts on that row only
- [ ] 2.2.1.20 Link, way 2: right-click a row > Link to chat puts the item link in chat (way 1: Shift-click)
- [ ] 2.2.1.21 Window, way 3: `/basement hide`, `show` and `toggle` work (way 1: the button above the AH)
- [ ] 2.2.1.22 Window, way 4: a key bound to "Show or hide the window" toggles it
- [ ] 2.2.1.28 "BiS source:" and "Spec:" labels sit left of their dropdowns, right-aligned, without covering the status text or the warning line
- [ ] 2.2.1.23 Spec dropdown shows the spec's icon and "Auto: <tree with most points> (talents)" (or "(class default)" with no points) and lists your class's specs, each with its icon (no green squares)
- [ ] 2.2.1.24 Picking a spec re-judges the rows; it stays after `/reload` on this character and doesn't carry to an alt; `/basement spec auto` goes back
- [ ] 2.2.1.25 Pawn with two scales showing (e.g. Arms and Protection): with Spec = Arms, only Arms upgrades are listed; hiding Arms in Pawn shows the "Pawn shows no Arms scale" warning
- [ ] 2.2.1.26 Forever Leveling BiS as source with a different main spec in /bis: the warning names its spec; matching them clears it
- [ ] 2.2.1.27 LootOptimizer Forever as source with a picked spec unlike your talents: the warning says it follows your talents
- [ ] 2.2.1.10 Repeat rescans by itself (journal `acc-repeat`); `/basement repeat idle 1` stops it after a minute idle `auto validated`

</details>

</details>

<details open>
<summary><b>2.3 Gate</b> · 0 / 1</summary>

- [ ] 2.3.1 `node tools/release-check.js` is GREEN after the game exits `auto executed · game exit` `auto validated`

</details>

</details>

<details open>
<summary><b>3 Stage 3: release</b> · 1 / 3</summary>

- [x] 3.1 Screenshots in `docs/screenshots/` show no character, player or seller names `auto validated · 5 crops of the Bargain Basement window checked by eye, 2026-11-29`
- [ ] 3.3 README "What makes Bargain Basement different": every bullet still true against the most-used gear-upgrade addons (re-check, no names, no "the only"); `lint-listing.js docs/listing.md --readme README.md` has no differences warning
- [ ] 3.2 Tag `v<version>` pushed only on your go-ahead; CurseForge upload checked

</details>
