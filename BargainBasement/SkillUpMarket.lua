-- SkillUp list: live AH prices for each reagent. One search per item, one at a time, throttled like the gear
-- look-ups; never a browse scan. Most reagents are commodities (priced per unit, bought in any amount); the rest
-- are item auctions (a whole stack per auction, and on Forever buyoutAmount is the price per item).
local ADDON_NAME, ns = ...

local SORT_PRICE  = { { sortOrder = 0, reverseSort = false } } -- Enum.AuctionHouseSortOrder.Price
local SORT_BUYOUT = { { sortOrder = 4, reverseSort = false } } -- Enum.AuctionHouseSortOrder.Buyout
local WAIT = 8 -- seconds before a look-up that got no answer is given up

local market = { byItem = {}, queue = {}, current = nil, token = 0 }
ns.skillupMarket = market

-- The most to pay per unit: SkillUp's price plus the margin (skillupMargin, percent). nil: no price, no cap, or
-- the page is showing prices without your limit (Rescan without limit). An explicit margin ignores that mode.
function ns.SkillUpCap(price, margin)
    if not price then return nil end
    if margin == nil and ns.skillup and ns.skillup.noLimit then return nil end
    margin = tonumber(margin or ns.DB("skillupMargin")) or 10
    return math.floor(price * (1 + math.max(0, margin) / 100) + 0.5)
end

-- A row's limit per unit (nil = none): SkillUp's price + your margin; for an item SkillUp plans only from a vendor,
-- just under the vendor price (the AH must beat the vendor). atLimit: your limit even while the page shows prices
-- without it.
function ns.SkillUpRowCap(r, atLimit)
    if not r.price then return nil end
    if not atLimit and ns.skillup and ns.skillup.noLimit then return nil end
    if r.vendorOnly then return math.max(0, r.price - 1) end
    return ns.SkillUpCap(r.price, atLimit and (tonumber(ns.DB("skillupMargin")) or 10) or nil)
end

-- Walk the listings from the cheapest: how many units of `missing` the ones at or under `cap` cover, and what
-- they cost. `lots` = { { per, qty, stack }, ... } sorted by per; `whole` = an item auction is bought as a whole
-- stack. One item result can group several identical auctions (18 single patterns at one price: qty 18, stack 1),
-- so `whole` takes only as many auctions of `stack` units as `missing` needs (no stack: the result is one auction).
-- Returns { units, cost, avg, under } where under = every unit listed at or under the cap.
function ns.SkillUpCover(lots, missing, cap, whole)
    local units, cost, under = 0, 0, 0
    for _, lot in ipairs(lots) do
        if cap and lot.per > cap then break end
        under = under + lot.qty
        if units < missing then
            local take = math.min(lot.qty, missing - units)
            if whole then
                local stack = math.max(1, lot.stack or lot.qty)
                take = math.min(lot.qty, math.ceil(take / stack) * stack)
            end
            units, cost = units + take, cost + take * lot.per
        end
    end
    return { units = units, cost = cost, avg = units > 0 and math.floor(cost / units + 0.5) or nil, under = under }
end

local function IsCommodity(itemID, key)
    local info = C_AuctionHouse.GetItemKeyInfo and C_AuctionHouse.GetItemKeyInfo(key)
    if info and info.isCommodity ~= nil then return info.isCommodity end
    local stack = select(8, ns.GetItemInfo(itemID))
    return (tonumber(stack) or 1) > 1 -- a guess until the AH answers; the kind of result corrects it
end

local function Refresh() if ns.skillup and ns.skillup.Refresh then ns.skillup.Refresh() end end
local SendNext

local function Done(itemID)
    if market.current == itemID then market.current = nil end
    Refresh()
    SendNext()
end

local function Send(itemID)
    local key = C_AuctionHouse.MakeItemKey(itemID)
    local m = market.byItem[itemID] or {}
    market.byItem[itemID] = m
    if m.isCommodity == nil then m.isCommodity = IsCommodity(itemID, key) end
    market.current, market.token = itemID, market.token + 1
    if m.isCommodity then
        C_AuctionHouse.SendSearchQuery(key, SORT_PRICE, false)
    else
        C_AuctionHouse.SendSearchQuery(key, SORT_BUYOUT, true)
    end
    local token = market.token
    C_Timer.After(WAIT, function()
        if market.token == token and market.current == itemID then
            -- No answer: the commodity guess may have been wrong. Ask once more as the other kind.
            if not m.switched and not ns.demo then
                m.switched, m.isCommodity = true, not m.isCommodity
                ns.Dbg("SkillUp list: no answer for item %d, asking as the other kind", itemID)
                return Send(itemID)
            end
            ns.Dbg("SkillUp list: no answer for item %d", itemID)
            Done(itemID)
        end
    end)
end

