# Changelog

## [Unreleased]

### Added
- **LagLens reports:** with LagLens installed, its lag snapshots show what Bargain Basement was doing: browse pages,
  listing look-ups, upgrade checks, page refreshes and SkillUp list reloads per second, when a scan started and
  ended, and any check or reload that took 20 ms or more. Nothing changes without LagLens.

### Fixed
- **No upgrades found with Pawn:** when Pawn judged the upgrades (Auto picks it when ItemTree isn't installed), every
  check waited forever with "Pawn is starting". Pawn is now asked properly. With ItemTree, the % of an upgrade can now
  come from Pawn too, as it was meant to, so some percentages and the order of the list may change.
- **Freezes on flights with SkillUp Forever:** after an Auction House visit, the hidden SkillUp list was rebuilt on
  every zone crossing, sometimes freezing the game for a third of a second. It now waits until you open the list.
- **Freezes when opening the SkillUp list:** with a long route tracked, opening the list at the Auction House could
  stop the game for 2 to 3 seconds, and again when a price changed. The list now waits until SkillUp Forever is done
  planning. It says so meanwhile, with the seconds so far, and a list already on screen stays usable. Re-check is off
  until the first list is there; after 30 seconds without one it becomes **Read now**, which gets the list at once but
  stops the game for a few seconds. A long route in a profession you don't
  track in SkillUp Forever can still stop the game once per login; tracking it avoids that.
- **Recipe scrolls had no price limit on the SkillUp list:** Buy next could buy one at any price. They now have the
  same limit as reagents: SkillUp's price plus your margin.
- **Demo tour:** picking a profession in the tour no longer tracks it in SkillUp Forever, and starting the tour while
  prices are being looked up no longer causes a Lua error.

## [1.2.0] - 2026-12-19

### Added
- **Demo tour:** `/basement demo` walks you through every feature in about two minutes, with made-up listings in
  the real Bargain Basement page and SkillUp list. Nothing can be bought and no setting is kept while it runs.
- **Welcome and What's new:** a small window once after installing (Welcome) or updating (the highlights since the
  version you last saw), with Take the tour. `/basement whatsnew` shows it again.
- **Live prices to SkillUp Forever, and Re-plan:** with a SkillUp Forever that has API 1.19 or later, the live AH
  prices found are handed to it once the list is priced (for the session only; Options: "Share live prices with SkillUp Forever"), and a Re-plan
  button re-plans with them (gold when a reagent is 25% or more off plan). Older SkillUp Forever versions are left
  alone.

### Changed
- **Vendor reagents and the Professions menu:** a reagent SkillUp plans only from a vendor (threads, vials) shows only when the AH sells it cheaper
  than the vendor; gathered ones only when something is under your limit. The Professions menu lists every
  profession SkillUp Forever knows, with icons; picking one that isn't tracked tracks it in SkillUp.

### Fixed
- **SkillUp list:** a recipe or other item the AH lists as several identical auctions no longer costs (or buys) all
  of them when you're missing one: 1 pattern listed 18 times showed 18 times its price.

### Known issues
- **Not yet played through in game:** this version shipped before its full in-game test pass. The demo tour, the
  Welcome and What's new popups, live prices to SkillUp Forever with Re-plan, and the SkillUp list changes passed
  the automated checks; please report anything odd on the CurseForge page.

## [1.1.0] - 2026-12-08

### Added
- **SkillUp list:** with SkillUp Forever, a second side tab on the Auction House lists the reagents your tracked
  routes still need, merged across professions. `/basement skillup` opens it.
- **Live AH prices for reagents:** one search per reagent; each row shows the AH price and what the missing amount
  costs, buying only units at or under SkillUp's price + 10% (Options, or `/basement margin <percent>`).
- **One click per purchase on the SkillUp list:** a reagent sold in any amount takes two clicks (the AH's price,
  then Confirm; a quote over your limit is cancelled), an auction one click. From the row, its menu, Buy next or the
  Buy-top key.
