-- The demo tour's steps and made-up data (the engine is Demo.lua). One step per main feature, in the README's
-- order. The listings below are made up: real items (game data) at invented prices and upgrade sizes, fed
-- through the real result list, sort, columns and SkillUp rows. Nothing here can be bought (ns.DemoBlocked).
local ADDON_NAME, ns = ...

local function AHOpen() return AuctionHouseFrame and AuctionHouseFrame:IsShown() end
local function Frame(name) return function() return _G[name] end end
local function HideOptions() if BargainBasementOptionsFrame then BargainBasementOptionsFrame:Hide() end end

-- A page: beside the AH when the tour runs there, else on its own (any character, anywhere: screenshots too).
local function ShowPage(list)
    return function()
        HideOptions()
        ns.demo.list = list or "gear"
        if AHOpen() then
            ns.CreateTab()
            ns.ShowTab()
        else
            if _G.BargainBasementSkillUpFrame then _G.BargainBasementSkillUpFrame:Hide() end
            ns.EnsurePanel():Show()
        end
        ns.DemoMark(_G.BargainBasementFrame)
        ns.QueueRefresh()
    end
end

-- itemID, name (until the item loads), AH price as a share of its vendor price, vendor price if unknown, verdict.
-- Real items (game data) the player never needs to have; prices and upgrade sizes are made up.
local LISTS = {
    gear = {
        { 2583, "Woolen Boots", 0.9, 180, { status = "upgrade", pct = 8.5 } },        -- under vendor price: free
        { 14119, "Aboriginal Loincloth", 0.98, 380, { status = "upgrade", pct = 6.0 } },
        { 3310, "Barbaric Cloth Vest", 1.2, 210, { status = "upgrade", empty = true } },
        { 6540, "Willow Pants", 1.3, 160, { status = "upgrade", pct = 14.2 } },
        { 6378, "Seer's Cape", 1.15, 292, { status = "upgrade", pct = 27.3 } },
        { 6528, "Spellbinder Robe", 1.12, 358, { status = "upgrade", pct = 16.8 } },
        { 7441, "Sentinel Cap", 1.45, 900, { status = "upgrade", pct = 11.0, ahead = 1 } },
        { 14364, "Mystic's Slippers", 1.06, 324, { status = "upgrade", pct = 5.2 } },
        { 15945, "Runic Stave", 1.0, 837, { status = "upgrade", pct = 3.4 } },
        { 4699, "Seer's Belt", 1.44, 221, { status = "upgrade", pct = 4.4 } },
        { 2984, "Seer's Gloves", 1.48, 215, { status = "upgrade", pct = 3.9 } },
        { 2482, "Inferior Tomahawk", 1.1, 120, { status = "upgrade", pct = 4.1 } },
        { 4245, "Small Silk Pack", 1.04, 2000, { status = "upgrade", slots = 4 } },
        { 4238, "Linen Bag", 1.0, 250, { status = "upgrade", slots = 2 } },
    },
    bags = {
        { 5573, "Green Leather Bag", 0.99, 875, { status = "upgrade", slots = 2 } },
        { 5574, "White Leather Bag", 0.99, 875, { status = "upgrade", slots = 2 } },
        { 856, "Blue Leather Bag", 0.99, 875, { status = "upgrade", slots = 2 } },
        { 5575, "Large Green Sack", 0.99, 2500, { status = "upgrade", slots = 4 } },
        { 5576, "Large Brown Sack", 1.0, 2500, { status = "upgrade", slots = 4 } },
        { 2657, "Red Leather Bag", 1.03, 875, { status = "upgrade", slots = 2 } },
        { 4245, "Small Silk Pack", 1.04, 2000, { status = "upgrade", slots = 4 } },
        { 4240, "Woolen Bag", 1.15, 300, { status = "upgrade", slots = 2 } },
        { 4498, "Brown Leather Satchel", 1.12, 625, { status = "upgrade", slots = 2 } },
        { 5762, "Red Linen Bag", 1.32, 250, { status = "upgrade", slots = 2 } },
        { 857, "Large Red Sack", 1.08, 2500, { status = "upgrade", slots = 4 } },
        { 804, "Large Blue Sack", 1.1, 2500, { status = "upgrade", slots = 4 } },
        { 1725, "Large Knapsack", 1.4, 5000, { status = "upgrade", slots = 6 } },
        { 5765, "Black Silk Pack", 1.5, 4000, { status = "upgrade", slots = 6 } },
    },
}

