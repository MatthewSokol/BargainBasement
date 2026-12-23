-- Scanning the Auction House for gear at (or near) vendor price, looking up the cheapest listing of each
-- candidate, and buying: ONE click = ONE purchase. Nothing is ever bought automatically.
--
--   1. Browse scan (Scan button), page by page, throttled, in two passes: weapons and armor needing your
--      level or up to levelsBelow under it (up to levelsAhead over it), then every bag (scanBags). A group is a
--      candidate when its lowest buyout per item <= your cap (vendor x mult + plus) and it's in that range.
--   2. Listing look-ups, after the scan, cheapest-to-vendor first (at most maxLookups): the real item link
--      (random suffixes such as "of the Bear" change the stats) and the auction to buy. Items without a
--      suffix are first checked from their base link, so non-upgrades cost no look-up.
--   3. Upgrade check (Upgrade.lua) on that link.
--   4. Buy (Buy.lua): one click on a row's Buy button buys that one auction.
-- Prices: on Forever an item auction's buyoutAmount is per item; a stack costs buyoutAmount x quantity.
local ADDON_NAME, ns = ...
local Dbg = ns.Dbg

local SORT_PRICE  = { { sortOrder = 0, reverseSort = false } } -- Enum.AuctionHouseSortOrder.Price
local SORT_BUYOUT = { { sortOrder = 4, reverseSort = false } } -- Enum.AuctionHouseSortOrder.Buyout
local MAX_PAGES = 300
local PAGE_WAIT, PAGE_RETRIES = 6, 2 -- seconds to wait for a browse page; re-asks before giving up
local ITEM_LOAD_WAIT = 5             -- seconds to wait for item data after the scan before looking up anyway
local LOOKUP_WAIT = 6                -- seconds to wait for one item's listings

local scan = { id = 0, active = false, done = false, pages = 0, groups = 0, pending = 0, retries = 0 }
local items = {}  -- key -> entry (see Consider)
local queue = {}  -- keys waiting for a listing look-up
local look = { key = nil, token = 0, lastKey = nil, active = false, done = 0 }
local buy = { inflight = nil, yieldUntil = 0, lastActivity = 0, count = 0, spent = 0 }
ns.items = items

local function AHOpen() return AuctionHouseFrame and AuctionHouseFrame:IsShown() end
local function Refresh() if ns.QueueRefresh then ns.QueueRefresh() end end

---------------------------------------------------------------------------
-- Candidates
---------------------------------------------------------------------------

-- An entry: key, itemKey, itemID, minPrice (lowest buyout per item), vendor, cap, ratio, name, quality,
-- icon, equipLoc, cheap (minPrice <= cap and wearable in time), listing (nil = not looked up,
-- false = nothing buyable within the cap any more, table = the auction to buy), link, verdict.
local function Consider(e)
    local name, link, quality, _, minLevel, _, _, _, equipLoc, icon, vendor = ns.GetItemInfo(e.itemID)
    if not name then return false end
    e.name, e.quality, e.icon, e.equipLoc, e.vendor = name, quality, icon, equipLoc, vendor
    e.cap = ns.PriceCap(vendor)
    e.ratio = e.cap and e.minPrice / vendor or nil
    e.cheap = e.cap ~= nil and e.minPrice <= e.cap and not ns.LevelBlock(minLevel)
    if ns.IsBag(e.itemID) then
        e.cheap = e.cheap and ns.DB("scanBags") and true or false
    else
        e.cheap = e.cheap and not ns.TooLow(minLevel)
    end
    if e.cheap and not e.verdict and (e.itemKey.itemSuffix or 0) == 0 then
        -- No random suffix: the base link has the real stats, so the upgrade check can run now.
        e.link = e.link or link
        e.verdict = ns.CheckItem(e.link)
    end
    return true
end

