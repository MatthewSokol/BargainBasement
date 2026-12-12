-- The demo tour's steps and made-up data (the engine is Demo.lua). One step per main feature, in the README's
-- order. The listings below are made up: real items (game data) at invented prices and upgrade sizes, fed
-- through the real result list, sort, columns and SkillUp rows. Nothing here can be bought (ns.DemoBlocked).
local ADDON_NAME, ns = ...

local function AHOpen() return AuctionHouseFrame and AuctionHouseFrame:IsShown() end
local function Frame(name) return function() return _G[name] end end
local function HideOptions() if BargainBasementOptionsFrame then BargainBasementOptionsFrame:Hide() end end
local function ShowPage()
    HideOptions()
    ns.ShowTab()
    ns.DemoMark(_G.BargainBasementFrame)
end

-- Gear: itemID, name (until the item loads), AH price as a share of its vendor price, vendor price if unknown,
-- upgrade verdict. Woolen Boots under vendor price: a free upgrade.
local GEAR = {
    { 6540, "Willow Pants", 1.3, 160, { status = "upgrade", pct = 14.2 } },
    { 2583, "Woolen Boots", 0.9, 180, { status = "upgrade", pct = 8.5 } },
    { 3310, "Barbaric Cloth Vest", 1.2, 210, { status = "upgrade", empty = true } },
    { 7441, "Sentinel Cap", 1.45, 900, { status = "upgrade", pct = 11.0, ahead = 1 } },
    { 2482, "Inferior Tomahawk", 1.1, 120, { status = "upgrade", pct = 4.1 } },
    { 4245, "Small Silk Pack", 1.4, 1000, { status = "upgrade", slots = 4 } },
    { 4238, "Linen Bag", 1.0, 250, { status = "upgrade", slots = 2 } },
}

-- Built on each call, so names, links and icons fill in as the items load.
local function GearResults()
    local out = {}
    for _, g in ipairs(GEAR) do
        local id = g[1]
        local name, link, quality, _, _, _, _, _, _, _, vendor = ns.GetItemInfo(id)
        local _, _, _, equipLoc, icon = ns.GetItemInfoInstant(id)
        vendor = (vendor and vendor > 0) and vendor or g[4]
        local per = math.floor(vendor * g[3])
        local v = ns.DemoCopy(g[5])
        if v.ahead then v.needLevel, v.ahead = UnitLevel("player") + v.ahead, nil end
        out[#out + 1] = { key = "demo:" .. id, itemID = id, name = name or g[2], link = link, quality = quality or 2,
            icon = icon, equipLoc = equipLoc, vendor = vendor, minPrice = per, cheap = true, verdict = v,
            cap = ns.PriceCap(vendor), ratio = g[3], listing = { per = per, cost = per, at = GetTime() + 86400 } }
    end
    table.sort(out, ns.ValueLess)
    return out
end

local function GearState()
    return { scanActive = true, scanDone = true, pages = 14, groups = 362, tracked = 362, pendingItems = 0,
        lookupsLeft = 0, lookupsDone = 41, lookupsTotal = 41, buying = false, bought = 0, spent = 0 }
end

-- SkillUp: a Leatherworking route in the shape SkillUp Forever's API returns, and its AH listings.
local SKILLUP = { { profession = "Leatherworking", skillLine = 165, items = {
    { itemID = 2318, need = 40, missing = 40, source = "auction", price = 45 },   -- Light Leather: under plan
    { itemID = 2319, need = 30, missing = 30, source = "auction", price = 90 },   -- Medium Leather: 10 of 30
    { itemID = 4231, need = 5, missing = 5, source = "auction", price = 400 },    -- Cured Light Hide: dearer
    { itemID = 4234, need = 12, missing = 12, source = "auction", price = 250 },  -- Heavy Leather: over the cap
    { itemID = 2321, need = 20, missing = 20, source = "vendor", price = 100 },   -- Fine Thread: a vendor's
} } }
local RECIPE = { itemID = 13287, need = 1, missing = 1, altHeld = 0, alts = {}, source = "auction", price = 177776,
    professions = { Leatherworking = true }, recipe = true, pending = 0, vendorMissing = 0 }
local LOTS = {
    [2318] = { true, { 38, 25 }, { 44, 30 } },
    [2319] = { true, { 95, 10 }, { 130, 50 } },
    [4231] = { true, { 430, 8 } },
    [4234] = { true, { 310, 40 } },
    [2321] = { true, { 105, 60 } },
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

-- Called by StartDemo: every data source the frames read is swapped for the made-up one.
function ns.DemoStage()
    ns.DemoSwap(ns, "Results", GearResults)
    ns.DemoSwap(ns, "State", GearState)
    local realRows = ns.SkillUpRows
    ns.DemoSwap(ns, "SkillUpRows", function()
        local rows, why, routes, only, covered = realRows(SKILLUP, nil, true)
        if rows then rows[#rows + 1] = ns.DemoCopy(RECIPE) end
        return rows, why, routes, only, covered
    end)
    if ns.skillupMarket then ns.DemoSwap(ns.skillupMarket, "byItem", Market()) end
    for id in pairs(LOTS) do if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end end
    for _, g in ipairs(GEAR) do if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(g[1]) end end
    ns.demo.onEnd = { function()
        HideOptions()
        local su = ns.skillup
        if su and su.page and su.page:IsShown() and su.Reload then su.Reload(true) end -- real prices again
    end }
end

local function SkillUpThere() return ns.SkillUpAPI and ns.SkillUpAPI() and true or false end

ns.DEMO_STEPS = {
    { key = "intro", waitAH = true,
        lines = function()
            return { "Bargain Basement finds gear upgrades on the Auction House listed at or near vendor price.",
                "Everything in this tour is made up, and nothing can be bought.",
                AHOpen() and "Click Next." or "Open the Auction House to go on: the tour waits for it." }
        end },
    { key = "results", needAH = true, frame = Frame("BargainBasementFrame"),
        enter = ShowPage,
        lines = { "The Bargain Basement page: its icon on the AH's right edge opens it, Scan fills it.",
            "Weapons and armor from 5 levels below you to 1 above, and bags with the Bags box, priced at most 1.5x vendor.",
            "Best value first: free upgrades (green Net cost) on top, then the most Upgrade % per copper." } },
    { key = "buy", needAH = true, frame = Frame("BargainBasementFrame"),
        enter = ShowPage,
        lines = { "Each press buys one listing: a row's Buy, Buy top at the bottom, a key binding or /click BargainBasementBuyButton.",
            "Check instead of Buy: that press re-checks the price, the next one buys.",
            "Bought one? That slot's other rows hide until the AH opens again." } },
    { key = "source", needAH = true, frame = Frame("BargainBasementFrame"),
        enter = ShowPage,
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
    { key = "skillup", needAH = true, frame = function() return SkillUpThere() and _G.BargainBasementSkillUpFrame or nil end,
        enter = function()
            HideOptions()
            if SkillUpThere() and AHOpen() then ns.ShowSkillUp(); ns.DemoMark(_G.BargainBasementSkillUpFrame) end
        end,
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
