-- Asking SkillUp Forever without freezing the game. Its ShoppingList and Professions plan every route they need in
-- the calling frame unless the plan is ready, and a long route takes 2 to 3 seconds. SkillUp plans tracked routes
-- ahead by itself, about 2 ms a frame, and starts over when a price changes, which our own look-ups cause. So: ask
-- only while it's idle, keep what it answered for this Auction House visit, and build the list from that until then.
-- Nothing else in Bargain Basement calls ShoppingList or Professions.
local ADDON_NAME, ns = ...

local LOGIN = 60   -- seconds after a login before the first question: its time per frame is an average, still empty then
local QUIET = 5    -- seconds since its last change notice: that average lags behind
local BUSY_MS = 1  -- it takes about 2 ms a frame while it plans and next to nothing when it's idle
local UNSEEN = 90  -- quiet seconds instead, where the client doesn't measure addons
local SLOW = 100   -- a slower answer (a route SkillUp hadn't planned ahead): N ms = not asked again for N seconds

-- By question ("ShoppingList", "Professions"): SkillUp's last answer or why there's none, whether it's from before its
-- last change notice, and when it may be asked again after a slow answer.
-- held[itemID]: what your bags and bank hold; got[itemID]: how many arrived since it made the shopping list.
-- now: read the shopping list once even though SkillUp is busy (Read now, after a long wait without a list).
-- since: when we started to wait for the first list of this visit; lastWait: how long that took last time.
local ask = { answers = {}, why = {}, stale = {}, notBefore = {}, held = {}, got = {}, reportedAt = 0 }
ns.skillupAsk = ask

local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount

function ns.SkillUpIdle()
    local since = GetTime() - ask.reportedAt
    local P, metric = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
    if not (P and P.GetAddOnMetric and metric) or (P.IsEnabled and not P.IsEnabled()) then return since >= UNSEEN end
    return since >= QUIET and (P.GetAddOnMetric("SkillUpForever", metric.RecentAverageTime) or 0) < BUSY_MS
end

-- An answer is missing or from before SkillUp's last change, and may be asked for. A SkillUp without change notices
-- never says so: `always` (building the list) then asks each time.
local function Due(call, always)
    local api = ns.SkillUpAPI()
    if ns.demo or not (api and type(api[call]) == "function") or GetTime() < (ask.notBefore[call] or 0) then return false end
    if call == "Professions" then
        -- It plans every route, also those you don't track: ask only for the open page, after a shopping list (the
        -- tracked ones are ready then).
        local page = ns.skillup and ns.skillup.page
        if not ask.answers.ShoppingList or ask.stale.ShoppingList or not (page and page:IsShown()) then return false end
    end
    return ask.answers[call] == nil or ask.stale[call] or (always and not ask.subscribed) or false
end

local function Remember(lists)
    wipe(ask.held)
    wipe(ask.got)
    for _, route in ipairs(lists) do
        for _, item in ipairs(route.items or {}) do
            local id = tonumber(item.itemID)
            if id then ask.held[id] = GetCount(id, true) or 0 end
        end
    end
end

-- Returns SkillUp's answer (its last one while it's busy), whether that one is from before its last change, and why
-- there's none. The demo never asks.
function ns.SkillUpAsk(call, arg)
    local api, why = ns.SkillUpAPI()
    if not api then return nil, false, why end
    local idle, now = ns.SkillUpIdle(), call == "ShoppingList" and ask.now
    if now then ask.now = nil end
    if Due(call, true) and (idle or now) then
        if call == "ShoppingList" and ask.since and idle then ask.lastWait = GetTime() - ask.since end
        local t0 = ns.LagNow()
        local ok, answer, reason = pcall(api[call], arg)
        local ms = ns.LagNow() - t0
        if not ok then answer, reason = nil, "SkillUp Forever's shopping list failed" end
        local wait = idle and ms > SLOW and ms or call == "Professions" and not answer and 60 -- (no answer: in a minute)
        ask.notBefore[call] = wait and GetTime() + wait or nil
        if idle then ask.slowest = math.max(ask.slowest or 0, ms) -- for LagLens (LagReport.lua)
        else ask.forced, ask.forcedMs = (ask.forced or 0) + 1, math.max(ask.forcedMs or 0, ms) end
        ask.answers[call], ask.why[call], ask.stale[call] = answer, reason, nil
        if answer and call == "ShoppingList" then Remember(answer) end
    end
    local answer = ask.answers[call]
    if answer == nil then return nil, false, ask.why[call] or "loading" end
    return answer, ask.stale[call] == true
