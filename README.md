# Bargain Basement

<img src="docs/logo.png" alt="Bargain Basement logo" width="128" align="right">

A WoW **Forever** addon (interface 16001, modern Auction House) that finds **gear upgrades listed at or near
vendor price**. It scans weapons and armor for your level and every bag, keeps what costs at most your cap,
checks each one with **Pawn**, **LootOptimizer Forever**, **Forever Leveling BiS** or **ItemTree** (bags by slot count), and lists the upgrades, biggest first. You buy with one click per item.

![Bargain Basement beside the Auction House: gear upgrades near vendor price, best value first](docs/screenshots/results.png)

## What makes Bargain Basement different

- **Priced against vendor value:** each item's cap is a multiple of its own vendor price (plus an optional
  fixed amount), so you see gear selling for about what a vendor pays, not just anything under one gold limit.
- **Uses the upgrade addon you already trust:** Pawn, LootOptimizer Forever, Forever Leveling BiS or ItemTree, picked in a
  dropdown, with no stat weights of its own to keep in step.
- **Spec from your talents, or your pick:** Auto follows the tree with the most points; choose another spec per
  character, and the window warns when your upgrade addon is scoring a different one.
- **Bigger bags too:** tick Bags to also list bags with more slots than your smallest one.
- **Repeat scanning that stops by itself:** rescans while you shop, and stops after a while without you.

## What it does

New here? Type `/basement demo` for a two-minute tour of every feature, with made-up listings (nothing can be bought).

- **The Bargain Basement side tab** is an icon on the Auction House's right edge, next to All The Things' when
  you have it. Click it to open the page beside the AH, again to close it; `/basement autoopen` opens it with the AH.
- **Scan** (button on the Bargain Basement page), page by page, throttled like the AH wants, in two passes:
  - weapons and armor from **5 levels below yours to 1 above** (`/basement below <levels>` or `below all`,
    `/basement ahead <levels>`); gear you can't wear yet shows the level it needs;
  - **every bag**, any level, when you tick the **Bags** box in the window (or `/basement bags`); off by default. A bag is an upgrade when it has more slots than your smallest bag, or a bag slot
    is empty. Special bags (soul, herb, enchanting...) are never called upgrades.
- **Price cap:** pay at most `vendor price × mult + plus`. Default `1.5×` vendor.
  - `/basement cap 1` and `/basement plus 50s`: vendor price + 50 silver
  - `/basement cap 2` and `/basement plus 0`: up to twice the vendor price
- **Wearable only:** skips shirts, tabards and ammo; items above your level (unless you set
  `/basement ahead <levels>`); and items your class, armor or weapon skill can't use (red tooltip lines).
- **Upgrade check:** asks whichever of these is loaded (all optional):
  - **Pawn**: the same test as Pawn's green upgrade arrow (`PawnIsItemAnUpgrade`), with the % from your best scale.
  - **LootOptimizer Forever**: its Upgrade Advisor's verdict for your spec (`LOF.Resolver.Upgrade.GetTooltipInfo`).
  - **Forever Leveling BiS**: the gain on its tooltip for the main spec you picked in it
    (`ForeverLevelingBiS_API.GetGain`), shown as a % of what you wear.
  - **ItemTree**: its gear verdict (`ItemTreeAPI.GetItemFacts`), counted when it names your spec. It gives
    no percentage: Upgrade % borrows one from another installed source, or stays blank.
  - With none loaded, the window says so and lists every wearable item under your cap, marked *unchecked*.
  - The **dropdown** at the top right of the window picks one, with each addon's own icon (or
    `/basement provider auto|pawn|lof|flb|itemtree|none`) (auto = ItemTree, else Pawn, else LootOptimizer Forever, else Forever Leveling BiS). Addons that aren't installed
    or are disabled are greyed out and can't be picked.
