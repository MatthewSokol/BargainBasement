-- Is this item an upgrade for the character? Asks Pawn, LootOptimizer Forever (LOF) or Forever Leveling
-- BiS (FLB), the first one loaded (all optional), after our own checks: can this character wear it, at this level?
--
-- ns.CheckItem(link) -> verdict table:
--   status   "upgrade" | "no" | "unusable" | "pending" (item or upgrade data not loaded yet: ask again)
--            | "unchecked" (no upgrade addon to ask)
--   pct      upgrade size in percent (nil when unknown or the slot is empty)
--   empty    true when it fills an empty slot
--   scale    Pawn scale name that gave the best result (nil for LOF)
--   by       "Pawn" | "LOF" | "FLB" | "bags" | nil
--   why      short reason for "unusable" / "no" / "pending"
--   needLevel  set when it's only wearable at a later level (levelsAhead)
--   slots    bags only: slots gained over your smallest bag (or the bag's size when a bag slot is empty)
local ADDON_NAME, ns = ...

-- Slots nobody upgrades: shirts, tabards, ammo, quivers. Bags are judged by slot count (CheckBag).
local SKIP_SLOTS = {
    [""] = true, INVTYPE_BAG = true, INVTYPE_BODY = true, INVTYPE_TABARD = true,
    INVTYPE_AMMO = true, INVTYPE_QUIVER = true, INVTYPE_NON_EQUIP_IGNORE = true,
}

-- Cheap pre-check from the item ID alone (browse results): is it gear in a slot we care about?
function ns.IsGear(itemID)
    local _, _, _, equipLoc = ns.GetItemInfoInstant(itemID)
    return equipLoc ~= nil and not SKIP_SLOTS[equipLoc], equipLoc
end

-- Bags and other containers.
function ns.IsBag(item)
    local _, _, _, equipLoc = ns.GetItemInfoInstant(item)
    return equipLoc == "INVTYPE_BAG"
end

-- Scan floor: gear needing more than levelsBelow levels under yours isn't scanned (bags always are).
-- levelsBelow < 0 = no floor.
function ns.LevelFloor(level, below)
    level, below = level or UnitLevel("player"), below or tonumber(ns.DB("levelsBelow")) or ns.DEFAULTS.levelsBelow
    if below < 0 then return nil end
    return math.max(0, level - below)
end

function ns.TooLow(minLevel, level, below)
    local floor = ns.LevelFloor(level, below)
    return floor ~= nil and (minLevel or 0) < floor
end

-- Level check: nil if wearable within levelsAhead, else the level it needs.
function ns.LevelBlock(minLevel, level, ahead)
    minLevel, level = minLevel or 0, level or UnitLevel("player")
    ahead = ahead or tonumber(ns.DB("levelsAhead")) or ns.DEFAULTS.levelsAhead
    if minLevel <= level + math.max(0, ahead) then return nil end
    return minLevel
end

---------------------------------------------------------------------------
-- Usability: red lines in the item's tooltip (class, armor or weapon skill, race, profession). The
-- level line is handled by LevelBlock, so it's not counted here.
---------------------------------------------------------------------------

local function IsRed(c)
    return c and (c.r or 0) > 0.9 and (c.g or 1) < 0.2 and (c.b or 1) < 0.2
end

local levelPattern
local function IsLevelLine(text)
    if not levelPattern and type(ITEM_MIN_LEVEL) == "string" then
        levelPattern = "^" .. ITEM_MIN_LEVEL:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%d", "%%d+") .. "$"
    end
    return levelPattern and text and text:match(levelPattern) ~= nil
end

-- true = wearable apart from level, false + the red line's text = not, nil = can't tell (no tooltip API).
function ns.TooltipUsable(link)
    if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
    if not ok or not data or not data.lines then return nil end
    local Surface = TooltipUtil and TooltipUtil.SurfaceArgs
    for _, line in ipairs(data.lines) do
        if Surface and line.leftText == nil and line.args then Surface(line) end
        local text = line.leftText
        if IsRed(line.leftColor) and text and text ~= "" and not IsLevelLine(text) then return false, text end
        if IsRed(line.rightColor) and line.rightText and line.rightText ~= "" then return false, line.rightText end
    end
    return true
end

---------------------------------------------------------------------------
-- Providers
---------------------------------------------------------------------------

local function PawnReady()
    return type(_G.PawnGetItemData) == "function" and type(_G.PawnIsItemAnUpgrade) == "function"
end

local function LOFUpgrade()
    local L = _G.LOF
    return L and L.Resolver and L.Resolver.Upgrade
end

local function LOFReady()
    local U = LOFUpgrade()
    return U and type(U.GetTooltipInfo) == "function" and type(U.IsEnabled) == "function"
end

-- Forever Leveling BiS: its public API (ForeverLevelingBiS_API, version 2 for GetGain and ScoreItem).
local function FLBApi()
    local F = _G.ForeverLevelingBiS_API
    if F and (F.version or 1) >= 2 and type(F.GetGain) == "function" and type(F.ScoreItem) == "function" then return F end
end

-- ItemTree: its read-only public API (ItemTreeAPI, version 1): GetItemFacts(itemId, link).keep.gear says whether
-- a weapon or armour piece is an upgrade and for which specs of your class (its own stat weights, suffixes read).
local function ITApi()
    local I = rawget(_G, "ItemTreeAPI")
    if type(I) == "table" and (I.version or 0) >= 1 and type(I.GetItemFacts) == "function"
        and type(I.IsReady) == "function" then return I end
end

ns.PROVIDER_NAMES = { Pawn = "Pawn", LOF = "LootOptimizer Forever", FLB = "Forever Leveling BiS", ItemTree = "ItemTree" }

-- The upgrade sources in menu order: setting key, provider id, addon folder (for its icon), ready check.
ns.PROVIDERS = {
    { key = "itemtree", id = "ItemTree", folder = "ItemTree", ready = ITApi },
    { key = "pawn", id = "Pawn", folder = "Pawn", ready = PawnReady },
    { key = "lof", id = "LOF", folder = "LOF", ready = LOFReady },
    { key = "flb", id = "FLB", folder = "ForeverLevelingBiS", ready = FLBApi },
}

-- The addon's own icon from its .toc (## IconTexture), or nil.
function ns.AddonIcon(folder)
    local Get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if not Get then return nil end
    local ok, icon = pcall(Get, folder, "IconTexture")
    return ok and icon ~= "" and icon or nil
end

-- Can this source judge right now? true, or false + why ("not installed", "disabled", "Upgrade Advisor off").
function ns.ProviderAvailable(s)
    if s.ready() then
        if s.id == "LOF" then
            local ok, on = pcall(LOFUpgrade().IsEnabled)
            if ok and not on then return false, "Upgrade Advisor off" end
        end
        return true
    end
    local Info = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
    local name, reason
    if Info then
        local ok, n, _, _, _, r = pcall(Info, s.folder)
        if ok then name, reason = n, r end
    end
    if not name or reason == "MISSING" then return false, "not installed" end
    return false, "disabled"
end

local function FindProvider(key)
    for _, s in ipairs(ns.PROVIDERS) do if s.key == key then return s end end
end

-- Change the upgrade source ("auto", "none" or a ns.PROVIDERS key) and judge everything again. A source that
-- isn't installed, is disabled, or can't judge right now can't be chosen: false.
function ns.SetProvider(key)
    local s = FindProvider(key)
    if s then
        local ok, why = ns.ProviderAvailable(s)
        if not ok then
            ns.Print(ns.PROVIDER_NAMES[s.id] .. " can't be chosen: " .. why .. ".")
            return false
        end
    end
    BargainBasementDB.provider = key
    if ns.Recheck then ns.Recheck(true, nil, "source") end
    if ns.QueueRefresh then ns.QueueRefresh() end
    return true
end

-- Which addon judges upgrades right now: "ItemTree", "Pawn", "LOF", "FLB" or nil (with the reason). Auto takes the
-- first available in ns.PROVIDERS order (ItemTree first). A chosen source that stopped being available falls back
-- to Auto; the third result says so for the window's warning line.
function ns.Provider()
    local want = ns.DB("provider")
    if want == "none" then return nil, "upgrade checks are off (/basement provider auto)" end
    local note
    local chosen = FindProvider(want)
    if chosen then
        local ok, why = ns.ProviderAvailable(chosen)
        if ok then return chosen.id end
        note = ns.PROVIDER_NAMES[chosen.id] .. " is " .. why
    end
    for _, s in ipairs(ns.PROVIDERS) do
        if ns.ProviderAvailable(s) then
            return s.id, nil, note and (note .. ": using " .. ns.PROVIDER_NAMES[s.id] .. ".")
        end
    end
    return nil, (note and (note .. "; ") or "") .. "none of ItemTree, Pawn, LootOptimizer Forever or Forever Leveling BiS is available"
end

-- Pawn: the same test as its green bag arrow (an upgrade for a visible scale, or an item level upgrade
-- when Pawn shows those), plus how big it is. When Pawn shows a scale made for your spec (Spec.lua), only
-- those scales' results count, so a tank scale left on doesn't list tank gear for a damage spec.
local function AskPawn(link)
    if not _G.PawnIsInitialized then return { status = "pending", why = "Pawn is starting" } end
    local ok, item = pcall(PawnGetItemData, link)
    if not ok then return { status = "pending", why = "Pawn error" } end
    if not item then return { status = "no", why = "no stats" } end
    if not item.Link then return { status = "pending", why = "item stats loading" } end
    local ok2, info, ilvl = pcall(PawnIsItemAnUpgrade, item)
    if not ok2 then return { status = "pending", why = "Pawn error" } end
    local only = ns.PawnSpecScales and ns.PawnSpecScales((ns.CurrentSpec()))
    if only and info then
        local kept = {}
        for _, u in ipairs(info) do if only[u.ScaleName] then kept[#kept + 1] = u end end
        info = #kept > 0 and kept or nil
        if not info then return { status = "no", why = "not for your spec" } end
    end
    local showIlvl = _G.PawnCommon and PawnCommon.ShowItemLevelUpgrades
    if not info and not (showIlvl and ilvl) then return { status = "no" } end
    local v = { status = "upgrade" }
    local big = _G.PawnBigUpgradeThreshold or 100
    for _, u in ipairs(info or {}) do
        local p = u.PercentUpgrade or 0
        if p >= big then
            v.empty, v.scale = true, v.scale or u.LocalizedScaleName
        elseif not v.pct or p * 100 > v.pct then
            v.pct, v.scale = p * 100, u.LocalizedScaleName
        end
    end
    if v.empty then v.pct = nil end
    if not info and ilvl then v.ilvl = ilvl end
    return v
end

-- LOF: its Upgrade Advisor's tooltip verdict for this link (stat weights for your spec).
local function AskLOF(link)
    local U = LOFUpgrade()
    local okE, enabled = pcall(U.IsEnabled)
    if okE and not enabled then return { status = "no", why = "LOF's Upgrade Advisor is off" } end
    local ok, info = pcall(U.GetTooltipInfo, link)
    if not ok then return { status = "pending", why = "LOF error" } end
    if not info then return { status = "pending", why = "LOF has no verdict yet" } end
    local s = info.self
    if not s then return { status = "no" } end
    return { status = "upgrade", pct = (not s.emptySlot) and s.percent or nil, empty = s.emptySlot and true or nil }
end

---------------------------------------------------------------------------
-- Bags: an upgrade when it has more slots than your smallest general-purpose bag, or a bag slot is empty.
---------------------------------------------------------------------------

local slotPattern
-- Slot count from the tooltip line "16 Slot Bag" (CONTAINER_SLOTS = "%d Slot %s").
function ns.BagSlots(link)
    if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return nil end
    if not slotPattern then
        local f = type(CONTAINER_SLOTS) == "string" and CONTAINER_SLOTS or "%d Slot %s"
        slotPattern = "^" .. f:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%d", "(%%d+)"):gsub("%%s", ".+") .. "$"
    end
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
    if not ok or not data or not data.lines then return nil end
    local Surface = TooltipUtil and TooltipUtil.SurfaceArgs
    for _, line in ipairs(data.lines) do
        if Surface and line.leftText == nil and line.args then Surface(line) end
        local n = line.leftText and line.leftText:match(slotPattern)
        if n then return tonumber(n) end
    end
    return nil
end

-- Your smallest general-purpose bag's slot count; 0 when a bag slot is empty; nil when every bag is special.
function ns.SmallestBag()
    local C = C_Container
    local NumSlots = (C and C.GetContainerNumSlots) or GetContainerNumSlots
    local NumFree = (C and C.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
    if not (NumSlots and NumFree) then return nil end
    local smallest
    for bag = 1, NUM_BAG_SLOTS or 4 do
        local n = NumSlots(bag) or 0
        if n == 0 then return 0 end
        local _, bagType = NumFree(bag)
        if (bagType or 0) == 0 and (not smallest or n < smallest) then smallest = n end
    end
    return smallest
end

function ns.CheckBag(link)
    local _, _, _, _, _, _, subclassID = ns.GetItemInfoInstant(link)
    if subclassID and subclassID ~= 0 then return { status = "no", why = "special bag", by = "bags" } end
    local slots = ns.BagSlots(link)
    if not slots then return { status = "pending", why = "bag size loading", by = "bags" } end
    local mine = ns.SmallestBag()
    if mine == 0 then return { status = "upgrade", empty = true, slots = slots, by = "bags" } end
    if mine and slots > mine then return { status = "upgrade", slots = slots - mine, by = "bags" } end
    return { status = "no", why = slots .. " slots", by = "bags" }
end

-- FLB: GetGain is the green/red number on its tooltip (score over what you wear, main spec). The % is that
-- gain over the worn item's score (ScoreItem - gain); a worn score of 0 means an empty slot.
local function AskFLB(link)
    local F = FLBApi()
    local ok, gain, loading = pcall(F.GetGain, link)
    if not ok then return { status = "pending", why = "FLB error" } end
    if loading then return { status = "pending", why = "FLB is loading" } end
    if not gain then return { status = "no", why = "FLB: can't wear" } end
    if gain <= 0 then return { status = "no" } end
    local okS, score = pcall(F.ScoreItem, link)
    local worn = okS and score and score - gain
    if worn and worn <= 0 then return { status = "upgrade", empty = true } end
    return { status = "upgrade", pct = worn and gain / worn * 100 or nil, gain = gain }
end

-- ItemTree: an upgrade only when it names your spec (Spec.lua; its spec keys are in spec.it). It gives no %.
-- Its data loads on demand: asked once, then judged again when it's ready.
local function AskItemTree(link)
    local I = ITApi()
    if not I.IsReady() then
        if type(I.RequestData) == "function" then pcall(I.RequestData) end
        return { status = "pending", why = "ItemTree data loading" }
    end
    local id = ns.GetItemInfoInstant(link)
    local facts = id and I.GetItemFacts(id, link)
    if not facts then return { status = "pending", why = "ItemTree has no answer yet" } end
    local g = facts.keep and facts.keep.gear
    if not g then return { status = "no", why = "ItemTree: not judged as gear" } end
    if g.off then return { status = "no", why = "ItemTree: gear suggestions off" } end
    if not g.upgrade then return { status = "no" } end
    local spec = ns.CurrentSpec and ns.CurrentSpec()
    local specs = type(g.specs) == "table" and g.specs or {}
    if spec and spec.it and #specs > 0 then
        local mine = false
        for _, k in ipairs(specs) do if k == spec.it then mine = true end end
        if not mine then return { status = "no", why = "not for your spec" } end
    end
    return { status = "upgrade", empty = g.basis == "empty" or nil }
end

-- Upgrade addons that say when their answers may have changed: Forever Leveling BiS (gear, spec, weights, item
-- data) and ItemTree (its data became ready, a setting changed). Safe to call again: each hooks once.
local hooked = {}
function ns.HookProviders(onChange)
    local F = _G.ForeverLevelingBiS_API
    if not hooked.FLB and F and type(F.OnChanged) == "function" then
        hooked.FLB = true
        pcall(F.OnChanged, onChange)
    end
    local I = ITApi()
    if not hooked.ItemTree and I then
        hooked.ItemTree = true
        if type(I.RegisterReadyCallback) == "function" then pcall(I.RegisterReadyCallback, onChange) end
        if type(I.RegisterChangeCallback) == "function" then pcall(I.RegisterChangeCallback, onChange) end
    end
end

-- Upgrade %: when the chosen source says "upgrade" without a size (ItemTree), the first other installed source
-- that sizes it (Pawn for your spec's scale, Forever Leveling BiS, LootOptimizer Forever) gives the %. The
-- verdict stays the chosen source's; pctBy names who gave the %.
-- LagLens (LagReport.lua): time spent asking each upgrade addon, per recheck pass. The game charges their work
-- (Pawn's hidden tooltip and every tooltip hook it runs) to Bargain Basement.
local ask, askOrder, slowest = {}, { "ItemTree", "Pawn", "FLB", "LOF" }, 0
local function Asked(name, ms)
    local a = ask[name]
    if not a then a = { ms = 0, n = 0 }; ask[name] = a end
    a.ms, a.n = a.ms + ms, a.n + 1
end
function ns.LagAskReset() wipe(ask); slowest = 0 end
function ns.LagAskSplit() -- built only for a slow pass's mark
    local parts = {}
    for _, name in ipairs(askOrder) do
        local a = ask[name]
        if a then parts[#parts + 1] = ("%s %.0f ms/%d"):format(name, a.ms, a.n) end
    end
    return ("%s; slowest check %.0f ms"):format(#parts > 0 and table.concat(parts, ", ") or "no asks", slowest)
end

local function BorrowPercent(link, v, provider)
    if v.status ~= "upgrade" or v.pct or v.empty or v.slots then return end
    for _, p in ipairs({ { "Pawn", PawnReady, AskPawn }, { "FLB", FLBApi, AskFLB }, { "LOF", LOFReady, AskLOF } }) do
        if p[1] ~= provider and p[2]() then
            local t0 = ns.LagNow()
            local ok, r = pcall(p[3], link)
            Asked(p[1], ns.LagNow() - t0)
            if ok and r and r.status == "upgrade" and (r.pct or r.empty) then
                v.pct, v.pctBy = r.pct, p[1]
                return
            end
        end
    end
end

local function CheckItem(link)
    local name, _, _, _, minLevel = ns.GetItemInfo(link)
    if not name then return { status = "pending", why = "item data loading" } end
    if ns.IsBag(link) then return ns.CheckBag(link) end
    local gear = ns.IsGear(link)
    if not gear then return { status = "unusable", why = "not gear" } end
    local needLevel = ns.LevelBlock(minLevel)
    if needLevel then return { status = "unusable", why = "level " .. needLevel } end
    local usable, red = ns.TooltipUsable(link)
    if usable == false then return { status = "unusable", why = red } end
    local later = (minLevel or 0) > UnitLevel("player") and minLevel or nil

    local provider = ns.Provider()
    local v, t0 = nil, ns.LagNow()
    if provider == "Pawn" then v = AskPawn(link)
    elseif provider == "LOF" then v = AskLOF(link)
    elseif provider == "FLB" then v = AskFLB(link)
    elseif provider == "ItemTree" then v = AskItemTree(link)
    else v = { status = "unchecked" } end
    if provider then Asked(provider, ns.LagNow() - t0) end
    v.by, v.needLevel = provider, later
    if provider then BorrowPercent(link, v, provider) end
    return v
end

function ns.CheckItem(link)
    local t0 = ns.LagNow()
    local v = CheckItem(link)
    local ms = ns.LagNow() - t0
    if ms > slowest then slowest = ms end
    return v
end

-- The Upgrade % column: "+12.3%" (lighter green when another source sized it), "empty slot", "+4 slots",
-- "+5 ilvl", or "upgrade" when nobody gave a size; "no", "..." and the rest for non-upgrades.
function ns.UpgradeText(v)
    if not v then return "" end
    if v.status == "upgrade" then
        local t = v.slots and not v.empty and string.format("|cff33ff99+%d slots|r", v.slots)
            or v.empty and "|cff33ff99empty slot|r"
            or v.pct and string.format(v.pctBy and "|cff99ddaa+%.1f%%|r" or "|cff33ff99+%.1f%%|r", v.pct)
            or v.ilvl and string.format("|cff33ff99+%d ilvl|r", v.ilvl) or "|cff33ff99upgrade|r"
        if v.needLevel then t = t .. " |cffffcc00(lvl " .. v.needLevel .. ")|r" end
        return t
    elseif v.status == "no" then return "|cff888888no|r"
    elseif v.status == "pending" then return "|cffffcc00...|r"
    elseif v.status == "unchecked" then return "|cffffcc00unchecked|r"
    end
    return "|cff888888" .. tostring(v.why or "can't use") .. "|r"
end
