-- Buying: a click on a row's Buy button buys that one auction. One click, at most one purchase, and
-- nothing is ever bought without a click. When a listing wasn't looked up in the last FRESH seconds, the
-- click only re-checks it and the next click buys.
-- Prices: on Forever an item auction's buyoutAmount is per item; a stack costs buyoutAmount x quantity.
local ADDON_NAME, ns = ...
local Dbg = ns.Dbg
local P = ns.scanParts
local items, queue, look, buy, SendLookup, Refresh = P.items, P.queue, P.look, P.buy, P.SendLookup, P.Refresh

local FRESH = 120  -- seconds a looked-up listing may be bought without re-checking
local YIELD = 6    -- seconds look-ups and paging hold off after you click a row
local BUY_WAIT = 8 -- seconds to wait for a purchase to be confirmed

local function AHOpen() return AuctionHouseFrame and AuctionHouseFrame:IsShown() end

function ns.NoteActivity()
    buy.lastActivity = GetTime()
    buy.yieldUntil = GetTime() + YIELD
end

function ns.IsFresh(e)
    return e and e.listing and e.listing.at and GetTime() - e.listing.at < FRESH and true or false
end

function ns.BuyEntry(e)
    if ns.DemoBlocked() then return end
    ns.NoteActivity()
    if not AHOpen() or not e then return end
    if buy.inflight then ns.Print("Still waiting for the last purchase.") return end
    if not ns.IsFresh(e) then
        -- Re-check the listing; this click buys nothing. The next click buys.
        if look.key and look.key ~= e.key then table.insert(queue, 1, look.key) end -- resumed later
        look.key = nil
        SendLookup(e)
        return
    end
    local l = e.listing
    if not (e.cap and l.per <= e.cap) then ns.Print("That listing is above your cap now.") return end
    if GetMoney() < l.cost then ns.Print("Not enough gold for that one.") return end
    buy.inflight = { key = e.key, auctionID = l.auctionID, cost = l.cost, link = e.link, at = GetTime() }
    Dbg("buying auction %s for %s", tostring(l.auctionID), ns.MoneyShort(l.cost))
    C_AuctionHouse.PlaceBid(l.auctionID, l.cost)
    local id = l.auctionID
    C_Timer.After(BUY_WAIT, function()
        if buy.inflight and buy.inflight.auctionID == id then
            buy.inflight = nil
            Dbg("purchase not confirmed in time")
            Refresh()
        end
    end)
    Refresh()
end

local function OnPurchased(auctionID)
    local b = buy.inflight
    if not b or b.auctionID ~= auctionID then return end
    buy.inflight = nil
    buy.count, buy.spent = buy.count + 1, buy.spent + b.cost
    ns.Print("Bought " .. (b.link or "item") .. " for " .. ns.Money(b.cost) .. ".")
    if ns.Journal then ns.Journal("acc-buy", true) end
    local e = items[b.key]
    if e and ns.NoteBoughtSlot then ns.NoteBoughtSlot(e.equipLoc) end
    items[b.key] = nil
    Refresh()
end

local function OnAHError(code)
    local b = buy.inflight
    if not b then return end
    buy.inflight = nil
    local e = items[b.key]
    if e then e.listing = nil end -- look it up again
    ns.Print("Purchase failed (someone may have been faster). Click Buy again to re-check.")
    if ns.Journal then ns.Journal("acc-buy", false, tostring(code)) end
    Refresh()
end


local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, { "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_HOUSE_SHOW_ERROR" })
ev:SetScript("OnEvent", function(_, event, a1)
    if event == "AUCTION_HOUSE_PURCHASE_COMPLETED" then OnPurchased(a1) else OnAHError(a1) end
end)
