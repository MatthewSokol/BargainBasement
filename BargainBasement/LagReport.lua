-- LagLens (optional): what Bargain Basement was doing, for LagLens's lag snapshots and /laglens api.
-- Counts (per second): browse pages, look-ups, upgrade checks, page refreshes, SkillUp list reloads.
-- Marks: scan started and done, and any recheck or SkillUp reload that took 20 ms or more.
-- State: the scan's progress and the slowest recheck and reload of the last minute.
-- Without LagLens (or with an older one) every helper does nothing. No names, counts and our own words only.
local ADDON_NAME, ns = ...

local clock = debugprofilestop -- never debugprofilestart: it would reset every addon's clock
local SLOW_MS, WINDOW = 20, 60

function ns.LagCount(key, n)
    local L = LagLens
    if L and L.Count then L.Count(ADDON_NAME, key, n or 1) end
end

-- Rare moments only: the text is built only when LagLens is there.
function ns.LagMark(fmt, ...)
    local L = LagLens
    if L and L.Mark then L.Mark(ADDON_NAME, fmt:format(...)) end
end

function ns.LagNow() return clock and clock() or 0 end

-- The slowest run of each kind in the last minute, with when it happened.
local worst = {}
function ns.LagWorst(kind, ms)
    local w, now = worst[kind], GetTime()
    if not w then w = {}; worst[kind] = w end
    if not w.ms or ms >= w.ms or now - w.at > WINDOW then w.ms, w.at, w.note = ms, now, nil end
    return ms >= SLOW_MS
end

-- A short note for the stored worst (e.g. the recheck's split by upgrade addon), if this run is it.
function ns.LagWorstNote(kind, ms, note)
    local w = worst[kind]
    if w and w.ms == ms then w.note = note end
end

local function Worst(out, kind, key)
    local w = worst[kind]
    if w and w.ms and GetTime() - w.at <= WINDOW then
        out[key .. "Ms"], out[key .. "Age"] = math.floor(w.ms + 0.5), math.floor(GetTime() - w.at)
        if w.note then out[key .. "Split"] = w.note end
    end
end

-- What LagLens reads at each snapshot: values we already keep, no scans (see ns.LagState in Scan.lua).
function ns.LagProvide()
    local out = ns.LagState and ns.LagState() or {}
    Worst(out, "recheck", "recheckWorst")
    Worst(out, "page", "pageWorst")
    Worst(out, "skillup", "skillupWorst")
    out.skillupRows = ns.lagSkillupRows
    return out
end

if LagLens and LagLens.Provide then LagLens.Provide(ADDON_NAME, function() return ns.LagProvide() end) end
