-- Options: one set of controls, shown on the game's Options > AddOns > Bargain Basement page and in a
-- standalone window (the cog on the Bargain Basement page, /basement config, settings or options), so it opens
-- without closing the AH. Every change applies at once: the current results are re-judged straight away,
-- and anything that needs new AH data (a wider level range) is picked up by the next scan.
local ADDON_NAME, ns = ...

---------------------------------------------------------------------------
-- Setters, shared with the slash commands (UI.lua).
---------------------------------------------------------------------------

local refreshers = {}
local content -- the controls (BuildContent), hosted by the page or the window
function ns.RefreshOptions()
    if not (content and content:IsVisible()) then return end
    for _, fn in ipairs(refreshers) do pcall(fn) end
end

-- reconsider: the change decides which cached items qualify (cap, levels, bags).
local function Applied(reconsider)
    if reconsider and ns.Reconsider then ns.Reconsider() end
    if ns.QueueRefresh then ns.QueueRefresh() end
    ns.RefreshOptions()
end

function ns.SetCapMult(n)
    n = tonumber(n)
    if not n or n <= 0 then return false end
    BargainBasementDB.capMult = n
    Applied(true)
    return true
end

function ns.SetCapPlus(copper)
    copper = tonumber(copper)
    if not copper or copper < 0 then return false end
    BargainBasementDB.capPlus = math.floor(copper)
    Applied(true)
    return true
end

-- n < 0: any level.
function ns.SetLevelsBelow(n)
    n = tonumber(n)
    if not n then return false end
    BargainBasementDB.levelsBelow = n < 0 and -1 or math.floor(n)
    Applied(true)
    return true
end

function ns.SetLevelsAhead(n)
    n = tonumber(n)
    if not n or n < 0 then return false end
    BargainBasementDB.levelsAhead = math.floor(n)
    Applied(true)
    return true
end

-- On/off settings that only change what's listed or when the page opens.
function ns.SetFlag(key, on)
    BargainBasementDB[key] = on and true or false
    Applied(false)
end

function ns.SetRepeatWait(sec)
    sec = tonumber(sec)
    if not sec then return false end
    BargainBasementDB.contScanWait = math.max(5, math.floor(sec))
    Applied(false)
    return true
end

-- SkillUp list: buy units up to SkillUp's price + this many percent.
function ns.SetSkillUpMargin(pct)
    pct = tonumber(pct)
    if not pct or pct < 0 or pct > 1000 then return false end
    BargainBasementDB.skillupMargin = math.floor(pct + 0.5)
    if ns.skillup and ns.skillup.Refresh then ns.skillup.Refresh() end
    Applied(false)
    return true
end

function ns.SetRepeatIdle(min)
    min = tonumber(min)
    if not min then return false end
    BargainBasementDB.contScanIdle = math.max(1, math.floor(min))
    Applied(false)
    return true
end

---------------------------------------------------------------------------
-- Controls
---------------------------------------------------------------------------

local function Label(parent, text, font)
    local fs = parent:CreateFontString(nil, "ARTWORK", font or "GameFontNormal")
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    return fs
end

