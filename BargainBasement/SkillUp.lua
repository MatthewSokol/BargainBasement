-- SkillUp Forever's shopping list (optional). SkillUp Forever plans profession skill-ups; its public API
-- (SkillUpForever.API, version 1) gives the reagents each tracked route still needs. Bargain Basement only calls
-- that API (SkillUp Forever is GPL-3.0; nothing of its code or data is copied) and shops for those reagents.
local ADDON_NAME, ns = ...

local SOURCES = { auction = true, unknown = true } -- what the AH can supply; gather and vendor items are left out

-- The API when SkillUp Forever is loaded and speaks version 1, else nil + why.
function ns.SkillUpAPI()
    local addon = _G.SkillUpForever
    local api = type(addon) == "table" and addon.API
    if type(api) ~= "table" then return nil, "SkillUp Forever isn't loaded" end
    if api.version ~= 1 then return nil, "SkillUp Forever's API version " .. tostring(api.version) .. " isn't supported" end
    if type(api.ShoppingList) ~= "function" then return nil, "this SkillUp Forever has no shopping list" end
    return api
end

-- Alt counts come off what's missing (the countAlts setting); the names stay in the tooltip, never in chat or logs.
-- The names the character you're on can go by in SkillUp's alt list (from Syndicator), lower-cased: on Forever a
-- character has a surname, which UnitName returns separately, so the stored name is "First Last"; also the first
-- name alone and Syndicator's own current-character key (without "-realm").
function ns.SkillUpMyNames()
    local first, surname = UnitName("player")
    local names = {}
    local function add(n) if type(n) == "string" and n ~= "" then names[n:lower()] = true end end
    add(first)
    if surname and surname ~= "" then
        local sep = Constants and Constants.CharacterNameSeparatorConsts
            and Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR or " "
        add(first .. sep .. surname)
        add(first .. " " .. surname)
    end
    local syn = _G.Syndicator and Syndicator.API and Syndicator.API.GetCurrentCharacter
    if type(syn) == "function" then
        local ok, key = pcall(syn)
        if ok and type(key) == "string" then add((key:gsub("%-[^%-]*$", ""))) end
    end
    return names
end