- **vs plan:** how much more (red) or less (green) the live cost is than SkillUp planned, bold at 25% or more off.
- **Bought, in the mail:** what you bought isn't asked for again until it reaches your bags.
- **Alts' reagents count:** what your other characters hold comes off what's missing (Options).
- **Recipe scrolls:** the ones your route plans to buy are listed when the AH has them.
- **Vendor and gathered reagents:** listed too, capped at that price; a share SkillUp plans from a limited vendor is
  bought on the AH.
- **Professions menu and Re-check:** shop for all tracked professions or one; Re-check reads the list and prices
  again, and the list follows your bags by itself.
- **Rescan without limit:** when your limit doesn't cover the whole list, see and buy the rest without it; Buy next
  says why when it has nothing to buy.
- **Options window:** price cap, gear levels, upgrade source, spec, bags, non-upgrades, hiding a bought slot,
  Repeat, opening with the AH, the SkillUp list and chat logging. The cog on the page, `/basement config` (also
  `settings` or `options`), or Options > AddOns. Changes apply at once. `/basement settings list` prints them.

### Changed
- Scans now cover gear from 5 levels below yours to 1 above by default (was your level or one below). A range
  you set with `/basement below` or `/basement ahead` is kept.

### Fixed
- The character you're on is never counted as one of your alts on the SkillUp list (on Forever, characters have
  surnames, which SkillUp Forever's alt list missed).

## [1.0.0] - 2026-12-06

### Changed
- First full release. The same features as the 0.1.1 Beta: the side tab on the Auction House, upgrades judged by
  ItemTree, Pawn, LootOptimizer Forever or Forever Leveling BiS, best value first, one click per purchase.

## [0.1.1] - 2026-11-30

### Changed
- Bargain Basement no longer opens by itself with the Auction House: click its icon on the AH's right edge (a side
  tab, like All The Things') to open it beside the AH, and again to close it. `/basement`,
  `/basement show|hide|toggle` and the key binding do the same; `/basement autoopen` opens it with the AH.

### Fixed
- The self-test of your equipped gear no longer fails on a ring, trinket or weapon that would beat the weaker
  of a pair.
- A new install starts with chat logging off, even on a development build.
- `/basement debug` a second time goes back to the chat logging level you had before, not always to basic.

## [0.1.0] - 2026-11-29

### Added
- **Gear upgrade scan:** weapons and armor on the Auction House priced at most `vendor × mult + plus` (default 1.5×
  vendor), for your level range (`/basement below`, `/basement ahead`), skipping gear you can't wear (level,
  class, armor and weapon skill).
- **Upgrade advisors:** ItemTree (the default), Pawn, LootOptimizer Forever or Forever Leveling BiS judge upgrades,
  picked from a dropdown with each addon's icon; addons that aren't installed or are disabled can't be picked.
- **Best value first:** results show AH price, net cost (AH price minus the vendor price) and Upgrade % ("empty
  slot" for an empty one), sorted by upgrade % per net cost.
- **Spec choice:** Auto follows your talents, or pick the spec to shop for (saved per character, also
  `/basement spec`); Pawn counts only a scale made for that spec.
- **Bags:** every level, judged by slot count against your smallest bag, when the Bags box is ticked (off by
  default), cheapest per extra slot first.
- **One click per purchase:** a row's Buy, Buy top (also a key binding and `/click BargainBasementBuyButton`) or the
  row's right-click menu; after a purchase that slot's other rows are hidden until the AH opens again
  (`/basement hidebought`).
- **Repeat:** scans again by itself while the page is open, and stops after the idle minutes.
- **Chat logging levels:** a Chat log dropdown and `/basement log off|basic|verbose` (off by default; `/basement
  debug` switches verbose). A level you chose is never reset.
- **Commands and help:** `/basement` alone opens the page (or a quick start), `/basement help` lists the commands;
  `/bbase` works too.

### Developer
- Self-tests (`/basement test`, and at every login), a test journal for release testing, and optional Mechanic
  integration.
- A logo and the addon icon (`tools/make-logo.ps1`, `tools/make-icon.ps1`), screenshots (`docs/screenshots/`),
  the README's "What makes Bargain Basement different" and a listing draft (`docs/listing.md`).