-- Built on each call, so names and icons fill in as the items load. No item link: a row's tooltip is built by
-- ns.DemoItemTooltip, never from the real item (other addons add your own data to item tooltips).
local function Results()
    local list = LISTS[ns.demo and ns.demo.list or "gear"] or LISTS.gear
    local out = {}
    for _, g in ipairs(list) do
        local id = g[1]
        local name, _, quality, _, _, _, _, _, _, _, vendor = ns.GetItemInfo(id)
        local _, _, _, equipLoc, icon = ns.GetItemInfoInstant(id)
        vendor = (vendor and vendor > 0) and vendor or g[4]
        local per = math.floor(vendor * g[3])
        local v = ns.DemoCopy(g[5])
        if v.ahead then v.needLevel, v.ahead = UnitLevel("player") + v.ahead, nil end
        out[#out + 1] = { key = "demo:" .. id, itemID = id, name = name or g[2], quality = quality or (v.slots and 1 or 2),
            icon = icon, equipLoc = equipLoc, vendor = vendor, minPrice = per, cheap = true, verdict = v,
            cap = ns.PriceCap(vendor), ratio = g[3], listing = { per = per, cost = per, at = GetTime() + 86400 },
            demoTip = { equipLoc and _G[equipLoc] or nil, "Sells to a vendor for " .. ns.Money(vendor) } }
    end
    table.sort(out, ns.ValueLess)
    return out
end
ns.DemoResults = Results

-- A demo row's tooltip: name, slot, vendor price and the made-up verdict, all as plain text.
function ns.DemoItemTooltip(tip, owner, e)
    if owner then tip:SetOwner(owner, "ANCHOR_LEFT") end
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality or 1]
    tip:SetText(ns.RowName(e), c and c.r or 1, c and c.g or 1, c and c.b or 1)
    for _, line in ipairs(e.demoTip or {}) do tip:AddLine(line, 1, 1, 1, true) end
    tip:AddLine("Bargain Basement: " .. ns.UpgradeText(e.verdict) .. " (a made-up demo listing)", 0.6, 0.87, 0.67, true)
    tip:Show()
end

local function GearState()
    local n = #Results()
    return { scanActive = true, scanDone = true, pages = 14, groups = 362, tracked = n, pendingItems = 0,
        lookupsLeft = 0, lookupsDone = 41, lookupsTotal = 41, buying = false, bought = 0, spent = 0 }
end

-- SkillUp: a Leatherworking route in the shape SkillUp Forever's API returns, and its AH listings.
local SKILLUP = { { profession = "Leatherworking", skillLine = 165, items = {
    { itemID = 2318, need = 40, missing = 40, source = "auction", price = 45 },   -- Light Leather: under plan
    { itemID = 2319, need = 30, missing = 30, source = "auction", price = 90 },   -- Medium Leather: 10 of 30
    { itemID = 4231, need = 5, missing = 5, source = "auction", price = 400 },    -- Cured Light Hide: dearer
    { itemID = 4234, need = 12, missing = 12, source = "auction", price = 250 },  -- Heavy Leather: over the cap
    { itemID = 2321, need = 20, missing = 20, source = "vendor", price = 100 },   -- Fine Thread: the AH beats the vendor
} } }
local RECIPE = { itemID = 13287, need = 1, missing = 1, altHeld = 0, alts = {}, source = "auction", price = 177776,
    professions = { Leatherworking = true }, recipe = true, pending = 0, vendorMissing = 0 }
