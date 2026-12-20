# Perf plan: slow AH frames after the browse (LagLens, 2026-12-20)

From the TipTrim session's LagLens review. Proposed P3; the user sets the level. Line numbers checked against main
at 2068543 (1.2.0).

## Evidence
LagLens session 4, snapshots #81-#82, no errors. #82 charged Bargain Basement 104.76 ms in one frame (3 AH frames of
50-143 ms in all), after its own browse had ended: last page 23:00:45, look-ups of 60 of 1,549 candidates from
23:00:50, #82 at 23:01:36. Browse paging is ruled out (OnBrowseResults ignores results once `scan.done`), so the cost
is in Bargain Basement's own C_Timer callbacks. Candidates:
1. **Recheck** (Scan.lua:193-209): `ns.CheckItem` (Upgrade.lua:369-391) for every qualifying entry in one frame; run
   by the 1 s ticker (Scan.lua:515) and GET_ITEM_INFO_RECEIVED (0.5 s queue, Scan.lua:505-506; 172 events in #82's
   window). **Bug:** QueueRecheck's merge (Scan.lua:465) turns pending-only + bags-only, in either order, into
   `Recheck(true, nil)`: every linked candidate (up to ~1,549) at once. Talent, provider and equipment changes do a
   full pass on purpose.
2. **su.Reload** (SkillUpUI.lua:158): subscribed to SkillUp Forever from the first AH open, so every SkillUp change
   runs it on BB's 1 s timer (SkillUp.lua:307-311) even with the SkillUp page hidden; SkillUp Forever's re-plan after
   AuctionDB price updates is charged to BB.
3. **ui.Refresh** (UI.lua:145-184): `ns.State()` up to 16 times per refresh; a few ms, too small alone.

## Plan
- 1.1 Measure first (dev build only, removed before shipping):
  - 1.1.a Tag each recheck with its trigger (rq.why: info, bag, equip, prov; direct callers tick, spec, talent,
    source) and end Recheck with `LagLens.Mark("BargainBasement", ("recheck %s n=%d %.0fms"):format(why, n, ms))`.
    Only `info+bag` is the merge bug; `prov` full passes are intended.
  - 1.1.b Time su.Reload: `LagLens.Mark(..., ("skillup reload %.0fms shown=%s"):format(ms, tostring(su.page and su.page:IsShown())))`.
  - 1.1.c In ui.Refresh: `LagLens.Count("BargainBasement", "refresh", 1)`.
  - 1.1.d Reproduce: restart the game, `/laglens watch BargainBasement`, open the AH and let AuctionDB scan, keep the
    gear page open, Scan, stay through "Checking listings". In snapshots over 50 ms: recheck marks → 1.3 (+1.2 if
    `info+bag` shows); `skillup reload ... shown=false` → 1.7; only refresh counts → 1.4; none → stop and report.
- 1.2 Merge fix (Scan.lua:463-470), only with 1.3 and only if `info+bag` passes show: keep pending, bags and all
  apart; an entry qualifies by `rq.all or (rq.bags and v.by == "bags") or (rq.pending and v.status == "pending")`; the
  20-try give-up applies only to entries qualifying through pending alone.
- 1.3 Slice Recheck (about 40 lines, one commit):
  - 1.3.a Collect qualifying entries first (tries++ and the 20-try give-up here, no CheckItem).
  - 1.3.b CheckItem in slices of about 4 ms (debugprofilestop after each), continued with `C_Timer.After(0, ...)`.
  - 1.3.c One pass at a time, no rerun loop: the ticker does nothing during a pass; other requests go to a separate
    next-wants table; at the end start one new pass only if any came in.
  - 1.3.d Skip entries gone from `items` and pending-only entries no longer pending.
  - 1.3.e Stop when the AH closes (a token bumped next to `wipe(items)`, Scan.lua:494).
  - 1.3.f One Refresh() at the end if anything changed.
- 1.4 P4: in ui.Refresh take `ns.State()` once and pass it on; only if 1.1.c shows refreshes in slow frames.
- 1.5 P4: slicing browse pages (ProcessBrowseResults/Consider, up to ~67 ms at #81), only alongside 1.3.
- 1.6 Checks: check.js, check-brackets, `/basement test` all pass, small commits, branch and PR, no merge before the
  in-game test.
- 1.7 Only if 1.1.b shows hidden-page reloads in slow frames: return early from su.Reload when the SkillUp page is
  hidden (its OnShow already calls `su.Reload(true)`).

## How to test
- BB 1 (1.1 build): the 1.1.d steps; at "Done: N gear groups" screenshot the top rows (names hidden), then
  `/run local p,m=C_AddOnProfiler,Enum.AddOnProfilerMetric local function g(k)return p.GetAddOnMetric("BargainBasement",m[k])end print("BB peak",g("PeakTime"),"over50",g("CountTimeOver50Ms"),"over100",g("CountTimeOver100Ms"))`.
- BB 2 (after the fix): same rows, order, prices and Upgrade % as the screenshot; "Checking listings x/y" counts to
  Done; tests pass, no Lua errors; no watch snapshot over 50 ms naming BB during Checking listings; recheck marks in
  slices of about 4 ms. The session peak may stay near the browse's ~67 ms.
- BB 3 (1.2, 1.3): moving a bag stack during Checking listings rechecks only bag and pending entries; a ring off and
  on gives one sliced `equip` pass, verdicts within about 2 s; fast scrolling doesn't stutter; no back-to-back full
  passes while nothing changes.
- BB 4 (1.7): no slow `skillup reload` mark with the gear page open; the SkillUp tab still shows the same rows.
- Failure: rows stuck on "..." over ~20 s or fewer rows; Buy enabled during a buy; a Lua error; recheck marks every
  second with the same n while nothing changes; a snapshot over 50 ms naming BB during Checking listings.
