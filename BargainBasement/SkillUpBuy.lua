-- SkillUp list: buying. One hardware event per protected action, never chained:
--   a commodity takes two clicks: the first asks the AH for a quote (StartCommoditiesPurchase) for the missing units
--   under the cap; if the quote is over the cap it's cancelled, otherwise the button turns into Confirm and the
--   second click buys (ConfirmCommoditiesPurchase).
--   an item auction takes one click: PlaceBid on the cheapest auction at or under the cap (a whole stack: one
--   auction of a result that groups several identical ones, never the whole group).
local ADDON_NAME, ns = ...

local WAIT = 10
local sb = { phase = nil } -- nil | "quoting" | "confirm" | "buying"
ns.skillupBuy = sb

local function Refresh() if ns.skillup and ns.skillup.Refresh then ns.skillup.Refresh() end end

local function Reset()
    sb.phase, sb.itemID, sb.qty, sb.cap, sb.total, sb.auctionID, sb.isCommodity = nil
    Refresh()
end

local function Recheck(itemID)
    if not (ns.skillupMarket and ns.SkillUpCheckPrices) then return end
    ns.SkillUpCheckPrices({ { itemID = itemID } }) -- that empties the queue: the rows still without a price go back in
    local su = ns.skillup
    if su and su.page and su.page:IsShown() then ns.SkillUpCheckNew(su.list, su.openedAt) end
end

local function Timeout(phase, itemID)
    local token = (sb.token or 0) + 1
    sb.token = token
    C_Timer.After(WAIT, function()
        if sb.token == token and sb.phase == phase and sb.itemID == itemID then
            if phase == "confirm" then pcall(C_AuctionHouse.CancelCommoditiesPurchase) end
            ns.Print(phase == "confirm" and "The price quote ran out; click Buy again for a new one."
                or "No answer from the Auction House; click Buy again.")
            Reset()
        end
    end)
end

-- What a row's Buy button says: "Buy", "Confirm", "..." (waiting).
function ns.SkillUpBuyLabel(itemID)
    if sb.itemID ~= itemID or not sb.phase then return "Buy" end
    return sb.phase == "confirm" and "Confirm" or "..."
end

function ns.SkillUpConfirmText()
    if sb.phase == "confirm" then return sb.qty .. " for " .. ns.Money(sb.total) end
end

local function Name(itemID) return (ns.GetItemInfo(itemID)) or ("item " .. itemID) end

-- One click on a row's Buy (or Buy next, the key binding, /click BargainBasementBuyButton).
-- While the page shows prices without your limit, there's no cap: still one AH action per click, and a commodity
-- still shows the AH's price before the Confirm click buys.
function ns.SkillUpBuy(r)
    if ns.DemoBlocked() then return end
    if not r then
        return ns.Print(ns.skillup.why == "loading" and "SkillUp Forever is still planning: there's no list yet."
            or "Nothing on the SkillUp list to buy right now.")
    end
    if sb.phase == "confirm" and sb.itemID == r.itemID then
        sb.phase = "buying"
        ns.Dbg("SkillUp list: confirming %d x item %d", sb.qty, r.itemID)
        C_AuctionHouse.ConfirmCommoditiesPurchase(r.itemID, sb.qty)
        Timeout("buying", r.itemID)
        return Refresh()
    end
    if sb.phase == "quoting" or sb.phase == "buying" then return ns.Print("Still waiting for the Auction House.") end
    if sb.phase == "confirm" then pcall(C_AuctionHouse.CancelCommoditiesPurchase); Reset() end
    local q = ns.SkillUpQuote(r)
    if not q then return ns.Print("Still checking that price; try again in a moment.") end
    local cap = ns.SkillUpRowCap(r)
    if q.units == 0 then return ns.Print(Name(r.itemID) .. (cap and ": nothing listed under your limit." or ": none listed.")) end
    sb.itemID, sb.cap, sb.isCommodity = r.itemID, cap, q.isCommodity
    if q.isCommodity then
        sb.phase, sb.qty = "quoting", q.units
        ns.Dbg("SkillUp list: quote for %d x item %d", q.units, r.itemID)
        C_AuctionHouse.StartCommoditiesPurchase(r.itemID, q.units)
        Timeout("quoting", r.itemID)
    else
        local m = ns.skillupMarket.byItem[r.itemID]
        local lot
        for _, l in ipairs(m and m.lots or {}) do
            if l.auctionID and (not cap or l.per <= cap) then lot = l break end
        end
        if not lot then sb.itemID = nil; return ns.Print(Name(r.itemID) .. ": nothing listed under your cap.") end
        local n = lot.stack or lot.qty
        sb.phase, sb.qty, sb.total, sb.auctionID = "buying", n, lot.per * n, lot.auctionID
        ns.Dbg("SkillUp list: buying auction %s (%d of %d listed) for %s", tostring(lot.auctionID), n, lot.qty,
            ns.MoneyShort(sb.total))
        C_AuctionHouse.PlaceBid(lot.auctionID, sb.total)
        Timeout("buying", r.itemID)
    end
    Refresh()