-- SkillUp's alt list should leave out the character you're on, but it compares only the first name (and the
-- realm), so on Forever you'd be counted as your own alt and your bags subtracted twice. Drop every entry that's you.
local function OtherChars(alt)
    local me, out = ns.SkillUpMyNames(), {}
    for _, a in ipairs(type(alt) == "table" and alt or {}) do
        if not (type(a.name) == "string" and me[a.name:lower()]) then out[#out + 1] = a end
    end
    return out
end

local function AltTotal(alts)
    local n = 0
    for _, a in ipairs(alts) do n = n + (tonumber(a.count) or 0) end
    return n
end

-- Which profession to shop for, per character: a skill line, or nil for All. Reads leave the saved data alone.
function ns.SkillUpChoice()
    local t = BargainBasementDB and BargainBasementDB.skillupProfession
    return t and t[UnitGUID("player") or "?"]
end

function ns.SetSkillUpChoice(skillLine)
    local db = BargainBasementDB
    db.skillupProfession = db.skillupProfession or {}
    db.skillupProfession[UnitGUID("player") or "?"] = skillLine
    if ns.skillup and ns.skillup.Reload then ns.skillup.Reload(true) end
end

local STEPS = { steps = 25 } -- one answer serves the Professions menu and the recipe rows

-- Every profession SkillUp Forever knows for this character, with icons and whether it's tracked:
-- { { skillLine, name, icon, tracked } }, tracked ones first. Falls back to the tracked routes (no icons).
function ns.SkillUpProfessions(routes)
    local api, out, seen = ns.SkillUpAPI(), {}, {}
    local trackedSet = {}
    for _, r in ipairs(routes or {}) do trackedSet[r.skillLine] = true end
    if api then
        for _, p in ipairs(ns.SkillUpAsk("Professions", STEPS) or {}) do
            if p.skillLineID and not seen[p.skillLineID] then
                seen[p.skillLineID] = true
                local tracked = trackedSet[p.skillLineID]
                if tracked == nil and type(api.IsTracked) == "function" then
                    local okT, t = pcall(api.IsTracked, p.skillLineID)
                    tracked = okT and t or false
                end
                out[#out + 1] = { skillLine = p.skillLineID, name = p.name or "?", icon = p.icon, tracked = tracked and true or false }
            end
        end
    end
    for _, r in ipairs(routes or {}) do
        if not seen[r.skillLine] then out[#out + 1] = { skillLine = r.skillLine, name = r.name, tracked = true } end
    end
    table.sort(out, function(a, b)
        if a.tracked ~= b.tracked then return a.tracked end
        return a.name < b.name
    end)
    return out
end

-- Track a profession in SkillUp Forever (the Professions menu: you picked one that isn't tracked).
function ns.SkillUpTrack(skillLine)
    if ns.DemoBlocked() then return false end -- the tour changes nothing in SkillUp
    local api = ns.SkillUpAPI()
    if not (api and type(api.SetTracked) == "function") then
        ns.Print("Track it in SkillUp Forever (Professions window, SkillUp tab, Track).")
        return false
    end
    local ok, changed, why = pcall(api.SetTracked, skillLine, true)
    if not ok or (changed == nil and why) then
        ns.Print("SkillUp Forever couldn't track it right now.")
        return false
    end
    ns.skillupAsk.notBefore.ShoppingList = nil -- the last list doesn't have its route yet
    ns.SkillUpChanged()
    return true
end

-- One row per item SkillUp says to buy, over every tracked route (or only the chosen profession's):
--   { itemID, need, have, missing, altHeld, alts, source, price, priceAge, professions }
-- missing has the alts' items taken off when countAlts is on. Returns rows, nil, routes ({ skillLine, name } for
-- every tracked route, for the Professions menu), the chosen skill line, what's covered, and whether the list is from
-- before SkillUp's last change; or nil + why ("loading", "none").
-- `lists` and `only` are for tests: a ShoppingList() result to read instead of asking SkillUp, and a skill line.
function ns.SkillUpRows(lists, only, allSources)
    local testing = lists ~= nil
    local outdated, why = false, nil
    if not testing then
        only = ns.SkillUpChoice()
        lists, outdated, why = ns.SkillUpAsk("ShoppingList")
        if not lists then return nil, why end
    end
    local byItem, order, routes = {}, {}, {}
    local countAlts = ns.DB("countAlts")
    local chosenTracked = false
    for _, route in ipairs(lists) do
        routes[#routes + 1] = { skillLine = route.skillLine, name = route.profession or "?" }
        if route.skillLine == only then chosenTracked = true end
    end
    -- Just tracked, and not in the last answer yet: the chosen profession, or the first one you track.
    if outdated and (#lists == 0 or only and not chosenTracked and not ns.SkillUpPaused()) then
        for _, p in ipairs(ns.SkillUpProfessions(routes)) do
            if p.tracked and (#lists == 0 or p.skillLine == only) then
                routes[#routes + 1] = { skillLine = p.skillLine, name = p.name }
                return nil, "loading", routes, p.skillLine == only and only or nil, nil, true
            end
        end
    end
    if not chosenTracked then only = nil end -- the chosen profession isn't tracked any more: All
    for _, route in ipairs(lists) do
        local left = {} -- what your bags gained and no line of this route has used yet (an item can have two lines)
        for _, item in ipairs((only == nil or route.skillLine == only) and route.items or {}) do
            local id = tonumber(item.itemID)
            -- Every source is read: an item SkillUp plans partly from a limited vendor (one "vendor" line next to its
            -- "auction" line) is bought whole on the AH. Items with no AH line at all (vials, gathered herbs) are
            -- left out below.
            if id then
                local source = item.source or "unknown"
                local ah = SOURCES[source] and true or false
                local r = byItem[id]
                if not r then
                    r = { itemID = id, need = 0, missing = 0, altHeld = 0, alts = {}, source = source,
                        professions = {}, vendorMissing = 0 }
                    byItem[id] = r
                    order[#order + 1] = r
                end
                -- An older list doesn't know what your bags gained since: never ask for more than is still missing.
                local gained = testing and 0 or ns.SkillUpGained(id)
                local have = item.have and item.have + gained
                local want = tonumber(item.missing) or tonumber(item.need) or 0
                local miss = math.max(0, want - (left[id] or gained))
                left[id] = (left[id] or gained) - (want - miss)
                r.need = r.need + (tonumber(item.need) or 0)
                r.missing = r.missing + miss
                if ah then
                    r.ahItem = true
                    if source == "auction" then r.source = "auction" end
                    -- SkillUp's price for the AH line (a vendor line's price is the vendor's)
                    if not r.price and item.price then r.price, r.priceAge = item.price, item.priceAge end
                    if have then r.have = math.max(r.have or 0, have) end
                else
                    if source == "vendor" then r.vendorMissing = r.vendorMissing + miss
                    elseif source == "gather" then r.gatherMissing = (r.gatherMissing or 0) + miss end
                    -- kept for an item with no AH line at all (the skillupAllSources setting)
                    if not r.otherPrice and item.price then r.otherPrice, r.otherAge = item.price, item.priceAge end
                    if have then r.otherHave = math.max(r.otherHave or 0, have) end
                end
                if route.profession then r.professions[route.profession] = true end
                if r.altHeld == 0 then
                    local others = OtherChars(item.alt)
                    r.altHeld = AltTotal(others)
                    for _, a in ipairs(others) do r.alts[#r.alts + 1] = a end
                end
            end
        end
    end
    if not testing then
        for _, r in ipairs(ns.SkillUpRecipeRows(only)) do
            if not byItem[r.itemID] then byItem[r.itemID] = r; order[#order + 1] = r end
        end
    end
    -- An item SkillUp plans only from a vendor or from gathering: listed too unless skillupAllSources is off, priced
    -- (and capped) at SkillUp's vendor or gathering price, so the AH only wins when it's within your margin of that.
    if allSources == nil then allSources = ns.DB("skillupAllSources") end
    for _, r in ipairs(order) do
        if not (r.ahItem or r.recipe) and allSources then
            r.otherOnly = true
            r.price, r.priceAge, r.have = r.otherPrice, r.otherAge, r.otherHave
            -- A vendor sells it anyway (threads, vials): only worth it when the AH is cheaper than the vendor.
            r.vendorOnly = (r.gatherMissing or 0) == 0 and r.vendorMissing > 0
        end
    end
    local rows, covered = {}, { alts = 0, mail = 0 }
    for _, r in ipairs(order) do
      if r.ahItem or r.recipe or r.otherOnly then
        if countAlts then
            local before = r.missing
            r.missing = math.max(0, r.missing - r.altHeld)
            if before > 0 and r.missing == 0 then covered.alts = covered.alts + 1 end
        end
        -- Bought but still in the mail: SkillUp only counts bags and bank.
        r.pending = testing and 0 or ns.SkillUpPending(r.itemID)
        if r.missing > 0 and r.missing <= r.pending then covered.mail = covered.mail + 1 end
        r.missing = math.max(0, r.missing - r.pending)
        if r.missing > 0 then rows[#rows + 1] = r end
      end
    end
    table.sort(rows, function(a, b)
        if (a.price ~= nil) ~= (b.price ~= nil) then return a.price ~= nil end -- priced first
        return (a.price or 0) * a.missing > (b.price or 0) * b.missing
    end)
    return rows, nil, routes, only, covered, outdated
end

local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local RECIPE_CLASS = (Enum and Enum.ItemClass and Enum.ItemClass.Recipe) or 9
local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

-- Recipe scrolls a tracked route plans to buy (its steps that are recipe items), as one-off rows. The page shows
-- them only once the AH lists them. Recipes you already hold are left out.
function ns.SkillUpRecipeRows(only)
    local api, out = ns.SkillUpAPI(), {}
    local seen = {}
    for _, prof in ipairs(ns.SkillUpAsk("Professions", STEPS) or {}) do
        local tracked = true
        if type(api.IsTracked) == "function" and prof.skillLineID then
            local okT, t = pcall(api.IsTracked, prof.skillLineID)
            tracked = okT and t and true or false
        end
        if only and prof.skillLineID ~= only then tracked = false end
        for _, step in ipairs(tracked and prof.steps or {}) do
            local id = tonumber(step.itemID)
            if id and (GetCount(id, true) or 0) > 0 then step.had = true end -- learned later, SkillUp's last answer still has it
            if id and not (seen[id] or step.had) and select(6, GetInstant(id)) == RECIPE_CLASS then
                seen[id] = true
                out[#out + 1] = { itemID = id, need = 1, missing = 1, altHeld = 0, alts = {}, source = "auction",
                    price = tonumber(step.cost), -- (SkillUp calls a scroll a "train" step) professions = { [prof.name or "?"] = true },
                    recipe = true }
            end
        end
    end
    return out
end

-- Bought on the AH but still in the mail, per character: { [itemID] = { n = count, base = bags+bank when bought } }.
-- Cleared as the bag count goes up (the mail taken) or after a week.
-- create: make the tables (only when noting a purchase); reads leave the saved data alone.
local function Pending(create)
    local db = BargainBasementDB
    local me = UnitGUID("player") or "?"
    if not create then return db and db.skillupPending and db.skillupPending[me] or {} end
    db.skillupPending = db.skillupPending or {}
    db.skillupPending[me] = db.skillupPending[me] or {}
    return db.skillupPending[me]
end

function ns.SkillUpNoteBought(itemID, qty)
    local p = Pending(true)
    local e = p[itemID] or { n = 0, base = GetCount(itemID, true) or 0 }
    e.n, e.at = e.n + qty, time()
    p[itemID] = e
    if ns.skillup and ns.skillup.Reload then ns.skillup.Reload() end
end

function ns.SkillUpPending(itemID)
    local e = Pending()[itemID]
    return e and e.n or 0
end

local function Settle()
    local changed, p = false, Pending()
    for itemID, e in pairs(p) do
        local now = GetCount(itemID, true) or 0
        local got = now - e.base
        if got > 0 then e.n, e.base, changed = e.n - got, now, true end
        if e.n <= 0 or time() - (e.at or 0) > 7 * 86400 then p[itemID] = nil; changed = true end
    end
    if changed and ns.skillup and ns.skillup.Reload then ns.skillup.Reload() end
end

local settleQueued = false
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, { "BAG_UPDATE_DELAYED", "PLAYER_ENTERING_WORLD" })
ev:SetScript("OnEvent", function()
    if settleQueued then return end
    settleQueued = true
    C_Timer.After(1, function()
        settleQueued = false
        Settle()
        local su = ns.skillup
        if su and su.page and su.page:IsShown() and su.Reload then su.Reload() end
    end)
end)