- **Spec:** the **Spec** dropdown (under the upgrade source) says which spec upgrades are judged for. **Auto**
  follows your talents (the tree with the most points; your class's usual levelling spec before you have any).
  Pick a spec to override it; it's saved per character (`/basement spec <name>` works too).
  - Pawn: only results from a visible Pawn scale made for that spec count (so a tank scale left on doesn't list
    tank gear). If Pawn shows no such scale, the window says so.
  - Forever Leveling BiS scores its own main spec, and LootOptimizer Forever follows your talents: the window
    warns when theirs differs from yours.
- **Random suffixes** ("of the Bear") change an item's stats, so each candidate's real listing is looked up
  before it's judged. Items still loading are checked again once their data arrives.
- **Results:** item, slot, **AH price** per item, vendor price, **Net cost** (AH price minus what a vendor pays
  you back when you replace it; green when it's free or better) and **Upgrade %** (`+12.5%`,
  `empty slot`, `+4 slots` for a bag, and `(lvl 24)` when it's for a later level). ItemTree says *whether* it's an
  upgrade but not by how much, so with ItemTree the % comes from Pawn, Forever Leveling BiS or LootOptimizer Forever
  when one is installed (the row's tooltip names it), else the column says *upgrade* (an upgrade of unknown size).
- **Best value first:** free upgrades (net cost zero or less) at the top, then the most upgrade % per copper of net
  cost; an empty slot counts as +100%. Bags come after gear, cheapest per extra slot first.
- **Bought one?** The other rows for that slot are left out until you open the AH again (`/basement hidebought`
  turns that off). Hover a row for the item's tooltip; Shift-click links it, or right-click > **Link to chat**.
- **Buying is manual:** each press buys one listing, from any of these:
  - a row's **Buy** button, or **Buy** on its right-click menu;
  - **Buy top** at the bottom of the window (the first listed upgrade);
  - a key for "Buy top listing" in Key Bindings > AddOns, or a macro with `/click BargainBasementBuyButton`.

  When a listing hasn't been checked in the last two minutes the button says **Check**: that click only
  re-checks the price, and the next click buys.
- **Repeat** (continual scanning): scans again a while after the last scan's look-ups finish
  (`/basement repeat <seconds>`, default 60). It only scans, never buys, and stops after 30 minutes without
  mouse movement or a Buy (`/basement repeat idle <minutes>`).

## SkillUp list (with SkillUp Forever)

With [SkillUp Forever](https://www.curseforge.com/wow/addons/skillup-forever) installed, a second side tab on the
Auction House shows its shopping list: the reagents your **tracked** SkillUp routes still need, merged across
professions, with SkillUp's planned price. Track a route in SkillUp Forever (Professions window, SkillUp tab, Track)
to shop for it here. What your other characters hold comes off what's missing (Options: "Count what your alts hold";
hover a row to see who holds it). `/basement skillup` opens it.

Each reagent is looked up on the AH, one search each (never a full scan). A row shows the AH price and what the
missing amount costs, counting only units at or under **SkillUp's price + 10%** (Options, or
`/basement margin <percent>`); when the cheap ones run out it says "12 of 40". A reagent SkillUp has no price for has
no cap. The vendor-price column is left out here: reagents sell far above vendor price. **vs plan** shows how much
more (red) or less (green) the live cost is than SkillUp planned for the same units, so you can judge when its plan
is off. With a SkillUp Forever new enough (API 1.19), the live prices are handed to it once the list is priced
(this session only), and **Re-plan** re-plans with them.
Reagents SkillUp plans only from a vendor show when the AH sells them cheaper than the vendor, and
gathered ones when the AH has some under your limit (Options: "Also vendor and gathered reagents").

**Buying** is one Auction House action per click, as everywhere in Bargain Basement: a row's **Buy**, its
right-click menu, **Buy next** at the bottom, or the "Buy top listing" key (and `/click BargainBasementBuyButton`)
while the SkillUp list is open. A reagent sold in any amount (a commodity) takes two clicks: the first gets the
AH's price for the missing units under your cap, the second (**Confirm**) buys; if the AH's price is over your cap,
the quote is cancelled and chat says why. A reagent sold as separate auctions takes one click per auction.

AH purchases arrive by mail, and SkillUp Forever counts only bags and bank, so what you bought shows as "(N in the
mail)" and comes off what's missing until it reaches your bags. Recipe scrolls your tracked route plans to buy in
its next 25 steps are listed too, once the AH has them, with the same limit.

The **Professions** menu at the top picks what to shop for: all your tracked professions, or one (saved per
character). It lists every profession SkillUp Forever knows, with icons; picking one that isn't tracked tracks it
in SkillUp. **Re-check** looks every price up again. The list follows your bags and SkillUp's changes by
itself, once SkillUp is done planning (usually within a minute; the status line says when it's waiting). While it says
"still planning", there's nothing to re-check, so the button is off. After 30 seconds without a list it becomes **Read
now**, which gets the list at once but stops the game for a few seconds. When it says "SkillUp's plan has changed",
Re-check reads the new plan and can stop the game too. A long route in a profession you don't track can also stop it, once per login; tracking it avoids that.

When Buy next has nothing to buy it says why ("3 items found above your limit, 1 not on the AH", "Nothing on the
shopping list"). When your limit doesn't cover the whole list, **Rescan without limit** looks every price up again
and shows (and buys) the rest without your limit; **Back to your limit**, or leaving the page, turns it off. A
reagent sold in any amount still shows the AH's price before the Confirm click buys. The **cog**
at the top right opens the options at the SkillUp list settings. Bargain Basement only reads SkillUp Forever's public
API; nothing of it is copied.

## Screenshots

Every character, player and seller name is hidden or left out of these screenshots.

![A tour of Bargain Basement](docs/screenshots/tour.gif)
*The tour (`/basement demo`): gear upgrades beside the AH, bags, then the SkillUp list. Everything in it is made up.*

![Hover a row for the item, its vendor price and its upgrade size](docs/screenshots/tooltip.png)
*Hover a row for the item, its vendor price and its upgrade size.*

![The BiS source menu](docs/screenshots/source-menu.png)
*Pick ItemTree, Pawn, LootOptimizer Forever or Forever Leveling BiS to judge upgrades.*

![The Spec menu](docs/screenshots/spec-menu.png)
*Auto follows your talents, or pick the spec to shop for.*

![The SkillUp list](docs/screenshots/skillup-list.png)
*The SkillUp list: what your tracked SkillUp Forever routes still need, at live AH prices under your limit.*

![A SkillUp list row explained](docs/screenshots/skillup-tooltip.png)
*Hover a row: what SkillUp plans, your limit, and how many are listed under it.*

![Buying from the SkillUp list](docs/screenshots/skillup-buy.png)
*One click per purchase: the first gets the AH's price, the second (Confirm) buys.*

![Bags sorted by cost per extra slot](docs/screenshots/bags.png)
*Bigger bags too, cheapest per extra slot first.*

## Commands

**Options:** the cog at the top right of the Bargain Basement page, `/basement config` (also `settings` or `options`),
or the game's Options > AddOns > Bargain Basement. Changes apply at once. `/basement settings list` prints them.

`/basement` alone opens the Bargain Basement page (or a quick start when the AH is closed); `/basement help` (also `/bbase`;
`/bb` belongs to BetterBags) lists everything: `scan`, `cap`, `plus`, `ahead`, `below`, `bags`, `hidebought`,
`provider`, `spec`, `all` (also list non-upgrades), `repeat`, `show`/`hide`/`toggle` (the page; also a key binding), `autoopen`, `log off|basic|verbose` (chat logging, also the Chat log dropdown; off by default), `test`, `demo` (the tour: `next`, `back`, `off`), `whatsnew` (what changed since the version you last saw; it also shows once after an update).

## For developers

- Self-tests: `/basement test`, run once at every login into the test journal. Chat logging: `/basement log verbose` (or `/basement debug`).
- [Mechanic](https://github.com/Falkicon/Mechanic) is optional: when it's installed the self-tests show in its
  Tests tab, debug lines in its console, and a status panel in its Tools tab.
- LagLens is optional too: when it's installed, its lag snapshots show what Bargain Basement was doing (browse
  pages, look-ups, upgrade checks, refreshes and SkillUp list reloads per second, scan start and end, any check
  that took 20 ms or more) and `/laglens api` shows the scan's progress.
- Nothing logs character, player or seller names.
- `/basement demo shots` (dev installs only, never packaged) hides the tour's DEMO marker for screenshots.

<!-- feature-status:start -->
## Feature status

### Released

- **Demo tour:** `/basement demo` walks you through every feature in about two minutes, with made-up listings in the real Bargain Basement page and SkillUp list. Nothing can be bought and no setting is kept while it runs.
- **Welcome and What's new:** a small window once after installing (Welcome) or updating (the highlights since the version you last saw), with Take the tour. `/basement whatsnew` shows it again.
- **Live prices to SkillUp Forever, and Re-plan:** with a SkillUp Forever that has API 1.19 or later, the live AH prices found are handed to it once the list is priced (for the session only; Options: "Share live prices with SkillUp Forever"), and a Re-plan button re-plans with them (gold when a reagent is 25% or more off plan). Older SkillUp Forever versions are left alone.
- **SkillUp list:** with SkillUp Forever, a second side tab on the Auction House lists the reagents your tracked routes still need, merged across professions. `/basement skillup` opens it.
- **Live AH prices for reagents:** one search per reagent; each row shows the AH price and what the missing amount costs, buying only units at or under SkillUp's price + 10% (Options, or `/basement margin <percent>`).
- **One click per purchase on the SkillUp list:** a reagent sold in any amount takes two clicks (the AH's price, then Confirm; a quote over your limit is cancelled), an auction one click. From the row, its menu, Buy next or the Buy-top key.
- **vs plan:** how much more (red) or less (green) the live cost is than SkillUp planned, bold at 25% or more off.
- **Bought, in the mail:** what you bought isn't asked for again until it reaches your bags.
- **Alts' reagents count:** what your other characters hold comes off what's missing (Options).
- **Recipe scrolls:** the ones your route plans to buy are listed when the AH has them.
- **Vendor and gathered reagents:** listed too, capped at that price; a share SkillUp plans from a limited vendor is bought on the AH.
- **Professions menu and Re-check:** shop for all tracked professions or one; Re-check reads the list and prices again, and the list follows your bags by itself.
- **Rescan without limit:** when your limit doesn't cover the whole list, see and buy the rest without it; Buy next says why when it has nothing to buy.
- **Options window:** price cap, gear levels, upgrade source, spec, bags, non-upgrades, hiding a bought slot, Repeat, opening with the AH, the SkillUp list and chat logging. The cog on the page, `/basement config` (also `settings` or `options`), or Options > AddOns. Changes apply at once. `/basement settings list` prints them.
- **Gear upgrade scan:** weapons and armor on the Auction House priced at most `vendor × mult + plus` (default 1.5× vendor), for your level range (`/basement below`, `/basement ahead`), skipping gear you can't wear (level, class, armor and weapon skill).
- **Upgrade advisors:** ItemTree (the default), Pawn, LootOptimizer Forever or Forever Leveling BiS judge upgrades, picked from a dropdown with each addon's icon; addons that aren't installed or are disabled can't be picked.
- **Best value first:** results show AH price, net cost (AH price minus the vendor price) and Upgrade % ("empty slot" for an empty one), sorted by upgrade % per net cost.
- **Spec choice:** Auto follows your talents, or pick the spec to shop for (saved per character, also `/basement spec`); Pawn counts only a scale made for that spec.
- **Bags:** every level, judged by slot count against your smallest bag, when the Bags box is ticked (off by default), cheapest per extra slot first.
- **One click per purchase:** a row's Buy, Buy top (also a key binding and `/click BargainBasementBuyButton`) or the row's right-click menu; after a purchase that slot's other rows are hidden until the AH opens again (`/basement hidebought`).
- **Repeat:** scans again by itself while the page is open, and stops after the idle minutes.
- **Chat logging levels:** a Chat log dropdown and `/basement log off|basic|verbose` (off by default; `/basement debug` switches verbose). A level you chose is never reset.
- **Commands and help:** `/basement` alone opens the page (or a quick start), `/basement help` lists the commands; `/bbase` works too.

<!-- feature-status:end -->

## Support

Report bugs and ideas in the CurseForge comments.

MIT license.