end

local function Bought()
    local itemID, qty, total = sb.itemID, sb.qty, sb.total
    ns.Print(("Bought %d x %s for %s. It comes by mail."):format(qty, Name(itemID), ns.Money(total or 0)))
    if ns.Journal then ns.Journal("su-buy", true, tostring(qty)) end
    if ns.SkillUpNoteBought then ns.SkillUpNoteBought(itemID, qty) end
    Reset()
    Recheck(itemID)
end

local function Failed(why)
    local itemID = sb.itemID
    ns.Print("Purchase failed" .. (why and (": " .. why) or "") .. ". The price is checked again; click Buy to retry.")
    if ns.Journal then ns.Journal("su-buy", false) end
    Reset()
    if itemID then Recheck(itemID) end
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, { "COMMODITY_PRICE_UPDATED", "COMMODITY_PRICE_UNAVAILABLE", "COMMODITY_PURCHASE_SUCCEEDED",
    "COMMODITY_PURCHASE_FAILED", "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_HOUSE_SHOW_ERROR", "AUCTION_HOUSE_CLOSED" })
ev:SetScript("OnEvent", function(_, event, a1, a2)
    if event == "COMMODITY_PRICE_UPDATED" then
        if sb.phase ~= "quoting" then return end
        local total = a2 or (a1 and a1 * sb.qty)
        if sb.cap and total > sb.cap * sb.qty then
            pcall(C_AuctionHouse.CancelCommoditiesPurchase)
            ns.Print(("%s went up: %s for %d, over your cap of %s each. Not bought."):format(Name(sb.itemID),
                ns.Money(total), sb.qty, ns.Money(sb.cap)))
            local itemID = sb.itemID
            Reset()
            return Recheck(itemID)
        end
        sb.phase, sb.total = "confirm", total
        Timeout("confirm", sb.itemID)
        Refresh()
    elseif event == "COMMODITY_PRICE_UNAVAILABLE" then
        if sb.phase == "quoting" then pcall(C_AuctionHouse.CancelCommoditiesPurchase); Failed("no price available") end
    elseif event == "COMMODITY_PURCHASE_SUCCEEDED" then
        if sb.phase == "buying" and sb.isCommodity then Bought() end
    elseif event == "COMMODITY_PURCHASE_FAILED" then
        if sb.phase == "buying" and sb.isCommodity then Failed() end
    elseif event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
        if sb.phase == "buying" and not sb.isCommodity and a1 == sb.auctionID then Bought() end
    elseif event == "AUCTION_HOUSE_SHOW_ERROR" then
        if sb.phase == "buying" and not sb.isCommodity then Failed("someone may have been faster") end
    elseif event == "AUCTION_HOUSE_CLOSED" then
        if sb.phase == "confirm" then pcall(C_AuctionHouse.CancelCommoditiesPurchase) end
        if sb.phase then Reset() end
    end
end)