local function Tip(frame, title, text)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title)
        GameTooltip:AddLine(text, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", GameTooltip_Hide)
end

local function Check(parent, text, get, set, tip)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(24, 24)
    local label = cb.Text or cb.text
    if label then label:SetText(text) label:SetFontObject("GameFontHighlight") end
    cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
    if tip then Tip(cb, text, tip) end
    refreshers[#refreshers + 1] = function() cb:SetChecked(get() and true or false) end
    return cb
end

-- A text box: Enter or leaving it applies; a value that can't be read goes back to the saved one.
local function Box(parent, width, get, set, what)
    local eb = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    eb:SetSize(width, 20)
    eb:SetAutoFocus(false)
    local function Apply(self)
        local text = self:GetText()
        if text ~= get() and not set(text) then ns.Print("That isn't " .. what .. ": " .. text) end
        self:SetText(get())
    end
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEditFocusLost", Apply)
    eb:SetScript("OnEscapePressed", function(self) self:SetText(get()) self:ClearFocus() end)
    refreshers[#refreshers + 1] = function() if not eb:HasFocus() then eb:SetText(get()) end end
    return eb
end

-- Dropdowns are rebuilt only when their text changes (rebuilding closes an open menu).
local function Keep(dd, textOf)
    if not dd then return end
    refreshers[#refreshers + 1] = function()
        local t = textOf()
        if dd.GenerateMenu and t ~= dd.bbText then dd.bbText = t dd:GenerateMenu() end
    end
end

local function Num(v) return tostring(v) end

local function BuildContent()
    local c = CreateFrame("Frame")
    c:SetSize(600, 660)
    local x = 16

    local title = Label(c, "Bargain Basement", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", x, -16)
    local intro = Label(c, "Finds gear upgrades on the Auction House at or near vendor price. Changes apply at once; "
        .. "a wider level range is found by the next scan.", "GameFontHighlightSmall")
    intro:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    intro:SetWidth(560)

    -- Price cap
    local capHead = Label(c, "Price")
    capHead:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -16)
    local capL = Label(c, "Pay at most vendor price x", "GameFontHighlight")
    capL:SetPoint("TOPLEFT", capHead, "BOTTOMLEFT", 0, -10)
    local mult = Box(c, 44, function() return Num(ns.DB("capMult")) end, ns.SetCapMult, "a multiplier")
    mult:SetPoint("LEFT", capL, "RIGHT", 10, 0)
    local plusL = Label(c, "plus", "GameFontHighlight")
    plusL:SetPoint("LEFT", mult, "RIGHT", 8, 0)
    local plus = Box(c, 80, function() return ns.MoneyShort(ns.DB("capPlus")) end,
        function(t) return ns.SetCapPlus(ns.ParseMoney(t)) end, "an amount (like 50s or 1g 20s)")
    plus:SetPoint("LEFT", plusL, "RIGHT", 10, 0)
    Tip(mult, "Price cap", "1.5 = up to one and a half times what the vendor pays. Also /basement cap.")
    Tip(plus, "Price cap: extra", "Added to every cap, like 50s or 1g 20s. Also /basement plus.")

    -- Levels
    local lvHead = Label(c, "Gear levels")
    lvHead:SetPoint("TOPLEFT", capL, "BOTTOMLEFT", 0, -18)
    local belowL = Label(c, "Levels below yours:", "GameFontHighlight")
    belowL:SetPoint("TOPLEFT", lvHead, "BOTTOMLEFT", 0, -10)
    local below = Box(c, 36, function()
        local b = tonumber(ns.DB("levelsBelow")) or 1
        return b < 0 and "all" or Num(b)
    end, function(t) return ns.SetLevelsBelow(t == "all" and -1 or tonumber(t)) end, "a number of levels (or all)")
    below:SetPoint("LEFT", belowL, "RIGHT", 10, 0)
    local any = Check(c, "Any level", function() return (tonumber(ns.DB("levelsBelow")) or 1) < 0 end,
        function(on) ns.SetLevelsBelow(on and -1 or ns.DEFAULTS.levelsBelow) end, "Scan gear of every level up to yours. Slower scans.")
    any:SetPoint("LEFT", below, "RIGHT", 10, 0)
    local aheadL = Label(c, "Levels above yours:", "GameFontHighlight")
    aheadL:SetPoint("LEFT", any, "RIGHT", 90, 0)
    local ahead = Box(c, 36, function() return Num(ns.DB("levelsAhead")) end, ns.SetLevelsAhead, "a number of levels")
    ahead:SetPoint("LEFT", aheadL, "RIGHT", 10, 0)
    Tip(ahead, "Levels above yours", "Gear you can't wear yet, to buy ahead. Also /basement ahead.")

    -- Upgrades
    local upHead = Label(c, "Upgrades")
    upHead:SetPoint("TOPLEFT", belowL, "BOTTOMLEFT", 0, -20)
    local srcL = Label(c, "BiS source:", "GameFontHighlight")
    srcL:SetPoint("TOPLEFT", upHead, "BOTTOMLEFT", 0, -12)
    local src = ns.CreateSourceDropdown and ns.CreateSourceDropdown(c)
    if src then
        src:ClearAllPoints()
        src:SetPoint("LEFT", srcL, "RIGHT", 10, 0)
        Keep(src, function() return ns.SourceText(ns.DB("provider")) end)
    end
    local specL = Label(c, "Spec:", "GameFontHighlight")
    specL:SetPoint("LEFT", srcL, "RIGHT", 190, 0)
    local spec = ns.CreateSpecDropdown and ns.CreateSpecDropdown(c)
    if spec then
        spec:ClearAllPoints()
        spec:SetPoint("LEFT", specL, "RIGHT", 10, 0)
        Keep(spec, function() return ns.SpecText(ns.ChosenSpecKey() or "auto") end)
    end
    local bags = Check(c, "Also scan bags (judged by extra slots)", function() return ns.DB("scanBags") end,
        ns.SetScanBags, "Bigger bags, cheapest per extra slot first. Also the Bags box and /basement bags.")
    bags:SetPoint("TOPLEFT", srcL, "BOTTOMLEFT", -4, -14)
    local all = Check(c, "List items that aren't upgrades too", function() return ns.DB("showAll") end,
        function(on) ns.SetFlag("showAll", on) end, "Also /basement all.")
    all:SetPoint("TOPLEFT", bags, "BOTTOMLEFT", 0, -2)
    local hide = Check(c, "After buying for a slot, hide that slot's other rows until the AH opens again",
        function() return ns.DB("hideBoughtSlot") end, function(on) ns.SetFlag("hideBoughtSlot", on) end,
        "Also /basement hidebought.")
    hide:SetPoint("TOPLEFT", all, "BOTTOMLEFT", 0, -2)

    -- Scanning
    local scHead = Label(c, "Scanning")
    scHead:SetPoint("TOPLEFT", hide, "BOTTOMLEFT", 4, -14)
    local rep = Check(c, "Repeat: scan again by itself while the page is open", function() return ns.DB("contScan") end,
        function(on) ns.SetRepeat(on) Applied(false) end, "Also the Repeat box and /basement repeat.")
    rep:SetPoint("TOPLEFT", scHead, "BOTTOMLEFT", -4, -8)
    local waitL = Label(c, "Seconds between scans:", "GameFontHighlight")
    waitL:SetPoint("TOPLEFT", rep, "BOTTOMLEFT", 4, -10)
    local wait = Box(c, 40, function() return Num(ns.DB("contScanWait")) end, ns.SetRepeatWait, "a number of seconds")
    wait:SetPoint("LEFT", waitL, "RIGHT", 10, 0)
    local idleL = Label(c, "Stop after idle minutes:", "GameFontHighlight")
    idleL:SetPoint("LEFT", wait, "RIGHT", 24, 0)
    local idle = Box(c, 40, function() return Num(ns.DB("contScanIdle")) end, ns.SetRepeatIdle, "a number of minutes")
    idle:SetPoint("LEFT", idleL, "RIGHT", 10, 0)
    local auto = Check(c, "Open Bargain Basement with the Auction House", function() return ns.DB("autoOpenTab") end,
        function(on) ns.SetFlag("autoOpenTab", on) end, "Off: open it from its icon on the AH's right edge. Also /basement autoopen.")
    auto:SetPoint("TOPLEFT", waitL, "BOTTOMLEFT", -4, -12)

    -- SkillUp Forever's shopping list
    local suHead = Label(c, "SkillUp list (with SkillUp Forever)")
    ns.optionsSkillUpHead = suHead -- highlighted when the SkillUp page's cog opens the options
    suHead:SetPoint("TOPLEFT", auto, "BOTTOMLEFT", 4, -14)
    local alts = Check(c, "Count what your alts hold", function() return ns.DB("countAlts") end,
        function(on) ns.SetFlag("countAlts", on); if ns.skillup and ns.skillup.Reload then ns.skillup.Reload() end end,
        "Reagents your other characters hold come off what the SkillUp list says is missing. Hover a row to see who holds them.")
    alts:SetPoint("TOPLEFT", suHead, "BOTTOMLEFT", -4, -6)
    local allSrc = Check(c, "Also vendor and gathered reagents", function() return ns.DB("skillupAllSources") end,
        function(on) ns.SetFlag("skillupAllSources", on); if ns.skillup and ns.skillup.Reload then ns.skillup.Reload() end end,
        "Reagents SkillUp plans only from a vendor (maybe far away, with limited stock) or from gathering are listed too. They're capped at SkillUp's vendor or gathering price plus your margin, so the AH only wins when it's about as cheap.")
    allSrc:SetPoint("TOPLEFT", alts, "BOTTOMLEFT", 0, -2)
    local share = Check(c, "Share live prices with SkillUp Forever", function() return ns.DB("skillupSharePrices") end,
        function(on) ns.SetFlag("skillupSharePrices", on) end,
        "Once the SkillUp list is priced, SkillUp Forever gets the live AH prices found (for this session only), so its plan and costs use them. Needs a SkillUp Forever with API 1.19 or later; older versions are left alone. The page's Re-plan button re-plans with them.")
    share:SetPoint("TOPLEFT", allSrc, "BOTTOMLEFT", 0, -2)
    local marginL = Label(c, "Pay up to SkillUp's price +", "GameFontHighlight")
    marginL:SetPoint("LEFT", alts, "RIGHT", 190, 0)
    local margin = Box(c, 40, function() return Num(ns.DB("skillupMargin")) end, ns.SetSkillUpMargin, "a percentage (0 to 1000)")
    margin:SetPoint("LEFT", marginL, "RIGHT", 10, 0)
    local pctL = Label(c, "%", "GameFontHighlight")
    pctL:SetPoint("LEFT", margin, "RIGHT", 4, 0)
    Tip(margin, "SkillUp list: price cap", "Units listed above SkillUp's planned price plus this are left alone, and the row says how many are under your cap. Also /basement margin <percent>.")

    -- Chat logging
    local logL = Label(c, "Chat logging:", "GameFontHighlight")
    logL:SetPoint("TOPLEFT", share, "BOTTOMLEFT", 4, -18)
    local log = ns.CreateChatLogDropdown and ns.CreateChatLogDropdown(c)
    if log then
        log:ClearAllPoints()
        log:SetPoint("LEFT", logL, "RIGHT", 10, 0)
        Keep(log, function() return (ns.ChatLevel()) end)
    end

    c:SetScript("OnShow", ns.RefreshOptions)
    return c
end

local function Host(frame, x, y)
    content:SetParent(frame)
    content:ClearAllPoints()
    content:SetPoint("TOPLEFT", frame, "TOPLEFT", x or 0, y or 0)
    content:Show()
    ns.RefreshOptions()
end

---------------------------------------------------------------------------
-- The Options > AddOns page and the standalone window
---------------------------------------------------------------------------

local category, window
function ns.OptionsCategory() return category end

local function BuildPage()
    local page = CreateFrame("Frame")
    page.name = "Bargain Basement"
    page:SetScript("OnShow", function(self)
        if window and window:IsShown() then window:Hide() end
        Host(self)
    end)
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        category = Settings.RegisterCanvasLayoutCategory(page, page.name)
        Settings.RegisterAddOnCategory(category)
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(page)
        category = page
    end
end

local function BuildWindow()
    local ok, w = pcall(CreateFrame, "Frame", "BargainBasementOptionsFrame", UIParent, "BasicFrameTemplateWithInset")
    if not ok then w = CreateFrame("Frame", "BargainBasementOptionsFrame", UIParent, "BackdropTemplate") end
    w:SetSize(620, 700)
    w:SetPoint("CENTER")
    w:SetFrameStrata("DIALOG")
    w:SetMovable(true)
    w:EnableMouse(true)
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart", w.StartMoving)
    w:SetScript("OnDragStop", w.StopMovingOrSizing)
    w:SetClampedToScreen(true)
    if w.TitleText then w.TitleText:SetText("Bargain Basement options") end
    tinsert(UISpecialFrames, "BargainBasementOptionsFrame") -- Esc closes it
    w:SetScript("OnShow", function(self) Host(self, 4, -22) end)
    w:Hide()
    return w
end

-- The cog, /basement config, settings and options.
-- section "skillup": open (never close) and point at the SkillUp list settings.
function ns.OpenOptions(section)
    if not content then return ns.PrintSettings() end
    window = window or BuildWindow()
    if section then
        window:Show()
        local head = section == "skillup" and ns.optionsSkillUpHead
        if head then
            head:SetTextColor(0.3, 1, 0.45)
            C_Timer.After(2, function() head:SetTextColor(1, 0.82, 0) end) -- back to GameFontNormal's gold
        end
        return
    end
    if window:IsShown() then window:Hide() else window:Show() end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    content = BuildContent()
    content:Hide()
    BuildPage()
end)
