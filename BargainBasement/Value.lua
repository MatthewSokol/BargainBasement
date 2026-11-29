-- What a row is worth for its money, and which slots to leave out after a purchase.
--
-- Net cost: the AH price minus the vendor price, since an upgrade is usually sold to a vendor when it's replaced
-- in turn. Zero or less means the vendor pays back at least what you paid: a free upgrade.
--
-- Best value first (ns.ValueLess, used by ns.Results):
--   1. gear upgrades: free ones (net cost <= 0) first, biggest upgrade % first; then the most upgrade % per copper
--      of net cost. An empty slot counts as a +100% upgrade; an upgrade nobody sized counts as +1%.
--   2. bag upgrades: the lowest net cost per extra slot.
--   3. the rest (unchecked, still being checked, not an upgrade): the lowest price for its vendor value.
--
-- Bought a piece from the basement? Every row for that slot is left out until the AH is opened again (setting
-- hideBoughtSlot, on by default; /basement hidebought).
local ADDON_NAME, ns = ...

local EMPTY_PCT, UNSIZED_PCT = 100, 1

function ns.RowPrice(e) return e.listing and e.listing.per or e.minPrice end

-- The name to show: the full name from the row's link ("Willow Pants of the Owl") once its listing was looked up;
-- before that, a random-suffix item reads "Willow Pants of ..." so suffix variants don't look like duplicates.
function ns.RowName(e)
    local fromLink = e.link and e.link:match("|h%[(.-)%]|h")
    if fromLink and fromLink ~= "" then return fromLink end
    local name = e.name or "?"
    if e.itemKey and (e.itemKey.itemSuffix or 0) ~= 0 then return name .. " |cff888888of ...|r" end
    return name
end

function ns.NetCost(e)
    local price = ns.RowPrice(e)
    if not price or not e.vendor then return nil end
    return price - e.vendor
end

local function Group(v)
    if not v or v.status ~= "upgrade" then return 3 end
    return v.slots and 2 or 1
end

-- Upgrade % per copper of net cost (higher is better); free upgrades rank above any paid one.
function ns.ValueScore(pct, net)
    if not net or net <= 0 then return 1e9 + (pct or 0) end
    return (pct or 0) / net
end

local function Pct(v) return v.pct or (v.empty and EMPTY_PCT) or UNSIZED_PCT end

function ns.ValueLess(a, b)
    local va, vb = a.verdict, b.verdict
    local ga, gb = Group(va), Group(vb)
    if ga ~= gb then return ga < gb end
    if ga == 1 then
        local sa, sb = ns.ValueScore(Pct(va), ns.NetCost(a)), ns.ValueScore(Pct(vb), ns.NetCost(b))
        if sa ~= sb then return sa > sb end
    elseif ga == 2 then
        local ca = math.max(0, ns.NetCost(a) or 0) / math.max(1, va.slots or 1)
        local cb = math.max(0, ns.NetCost(b) or 0) / math.max(1, vb.slots or 1)
        if ca ~= cb then return ca < cb end
    end
    return (a.ratio or 99) < (b.ratio or 99)
end

---------------------------------------------------------------------------
-- Slots bought this AH visit
---------------------------------------------------------------------------

-- Equip locations that fill the same slot share a group.
local SLOT_GROUP = {
    INVTYPE_ROBE = "INVTYPE_CHEST",
    INVTYPE_2HWEAPON = "MAINHAND", INVTYPE_WEAPON = "MAINHAND", INVTYPE_WEAPONMAINHAND = "MAINHAND",
    INVTYPE_WEAPONOFFHAND = "OFFHAND", INVTYPE_SHIELD = "OFFHAND", INVTYPE_HOLDABLE = "OFFHAND",
    INVTYPE_RANGED = "RANGED", INVTYPE_RANGEDRIGHT = "RANGED", INVTYPE_THROWN = "RANGED", INVTYPE_RELIC = "RANGED",
}
function ns.SlotGroup(equipLoc)
    if not equipLoc or equipLoc == "" then return nil end
    return SLOT_GROUP[equipLoc] or equipLoc
end

local boughtSlots = {}

function ns.SlotBought(e)
    return ns.DB("hideBoughtSlot") and e.equipLoc and boughtSlots[ns.SlotGroup(e.equipLoc)] or false
end

-- After a purchase from the basement: leave that slot's rows out until the AH opens again.
function ns.NoteBoughtSlot(equipLoc)
    local g = ns.SlotGroup(equipLoc)
    if not g then return end
    boughtSlots[g] = true
    if ns.DB("hideBoughtSlot") then
        ns.Log("basic", "Bought for %s: hiding that slot's other rows until the AH opens again.", _G[equipLoc] or equipLoc)
    end
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, { "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" })
ev:SetScript("OnEvent", function() wipe(boughtSlots) end)
