-- Bargain Basement: core. Settings, printing, debug lines, money and the price cap.
-- Files share one namespace (ns); the only globals are BargainBasementDB and the slash commands.
local ADDON_NAME, ns = ...

-- Every file registers its events through this: an event this client doesn't have is skipped (rather
-- than stopping the file from loading) and remembered, so /basement debug and the self-tests report it.
ns.missingEvents = {}
function ns.RegisterEvents(frame, events, unit)
    for _, e in ipairs(events) do
        local ok
        if unit then ok = pcall(frame.RegisterUnitEvent, frame, e, unit) else ok = pcall(frame.RegisterEvent, frame, e) end
        if not ok then ns.missingEvents[e] = true end
    end
end

-- capMult / capPlus: the most you'll pay is vendor price x capMult + capPlus (copper).
--   1.5 / 0 = up to 1.5x vendor;  1 / 5000 = vendor + 50s;  1 / 0 = vendor price or less.
-- provider: which addon judges upgrades: auto (ItemTree, else Pawn, else LootOptimizer Forever, else Forever Leveling BiS)
--   | pawn | lof | flb | itemtree | none
-- levelsAhead: also list gear you can wear within this many levels (0 = only what you can wear now)
-- levelsBelow: scan gear needing at least your level minus this (-1 = any level); bags ignore it
-- scanBags: also scan bags (any level), judged by slot count (off by default)
-- hideBoughtSlot: after buying from the basement, leave that slot's rows out until the AH opens again
-- autoOpenTab: open the Bargain Basement page with the AH (off: only from its side tab)
-- countAlts: SkillUp list: what your other characters hold comes off what's missing
-- skillupMargin: SkillUp list: buy units up to SkillUp's price + this many percent
-- skillupAllSources: SkillUp list: also list what SkillUp plans only from a vendor or gathering (capped at that price)
-- skillupSharePrices: SkillUp list: hand live AH prices to SkillUp Forever (its API 1.19+) once the list is priced
-- showAll: also list items that aren't upgrades (greyed), not only upgrades
-- maxLookups: listings looked up per scan (cheapest-to-vendor ratio first)
ns.DEFAULTS = {
    capMult = 1.5, capPlus = 0, provider = "auto", levelsAhead = 1, levelsBelow = 5, scanBags = false, hideBoughtSlot = true, autoOpenTab = false, countAlts = true, skillupMargin = 10, skillupAllSources = true, skillupSharePrices = true, showAll = false, maxLookups = 60,
    contScan = false,  -- continual scanning: scan again contScanWait seconds after a scan finishes
    contScanWait = 60,
    contScanIdle = 30, -- minutes with no mouse movement or Buy press before continual scanning stops
}

function ns.DB(k)
    local v = BargainBasementDB and BargainBasementDB[k]
    if v == nil then v = ns.DEFAULTS[k] end
    return v
end

function ns.Print(msg) print("|cffd8a657Bargain Basement|r: " .. msg) end

-- The demo's one guard (Demo.lua): every action that spends gold or asks the AH anything starts with this.
-- True while the demo runs: the action is refused (said in chat unless quiet: automatic look-ups and scans).
function ns.DemoBlocked(quiet)
    local d = ns.demo
    if not d then return false end
    d.refused = (d.refused or 0) + 1
    if not quiet and not d.test then ns.Print("Not in the demo: nothing is bought or looked up. /basement demo off ends it.") end
    return true
end

---------------------------------------------------------------------------
-- Chat logging: off, basic, verbose (/basement log). This limits logging only: found bargains, purchases,
-- warnings and replies to typed commands always use ns.Print.
--   ns.Log("basic", ...)    routine progress (a scan started, a scan finished)
--   ns.Log("verbose", ...)  detail for chasing a problem (ns.Dbg is this)
--   ns.Trace(...)           per-page / per-item detail: never in chat, only Mechanic's console
-- Default: off on every build. Only an explicit choice is saved (chatLog), and it's never reset. The level is
-- also a dropdown at the bottom of the window (Off, Basic, plus Verbose on dev builds or once chosen). Lines never name characters, players or sellers.
---------------------------------------------------------------------------

ns.LOG_LEVELS = { off = 0, basic = 1, verbose = 2 }

-- A release build's .toc version is a plain tag (1.2.0 or v1.2.0); anything else (git describe output,
-- "dev", a bare commit hash, candidate/v..., the unfilled @project-version@ token) is a dev build.
-- A .toc line "## X-Dev-Build: <anything>" also marks a dev build, whatever the version says.
function ns.IsDevVersion(v, devFlag)
    if devFlag and devFlag ~= "" then return true end
    v = v or ""
    return not v:match("^v?%d+%.%d+%.%d+$")
end

function ns.IsDevBuild()
    local Get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if not Get then return true end
    return ns.IsDevVersion(Get(ADDON_NAME, "Version") or "", Get(ADDON_NAME, "X-Dev-Build"))
end

function ns.DefaultChatLevel() return "off" end