local LOTS = {
    [2318] = { true, { 38, 25 }, { 44, 30 } },
    [2319] = { true, { 95, 10 }, { 130, 50 } },
    [4231] = { true, { 430, 8 } },
    [4234] = { true, { 310, 40 } },
    [2321] = { true, { 90, 60 } },             -- under the vendor price, so it shows (#33)
    [13287] = { false, { 177776, 18, 1 } }, -- 18 single auctions in one AH result
}

local function Market()
    local byItem = {}
    for id, l in pairs(LOTS) do
        local m = { isCommodity = l[1], lots = {}, listed = 0, at = GetTime() }
        for i = 2, #l do
            m.lots[#m.lots + 1] = { per = l[i][1], qty = l[i][2], stack = l[i][3], auctionID = not l[1] and 0 or nil }
            m.listed = m.listed + l[i][2]
        end
        byItem[id] = m
    end
    return byItem
end

-- The made-up route through the real SkillUpRows (SkillUp.lua loads first), plus a recipe row.
local realSkillUpRows = ns.SkillUpRows
function ns.DemoSkillUpRows()
    local rows, why, routes, only, covered = realSkillUpRows(SKILLUP, nil, true)
    if rows then rows[#rows + 1] = ns.DemoCopy(RECIPE) end
    return rows, why, routes, only, covered
end

-- Called by StartDemo: every data source the frames read is swapped for the made-up one.
function ns.DemoStage()
    ns.DemoSwap(ns, "Results", Results)
    ns.DemoSwap(ns, "State", GearState)
    ns.DemoSwap(ns, "SkillUpRows", ns.DemoSkillUpRows)
    if ns.skillupMarket then ns.DemoSwap(ns.skillupMarket, "byItem", Market()) end
    for id in pairs(LOTS) do if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end end
    for _, list in pairs(LISTS) do -- every made-up list (gear, bags): their item names and icons load in time
        for _, g in ipairs(list) do if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(g[1]) end end
    end
    ns.demo.onEnd = { function()
        HideOptions()
        -- pages shown on their own (no AH) close with the tour
        for _, f in ipairs({ _G.BargainBasementFrame, _G.BargainBasementSkillUpFrame }) do
            if f and f:GetParent() ~= AuctionHouseFrame then f:Hide() end
        end
        local su = ns.skillup
        if su and su.page and su.page:IsShown() and su.Reload then su.Reload(true) -- real prices again
        elseif su then su.list, su.shown = {}, nil end -- hidden: drop the made-up rows; OnShow reloads
    end }
end

local function SkillUpThere() return ns.SkillUpAPI and ns.SkillUpAPI() and true or false end

local function ShowSkillUpPage()
    HideOptions()
    if not SkillUpThere() then return end
    if AHOpen() then
        local shown = _G.BargainBasementSkillUpFrame and _G.BargainBasementSkillUpFrame:IsShown()
        ns.ShowSkillUp()
        if shown then ns.skillup.Reload(true) end -- open since before the tour: its real rows go
    else
        if _G.BargainBasementFrame then _G.BargainBasementFrame:Hide() end
        ns.EnsureSkillUpPage():Show()
    end
    ns.DemoMark(_G.BargainBasementSkillUpFrame)
end

-- Every step works on any character, anywhere: beside the AH when the tour starts there, on its own otherwise.
ns.DEMO_STEPS = {
    { key = "intro",
        enter = function()
            HideOptions()
            for _, f in ipairs({ _G.BargainBasementFrame, _G.BargainBasementSkillUpFrame }) do
                if f and f:GetParent() ~= AuctionHouseFrame then f:Hide() end
            end
        end,
        lines = function()
            return { "Bargain Basement finds gear upgrades on the Auction House listed at or near vendor price.",
                "Everything in this tour is made up, and nothing can be bought.",
                AHOpen() and "Click Next." or "Its pages open beside the AH; the tour shows them here. Click Next." }
        end },
    { key = "results", frame = Frame("BargainBasementFrame"), enter = ShowPage("gear"),
        lines = { "The Bargain Basement page: its icon on the AH's right edge opens it, Scan fills it.",
            "Weapons and armor from 5 levels below you to 1 above, priced at most 1.5x vendor. Hover a row for its item.",
            "Best value first: free upgrades (green Net cost) on top, then the most Upgrade % per copper." } },
    { key = "bags", frame = Frame("BargainBasementFrame"), enter = ShowPage("bags"),
        lines = { "Tick Bags (or /basement bags) and every bag on the AH is judged too, at any level.",
            "+4 slots: four more than your smallest bag. Cheapest per extra slot first." } },
    { key = "buy", frame = Frame("BargainBasementFrame"), enter = ShowPage("gear"),
        lines = { "Each press buys one listing: a row's Buy, Buy top at the bottom, a key binding or /click BargainBasementBuyButton.",
            "Check instead of Buy: that press re-checks the price, the next one buys.",
            "Bought one? That slot's other rows hide until the AH opens again." } },
    { key = "source", frame = Frame("BargainBasementFrame"), enter = ShowPage("gear"),
        lines = { "Top right: who judges upgrades (ItemTree, Pawn, LootOptimizer Forever or Forever Leveling BiS).",
            "Spec, below it: Auto follows your talents, or pick the spec to shop for." } },
    { key = "options", frame = Frame("BargainBasementOptionsFrame"),
        enter = function()
            ns.OpenOptions("demo")
            ns.DemoMark(BargainBasementOptionsFrame, "TOPLEFT", 12, -30)
        end,
        lines = { "Options (the cog, or /basement config): the price cap, gear levels, bags, Repeat and chat logging.",
            "Repeat scans again by itself while the page is open; it only scans, never buys.",
            "In the demo, changes here aren't kept." } },
    { key = "skillup", frame = function() return SkillUpThere() and _G.BargainBasementSkillUpFrame or nil end,
        enter = ShowSkillUpPage,
        lines = function()
            if not SkillUpThere() then
                return { "With SkillUp Forever installed, a second side tab shops for the reagents your tracked routes still need, at live AH prices under your limit." }
            end
            return { "SkillUp list: the reagents your tracked SkillUp routes still need, at AH prices up to SkillUp's price + 10% (\"10 of 30\" when the cheap ones run out).",
                "vs plan: red when dearer than SkillUp planned, green when cheaper.",
                "A reagent sold in any amount takes two clicks: the AH's price, then Confirm." }
        end },
    { key = "done",
        enter = HideOptions,
        lines = { "That's the tour. For real: open the Auction House, click the Bargain Basement icon on its right edge, then Scan.",
            "/basement demo replays the tour; /basement help lists every command." } },
}
