-- Bargain Basement self-tests. One list, two ways to run it:
--   * in game: /basement test (no other addon needed)
--   * Mechanic's Tests tab, when Mechanic is installed (Mechanic.lua registers ns.tests)
-- Tests never search, buy, bid or cast anything, and never change your settings or data.
-- ns.tests follows MechanicLib's tests contract: getAll, getCategories, run, runAll (-> passed, total),
-- getResult.

local ADDON_NAME, ns = ...

local defs, byId, results = {}, {}, {}
local CATEGORIES = { "Logic", "Client", "Integration" }

local function Add(id, name, category, fn)
    local def = { id = id, name = name, category = category, type = "auto", fn = fn }
    defs[#defs + 1] = def
    byId[id] = def
end

-- Collects { label, value, status } rows. passed is false if any row failed.
local function Checker()
    local c = { details = {}, failed = 0 }
    local function row(label, ok, value)
        if not ok then c.failed = c.failed + 1 end
        c.details[#c.details + 1] = { label = label, value = value, status = ok and "pass" or "fail" }
    end
    function c.eq(label, got, want)
        local ok = got == want
        row(label, ok, ok and tostring(got) or ("got " .. tostring(got) .. ", want " .. tostring(want)))
    end
    function c.ok(label, cond, failText) row(label, cond and true or false, cond and "ok" or (failText or "missing")) end
    function c.warn(label, value) c.details[#c.details + 1] = { label = label, value = value, status = "warn" } end
    function c.result(summary)
        local passed = c.failed == 0
        return passed, passed and summary or (c.failed .. " check(s) failed"), c.details
    end
    return c
end

---------------------------------------------------------------------------
-- Logic
---------------------------------------------------------------------------

-- The demo's guard: while it runs, every buy and look-up is refused. The made-up calls below can't buy anything
-- even without the guard (no cap, no quote, no rows), so a missing guard only fails the count.
Add("logic.demo", "Demo: nothing is bought or looked up while it runs", "Logic", function()
    local c = Checker()
    if ns.demo then
        c.warn("demo running", "end it (/basement demo off) to run this test")
        return c.result("skipped while the demo runs")
    end
    ns.demo = { test = true, refused = 0 }
    local ok, err = pcall(function()
        ns.BuyEntry({ key = "demo:test", listing = { per = 1, cost = 1, at = GetTime(), auctionID = 0 } })
        ns.SkillUpBuy({ itemID = 0, missing = 1 })
        ns.SkillUpCheckPrices({})
        ns.SkillUpCheckNew({})
        ns.SkillUpSharePrices()
        ns.SkillUpReplan()
        ns.SkillUpTrack(0)
    end)
    local refused = ns.demo.refused
    ns.demo = nil
    c.ok("no error", ok, tostring(err))
    c.eq("buys, look-ups, SkillUp Forever price hand-offs and tracking refused", refused, 7)
    c.eq("nothing being bought", ns.State().buying, false)
    local t = { a = 1 }
    local d = { swaps = {}, seen = {} }
    ns.demo = d
    ns.DemoSwap(t, "a", 2); ns.DemoSwap(t, "a", 3)
    ns.demo = nil
    for i = #d.swaps, 1, -1 do local s = d.swaps[i]; s[1][s[2]] = s[3] end
    c.eq("a swapped value comes back", t.a, 1)
    local copy = ns.DemoCopy({ x = { y = 1 } })
    c.eq("settings copy is deep", copy.x.y, 1)
    return c.result("The demo can't buy, look up or keep anything")
end)

-- Demo tooltips never show a real item: other addons add the player's own data (names, counts) to tooltips set
-- from an item (SetHyperlink, SetItemByID, SetBagItem...). A stand-in tooltip records every call.
Add("logic.demotip", "Demo: tooltips are plain text, never a real item", "Logic", function()
    local c = Checker()
    if ns.demo then
        c.warn("demo running", "end it (/basement demo off) to run this test")
        return c.result("skipped while the demo runs")
    end
    local calls = {}
    local tip = setmetatable({}, { __index = function(_, k) return function() calls[#calls + 1] = k end end })
    local function ItemCalls()
        local bad = {}
        for _, k in ipairs(calls) do
            if k == "SetHyperlink" or k:find("Item") or k:find("Bag") or k:find("Unit") then bad[#bad + 1] = k end
        end
        wipe(calls)
        return #bad == 0, table.concat(bad, ", ")
    end
    local rows, linked = 0, 0
    for _, list in ipairs({ "gear", "bags" }) do
        ns.demo = { test = true, list = list }
        local ok, err = pcall(function()
            for _, e in ipairs(ns.DemoResults()) do
                rows = rows + 1
                if e.link then linked = linked + 1 end
                ns.DemoItemTooltip(tip, nil, e)
            end
        end)
        ns.demo = nil
        c.ok(list .. ": tooltips built", ok, tostring(err))
        c.ok(list .. ": no real item in a tooltip", ItemCalls())
    end
    c.ok("demo rows listed", rows > 0)
    c.eq("demo rows with an item link", linked, 0)
    if ns.DemoSkillUpRows and ns.SkillUpRowTooltip then
        ns.demo = { test = true }
        local ok, err = pcall(function()
            for _, r in ipairs((ns.DemoSkillUpRows())) do ns.SkillUpRowTooltip({ entry = r }, tip) end
        end)
        ns.demo = nil
        c.ok("SkillUp: tooltips built", ok, tostring(err))
        c.ok("SkillUp: no real item in a tooltip", ItemCalls())
    end
    return c.result(rows .. " demo rows, plain-text tooltips")
end)

Add("logic.whatsnew", "What's new: highlights table and version order", "Logic", function()
    local c = Checker()
    local list = ns.WhatsNew or {}
    c.ok("has entries", #list > 0)
    for i, e in ipairs(list) do
        c.ok(tostring(e.v) .. " is X.Y.Z", type(e.v) == "string" and e.v:match("^%d+%.%d+%.%d+$") ~= nil)
        if i > 1 then c.ok(e.v .. " older than " .. list[i - 1].v, ns.CompareVersions(list[i - 1].v, e.v) > 0) end
        for n, line in ipairs(e) do c.ok(e.v .. " line " .. n .. " under 90 characters", #line <= 90, #line .. " characters") end
    end
    -- A dev build carries the next release's lines before its tag exists, so only a release build is held to this.
    local Get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local running = ns.RunningVersion()
    if running and list[1] and not ns.IsDevVersion(Get and Get(ADDON_NAME, "Version")) then
        c.ok("newest entry not newer than this build (" .. running .. ")", ns.CompareVersions(list[1].v, running) <= 0)
    end
    c.eq("1.10.0 is newer than 1.9.0", ns.CompareVersions("1.10.0", "1.9.0"), 1)
    c.eq("a dev build compares its X.Y.Z", ns.CompareVersions("v1.1.0-3-gabc1234", "1.1.0"), 0)
    c.eq("nothing new since the newest", #ns.WhatsNewLines(list[1] and list[1].v), 0)
    return c.result(#list .. " versions of highlights")
end)

Add("logic.spec", "Spec from talents, and every class's specs", "Logic", function()
    local c, P = Checker(), ns.PickTree
    c.eq("most points", P({ 0, 5, 3 }), 2)
    c.eq("tie goes to the first tree", P({ 5, 5, 0 }), 1)
    c.eq("no points", P({ 0, 0, 0 }), nil)
    c.eq("no talent data", P(nil), nil)
    for file, specs in pairs(ns.SPECS) do
        c.ok(file .. ": three trees", #specs >= 3 and specs[1].tree == 1)
        c.ok(file .. ": starter spec is one of them", ns.FindSpec(file, ns.STARTER_SPECS[file]) ~= nil)
        for _, s in ipairs(specs) do c.ok(file .. " " .. s.key .. ": icon", s.icon ~= nil) end
    end
    c.eq("druid Restoration is Pawn spec 4", ns.FindSpec("DRUID", "restoration").pawn, 4)
    c.eq("druid bear is ItemTree's feral_tank", ns.FindSpec("DRUID", "bear").it, "feral_tank")
    c.eq("Beast Mastery is ItemTree's beast_mastery", ns.FindSpec("HUNTER", "beastmastery").it, "beast_mastery")
    local s, source = ns.CurrentSpec()
    c.ok("spec in effect: " .. tostring(s and s.label) .. " (" .. tostring(source) .. ")", s ~= nil)
    return c.result("Specs resolve")
end)

Add("logic.value", "Net cost, best-value order and bought slots", "Logic", function()
    local c = Checker()
    c.eq("net cost", ns.NetCost({ minPrice = 500, vendor = 300 }), 200)
    c.eq("net cost from the listing", ns.NetCost({ minPrice = 500, vendor = 300, listing = { per = 350 } }), 50)
    c.ok("free upgrade beats a paid one", ns.ValueScore(1, 0) > ns.ValueScore(50, 10))
    c.ok("more % per copper wins", ns.ValueScore(20, 100) > ns.ValueScore(30, 300))
    local function row(pct, price, vendor, extra)
        local v = { status = "upgrade", pct = pct }
        for k, x in pairs(extra or {}) do v[k] = x end
        return { verdict = v, minPrice = price, vendor = vendor, ratio = price / vendor }
    end
    c.ok("cheap +10% before dear +30%", ns.ValueLess(row(10, 120, 100), row(30, 400, 100)))
    c.ok("gear before bags", ns.ValueLess(row(1, 900, 100), row(nil, 200, 100, { slots = 4 })))
    c.ok("bags: cheaper per slot first", ns.ValueLess(row(nil, 300, 100, { slots = 4 }), row(nil, 200, 100, { slots = 1 })))
    c.ok("upgrades before the rest", ns.ValueLess(row(1, 900, 100), { verdict = { status = "no" }, minPrice = 1, vendor = 1, ratio = 1 }))
    c.eq("full name from the link", ns.RowName({ name = "Willow Pants", link = "|cff1eff00|Hitem:1:0:0:0:0:0:-5:0|h[Willow Pants of the Owl]|h|r" }), "Willow Pants of the Owl")
    c.ok("suffix not looked up yet", ns.RowName({ name = "Willow Pants", itemKey = { itemSuffix = 5 } }):find("of ...", 1, true))
    c.eq("plain item", ns.RowName({ name = "Seer's Cape", itemKey = { itemSuffix = 0 } }), "Seer's Cape")
    c.eq("robe and chest are one slot", ns.SlotGroup("INVTYPE_ROBE"), ns.SlotGroup("INVTYPE_CHEST"))
    c.eq("two-hander and one-hander share the main hand", ns.SlotGroup("INVTYPE_2HWEAPON"), ns.SlotGroup("INVTYPE_WEAPON"))
    return c.result("Best value first")
end)

Add("logic.chatlog", "Chat logging levels and the build default", "Logic", function()
    local c, A = Checker(), ns.LogAllowed
    c.eq("off hides basic", A("off", "basic"), false)
    c.eq("basic shows basic", A("basic", "basic"), true)
    c.eq("basic hides verbose", A("basic", "verbose"), false)
    c.eq("verbose shows basic", A("verbose", "basic"), true)
    c.eq("unknown level hides", A("verbose", "trace"), false)
    c.eq("release tag", ns.IsDevVersion("1.2.0"), false)
    c.eq("release tag with v", ns.IsDevVersion("v1.2.0"), false)
    c.eq("git describe", ns.IsDevVersion("v1.2.0-3-gabc1234"), true)
    c.eq("dirty commit", ns.IsDevVersion("81f1df1-dirty"), true)
    c.eq("unfilled token", ns.IsDevVersion("@project-version@"), true)
    c.eq("dev", ns.IsDevVersion("dev"), true)
    c.eq("bare hash", ns.IsDevVersion("81f1df1"), true)
    c.eq("candidate tag", ns.IsDevVersion("candidate/v0.1.0"), true)
    c.eq("X-Dev-Build line", ns.IsDevVersion("1.2.0", "1"), true)
    c.eq("empty X-Dev-Build line", ns.IsDevVersion("1.2.0", ""), false)
    c.eq("default is off on every build", ns.DefaultChatLevel(), "off")
    -- The one-time upgrade, on throwaway tables (never the saved settings).
    local U = ns.UpgradeChatLog
    local t1 = {}; U(t1, true)
    c.eq("dev install with no choice keeps basic", t1.chatLog, "basic")
    local t2 = { chatLog = "verbose" }; U(t2, true)
    c.eq("a saved verbose is never reset", t2.chatLog, "verbose")
    local t3 = { chatLog = "off" }; U(t3, true)
    c.eq("a saved off stays off", t3.chatLog, "off")
    local t4 = {}; U(t4, false)
    c.eq("release install stays at the default", t4.chatLog, nil)
    local t5 = { chatLogUpgraded = true }; U(t5, true)
    c.eq("runs only once", t5.chatLog, nil)
    local t6 = {}; U(t6, true, true)
    c.eq("a fresh dev install starts at the default", t6.chatLog, nil)
    -- /basement debug, on throwaway tables.
    local D = ns.DebugToggle
    local d1 = { chatLog = "basic" }
    c.eq("debug turns verbose on", D(d1), "verbose")
    d1.chatLog = "verbose"
    c.eq("debug again returns to the level before", D(d1), "basic")
    local d2 = {}; D(d2); d2.chatLog = "verbose"
    c.eq("debug from the default returns to the default", D(d2), "default")
    local d3 = { chatLog = "off" }; D(d3); d3.chatLog = "verbose"
    c.eq("debug from off returns to off", D(d3), "off")
    local level, chosen = ns.ChatLevel()
    c.ok("level in effect: " .. level .. (chosen and " (chosen)" or " (default)"), ns.LOG_LEVELS[level] ~= nil)
    return c.result("Chat logging levels work")
end)

Add("logic.parsemoney", "Money typed into settings is read correctly", "Logic", function()
    local c, P = Checker(), ns.ParseMoney
    c.eq("50s", P("50s"), 5000)
    c.eq("12g50s", P("12g50s"), 125000)
    c.eq("1g 2s 3c (spaces)", P("1g 2s 3c"), 10203)
    c.eq("plain number = gold", P("2"), 20000)
    c.eq("0", P("0"), 0)
    c.eq("nonsense", P("abc"), nil)
    for _, v in ipairs({ 1, 99, 100, 10001, 1234567 }) do c.eq("round trip " .. v .. "c", P(ns.MoneyShort(v)), v) end
    return c.result("Gold, silver and copper all parse")
end)

Add("logic.pricecap", "Price cap: vendor x mult + plus", "Logic", function()
    local c, Cap = Checker(), ns.PriceCap
    c.eq("1.5x of 1s", Cap(100, 1.5, 0), 150)
    c.eq("vendor + 50s", Cap(100, 1, 5000), 5100)
    c.eq("vendor or less", Cap(1234, 1, 0), 1234)
    c.eq("rounds down", Cap(3, 1.5, 0), 4)
    c.eq("no vendor price", Cap(0, 2, 0), nil)
    c.eq("unknown vendor price", Cap(nil, 2, 0), nil)
    c.eq("negative plus is ignored", Cap(100, 1, -50), 100)
    return c.result("Caps come out as set")
end)

Add("logic.pawn", "Pawn: asked once it's ready, and its answer is used", "Logic", function()
    local c, ready, info = Checker(), false, nil
    -- A stand-in with only what Pawn shows other addons (never the real one, and no PawnIsInitialized).
    local G = { PawnIsReady = function() return ready end, PawnGetItemData = function(link) return { Link = link } end,
        PawnIsItemAnUpgrade = function() return info end }
    local scales = ns.PawnSpecScales
    ns.PawnSpecScales = function() return nil end
    local ok, err = pcall(function()
        c.eq("Starting: wait", ns.AskPawn("item:1", G).status, "pending")
        ready = true
        c.eq("Ready, no upgrade", ns.AskPawn("item:1", G).status, "no")
        info = { { ScaleName = "a", LocalizedScaleName = "A", PercentUpgrade = 0.25 } }
        local v = ns.AskPawn("item:1", G)
        c.eq("Ready, an upgrade", v.status, "upgrade")
        c.eq("Its size in %", v.pct, 25)
        G.PawnIsReady = nil
        c.eq("A Pawn without PawnIsReady is asked", ns.AskPawn("item:1", G).status, "upgrade")
    end)
    ns.PawnSpecScales = scales
    c.ok("Ran", ok, tostring(err))
    return c.result("Pawn's verdict and % come through")
end)

Add("logic.level", "Level requirement and levels ahead", "Logic", function()
    local c, L = Checker(), ns.LevelBlock
    c.eq("same level", L(20, 20, 0), nil)
    c.eq("one level too high", L(21, 20, 0), 21)
    c.eq("within 2 levels ahead", L(22, 20, 2), nil)
    c.eq("beyond levels ahead", L(23, 20, 2), 23)
    c.eq("no requirement", L(nil, 1, 0), nil)
    c.eq("one below is scanned", ns.TooLow(19, 20, 1), false)
    c.eq("two below is not", ns.TooLow(18, 20, 1), true)
    c.eq("default: 5 levels below", ns.DEFAULTS.levelsBelow, 5)
    c.eq("default: 1 level above", ns.DEFAULTS.levelsAhead, 1)
    c.eq("below all", ns.TooLow(1, 20, -1), false)
    c.eq("floor at level 1", ns.LevelFloor(1, 1), 0)
    return c.result("Gear is listed only when you can wear it in time")
end)

-- /basement settings and /basement options (the wow-mod-dev standard), through the real slash handler on
-- both aliases. PrintSettings is swapped for a counter, so nothing is printed and no setting changes.
-- Bare /basement, help and an unknown word, through the real slash handler. The actions are swapped for
-- counters (nothing printed, no window shown).
Add("logic.help", "Bare command, help and unknown words", "Logic", function()
    local c, handler = Checker(), SlashCmdList and SlashCmdList.BARGAINBASEMENT
    if type(handler) ~= "function" then c.ok("slash handler", false) return c.result("") end
    local realBare, realHelp, realPrint, realJournal = ns.BareCommand, ns.PrintHelp, ns.Print, ns.Journal
    local n = { bare = 0, help = 0 }
    local printed
    ns.BareCommand = function() n.bare = n.bare + 1 end
    ns.PrintHelp = function() n.help = n.help + 1 end
    ns.Print = function(msg) printed = msg end
    ns.Journal = function() end
    local ok, err = pcall(function()
        handler(""); handler("  ")
        handler("help"); handler("?"); handler("HELP")
        handler("frobnicate")
    end)
    ns.BareCommand, ns.PrintHelp, ns.Print, ns.Journal = realBare, realHelp, realPrint, realJournal
    c.ok("ran without errors", ok, tostring(err))
    c.eq("bare command does the main thing", n.bare, 2)
    c.eq("help and ? list the commands", n.help, 3)
    c.ok("unknown word: one line pointing to help", printed and printed:find("Unknown command 'frobnicate'", 1, true)
        and printed:find("/basement help", 1, true), tostring(printed))
    return c.result("Bare command and help work")
end)

Add("logic.settings", "settings, options and config open the options, on every alias", "Logic", function()
    local c, handler = Checker(), SlashCmdList and SlashCmdList.BARGAINBASEMENT
    c.ok("/basement registered", SLASH_BARGAINBASEMENT1 == "/basement")
    c.ok("/bbase registered", SLASH_BARGAINBASEMENT2 == "/bbase")
    c.ok("slash handler", type(handler) == "function")
    if type(handler) ~= "function" then return c.result("") end
    -- Stubbed, so the test opens no window and prints nothing.
    local realOpen, realPrint, opened, printed = ns.OpenOptions, ns.PrintSettings, 0, 0
    ns.OpenOptions = function() opened = opened + 1 end
    ns.PrintSettings = function() printed = printed + 1 end
    for _, word in ipairs({ "settings", "options", "config", "  OPTIONS ", "Settings" }) do
        local before = opened
        local ok, err = pcall(handler, word)
        c.ok("'" .. word .. "'", ok and opened == before + 1, ok and "didn't open the options" or tostring(err))
    end
    local ok, err = pcall(handler, "settings list")
    c.ok("'settings list' prints them", ok and printed == 1, ok and "didn't print the settings" or tostring(err))
    ns.OpenOptions, ns.PrintSettings = realOpen, realPrint
    return c.result("Every alias opens the options")
end)

Add("logic.text", "Upgrade column text and order", "Logic", function()
    local c = Checker()
    c.ok("percent", ns.UpgradeText({ status = "upgrade", pct = 12.34 }):find("+12.3%", 1, true))
    c.ok("borrowed percent", ns.UpgradeText({ status = "upgrade", pct = 7, pctBy = "Pawn" }):find("+7.0%", 1, true))
    c.ok("empty slot instead of a percent", ns.UpgradeText({ status = "upgrade", empty = true, pct = 50 }):find("empty slot", 1, true))
    c.ok("no percent for a no", not ns.UpgradeText({ status = "no", pct = 3 }):find("%", 1, true))
    c.ok("upgrade without a size says upgrade", ns.UpgradeText({ status = "upgrade" }):find("upgrade", 1, true))
    c.ok("closed spec dropdown leaves out (talents)", not ns.SpecText("auto", true, true):find("(", 1, true))
    c.ok("empty slot", ns.UpgradeText({ status = "upgrade", empty = true }):find("empty slot", 1, true))
    c.ok("bag slots", ns.UpgradeText({ status = "upgrade", slots = 4 }):find("+4 slots", 1, true))
    c.ok("later level", ns.UpgradeText({ status = "upgrade", pct = 5, needLevel = 30 }):find("lvl 30", 1, true))
    c.eq("key string", ns.KeyString({ itemID = 7, itemLevel = 20, itemSuffix = 5 }), "7:20:5:0")
    return c.result("Upgrades read and sort right")
end)

---------------------------------------------------------------------------
-- Client: what Bargain Basement needs from this WoW client
---------------------------------------------------------------------------

Add("client.events", "Every event Bargain Basement listens for exists", "Client", function()
    local c, missing = Checker(), {}
    for e in pairs(ns.missingEvents) do missing[#missing + 1] = e end
    table.sort(missing)
    c.ok("Events this client doesn't have", #missing == 0, table.concat(missing, ", "))
    return c.result("All events registered")
end)

Add("laglens.state", "LagLens report: small and plain", "Client", function()
    local c = Checker()
    local s, n, plain = ns.LagProvide(), 0, true
    for k, v in pairs(s) do
        n = n + 1
        local tv = type(v)
        if type(k) ~= "string" or not (tv == "number" or tv == "boolean" or tv == "string") then plain = false end
    end
    c.ok("At most 20 values", n <= 20, n .. " values")
    c.ok("Only numbers, booleans and short strings", plain)
    c.ok("Count and Mark helpers exist", ns.LagCount ~= nil and ns.LagMark ~= nil)
    -- Worst case for a slow recheck: LagLens keeps 60 characters of a mark and 80 of a value.
    local big = { ms = 9999, n = 99999 }
    local pass, asks, split = ns.LagRecheckText("info+bag+equip+prov+spec", 15490, 9999, 9999,
        { ItemTree = big, Pawn = big, FLB = big, LOF = big })
    c.ok("Recheck mark fits 60 characters", #pass <= 60, #pass .. ": " .. pass)
    c.ok("Asks mark fits 60 characters", #asks <= 60, #asks .. ": " .. asks)
    c.ok("Recheck split fits 80 characters", #split <= 80, #split .. ": " .. split)
    return c.result((LagLens and "LagLens is here: " or "No LagLens (helpers do nothing): ") .. n .. " values")
end)

Add("client.ah", "Auction House API", "Client", function()
    local c, AH = Checker(), C_AuctionHouse
    c.ok("C_AuctionHouse", AH)
    if AH then
        -- Everything Scan.lua and Buy.lua call. (Keep in step: grep for "C_AuctionHouse." in them.)
        for _, fn in ipairs({ "SendBrowseQuery", "RequestMoreBrowseResults", "GetBrowseResults", "HasFullBrowseResults",
            "SendSearchQuery", "IsThrottledMessageSystemReady", "GetNumItemSearchResults", "GetItemSearchResultInfo",
            "PlaceBid" }) do
            c.ok(fn, type(AH[fn]) == "function")
        end
    end
    if not (Enum and Enum.ItemClass) then c.warn("Enum.ItemClass", "missing: using class IDs 1, 2 and 4") end
    c.ok("GetCursorPosition (continual scanning's idle stop)", type(GetCursorPosition) == "function")
    return c.result("Everything the scan and Buy call is there")
end)

Add("client.items", "Item, tooltip and list API", "Client", function()
    local c = Checker()
    c.ok("GetItemInfo", type(ns.GetItemInfo) == "function")
    c.ok("GetItemInfoInstant", type(ns.GetItemInfoInstant) == "function")
    c.ok("Item:CreateFromItemID", Item and Item.CreateFromItemID)
    c.ok("ITEM_MIN_LEVEL", type(ITEM_MIN_LEVEL) == "string")
    c.ok("FauxScrollFrame_Update", type(FauxScrollFrame_Update) == "function")
    if not (C_ClassTalents and C_Traits) then c.warn("C_ClassTalents / C_Traits", "missing: Auto spec uses your class's starter spec") end
    c.ok("UnitGUID (spec saved per character)", type(UnitGUID) == "function")
    local tmpl = C_XMLUtil and C_XMLUtil.GetTemplateInfo and C_XMLUtil.GetTemplateInfo("QuestLogTabButtonTemplate")
    if not tmpl then c.warn("QuestLogTabButtonTemplate", "missing: the side tab is a plain icon button") end
    if not (Settings and Settings.RegisterCanvasLayoutCategory) then c.warn("Settings.RegisterCanvasLayoutCategory", "missing: no Options > AddOns page; the cog and /basement config still open the options") end
    c.ok("Options page registered (Options > AddOns)", ns.OptionsCategory and ns.OptionsCategory() ~= nil, "not registered")
    local AH = C_AuctionHouse or {}
    for _, f in ipairs({ "MakeItemKey", "GetNumCommoditySearchResults", "GetCommoditySearchResultInfo", "GetItemKeyInfo",
        "StartCommoditiesPurchase", "ConfirmCommoditiesPurchase", "CancelCommoditiesPurchase" }) do
        c.ok("C_AuctionHouse." .. f .. " (SkillUp list)", type(AH[f]) == "function")
    end
    c.ok("Key binding labels (Bindings.xml)", type(BINDING_NAME_BARGAINBASEMENT_BUY) == "string")
    c.ok("ChatEdit_InsertLink (Link)", type(ChatEdit_InsertLink) == "function")
    if not (MenuUtil and MenuUtil.CreateContextMenu) then c.warn("MenuUtil.CreateContextMenu", "missing: right-click links instead of a menu") end
    local okDD, dd = pcall(CreateFrame, "DropdownButton", nil, nil, "WowStyle1DropdownTemplate")
    if okDD and dd then dd:Hide() else c.warn("DropdownButton", "missing: no upgrade source dropdown; /basement provider still works") end
    if not ((C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata) then c.warn("GetAddOnMetadata", "missing: no addon icons") end
    c.ok("GetInventoryItemLink", type(GetInventoryItemLink) == "function")
    local C = C_Container
    c.ok("GetContainerNumSlots (bag check)", (C and C.GetContainerNumSlots) or GetContainerNumSlots)
    c.ok("GetContainerNumFreeSlots (bag type)", (C and C.GetContainerNumFreeSlots) or GetContainerNumFreeSlots)
    if type(CONTAINER_SLOTS) ~= "string" then c.warn("CONTAINER_SLOTS", "missing: assuming \"%d Slot %s\"") end
    local P = C_AddOnProfiler
    if not (P and P.GetAddOnMetric and Enum and Enum.AddOnProfilerMetric) or (P.IsEnabled and not P.IsEnabled()) then
        c.warn("C_AddOnProfiler", "missing or off: the SkillUp list waits until SkillUp Forever has been quiet for 90 seconds")
    end
    if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then
        c.warn("C_TooltipInfo.GetHyperlink", "missing: class / armor skill checks are left to the upgrade addon")
    end
    return c.result("Item data and the results list work")
end)

---------------------------------------------------------------------------
-- Integration
---------------------------------------------------------------------------

Add("integration.provider", "Upgrade check addon (Pawn, LootOptimizer Forever, Forever Leveling BiS or ItemTree)", "Integration", function()
    local c = Checker()
    local p, why = ns.Provider()
    if p then c.ok("Upgrades judged by " .. p, true) else c.warn("No upgrade check", why) end
    if _G.PawnGetItemData or _G.PawnIsItemAnUpgrade then
        c.ok("Pawn: PawnGetItemData", type(_G.PawnGetItemData) == "function")
        c.ok("Pawn: PawnIsItemAnUpgrade", type(_G.PawnIsItemAnUpgrade) == "function")
        -- Pawn finishes starting a few seconds after login, sometimes after the login self-test: not a failure.
        if type(_G.PawnIsReady) ~= "function" then c.warn("Pawn: PawnIsReady", "missing: Pawn is asked without knowing if it's ready")
        elseif not PawnIsReady() then c.warn("Pawn ready", "not yet (still starting; checks wait for it)") end
    end
    if _G.LOF then
        local U = LOF.Resolver and LOF.Resolver.Upgrade
        c.ok("LOF: Resolver.Upgrade.GetTooltipInfo", U and type(U.GetTooltipInfo) == "function")
        c.ok("LOF: Resolver.Upgrade.IsEnabled", U and type(U.IsEnabled) == "function")
        if U and U.IsEnabled and not U.IsEnabled() then c.warn("LOF", "its Upgrade Advisor is off: LOF calls nothing an upgrade") end
    end
    local F = _G.ForeverLevelingBiS_API
    if F then
        c.ok("FLB: API version 2 or later", (F.version or 1) >= 2, "version " .. tostring(F.version))
        for _, fn in ipairs({ "GetGain", "ScoreItem", "OnChanged" }) do c.ok("FLB: " .. fn, type(F[fn]) == "function") end
    end
    local I = rawget(_G, "ItemTreeAPI")
    if type(I) == "table" then
        c.ok("ItemTree: API version 1 or later", (I.version or 0) >= 1, "version " .. tostring(I.version))
        for _, fn in ipairs({ "IsReady", "GetItemFacts" }) do c.ok("ItemTree: " .. fn, type(I[fn]) == "function") end
        if type(I.IsReady) == "function" and not I.IsReady() then c.warn("ItemTree data", "not loaded yet (asked for on the first check)") end
    end
    return c.result("Using " .. tostring(p or "no upgrade check"))
end)

-- What you wear can't be an upgrade over itself: a cheap end-to-end check of the upgrade path.
Add("integration.equipped", "Your equipped gear isn't called an upgrade", "Integration", function()
    local c, n = Checker(), 0
    -- Paired slots (rings, trinkets, main and off hand): a second copy of what you wear really can be an upgrade,
    -- filling the other slot when it's empty or beating the weaker of the pair, so those warn instead of failing.
    local PAIR = { [11] = 12, [12] = 11, [13] = 14, [14] = 13, [16] = 17, [17] = 16 }
    for slot = 1, 18 do
        local link = GetInventoryItemLink("player", slot)
        if link and slot ~= 4 then -- 4: shirt
            local v = ns.CheckItem(link)
            n = n + 1
            local partnerEmpty = PAIR[slot] and not GetInventoryItemLink("player", PAIR[slot])
            if v.status == "pending" then c.warn("slot " .. slot, "data still loading")
            elseif PAIR[slot] and v.status == "upgrade" then
                c.warn("slot " .. slot, partnerEmpty and "its pair slot is empty, so another one would fill it"
                    or "another one would replace the weaker of the pair")
            else c.ok("slot " .. slot .. " is not an upgrade", v.status ~= "upgrade", "called an upgrade") end
        end
    end
    if n == 0 then c.warn("Equipped items", "none to check") end
    return c.result(n .. " equipped items checked")
end)

Add("logic.skillupHidden", "SkillUp list: no reload while its page is hidden", "Logic", function()
    local c, su = Checker(), ns.skillup
    if not (su and su.Reload) then return c.result("no SkillUp list") end
    -- A stand-in hidden page and a counting stand-in for SkillUpRows (never asks SkillUp, never searches).
    local page, rowsFn, skips, calls = su.page, ns.SkillUpRows, su.skips or 0, 0
    su.page = { IsShown = function() return false end }
    ns.SkillUpRows = function() calls = calls + 1; return {} end
    local ok, err = pcall(su.Reload, true)
    su.page, ns.SkillUpRows = page, rowsFn
    c.ok("Reload ran", ok, tostring(err))
    c.eq("Hidden: SkillUp's list not read", calls, 0)
    c.eq("Hidden: one skip counted", (su.skips or 0) - skips, 1)
    return c.result("hidden reloads skipped")
end)

Add("logic.skillupAsk", "SkillUp list: SkillUp is asked only while it's idle", "Logic", function()
    local c, ask = Checker(), ns.skillupAsk
    if ns.demo then return c.result("the demo never asks") end
    -- A stand-in SkillUp (never the real one); its real answers are put back after.
    local kept, api, idle = {}, ns.SkillUpAPI, ns.SkillUpIdle
    for k, v in pairs(ask) do kept[k] = v end
    local calls, busy = 0, true
    local ok, err = pcall(function()
        ask.answers, ask.why, ask.stale, ask.notBefore, ask.held, ask.got, ask.subscribed = {}, {}, {}, {}, {}, {}, true
        ns.SkillUpIdle = function() return not busy end
        ns.SkillUpAPI = function() return { ShoppingList = function()
            calls = calls + 1
            return { { profession = "Tailoring", skillLine = 197, items = { { itemID = 2589, need = 8, missing = 8 } } } }
        end } end
        local none, _, why = ns.SkillUpAsk("ShoppingList")
        c.ok("Busy: not asked", none == nil and why == "loading" and calls == 0, calls .. " calls")
        busy = false
        c.ok("Idle: asked once", ns.SkillUpAsk("ShoppingList") and ns.SkillUpAsk("ShoppingList") and calls == 1, calls .. " calls")
        busy, ask.stale.ShoppingList = true, true
        local last, before = ns.SkillUpAsk("ShoppingList")
        c.ok("Busy after a change: its last answer, marked", last and before and calls == 1, calls .. " calls")
        ask.held[2589] = (ask.held[2589] or 0) - 3
        c.eq("What your bags gained since", ns.SkillUpGained(2589), 3)
        busy, ask.notBefore.ShoppingList = false, GetTime() + 60
        ns.SkillUpAsk("ShoppingList")
        c.ok("Not asked again right after a slow answer", calls == 1 and ns.SkillUpPaused(), calls .. " calls")
    end)
    wipe(ask)
    for k, v in pairs(kept) do ask[k] = v end
    ns.SkillUpAPI, ns.SkillUpIdle = api, idle
    c.ok("Ran", ok, tostring(err))
    return c.result("asked only while idle")
end)

Add("logic.skillupRecipe", "SkillUp list: a recipe scroll has a price limit", "Logic", function()
    local c = Checker()
    local RECIPE, SCROLL = (Enum and Enum.ItemClass and Enum.ItemClass.Recipe) or 9, 10321
    if select(6, ((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant)(SCROLL)) ~= RECIPE
        or (((C_Item and C_Item.GetItemCount) or GetItemCount)(SCROLL, true) or 0) > 0 then
        c.warn("Test scroll", "not a recipe on this client, or you hold it")
        return c.result("skipped")
    end
    -- A stand-in answer in SkillUp's shape: it calls the scroll a "train" step (never asks SkillUp).
    local api, ask = ns.SkillUpAPI, ns.SkillUpAsk
    ns.SkillUpAPI = function() return { IsTracked = function() return true end } end
    ns.SkillUpAsk = function() return { { name = "Tailoring", skillLineID = 197,
        steps = { { kind = "train", itemID = SCROLL, cost = 5000 } } } } end
    local ok, rows = pcall(ns.SkillUpRecipeRows)
    ns.SkillUpAPI, ns.SkillUpAsk = api, ask
    c.ok("Ran", ok, tostring(rows))
    local r = ok and rows[1]
    c.eq("SkillUp's price", r and r.price, 5000)
    c.ok("Its profession", r and r.professions and r.professions.Tailoring)
    c.eq("Limit: its price + your margin", r and ns.SkillUpRowCap(r, true), ns.SkillUpCap(5000, tonumber(ns.DB("skillupMargin")) or 10))
    local market, was = ns.skillupMarket, ns.skillupMarket.byItem[SCROLL]
    market.byItem[SCROLL] = { isCommodity = false, listed = 1, lots = { { per = 2000000, qty = 1, stack = 1 } } }
    local ok2, q = pcall(ns.SkillUpQuote, r or {}, true)
    local _, shared = ns.SkillUpLivePrices({ r })
    market.byItem[SCROLL] = was
    c.eq("Listed far above it: none to buy", ok2 and q and q.units, 0)
    c.eq("Its live price isn't handed to SkillUp", shared, 0)
    return c.result("limited to SkillUp's price + your margin")
end)

Add("logic.skillup", "SkillUp list: rows from SkillUp Forever's shopping list", "Logic", function()
    local c = Checker()
    -- A made-up list in the shape SkillUp Forever's API returns (never asks SkillUp, never searches).
    -- Your name as Syndicator stores it: on Forever "First Last" (UnitName returns the surname separately).
    local first, surname = UnitName("player")
    local myFullName = (surname and surname ~= "") and (first .. " " .. surname) or first
    local lists = { { profession = "Tailoring", items = {
        -- The second "alt" is you (SkillUp's list can include you on Forever): it must not count.
        { itemID = 2589, need = 20, have = 5, missing = 15, source = "auction", price = 30,
            alt = { { name = "Alt", count = 4 }, { name = myFullName, count = 5 } } },
        { itemID = 2589, need = 6, missing = 6, source = "auction", price = 30 },
        { itemID = 2320, need = 10, missing = 10, source = "vendor", price = 10 },
        { itemID = 2321, need = 3, missing = 0, source = "auction", price = 50 },
        { itemID = 4306, need = 2, missing = 2, source = "unknown" },
    } } }
    local rows = ns.SkillUpRows(lists, nil, false)
    c.eq("vendor-only and covered items left out (option off)", rows and #rows, 2)
    local withVendor = ns.SkillUpRows(lists, nil, true)
    c.eq("vendor-only items listed (option on)", withVendor and #withVendor, 3)
    local vendorRow
    for _, r in ipairs(withVendor or {}) do if r.itemID == 2320 then vendorRow = r end end
    c.eq("vendor-only item capped at the vendor price", vendorRow and vendorRow.price, 10)
    c.eq("vendor-only: the AH must beat the vendor", ns.SkillUpRowCap({ price = 100, vendorOnly = true }, true), 99)
    c.eq("AH item: SkillUp's price + your margin", ns.SkillUpRowCap({ price = 100 }, true), 100 + math.floor(100 * (tonumber(ns.DB("skillupMargin")) or 10) / 100 + 0.5))
    local cloth = rows and rows[1]
    c.eq("the same item adds up", cloth and cloth.need, 26)
    c.eq("alts held (you left out)", cloth and cloth.altHeld, 4)
    c.eq("missing, alts " .. (ns.DB("countAlts") and "counted" or "not counted"), cloth and cloth.missing, ns.DB("countAlts") and 17 or 21)
    c.eq("no price sorts last", rows and rows[2] and rows[2].price, nil)
    -- An item SkillUp plans partly from a limited vendor: its vendor share is bought on the AH too.
    local split = ns.SkillUpRows({ { profession = "Alchemy", items = {
        { itemID = 785, need = 1, have = 0, missing = 1, source = "vendor", price = 5 },
        { itemID = 785, need = 9, have = 9, missing = 0, source = "auction", price = 30 },
    } } })
    local mr = split and split[1]
    c.eq("vendor share of an AH item: missing", mr and mr.missing, 1)
    c.eq("vendor share of an AH item: SkillUp's AH price", mr and mr.price, 30)
    local two = { { profession = "Tailoring", skillLine = 197, items = { { itemID = 2589, need = 2, missing = 2, source = "auction" } } },
        { profession = "Alchemy", skillLine = 171, items = { { itemID = 785, need = 3, missing = 3, source = "auction" } } } }
    local onlyAlch, _, routes, used = ns.SkillUpRows(two, 171)
    c.eq("one profession: only its reagents", onlyAlch and #onlyAlch == 1 and onlyAlch[1].itemID, 785)
    c.eq("the menu lists every tracked profession", routes and #routes, 2)
    local _, _, _, fallback = ns.SkillUpRows(two, 164)
    c.eq("an untracked choice falls back to All", fallback, nil)
    c.ok("mail and recipes left out of a made-up list", cloth and cloth.pending == 0)
    c.ok("SkillUpPending reads", type(ns.SkillUpPending(2589)) == "number")
    -- The cap and the cost of what's missing, on made-up listings.
    c.eq("cap: price + 10%", ns.SkillUpCap(100, 10), 110)
    if ns.WhatsNewTitleVersion then
        local newest = ns.WhatsNew and ns.WhatsNew[1] and ns.WhatsNew[1].v
        local tv = ns.WhatsNewTitleVersion(nil, nil)
        c.ok("What's new title names the newest entry or the running version", tv ~= nil and (tv == newest or tv == ns.RunningVersion()))
    end
    local d, p = ns.SkillUpVsPlan(100, 10, 1250)
    c.eq("vs plan: dearer", d, 250)
    c.eq("vs plan: percent", p, 25)
    c.eq("vs plan: no SkillUp price", ns.SkillUpVsPlan(nil, 10, 1250), nil)
    c.eq("no price, no cap", ns.SkillUpCap(nil, 10), nil)
    local lots = { { per = 90, qty = 5 }, { per = 105, qty = 10 }, { per = 150, qty = 50 } }
    local q = ns.SkillUpCover(lots, 12, 110, false)
    c.eq("commodity: units under the cap", q.units, 12)
    c.eq("commodity: cost", q.cost, 5 * 90 + 7 * 105)
    c.eq("commodity: listed under the cap", q.under, 15)
    local short = ns.SkillUpCover(lots, 40, 110, false)
    c.eq("short: only what's under the cap", short.units, 15)
    local whole = ns.SkillUpCover(lots, 7, 110, true)
    c.eq("item auctions: whole stacks", whole.units, 15)
    -- The AH groups identical 1-item auctions into one result (qty 18): missing 1 buys one auction, not all 18.
    local grouped = ns.SkillUpCover({ { per = 177776, qty = 18, stack = 1 } }, 1, nil, true)
    c.eq("grouped auctions: one auction", grouped.units, 1)
    c.eq("grouped auctions: one auction's cost", grouped.cost, 177776)
    c.eq("grouped auctions: all listed", grouped.under, 18)
    local stacks = ns.SkillUpCover({ { per = 10, qty = 15, stack = 5 } }, 7, nil, true)
    c.eq("grouped stacks: two stacks of 5", stacks.units, 10)
    c.eq("no cap: cheapest first", ns.SkillUpCover(lots, 60, nil, false).units, 60)
    -- Live prices for SkillUp: the average of the missing units from the cheapest listings, without the limit.
    -- A made-up item, removed again (never searches, never sends anything).
    local fakeID, market = 999999001, ns.skillupMarket
    market.byItem[fakeID] = { isCommodity = true, lots = { { per = 100, qty = 2 }, { per = 300, qty = 10 } } }
    local live = ns.SkillUpLivePrices({ { itemID = fakeID, missing = 4, price = 100 } })
    market.byItem[fakeID] = nil
    c.eq("live price for SkillUp: average of the missing units", live[fakeID], 200)
    local api = ns.SkillUpAPI()
    if api then
        if not ns.SkillUpFeedAPI() then c.warn("SkillUp live prices and Re-plan", "this SkillUp Forever is older than API 1.19: not used") end
        c.ok("SkillUp API version 1", api.version == 1)
        c.ok("SkillUp ShoppingList", type(api.ShoppingList) == "function")
        if type(api.Subscribe) ~= "function" then c.warn("SkillUp Subscribe", "missing: the list refreshes when the page opens") end
    else
        c.warn("SkillUp Forever", "not loaded: no SkillUp list")
    end
    return c.result("SkillUp rows add up")
end)

Add("integration.data", "Saved data loaded", "Integration", function()
    local c = Checker()
    c.ok("BargainBasementDB", type(BargainBasementDB) == "table", "not loaded yet")
    c.ok("Slash command", SlashCmdList and SlashCmdList.BARGAINBASEMENT)
    return c.result("Settings and commands are in place")
end)

Add("integration.journal", "Test journal (for release testing)", "Integration", function()
    local c = Checker()
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    c.ok("GetAddOnMetadata", type(meta) == "function")
    local v = meta and meta(ADDON_NAME, "Version")
    c.ok("version in the .toc", type(v) == "string" and v ~= "" and not v:find("@project%-version@"))
    c.ok("ns.Journal", type(ns.Journal) == "function")
    local j = BargainBasementDB and BargainBasementDB.journal
    c.ok("journal is a list", j == nil or type(j) == "table")
    c.ok("journal is capped", j == nil or #j <= 200)
    return c.result("Entries are tagged with version " .. tostring(v))
end)

---------------------------------------------------------------------------
-- Runner
---------------------------------------------------------------------------

local clock = debugprofilestop or function() return GetTime() * 1000 end

local function Run(id)
    local def = byId[id]
    if not def then return nil end
    local start = clock()
    local ok, passed, message, details = pcall(def.fn)
    if not ok then passed, message, details = false, "Error: " .. tostring(passed), nil end
    local r = { passed = passed, message = message, details = details, duration = (clock() - start) / 1000 }
    results[id] = r
    return r
end

local function RunAll()
    local passed = 0
    for _, d in ipairs(defs) do
        if Run(d.id).passed then passed = passed + 1 end
    end
    return passed, #defs
end

ns.tests = {
    getAll = function()
        local list = {}
        for i, d in ipairs(defs) do
            list[i] = { id = d.id, name = d.name, category = d.category, type = d.type }
        end
        return list
    end,
    getCategories = function() return CATEGORIES end,
    run = Run,
    runAll = RunAll,
    getResult = function(id) return results[id] end,
}

-- /basement test: run everything and print the failures (and any notes).
function ns.RunTests()
    local passed, total = RunAll()
    for _, d in ipairs(defs) do
        local r = results[d.id]
        if not r.passed then
            ns.Print("|cffff4040FAIL|r " .. d.name .. ": " .. tostring(r.message))
        end
        for _, row in ipairs(r.details or {}) do
            if row.status == "fail" then
                print("    " .. row.label .. ": " .. tostring(row.value))
            elseif row.status == "warn" then
                ns.Print("|cffffcc00note|r " .. row.label .. ": " .. tostring(row.value))
            end
        end
    end
    ns.Print(string.format("Self-test: %d passed, %d failed.%s", passed, total - passed,
        passed == total and " |cff33ff99All good.|r" or ""))
    return passed == total
end