-- One-time upgrade: dev builds used to default to basic. A dev install with no saved choice keeps basic by
-- saving it once; a flag makes sure it never runs again (so a later "off" or "default" sticks).
-- fresh = no saved data before this load: a new install starts at the default (off), even on a dev build.
function ns.UpgradeChatLog(db, dev, fresh)
    if not db or db.chatLogUpgraded then return end
    db.chatLogUpgraded = true
    if fresh then return end
    if dev and db.chatLog == nil and not db.debug then db.chatLog = "basic" end
end

-- /basement debug: verbose on (remembering the level before), or back to that level.
-- Returns the new level; "default" means nothing saved (the build's default).
function ns.DebugToggle(db)
    local current = db.chatLog or (db.debug and "verbose") or nil
    if current ~= "verbose" then
        db.chatLogBefore = current or "default"
        return "verbose"
    end
    local before = db.chatLogBefore or "basic" -- from before chatLogBefore was kept: the old behaviour
    db.chatLogBefore = nil
    return before
end

function ns.ChatLevel()
    local db = BargainBasementDB
    local v = db and db.chatLog
    if v and ns.LOG_LEVELS[v] then return v, true end
    if db and db.debug then return "verbose", true end -- /basement debug from before the levels
    return ns.DefaultChatLevel(), false
end

-- level nil = back to the build's default (nothing saved).
function ns.SetChatLevel(level)
    BargainBasementDB.chatLog, BargainBasementDB.debug = level, nil
end

function ns.LogAllowed(current, level) return (ns.LOG_LEVELS[current] or 0) >= (ns.LOG_LEVELS[level] or 9) end

local function Format(fmt, ...) return select("#", ...) > 0 and string.format(fmt, ...) or fmt end

function ns.Log(level, fmt, ...)
    local inChat = ns.LogAllowed((ns.ChatLevel()), level)
    if not (inChat or ns.DebugSink) then return end
    local msg = Format(fmt, ...)
    if ns.DebugSink then ns.DebugSink(msg) end
    if inChat then print("|cff888888Bargain Basement:|r " .. msg) end
end

function ns.Dbg(fmt, ...) ns.Log("verbose", fmt, ...) end

function ns.Trace(fmt, ...)
    if ns.DebugSink then ns.DebugSink(Format(fmt, ...)) end
end

function ns.Money(copper)
    copper = math.max(0, math.floor(copper or 0))
    if GetMoneyString then return GetMoneyString(copper, true) end
    return C_CurrencyInfo.GetCoinTextureString(copper)
end

-- "1g23s45c": short form for chat and option boxes; reads back with ParseMoney.
function ns.MoneyShort(c)
    c = math.floor(c or 0)
    if c <= 0 then return "0" end
    local g, s, co = math.floor(c / 10000), math.floor(c % 10000 / 100), c % 100
    local out = ""
    if g > 0 then out = out .. g .. "g" end
    if s > 0 then out = out .. s .. "s" end
    if co > 0 then out = out .. co .. "c" end
    return out
end

-- "12g50s", "75s", "30c", "1g 2s 3c"; a plain number is gold. nil if it can't be read.
function ns.ParseMoney(s)
    s = (s or ""):lower():gsub("%s", "")
    if s == "" then return nil end
    if s:match("^%d+$") then return tonumber(s) * 10000 end
    local total, found = 0, false
    for n, unit in s:gmatch("(%d+)([gsc])") do
        found = true
        total = total + tonumber(n) * (unit == "g" and 10000 or unit == "s" and 100 or 1)
    end
    return found and total or nil
end

-- The most you'll pay for one item with this vendor price, or nil (no vendor price: can't judge it).
function ns.PriceCap(vendor, mult, plus)
    if not vendor or vendor <= 0 then return nil end
    mult = tonumber(mult or ns.DB("capMult")) or 1
    plus = tonumber(plus or ns.DB("capPlus")) or 0
    return math.floor(vendor * math.max(0, mult) + math.max(0, plus))
end

function ns.CapText()
    local mult, plus = tonumber(ns.DB("capMult")) or 1, tonumber(ns.DB("capPlus")) or 0
    local t = string.format("vendor x %s", (string.format("%.2f", mult):gsub("0+$", ""):gsub("%.$", "")))
    if plus > 0 then t = t .. " + " .. ns.MoneyShort(plus) end
    return t
end

-- Item key -> string, so one listing group is one table entry.
function ns.KeyString(k)
    return string.format("%d:%d:%d:%d", k.itemID or 0, k.itemLevel or 0, k.itemSuffix or 0, k.battlePetSpeciesID or 0)
end

ns.GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
ns.GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

-- Key Bindings labels (Bindings.xml). The binding system reads these globals by name.
BINDING_HEADER_BARGAINBASEMENT = "Bargain Basement"
BINDING_NAME_BARGAINBASEMENT_BUY = "Buy top listing (one per press)"
BINDING_NAME_BARGAINBASEMENT_TOGGLE = "Open or close Bargain Basement (AH side tab)"
