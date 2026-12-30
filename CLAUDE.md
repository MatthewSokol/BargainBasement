# Bargain Basement

WoW **Forever** addon (interface 16001, modern auction house API): finds gear upgrades on the AH at or near
vendor price. The addon lives in `BargainBasement/`; `README.md` documents its features. Its AH scanning
follows VendorFlip's patterns (`C:\Users\Matt\code\VendorFlip`).

## Workflow

Follow the `wow-mod-dev` skill after every edit. Chat logging: `/basement log off|basic|verbose` (`debug` toggles verbose); self-tests: `/basement test`.
`/bb` is BetterBags' command: don't take it.

Pipeline: `.devroutine/pipeline.json`, run with the dev-routine skill (`pipeline.js loop` after edits,
`candidate` at merge, `prep` for a release). Repo checks: `node tools/check.js BargainBasement/<file>.lua`
for every Lua file and `node tools/pipes.js BargainBasement` (a bare `|` in chat text is a WoW escape: write `||`).

## Upgrade addons (both optional)

- **Pawn** (`Pawn`): `PawnGetItemData(link)` (nil = no stats; `.Link` nil = still loading), then
  `PawnIsItemAnUpgrade(item)` -> upgrade list `{ LocalizedScaleName, PercentUpgrade (0.15 = 15%), ExistingItemLink }`
  and an item-level increase. `PercentUpgrade >= PawnBigUpgradeThreshold` means an empty slot. Its bag arrow is
  `PawnShouldItemLinkHaveUpgradeArrow` (time-budgeted, returns nil when over budget: don't call it in a loop).
- **LootOptimizer Forever** (folder `LOF`, global `LOF`): `LOF.Resolver.Upgrade.GetTooltipInfo(link)` ->
  `{ self = { percent (already %), emptySlot, tooLow, needLevel } }` when it's an upgrade for you, nil while item
  data loads; `Upgrade.IsEnabled()` is its Upgrade Advisor switch.
- **Forever Leveling BiS** (folder `ForeverLevelingBiS`): public API `ForeverLevelingBiS_API` (documented in its
  `API.md`; version >= 2): `GetGain(link)` -> gain over worn gear (nil = can't wear, 2nd result true = loading),
  `ScoreItem(link)`, `OnChanged(func)`. Its terms allow calling the API but not copying its weights or data.

## The AH side tab (Tab.lua)

The page (`BargainBasementFrame`, UI.lua) docks to the right of `AuctionHouseFrame` and is opened by an icon side
tab (`BargainBasementSideTab`, `QuestLogTabButtonTemplate`), like All The Things' AH tab. It joins ATT's shared
`AuctionHouseFrameTabSideBar` (`.Tabs`, `.selTab`): opening ours closes the open one, and the side bar moves to the
right edge of the open page. The tab is made a frame after the first `AUCTION_HOUSE_SHOW`, after ATT's.

## Options (Options.lua)

One set of controls, built at PLAYER_LOGIN, hosted by the Options > AddOns canvas page or the standalone
`BargainBasementOptionsFrame` (the cog, `/basement config|settings|options`), whichever shows; the window keeps the
AH open. Every change goes through the setters there (`ns.SetCapMult`, `SetLevelsBelow`, `SetFlag`, ...), which the
slash commands use too: they re-judge the cached results at once (`ns.Reconsider`) and refresh the page and options.

## Value (Value.lua)

Net cost = AH price - vendor price. Sort: gear upgrades by upgrade % per copper of net cost (free first, empty
slot = 100%), then bags by net cost per extra slot, then the rest. A purchase hides that slot group's rows until
the AH opens again (`hideBoughtSlot`).

## Spec (Spec.lua, SpecUI.lua)

Auto = the talent tree with the most points (C_ClassTalents / C_Traits, as LOF reads them), else a starter
spec; a choice is saved per character in `specByChar[UnitGUID]`. Pawn's SpecID isn't always the tree index
(druids: Balance 1, Feral 2, Guardian 3, Restoration 4), so each spec carries its own `pawn` id.

- **ItemTree** (folder `ItemTree`): read-only public API `ItemTreeAPI` (version 1, contract in its Core/API.lua):
  `IsReady()`, `RequestData()` (data is load-on-demand), `GetItemFacts(itemId, link).keep.gear` ->
  `{ upgrade, basis ("empty" = empty slot), specs = { its spec keys }, off }`; no percentage. Its spec keys differ
  for some specs (`beast_mastery`, `feral_dps`, `feral_tank`; Spec.lua's `it`). License All Rights Reserved: call
  the API only, never copy its data or code.

## Mechanic (optional, developer-only)

Same rules as VendorFlip: never a dependency (`## OptionalDeps: !Mechanic` only sets load order).
`Mechanic.lua` registers the self-tests, debug lines and a Tools status panel when MechanicLib is there.
`Tests.lua` must never search, buy, bid or cast, and never change settings or saved data; a call to a new
WoW API or event gets a `client.*` test. Register events through `ns.RegisterEvents`. Expose state through `ns`.

**Test journal** (`Journal.lua`): `ns.Journal(stepId, ok, info)`, counts and kinds only, never item,
character, player or seller names. Steps code can prove get a row in `tools/release-check.js`'s `STEPS`.
The gate: `node tools/release-check.js`; `node tools/mechanic-report.js` reads Mechanic's and BugGrabber's output.

## Demo (Demo.lua, DemoTour.lua, WhatsNew.lua)

`/basement demo` (wow-mod-dev references/demo.md): the engine is Demo.lua, the steps and made-up data DemoTour.lua.
One guard, `ns.DemoBlocked` (Core.lua), starts every buy and AH look-up (BuyEntry, SkillUpBuy, StartScan,
SkillUpCheckPrices/CheckNew, SkillUpTrack, SkillUpSharePrices, SkillUpReplan): add it to any new action. BargainBasementDB is an in-memory copy while the demo runs
(put back at the end and on PLAYER_LOGOUT). Made-up data goes in through `ns.DemoSwap` on ns.Results, ns.State,
ns.SkillUpRows and the SkillUp market. The tour runs on any character, anywhere: beside the AH when started there,
otherwise the pages are made on their own (UIParent; AddSideTab docks them when the AH first opens). The real AH
opening, or the AH it ran beside closing, ends it. Demo rows have no item link: their tooltips are plain text
(ns.DemoItemTooltip, ns.SkillUpRowTooltip), never SetHyperlink/SetItemByID, which other addons fill with the
player's own data (self-test logic.demotip). Every listing screenshot is staged with `/basement demo <scenario>`
+ `demo shots`. Screenshot mode
(`demo shots`) is DemoShots.lua, dev-only. Welcome / What's new: WhatsNew.lua (add a version's lines at its candidate).

| Scenario | Shows | Screenshot |
|---|---|---|
| intro | what the addon does | - |
| results | gear page, 14 rows: free upgrade, empty slot, (lvl N), two bags, best value first; hover a row | results.png, tooltip.png |
| bags | 14 bags by cost per extra slot | bags.png |
| buy | Buy, Buy top, key binding, Check | - |
| source | upgrade-source and spec dropdowns | source-menu.png, spec-menu.png |
| options | the options window | options.png |
| skillup | SkillUp list: under plan, 10 of 30, dearer (red), none under limit, vendor reagent, a pattern listed 18 times | skillup.png (to take) |
| done | how to start for real | - |

## Release

Versions come from the tag (the `.toc` says `@project-version@`); changes go under `## [Unreleased]` in
`CHANGELOG.md`. `TESTING.md` is the standing next-release checklist. `package.ps1` builds
`dist/BargainBasement-<version>.zip`; `node tools/verify-zip.js` checks it. Tag with a lightweight tag.

**Shipping:** pushing a `vX.Y.Z` tag that's on main runs `.github/workflows/release.yml`: checks, the changelog entry
(`tools/changelog-section.js`), the zip under pwsh on Linux, `verify-zip.js --version`, then `tools/cf-upload.js` to
CurseForge as `CF_RELEASE_TYPE` (repo variable, `beta`), with the file ID and what's left (description,
Images tab) in the run summary. Every candidate ships as a Beta once its `[beta]` rows pass; promoting to Release
needs the user's go-ahead, and the first Release is 1.0.0. Versions are plain X.Y.Z. A manual run (or a branch push
that touches the release files) is a dry run. Repo variables `CF_GAME_VERSION=1.60.1`, `CF_RELEASE_TYPE=beta`; the
`CF_API_KEY` secret is the user's. `.pkgmeta` stays for reference, but CurseForge's GitHub packaging webhook must
not be connected (one uploader). `.github/workflows/checks.yml` runs the Lua and pipe checks on every push.

**Beta, then promote:** every candidate ships as a **Beta** (`CF_RELEASE_TYPE` stays `beta`), pushed by Claude once
its beta rows pass (the user's standing OK, unless the check shows a blocking bug). A Beta reaches only players who
opt in. After each upload the workflow makes a GitHub prerelease for the tag with the zip and a
`CurseForge file: <id>` line, since CurseForge's API can't list a project's files. **Promoting** that Beta to Release
needs the user's go-ahead, and keeps the same file and version:
`gh workflow run promote.yml -f version=x.y.z -f dry_run=false` finds the id in the GitHub release, switches the
CurseForge file to Release (`tools/cf-promote.js`, the upload API's `update-file`, not yet verified live) and marks
the GitHub release as a full release. Its default dry run only finds the id and checks the token.
Screenshots must not show character or player names.

## Notes

- Buying: one hardware event (click) per purchase. Never automate buying.
- On Forever an item auction's `buyoutAmount` is the price **per item**; a stack costs `buyoutAmount × quantity`.
