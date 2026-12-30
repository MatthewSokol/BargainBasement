-- SkillUp list: hand Bargain Basement's live AH prices to SkillUp Forever and re-plan with them. Needs SkillUp
-- Forever's API minor 19 (ObservePrices and Replan); older versions are left alone. Only with the AH open, only for
-- reagents just looked up, and only for this session (SkillUp never saves them). Public API only.
local ADDON_NAME, ns = ...

local CALLER = "BargainBasement"

-- The API when it can take live prices and re-plan, else nil + why.
function ns.SkillUpFeedAPI()
    local api, why = ns.SkillUpAPI()
    if not api then return nil, why end
    if (tonumber(api.minor) or 0) < 19 or type(api.ObservePrices) ~= "function" or type(api.Replan) ~= "function" then
        return nil, "needs a newer SkillUp Forever (API 1.19)"
    end
    return api
end

-- A row's live price per unit: the average of what its missing amount costs from the cheapest listings, without
-- your limit (SkillUp should plan with what the AH really charges). nil before the look-up or with nothing listed.
function ns.SkillUpLivePrice(r)
    local m = ns.skillupMarket and ns.skillupMarket.byItem[r.itemID]
    if not (m and m.lots and #m.lots > 0) then return nil end
    local cover = ns.SkillUpCover(m.lots, math.max(1, r.missing or 1), nil, not m.isCommodity)
    return cover.avg
end

-- prices = { [itemID] = copper per unit } for the rows given; for tests and the feed. Recipe scrolls are left out:
-- SkillUp would take the live price as its own, and their limit would follow whatever the AH asks.
function ns.SkillUpLivePrices(rows)
    local prices, n = {}, 0
    for _, r in ipairs(rows or {}) do
        local p = not r.recipe and ns.SkillUpLivePrice(r)
        if p and p > 0 then prices[r.itemID] = p; n = n + 1 end
    end
    return prices, n
end

-- Send the list's live prices (when the setting is on, the API can take them and the AH is open). Returns how many.
function ns.SkillUpSharePrices()
    if ns.DemoBlocked(true) then return 0 end -- the demo's made-up prices never reach SkillUp Forever
    local api = ns.SkillUpFeedAPI()
    local su = ns.skillup
    if not (api and su and ns.DB("skillupSharePrices")) then return 0 end
    if not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then return 0 end
    local prices, n = ns.SkillUpLivePrices(su.list)
    if n == 0 then return 0 end
    local ok, accepted, why = pcall(api.ObservePrices, CALLER, prices)
    if not ok or not accepted then
        ns.Dbg("SkillUp list: SkillUp Forever didn't take the prices (%s)", tostring(ok and why or accepted))
        return 0
    end
    ns.Dbg("SkillUp list: shared %d live prices with SkillUp Forever", n)
    return n
end

-- Re-plan in SkillUp: share the live prices, then re-plan the chosen profession (or all tracked ones).
function ns.SkillUpReplan()
    if ns.DemoBlocked() then return end
    local api, why = ns.SkillUpFeedAPI()
    if not api then return ns.Print("Re-plan " .. why .. ".") end
    if not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then return ns.Print("Open the Auction House first: re-planning uses its live prices.") end
    local n = 0
    local su = ns.skillup
    local prices
    prices, n = ns.SkillUpLivePrices(su and su.list)
    if n > 0 then pcall(api.ObservePrices, CALLER, prices) end
    local ok, accepted, reason = pcall(api.Replan, su and su.only or nil)
    if not ok or not accepted then
        return ns.Print("SkillUp Forever couldn't re-plan right now" .. ((ok and reason) and (" (" .. tostring(reason) .. ")") or "") .. ".")
    end
    ns.SkillUpForget() -- you asked for another plan: nothing of the old one stays for sale
    ns.SkillUpChanged(true)
    ns.Print(("SkillUp Forever is re-planning with %d live prices. The list comes back when it's done."):format(n))
    if ns.Journal then ns.Journal("su-replan", true, tostring(n)) end
end