local function ProcessBrowseResults()
    if not scan.active then return end
    local id = scan.id
    scan.gotResults, scan.awaitingPage = true, false
    local t0 = ns.LagNow()
    local results = C_AuctionHouse.GetBrowseResults() or {}
    ns.Trace("browse results: %d groups, page %d, full=%s", #results, scan.pages, tostring(C_AuctionHouse.HasFullBrowseResults()))
    for _, r in ipairs(results) do
        local k = r.itemKey
        if k and k.itemID and r.minPrice and r.minPrice > 0 and (ns.IsGear(k.itemID) or (ns.DB("scanBags") and ns.IsBag(k.itemID))) then
            local key = ns.KeyString(k)
            local e = items[key]
            if not e then
                e = { key = key, itemKey = k, itemID = k.itemID }
                items[key] = e
            end
            if e.seen ~= id then scan.groups = scan.groups + 1 end
            e.seen = id
            if e.minPrice ~= r.minPrice then
                e.minPrice, e.listing = r.minPrice, nil -- price moved: look the listing up again
                if not Consider(e) then
                    scan.pending = scan.pending + 1
                    Item:CreateFromItemID(k.itemID):ContinueOnItemLoad(function()
                        if id ~= scan.id then return end
                        scan.pending = scan.pending - 1
                        Consider(e)
                        Refresh()
                    end)
                end
            end
        end
    end
    ns.LagCount("browsePage", 1)
    ns.LagWorst("page", ns.LagNow() - t0)
end

---------------------------------------------------------------------------
-- Listing look-ups
---------------------------------------------------------------------------

local SendNextLookup

local function BuildQueue()
    wipe(queue)
    local list = {}
    for _, e in pairs(items) do
        local v = e.verdict
        local skip = v and (v.status == "no" or v.status == "unusable") and not ns.DB("showAll")
        if e.cheap and e.listing == nil and not skip then list[#list + 1] = e end
    end
    table.sort(list, function(a, b) return (a.ratio or 99) < (b.ratio or 99) end)
    local max = math.max(1, tonumber(ns.DB("maxLookups")) or 60)
    for i = 1, math.min(#list, max) do queue[#queue + 1] = list[i].key end
    look.active, look.done, look.total = #queue > 0, 0, #queue
    Dbg("listing look-ups: %d of %d candidates", #queue, #list)
end

local function SendLookup(e)
    look.key, look.token = e.key, look.token + 1
    look.lastKey = e.key
    ns.LagCount("lookup", 1)
    ns.Trace("look-up: %s", e.name or e.key)
    C_AuctionHouse.SendSearchQuery(e.itemKey, SORT_BUYOUT, true)
    local token = look.token
    C_Timer.After(LOOKUP_WAIT, function()
        if look.token ~= token or not look.key then return end
        Dbg("look-up timed out: %s", e.name or e.key)
        look.key = nil
        SendNextLookup()
    end)
end

function SendNextLookup()
    if look.key or not AHOpen() then return end
    if buy.inflight or GetTime() < buy.yieldUntil then
        C_Timer.After(1, SendNextLookup)
        return
    end
    if not C_AuctionHouse.IsThrottledMessageSystemReady() then
        look.waitingThrottle = true
        return -- resumed on AUCTION_HOUSE_THROTTLED_SYSTEM_READY
    end
    local key = table.remove(queue, 1)
    while key and not items[key] do key = table.remove(queue, 1) end
    if not key then
        if look.active then
            look.active = false
            scan.lookupsDoneAt = GetTime()
            if ns.Journal then ns.Journal("acc-lookups", true, look.done .. "/" .. (look.total or 0)) end
            ns.Log("basic", "Scan done: %d groups, %d listings checked, %d listed.", scan.groups, look.done, #ns.Results())
            ns.LagMark("look-ups done %d/%d", look.done, look.total or 0)
        end
        Refresh()
        return
    end
    SendLookup(items[key])
end

local function ProcessItemResults(itemKey)
    local key = ns.KeyString(itemKey)
    local e = items[key]
    if not e or key ~= look.lastKey then return end -- someone else's search
    local best
    for i = 1, C_AuctionHouse.GetNumItemSearchResults(itemKey) do
        local r = C_AuctionHouse.GetItemSearchResultInfo(itemKey, i)
        if r and r.buyoutAmount and r.buyoutAmount > 0 and not r.containsOwnerItem and not r.containsAccountItem
            and (not best or r.buyoutAmount < best.per) then
            best = { auctionID = r.auctionID, per = r.buyoutAmount, qty = r.quantity or 1, link = r.itemLink }
        end
    end
    if best and e.cap and best.per <= e.cap then
        best.cost, best.at = best.per * best.qty, GetTime()
        e.listing = best
        if best.link and best.link ~= e.link then
            e.link = best.link
            e.verdict = ns.CheckItem(e.link)
        end
    else
        e.listing = false -- sold, or nothing left within the cap
    end
    if look.key == key then
        look.key = nil
        look.done = look.done + 1
        SendNextLookup()
    end
    Refresh()
end

-- Settings changed (cap, levels ahead): judge the tracked groups again. Listings ruled out by the old
-- cap get looked up on the next scan.
function ns.Reconsider()
    for _, e in pairs(items) do
        if e.minPrice and Consider(e) and e.listing == false then e.listing = nil end
    end
    Refresh()
end

-- Ask again for verdicts that were waiting on item or upgrade data.
local function Recheck(all, bagsOnly, why)
    local changed, n, t0 = false, 0, ns.LagNow()
    ns.LagAskReset()
    for _, e in pairs(items) do
        local v = e.verdict
        if e.link and v and (all or v.status == "pending") and not (bagsOnly and v.by ~= "bags") then
            e.tries = (e.tries or 0) + 1
            if all or e.tries <= 20 then
                e.verdict = ns.CheckItem(e.link)
                changed, n = true, n + 1
            elseif v.status == "pending" then
                v.status, v.why = "no", "no verdict" -- gave up asking; shown with /basement all
                changed = true
            end
        end
    end
    if n > 0 then
        ns.LagCount("check", n)
        local ms = ns.LagNow() - t0
        if ns.LagWorst("recheck", ms) then
            local ask, slowest = ns.LagAskData()
            local pass, asks, split = ns.LagRecheckText(why, n, ms, slowest, ask)
            ns.LagWorstNote("recheck", ms, split)
            ns.LagMark("%s", pass)
            ns.LagMark("%s", asks)
        end
    end
    if changed then Refresh() end
end
ns.Recheck = Recheck

---------------------------------------------------------------------------
-- Browse scan
---------------------------------------------------------------------------

local function AfterScan(force)
    if not scan.done or scan.lookupsBuilt then return end
    if scan.pending > 0 and not force then return end
    scan.lookupsBuilt = true
    for key, e in pairs(items) do
        if e.seen ~= scan.id and not scan.interrupted then items[key] = nil end -- gone from the AH
    end
    BuildQueue()
    if ns.Journal then ns.Journal("acc-scan", not scan.interrupted, scan.groups .. " groups, " .. scan.pages .. " pages") end
    SendNextLookup()
    Refresh()
end

local function FinishScan(why)
    scan.done = true
    if why then ns.Print(why) end
    ns.LagMark("scan done: %d pages, %d groups", scan.pages, scan.groups)
    local id = scan.id
    AfterScan()
    C_Timer.After(ITEM_LOAD_WAIT, function() if scan.id == id then AfterScan(true) end end)
    Refresh()
end

local function RequestMoreBrowse(isRetry)
    if not scan.active or scan.done then return end
    if scan.awaitingPage and not isRetry then return end
    if buy.inflight or GetTime() < buy.yieldUntil or not C_AuctionHouse.IsThrottledMessageSystemReady() then
        scan.waitingThrottle = true
        local id = scan.id
        C_Timer.After(1, function()
            if scan.id == id and scan.waitingThrottle then scan.waitingThrottle = false; RequestMoreBrowse(isRetry) end
        end)
        return
    end
    scan.waitingThrottle = false
    if not isRetry then scan.pages, scan.retries = scan.pages + 1, 0 end
    scan.awaitingPage = true
    scan.pageToken = (scan.pageToken or 0) + 1
    ns.Trace("requesting browse page %d%s", scan.pages, isRetry and " (retry)" or "")
    C_AuctionHouse.RequestMoreBrowseResults()
    local token, id = scan.pageToken, scan.id
    C_Timer.After(PAGE_WAIT, function()
        if scan.id ~= id or scan.pageToken ~= token or not scan.awaitingPage or scan.done then return end
        if scan.retries < PAGE_RETRIES then
            scan.retries = scan.retries + 1
            RequestMoreBrowse(true)
        else
            scan.awaitingPage, scan.interrupted = false, true
            FinishScan("The AH stopped sending results - showing what was found.")
        end
    end)
end

local SendPass

-- The bag pass waits for the AH's throttle (and a purchase), then gives up if no answer comes.
local function StartBagPass()
    local id = scan.id
    scan.pass = "bags-wait"
    if buy.inflight or GetTime() < buy.yieldUntil or not C_AuctionHouse.IsThrottledMessageSystemReady() then
        C_Timer.After(1, function() if scan.id == id and not scan.done and AHOpen() then StartBagPass() end end)
        return
    end
    SendPass("bags")
    C_Timer.After(PAGE_WAIT * 2, function()
        if scan.id == id and not scan.done and scan.pass == "bags" and not scan.bagResults then
            scan.interrupted = true
            FinishScan("No answer to the bag search - showing what was found.")
        end
    end)
end

local function OnBrowseResults()
    if not scan.active or scan.done or scan.pass == "bags-wait" then return end
    if scan.pass == "bags" then scan.bagResults = true end
    ProcessBrowseResults()
    if C_AuctionHouse.HasFullBrowseResults() then
        if scan.pass == "gear" and ns.DB("scanBags") then StartBagPass() else FinishScan() end
    elseif scan.pages >= MAX_PAGES then
        FinishScan("Stopped after " .. MAX_PAGES .. " pages.")
    else
        RequestMoreBrowse()
    end
    Refresh()
end

-- Pass "gear": weapons and armor in your level range (the AH filters by required level).
-- Pass "bags": every container, any level.
local function PassQuery(pass)
    local C = Enum and Enum.ItemClass
    local q = { searchString = "", sorts = SORT_PRICE, filters = {} }
    if pass == "bags" then
        q.itemClassFilters = { { classID = C and C.Container or 1 } }
    else
        q.itemClassFilters = { { classID = C and C.Weapon or 2 }, { classID = C and C.Armor or 4 } }
        local level = UnitLevel("player")
        q.minLevel = ns.LevelFloor(level)
        q.maxLevel = level + math.max(0, tonumber(ns.DB("levelsAhead")) or 0)
    end
    return q
end

-- Sends one pass's browse query. Returns false + the error when the client refused the first pass.
function SendPass(pass)
    scan.pass, scan.awaitingPage = pass, false
    local q = PassQuery(pass)
    if pass == "gear" then
        ns.Log("basic", "Scanning gear for levels %s-%s%s.", tostring(q.minLevel or "any"), tostring(q.maxLevel or "any"),
            ns.DB("scanBags") and ", then bags" or "")
    else
        ns.Log("basic", "Scanning bags.")
    end
    scan.ownSearch = true
    local ok, err = pcall(C_AuctionHouse.SendBrowseQuery, q)
    if not ok and pass == "gear" then
        Dbg("browse query with filters failed (%s); scanning everything", tostring(err))
        scan.pass = "all" -- one unfiltered pass covers bags too
        ok, err = pcall(C_AuctionHouse.SendBrowseQuery, { searchString = "", sorts = SORT_PRICE, filters = {}, itemClassFilters = {} })
    end
    scan.ownSearch = false
    if not ok and pass == "bags" then FinishScan("Bag search failed: " .. tostring(err)) return true end
    return ok, err
end

function ns.StartScan(auto)
    if ns.DemoBlocked(auto) then return end -- Repeat's scans pause quietly
    if not AHOpen() then ns.Print("Open the Auction House first.") return end
    local provider, why = ns.Provider()
    if not provider and not auto then
        ns.Print("|cffffcc00No upgrade check:|r " .. why .. ". Listing every wearable item under your cap, unchecked.")
    end
    scan.id = scan.id + 1
    scan.active, scan.done, scan.lookupsBuilt, scan.interrupted, scan.byOther = true, false, false, false, false
    scan.pages, scan.groups, scan.pending, scan.retries, scan.gotResults = 0, 0, 0, 0, false
    scan.awaitingPage, scan.waitingThrottle, scan.lookupsDoneAt, scan.bagResults = false, false, nil, false
    scan.startedAt = GetTime()
    ns.LagMark("scan started")
    wipe(queue)
    look.key, look.active = nil, false
    ns.Dbg("scan %d: cap %s, provider %s", scan.id, ns.CapText(), tostring(provider))
    local ok, err = SendPass("gear")
    if not ok then
        scan.active = false
        ns.Print("Search failed: " .. tostring(err))
    end
    Refresh()
end

-- Another browse search (Blizzard's UI, another addon) replaces the results: keep what was found.
local function OnOtherSearch()
    if scan.ownSearch or not scan.active or scan.done or not scan.gotResults then return end
    Dbg("another browse search ran")
    scan.interrupted, scan.byOther = true, true -- not repeated by continual scanning
    FinishScan("Scan interrupted by another search - showing what was found.")
end

-- Shared with Buy.lua.
ns.scanParts = { items = items, queue = queue, look = look, buy = buy, SendLookup = SendLookup, Refresh = Refresh }

---------------------------------------------------------------------------
-- Continual scanning (the Repeat box): once a scan and its look-ups are finished, wait contScanWait
-- seconds, then scan again. It only ever scans; buying stays one click per purchase. It stops after
-- contScanIdle minutes without you (no mouse movement, no Buy), when the AH closes, or after another
-- search interrupted it.
---------------------------------------------------------------------------

local repeatIdle, lastInput, lastX, lastY = false, GetTime(), nil, nil

function ns.SetRepeat(on)
    BargainBasementDB.contScan = on and true or false
    if on then repeatIdle, lastInput, scan.byOther = false, GetTime(), false end
end

local function RepeatDue()
    if not ns.DB("contScan") or repeatIdle or scan.byOther then return nil end
    if not (scan.active and scan.done and scan.lookupsBuilt and not look.active and not look.key) then return nil end
    if buy.inflight or not AHOpen() or not (ns.ui and ns.ui.panel and ns.ui.panel:IsVisible()) then return nil end
    local from = math.max(scan.lookupsDoneAt or GetTime(), buy.lastActivity or 0)
    scan.lookupsDoneAt = scan.lookupsDoneAt or from
    return math.max(0, from + math.max(5, tonumber(ns.DB("contScanWait")) or 60) - GetTime())
end
ns.RepeatDue = RepeatDue

C_Timer.NewTicker(0.5, function()
    local x, y = GetCursorPosition()
    if x ~= lastX or y ~= lastY then lastX, lastY, lastInput = x, y, GetTime() end
    if buy.lastActivity > lastInput then lastInput = buy.lastActivity end
    if ns.DB("contScan") and not repeatIdle and AHOpen() then
        local mins = math.max(1, tonumber(ns.DB("contScanIdle")) or 30)
        if GetTime() - lastInput >= mins * 60 then
            repeatIdle = true
            ns.Print(string.format("Continual scanning stopped: no mouse movement or Buy for %d minutes. Tick Repeat to start it again.", mins))
            if ns.Journal then ns.Journal("acc-repeat-idle", true, mins .. " min") end
            Refresh()
        end
    end
    local left = RepeatDue()
    if ns.ui and ns.ui.UpdateRepeat then ns.ui.UpdateRepeat(left, repeatIdle) end
    if left and left <= 0 then
        ns.Log("basic", "Repeat: scanning again.")
        if ns.Journal then ns.Journal("acc-repeat", true) end
        ns.StartScan(true)
    end
end)

---------------------------------------------------------------------------
-- Results and state
---------------------------------------------------------------------------

-- Rows to show: upgrades (or unchecked, without an upgrade addon) at or under the cap; with showAll also
-- the rest. Not a slot bought this AH visit. Best value first (Value.lua).
function ns.Results()
    local out, showAll = {}, ns.DB("showAll")
    for _, e in pairs(items) do
        local s = e.verdict and e.verdict.status
        if e.cheap and e.listing ~= false and s and not ns.SlotBought(e)
            and (s == "upgrade" or s == "unchecked" or (showAll and s ~= "unusable") or (s == "pending" and e.listing)) then
            out[#out + 1] = e
        end
    end
    table.sort(out, ns.ValueLess) -- best value first (Value.lua)
    return out
end

function ns.State()
    local n = 0
    for _ in pairs(items) do n = n + 1 end
    return {
        scanActive = scan.active, scanDone = scan.done, pages = scan.pages, groups = scan.groups, tracked = n, pass = scan.pass,
        pendingItems = scan.pending, lookupsLeft = #queue + (look.key and 1 or 0), lookupsDone = look.done,
        lookupsTotal = look.total or 0, interrupted = scan.interrupted, buying = buy.inflight ~= nil,
        bought = buy.count, spent = buy.spent, repeatOn = ns.DB("contScan") and not repeatIdle,
    }
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, {
    "ADDON_LOADED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
    "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
    "AUCTION_HOUSE_THROTTLED_SYSTEM_READY", "ITEM_SEARCH_RESULTS_UPDATED",
    "GET_ITEM_INFO_RECEIVED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "BAG_UPDATE",
})

-- One queued recheck at a time; a wider request joins the queued one.
local rq = nil
local function QueueRecheck(all, delay, bagsOnly, why)
    if rq then
        rq.all, rq.bagsOnly = rq.all or all, rq.bagsOnly and bagsOnly
        if why and not rq.why:find(why, 1, true) then rq.why = rq.why .. "+" .. why end -- LagLens marks
        return
    end
    rq = { all = all, bagsOnly = bagsOnly, why = why or "other" }
    C_Timer.After(delay or 1, function() local r = rq; rq = nil; Recheck(r.all, r.bagsOnly, r.why) end)
end

-- For LagLens (LagReport.lua): only values already kept, no loop over the items.
function ns.LagState()
    return {
        scanning = scan.active and not scan.done, pages = scan.pages, groups = scan.groups, itemsLoading = scan.pending,
        lookupsLeft = #queue + (look.key and 1 or 0), lookupsDone = look.done, buying = buy.inflight ~= nil,
        recheckQueued = rq and rq.why or nil,
    }
end

local hooked = false
ev:SetScript("OnEvent", function(_, event, ...)
    local a1 = ...
    if event == "ADDON_LOADED" then
        if a1 == ADDON_NAME then
            local fresh = BargainBasementDB == nil
            ns.freshInstall = fresh -- WhatsNew.lua: the Welcome popup
            BargainBasementDB = BargainBasementDB or {}
            ns.UpgradeChatLog(BargainBasementDB, ns.IsDevBuild(), fresh)
        end
        -- FLB's change callback, once its API exists (it may load after us).
        ns.HookProviders(function() if next(items) then QueueRecheck(true, 1, nil, "prov") end end)
        -- Blizzard's AH frame runs every search it makes through this method (as VendorFlip relies on).
        if not hooked and AuctionHouseFrame and AuctionHouseFrame.SendBrowseQuery then
            hooked = true
            hooksecurefunc(AuctionHouseFrame, "SendBrowseQuery", OnOtherSearch)
        end
    elseif event == "AUCTION_HOUSE_SHOW" then
        repeatIdle, lastInput = false, GetTime()
        buy.count, buy.spent = 0, 0
    elseif event == "AUCTION_HOUSE_CLOSED" then
        scan.active, scan.done = false, false
        wipe(queue); wipe(items)
        look.key, look.active, look.lastKey = nil, false, nil
        buy.inflight = nil
        Refresh()
    elseif event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" then
        OnBrowseResults()
    elseif event == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then
        if scan.waitingThrottle then scan.waitingThrottle = false; RequestMoreBrowse() end
        if look.waitingThrottle then look.waitingThrottle = false; SendNextLookup() end
    elseif event == "ITEM_SEARCH_RESULTS_UPDATED" then
        ProcessItemResults(a1)
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        QueueRecheck(false, 0.5, nil, "info")
    elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "PLAYER_LEVEL_UP" then
        QueueRecheck(true, 1.5, nil, "equip") -- what counts as an upgrade just changed
    elseif event == "BAG_UPDATE" then
        if next(items) then QueueRecheck(true, 2, true, "bag") end -- a bag may have been swapped
    end
end)

-- Pending verdicts (item stats still loading, Pawn starting) are asked again every second for a while.
C_Timer.NewTicker(1, function() if next(items) then Recheck(false, nil, "tick") end end)
