# Changelog

## [Unreleased]

## [1.1.0] - 2026-12-08

### Added
- SkillUp list (with SkillUp Forever): a second side tab on the Auction House lists the reagents your tracked
  SkillUp Forever routes still need, with SkillUp's price. What your alts hold comes off what's missing (Options:
  "Count what your alts hold"). `/basement skillup` opens it. Each reagent is looked up on the AH (one search
  each): the row shows the AH price and what the missing amount costs, buying only units at or under SkillUp's price
  + 10% (Options, or `/basement margin <percent>`), and "12 of 40" when the cheap ones run out. Buy from the row,
  its right-click menu, "Buy next", or the Buy-top key: a reagent sold in any amount takes two clicks (the AH's
  price, then Confirm; a quote over your cap is cancelled), an auction one click. What you bought shows as "in the
  mail" and isn't asked for again until it reaches your bags. Recipe scrolls your route plans to buy are listed when
  the AH has them.
  The character you're on is never counted as one of your alts. SkillUp Forever's alt list compares only your
  first name, so on Forever (where characters have surnames) it included you, and reagents looked already covered.
  An item SkillUp plans partly from a limited vendor is bought whole on the AH (its vendor share was left out).
  A "vs plan" column shows how much more (red) or less (green) the live AH cost is than SkillUp planned for the same
  units, bold when 25% or more off; the tooltip gives the percentage. Reagents SkillUp plans only from a vendor
  (perhaps far away, with limited stock) or from gathering are listed too, capped at that price (Options: "Also
  vendor and gathered reagents").
  A Professions menu picks All or one tracked profession (saved per character), and Re-check reads SkillUp's list
  and every price again; the list also re-reads by itself when your bags change. Buy next says why when it has
  nothing to buy ("3 items found above your limit, 1 not on the AH", "Nothing on the shopping list"), and when your
  limit doesn't cover the whole list, "Rescan without limit" shows and buys the rest without it ("Back to your
  limit" returns). A cog on the page opens the options at the SkillUp list settings.
- An options window: price cap, gear levels, upgrade source, spec, bags, non-upgrades, hiding a bought slot,
  Repeat, opening with the AH and chat logging. Open it with the cog on the Bargain Basement page,
  `/basement config` (also `settings` or `options`), or Options > AddOns > Bargain Basement. Changes apply at once,
  without reopening the AH. `/basement settings list` prints the settings, as `/basement settings` did before.

### Changed
- Scans now cover gear from 5 levels below yours to 1 above by default (was your level or one below). A range
  you set with `/basement below` or `/basement ahead` is kept.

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
- Screenshots in the README and listing (`docs/screenshots/`).
- Results show **AH price**, **Net cost** (AH price minus the vendor price) and **Upgrade %** ("empty slot" for an
  empty slot), best value first: most upgrade % per net cost; bags by net cost per extra slot. With ItemTree, the %
  comes from another installed upgrade addon.
- After a purchase, that slot's other rows are hidden until the AH opens again (`/basement hidebought`).
- ItemTree is the default BiS source; addons that aren't installed or are disabled can't be picked.
- ItemTree as a BiS source (its gear verdict for your spec; no percentage).
- A logo, also the addon's icon in the AddOn list (`tools/make-logo.ps1` draws it, `tools/make-icon.ps1` makes the icon).
- README: "What makes Bargain Basement different", and a listing draft (`docs/listing.md`).
- `/basement` alone shows the window (with the AH open) or a short quick start; `/basement help` (or `?`) lists
  the commands, and an unknown word says to use help.
- Spec dropdown (with each spec's icon): Auto follows your talents, or pick the spec to judge upgrades for (saved per character,
  also `/basement spec`). Pawn counts only a scale made for that spec; the window warns when Forever Leveling
  BiS or LootOptimizer Forever is scoring a different spec.
- Chat logging levels: a Chat log dropdown in the window and `/basement log off|basic|verbose` (off by default).
  Basic shows when a scan starts and finishes; verbose (dev builds) adds detail for chasing problems.
  `/basement debug` switches verbose on and off. A level you chose is never reset.
- More than one way to do each thing: **Buy top** button (also a key binding and `/click BargainBasementBuyButton`),
  a row right-click menu (Link to chat, Buy), and `/basement hide` / `toggle` plus a key binding for the window.
- `/basement settings` and `/basement options` (also `/bbase`) list your settings and the command that changes each one.
- Scan the Auction House for weapons and armor priced at most `vendor × mult + plus` (default 1.5× vendor),
  only gear needing your level or one below by default (`/basement below`), which keeps scans quick.
- Bags of every level, judged by slot count against your smallest bag, when the Bags box is ticked (off by default).
- Upgrade check with Pawn, LootOptimizer Forever or Forever Leveling BiS, whichever is loaded; says so when none is.
  A dropdown in the window (with each addon's icon) picks the source.
- Skips gear you can't wear: level (with an optional look-ahead), class, armor and weapon skill.
- Results with slot, price vs vendor value and upgrade size; one-click Buy per listing.
- Continual scanning (Repeat) with an idle stop, self-tests, test journal and optional Mechanic integration.