end

-- Seconds we've waited for the first list of this visit.
function ns.SkillUpWaited() return ask.since and GetTime() - ask.since or 0 end

-- What arrived in your bags and bank since SkillUp made its list (mail taken): a list from before doesn't know it yet.
-- Added up as it comes: used on the route since, it still counts, because the route needs that much less now.
function ns.SkillUpGained(itemID)
    local was, has = ask.held[itemID], GetCount(itemID, true) or 0
    if not was then return 0 end
    ask.held[itemID], ask.got[itemID] = has, (ask.got[itemID] or 0) + math.max(0, has - was)
    return ask.got[itemID]
end

-- The last shopping list was so slow to get that it isn't read again unasked for now (Re-check does).
function ns.SkillUpPaused() return GetTime() < (ask.notBefore.ShoppingList or 0) end

-- While the page is open and its list outdated: look once a second, and read SkillUp again as soon as it's idle (every
-- 5 seconds when SkillUp has no list to give).
local waiting = false
function ns.SkillUpWhenIdle()
    local su = ns.skillup
    if waiting or not (su and su.page and su.page:IsShown() and (Due("ShoppingList") or Due("Professions"))) then return end
    waiting = true
    C_Timer.After(ask.why.ShoppingList and 5 or 1, function()
        waiting = false
        if su.page:IsShown() and ns.SkillUpIdle() then su.Reload() else su.ShowWait() end
        ns.SkillUpWhenIdle()
    end)
end

-- Something changed in SkillUp (prices, recipes, skill, bags, zone; it doesn't say what): every answer is from before.
-- gone: rows of the page's list must go now, not only once SkillUp is read again. With no route in the last list the
-- page is built again too: you may have just tracked one.
function ns.SkillUpChanged(gone)
    ask.reportedAt = math.max(ask.reportedAt, GetTime())
    for call in pairs(ask.answers) do ask.stale[call] = true end
    local api, list = ns.SkillUpAPI(), ask.answers.ShoppingList or {}
    for i = #list, 1, -1 do -- a route you stopped tracking leaves the last list
        local ok, on = pcall(api and api.IsTracked, list[i].skillLine)
        if ok and on == false then table.remove(list, i); gone = true end
    end
    if ask.answers.ShoppingList and #list == 0 then ask.notBefore.ShoppingList = nil end -- the slow routes are gone
    local su = ns.skillup
    if su and su.Outdated then su.Outdated(gone or #list == 0) end
end

-- Nothing SkillUp has answered so far counts any more.
function ns.SkillUpForget()
    for _, t in ipairs({ ask.answers, ask.why, ask.stale, ask.notBefore }) do wipe(t) end
    ask.since = nil
end

-- SkillUp's change notices. Tried again when the AH opens: its API can come after our PLAYER_LOGIN.
local function Subscribe()
    local api = ns.SkillUpAPI()
    if ask.subscribed or not (api and type(api.Subscribe) == "function") then return end
    ask.subscribed = pcall(api.Subscribe, function(changes)
        if type(changes) == "table" and not (changes.shopping or changes.professions) then return end
        ns.SkillUpChanged()
    end)
    ask.reportedAt = math.max(ask.reportedAt, GetTime()) -- it may have changed just before we listened
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, { "PLAYER_LOGIN", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" })
ev:SetScript("OnEvent", function(_, event)
    if event == "AUCTION_HOUSE_CLOSED" then
        -- What you bought may be used up before the next visit: an old list would ask for it again. A slow Professions
        -- keeps its pause: it plans the routes you don't track too, and would stop the game on every visit.
        local pause = ask.notBefore.Professions
        ns.SkillUpForget()
        ask.notBefore.Professions = pause
        return
    end
    if event == "PLAYER_LOGIN" then ask.reportedAt = GetTime() + LOGIN - QUIET end
    Subscribe()
end)
