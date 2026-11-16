# Bargain Basement

A WoW **Forever** addon (interface 16001, modern Auction House) that finds **gear upgrades listed at or near
vendor price**. It scans every weapon and armor listing, keeps what costs at most your cap, checks each one
with **Pawn** or **LootOptimizer Forever**, and lists the upgrades, biggest first. You buy with one click per item.

## What it does

- **Scan** (button in the Bargain Basement window, docked to the right of the AH): every weapon and armor
  group on the AH, page by page, throttled like the AH wants.
- **Price cap:** pay at most `vendor price × mult + plus`. Default `1.5×` vendor.
  - `/basement cap 1` and `/basement plus 50s`: vendor price + 50 silver
  - `/basement cap 2` and `/basement plus 0`: up to twice the vendor price
- **Wearable only:** skips bags, shirts, tabards and ammo; items above your level (unless you set
  `/basement ahead <levels>`); and items your class, armor or weapon skill can't use (red tooltip lines).
- **Upgrade check:** asks whichever of these is loaded (both optional):
  - **Pawn**: the same test as Pawn's green upgrade arrow (`PawnIsItemAnUpgrade`), with the % from your best scale.
  - **LootOptimizer Forever**: its Upgrade Advisor's verdict for your spec (`LOF.Resolver.Upgrade.GetTooltipInfo`).
  - With neither loaded, the window says so and lists every wearable item under your cap, marked *unchecked*.
  - `/basement provider auto|pawn|lof|none` picks one (auto = Pawn, else LootOptimizer Forever).
- **Random suffixes** ("of the Bear") change an item's stats, so each candidate's real listing is looked up
  before it's judged. Items still loading are checked again once their data arrives.
- **Results:** item, slot, price per item, vendor price, price ÷ vendor, upgrade size (`+12.5%`, `empty slot`,
  or `(lvl 24)` when it's for a later level). Hover a row for the item's tooltip; Shift-click links it.
- **Buying is manual:** each **Buy** click buys one listing. When a listing hasn't been checked in the last two
  minutes the button says **Check**: that click only re-checks the price, and the next click buys.
- **Repeat** (continual scanning): scans again a while after the last scan's look-ups finish
  (`/basement repeat <seconds>`, default 60). It only scans, never buys, and stops after 30 minutes without
  mouse movement or a Buy (`/basement repeat idle <minutes>`).

## Commands

`/basement` (also `/bbase`; `/bb` belongs to BetterBags) lists everything: `scan`, `cap`, `plus`, `ahead`,
`provider`, `all` (also list non-upgrades), `repeat`, `show`, `debug`, `test`.

## For developers

- Self-tests: `/basement test`, run once at every login into the test journal. Debug lines: `/basement debug`.
- [Mechanic](https://github.com/Falkicon/Mechanic) is optional: when it's installed the self-tests show in its
  Tests tab, debug lines in its console, and a status panel in its Tools tab.
- Nothing logs character, player or seller names.

MIT license.
