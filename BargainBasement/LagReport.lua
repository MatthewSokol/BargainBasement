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

-- A slow recheck's two marks and its split, within LagLens's limits (60 characters a mark, 80 a value):
--   "recheck info+bag n=1549 104ms max6ms", "asks IT31/1549 P58/212 F3/9" and "IT 31/1549 P 58/212 F 3/9 max 6".
-- ask: addon -> { ms, n } (Upgrade.lua); addons not asked are left out.
local ASKS = { { "ItemTree", "IT" }, { "Pawn", "P" }, { "FLB", "F" }, { "LOF", "L" } }
function ns.LagRecheckText(why, n, ms, slowest, ask)
    local pass = ("recheck %s n=%d %dms max%dms"):format(tostring(why or "other"):sub(1, 20), n, ms + 0.5, slowest + 0.5)
    local a, s = {}, {}
    for _, p in ipairs(ASKS) do
        local x = ask[p[1]]
        if x then
            a[#a + 1] = ("%s%d/%d"):format(p[2], x.ms + 0.5, x.n)
            s[#s + 1] = ("%s %d/%d"):format(p[2], x.ms + 0.5, x.n)
        end
    end
    s[#s + 1] = ("max %d"):format(slowest + 0.5)
    return pass, "asks " .. (#a > 0 and table.concat(a, " ") or "none"), table.concat(s, " ")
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
    local ask = ns.skillupAsk -- the longest SkillUp took to answer us since the login
    out.skillupAskMaxMs = ask.slowest and math.floor(ask.slowest + 0.5)
    out.skillupForced, out.skillupForcedMs = ask.forced, ask.forcedMs and math.floor(ask.forcedMs + 0.5) -- "Read now"
    out.skillupWaitS = ask.lastWait and math.floor(ask.lastWait + 0.5) -- the last wait for a visit's first list
    return out
end

if LagLens and LagLens.Provide then LagLens.Provide(ADDON_NAME, function() return ns.LagProvide() end) end
