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
local function AltTotal(alt)
    local n = 0
    for _, a in ipairs(type(alt) == "table" and alt or {}) do n = n + (tonumber(a.count) or 0) end
    return n
end

-- One row per item SkillUp says to buy, over every tracked route:
--   { itemID, need, have, missing, altHeld, alts, source, price, priceAge, professions }
-- missing has the alts' items taken off when countAlts is on. Returns rows, or nil + why ("loading", "none").
-- `lists` is for tests: a ShoppingList() result to read instead of asking SkillUp.
function ns.SkillUpRows(lists)
    if not lists then
        local api, why = ns.SkillUpAPI()
        if not api then return nil, why end
        local ok, result, reason = pcall(api.ShoppingList)
        if not ok then return nil, "SkillUp Forever's shopping list failed" end
        if result == nil then return nil, reason or "loading" end
        lists = result
    end
    local byItem, order = {}, {}
    local countAlts = ns.DB("countAlts")
    for _, route in ipairs(lists) do
        for _, item in ipairs(route.items or {}) do
            local id = tonumber(item.itemID)
            if id and SOURCES[item.source or "unknown"] then
                local r = byItem[id]
                if not r then
                    r = { itemID = id, need = 0, have = item.have, missing = 0, altHeld = 0, alts = {},
                        source = item.source or "unknown", price = item.price, priceAge = item.priceAge, professions = {} }
                    byItem[id] = r
                    order[#order + 1] = r
                end
                -- The same item can appear twice (a limited vendor covers part of it): add the rows together.
                r.need = r.need + (tonumber(item.need) or 0)
                r.missing = r.missing + (tonumber(item.missing) or tonumber(item.need) or 0)
                if not r.price and item.price then r.price, r.priceAge = item.price, item.priceAge end
                if item.source == "auction" then r.source = "auction" end
                if route.profession then r.professions[route.profession] = true end
                if r.altHeld == 0 then
                    r.altHeld = AltTotal(item.alt)
                    for _, a in ipairs(type(item.alt) == "table" and item.alt or {}) do r.alts[#r.alts + 1] = a end
                end
            end
        end
    end
    local rows = {}
    for _, r in ipairs(order) do
        if countAlts then r.missing = math.max(0, r.missing - r.altHeld) end
        if r.missing > 0 then rows[#rows + 1] = r end
    end
    table.sort(rows, function(a, b)
        if (a.price ~= nil) ~= (b.price ~= nil) then return a.price ~= nil end -- priced first
        return (a.price or 0) * a.missing > (b.price or 0) * b.missing
    end)
    return rows
end

-- Read again when SkillUp's list changes, at most once a second (ShoppingList re-plans every tracked route).
local subscribed, queued = false, false
function ns.SkillUpWatch(onChange)
    if subscribed then return end
    local api = ns.SkillUpAPI()
    if not (api and type(api.Subscribe) == "function") then return end
    subscribed = true
    pcall(api.Subscribe, function(changes)
        if type(changes) == "table" and not changes.shopping then return end
        if queued then return end
        queued = true
        C_Timer.After(1, function() queued = false; onChange() end)
    end)
end