function SendNext()
    if ns.demo then -- the tour started during a look-up: the rest waits for the real list to come back
        wipe(market.queue)
        market.active = false
        return
    end
    if market.current or not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then return end
    if not C_AuctionHouse.IsThrottledMessageSystemReady() then
        market.waiting = true -- resumed on AUCTION_HOUSE_THROTTLED_SYSTEM_READY
        return
    end
    local itemID = table.remove(market.queue, 1)
    if itemID then Send(itemID)
    elseif market.active then
        market.active = false
        ns.Log("basic", "SkillUp list: %d reagents priced.", market.asked or 0)
        if ns.SkillUpSharePrices then ns.SkillUpSharePrices() end
    end
end

-- Look up every row's listings (the page opened, or "Check prices").
function ns.SkillUpCheckPrices(rows)
    if ns.DemoBlocked(true) then return end -- the demo's made-up listings stay
    wipe(market.queue)
    for _, r in ipairs(rows or {}) do market.queue[#market.queue + 1] = r.itemID end
    market.active, market.asked = #market.queue > 0, #market.queue
    SendNext()
end

-- Live cost against SkillUp's plan for the same units: diff (copper, + = dearer than planned) and pct, or nil
-- when SkillUp has no price or nothing's buyable.
function ns.SkillUpVsPlan(price, units, cost)
    if not price or price <= 0 or not units or units <= 0 then return nil end
    local planned = price * units
    return cost - planned, (cost - planned) * 100 / planned
end

-- Look up only the rows that have no listings yet (a new reagent, another profession chosen), after the queue.
-- since: listings from before then (an earlier visit) count as none.
function ns.SkillUpCheckNew(rows, since)
    if ns.DemoBlocked(true) then return end
    local queued = {}
    for _, id in ipairs(market.queue) do queued[id] = true end
    if market.current then queued[market.current] = true end
    local added = 0
    for _, r in ipairs(rows or {}) do
        local m = market.byItem[r.itemID]
        if not (m and m.lots and (m.at or 0) >= (since or 0)) and not queued[r.itemID] then
            market.queue[#market.queue + 1] = r.itemID
            queued[r.itemID], added = true, added + 1
        end
    end
    if added > 0 then
        market.active, market.asked = true, (market.asked or 0) + added
        SendNext()
    end
end

-- What a row's missing amount costs from the live listings, or nil before its look-up answered.
-- atLimit: use your limit even while the page shows prices without it (to tell whether it covers the list).
function ns.SkillUpQuote(r, atLimit)
    local m = market.byItem[r.itemID]
    if not (m and m.lots) then return nil end
    local cover = ns.SkillUpCover(m.lots, r.missing, ns.SkillUpRowCap(r, atLimit), not m.isCommodity)
    cover.isCommodity, cover.listed, cover.at = m.isCommodity, m.listed, m.at
    return cover
end

local function OnCommodity(itemID)
    if itemID ~= market.current then return end
    local m = market.byItem[itemID]
    if ns.demo or not m then return Done(itemID) end -- the tour's made-up listings took its place
    m.isCommodity = true
    local lots, listed = {}, 0
    for i = 1, C_AuctionHouse.GetNumCommoditySearchResults(itemID) do
        local r = C_AuctionHouse.GetCommoditySearchResultInfo(itemID, i)
        local qty = r and (r.quantity - (r.numOwnerItems or 0)) or 0
        if qty > 0 then
            lots[#lots + 1] = { per = r.unitPrice, qty = qty }
            listed = listed + qty
        end
    end
    m.lots, m.listed, m.at = lots, listed, GetTime()
    Done(itemID)
end

local function OnItem(itemKey)
    local itemID = itemKey and itemKey.itemID
    if not itemID or itemID ~= market.current then return end
    local m = market.byItem[itemID]
    if ns.demo or not m then return Done(itemID) end -- the tour's made-up listings took its place
    m.isCommodity = false
    local lots, listed = {}, 0
    -- One auction's stack: an item that doesn't stack (a recipe) is one per auction even when the AH groups
    -- several identical auctions into one result. Unknown until the item loads: then the result is one auction.
    local maxStack = tonumber((select(8, ns.GetItemInfo(itemID))))
    for i = 1, C_AuctionHouse.GetNumItemSearchResults(itemKey) do
        local r = C_AuctionHouse.GetItemSearchResultInfo(itemKey, i)
        if r and r.buyoutAmount and r.buyoutAmount > 0 and not r.containsOwnerItem and not r.containsAccountItem then
            local qty = r.quantity or 1
            lots[#lots + 1] = { per = r.buyoutAmount, qty = qty, auctionID = r.auctionID,
                stack = maxStack and maxStack > 0 and math.min(qty, maxStack) or qty }
            listed = listed + (r.quantity or 1)
        end
    end
    table.sort(lots, function(a, b) return a.per < b.per end)
    m.lots, m.listed, m.at = lots, listed, GetTime()
    Done(itemID)
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, { "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED",
    "AUCTION_HOUSE_THROTTLED_SYSTEM_READY", "AUCTION_HOUSE_CLOSED" })
ev:SetScript("OnEvent", function(_, event, a1)
    if event == "COMMODITY_SEARCH_RESULTS_UPDATED" then OnCommodity(a1)
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then OnItem(a1)
    elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        if market.waiting then market.waiting = false; SendNext() end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        wipe(market.queue)
        market.current, market.active = nil, false
    end
end)
