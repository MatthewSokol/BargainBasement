-- The Bargain Basement page (docked to the right of the Auction House, opened by its side tab: Tab.lua) and the
-- slash commands.
-- Each row: item, slot, price (per item), vendor price, price / vendor, upgrade size, and a Buy button.
-- A Buy click buys that one listing (or, when its listing isn't fresh, re-checks it first).
local ADDON_NAME, ns = ...
local ui = {}
ns.ui = ui

local ROWS, ROW_H, WIDTH, TOP = 14, 24, 620, 104
local COLS = { -- x offset, width, justify
    item = { 30, 176, "LEFT" }, slot = { 208, 66, "LEFT" }, price = { 276, 58, "RIGHT" },
    vendor = { 336, 58, "RIGHT" }, ratio = { 396, 58, "RIGHT" }, up = { 456, 70, "RIGHT" },
}

local refreshQueued = false
function ns.QueueRefresh()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0.2, function() refreshQueued = false; if ui.Refresh then ui.Refresh() end end)
end

local function Text(parent, col, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fs:SetPoint("LEFT", parent, "LEFT", col[1], 0)
    fs:SetWidth(col[2])
    fs:SetJustifyH(col[3])
    fs:SetWordWrap(false)
    return fs
end

local function Short(c)
    c = math.floor(c or 0)
    if c >= 10000 then return string.format("%dg%02ds", c / 10000, c % 10000 / 100) end
    if c >= 100 then return string.format("%ds%02dc", c / 100, c % 100) end
    return c .. "c"
end

local function CreateRow(parent, i)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(WIDTH - 44, ROW_H)
    row:SetPoint("TOPLEFT", 12, -TOP - (i - 1) * ROW_H)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("LEFT", 4, 0)
    for k, col in pairs(COLS) do row[k] = Text(row, col) end
    row.buy = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.buy:SetSize(46, 20)
    row.buy:SetPoint("RIGHT", 0, 0)
    row.buy:SetText("Buy")
    -- One click = at most one purchase (a hardware event per PlaceBid).
    row.buy:SetScript("OnClick", function() ns.BuyEntry(row.entry) end)
    row.buy:SetScript("OnEnter", function(b)
        local e = row.entry
        if not e then return end
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        if ns.IsFresh(e) then
            GameTooltip:SetText("Buy this one for " .. ns.Money(e.listing.cost))
        else
            GameTooltip:SetText("Check the listing")
            GameTooltip:AddLine("Its price may have changed. This click buys nothing; the next one does.", 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    row.buy:SetScript("OnLeave", GameTooltip_Hide)
    row:SetScript("OnEnter", function(r)
        if r.entry and r.entry.demoTip and ns.DemoItemTooltip then return ns.DemoItemTooltip(GameTooltip, r, r.entry) end
        if not (r.entry and r.entry.link) then return end
        GameTooltip:SetOwner(r, "ANCHOR_LEFT")
        GameTooltip:SetHyperlink(r.entry.link)
        local v = r.entry.verdict
        if v and v.pctBy and v.pct then
            GameTooltip:AddLine(string.format("Bargain Basement: upgrade by %s, +%.1f%% sized by %s",
                ns.PROVIDER_NAMES[v.by] or tostring(v.by), v.pct, ns.PROVIDER_NAMES[v.pctBy] or v.pctBy), 0.6, 0.87, 0.67, true)
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(r, button)
        ns.NoteActivity()
        local e = r.entry
        if not e then return end
        if button == "RightButton" then ui.RowMenu(r, e)
        elseif e.link and IsModifiedClick("CHATLINK") then ns.LinkEntry(e) end
    end)
    return row
end

-- Put an item's link in chat: into the open chat box, or open one with it.
function ns.LinkEntry(e)
    if not (e and e.link) then return end
    if ChatEdit_InsertLink and ChatEdit_InsertLink(e.link) then return end
    if ChatFrame_OpenChat then ChatFrame_OpenChat(e.link) end
end

-- Right-click on a row: Link to chat, and Buy (or Check) that one listing. A menu click is one hardware
-- event, so Buy here is still one ns.BuyEntry call per click. Without the menu API, right-click links.
function ui.RowMenu(owner, e)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return ns.LinkEntry(e) end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(ns.RowName(e))
        root:CreateButton("Link to chat", function() ns.LinkEntry(e) end)
        if e.listing ~= false then
            root:CreateButton(ns.IsFresh(e) and ("Buy for " .. ns.Money(e.listing.cost)) or "Check the listing",
                function() ns.BuyEntry(e) end)
        end
    end)
end

-- The row "Buy top" acts on: the first listed upgrade (or unchecked) that still has a listing.
function ns.TopEntry()
    for _, e in ipairs(ui.list or ns.Results()) do
        local s = e.verdict and e.verdict.status
        if e.listing ~= false and s ~= "no" then return e end
    end
end

local function UpdateBuyTop()
    local b = ui.panel and ui.panel.buyTop
    if not b then return end
    local e = ns.TopEntry()
    b:SetText(not e and "Buy top" or (ns.IsFresh(e) and "Buy top: " or "Check top: ") .. ns.RowName(e))
    b:SetEnabled(e ~= nil and not ns.State().buying)
end

local function StatusLine()
    local s = ns.State()
    local provider, why = ns.Provider()
    local scanText
    if not s.scanActive then scanText = "Click Scan."
    elseif not s.scanDone then scanText = string.format("Scanning... page %d, %d gear groups", s.pages, s.groups)
    elseif s.lookupsLeft > 0 then scanText = string.format("Checking listings %d/%d", s.lookupsDone, s.lookupsTotal)
    else scanText = string.format("Done: %d gear groups%s", s.groups, s.interrupted and " (interrupted)" or "") end
    return scanText .. "\nCap: " .. ns.CapText()
end

-- The warning line under the buttons: no upgrade check, or an upgrade addon judging another spec.
local function WarningLine()
    local provider, why, note = ns.Provider()
    if not provider then return "No upgrade check: " .. why end
    return note or (ns.SpecWarning and ns.SpecWarning(provider)) or ""
end

function ui.Refresh()
    if ns.RefreshOptions then ns.RefreshOptions() end
    local p = ui.panel
    if not (p and p:IsShown()) then return end
    ns.LagCount("refresh", 1)
    p.status:SetText(StatusLine())
    if p.warn then p.warn:SetText(WarningLine()) end
    if p.spec and ns.UpdateSpecDropdown then ns.UpdateSpecDropdown(p.spec) end
    if p.chatLog and ui.UpdateChatLog then ui.UpdateChatLog() end
    if p.bagsCheck then p.bagsCheck:SetChecked(ns.DB("scanBags")) end
    if ui.UpdateSource then ui.UpdateSource() end
    local list = ns.Results()
    ui.list = list
    local offset = FauxScrollFrame_GetOffset(p.scroll)
    FauxScrollFrame_Update(p.scroll, #list, ROWS, ROW_H)
    for i = 1, ROWS do
        local row, e = p.rows[i], list[i + offset]
        row.entry = e
        if e then
            local price = e.listing and e.listing.per or e.minPrice
            local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality or 1]
            row.icon:SetTexture(e.icon)
            row.item:SetText((color and color.hex or "") .. ns.RowName(e) .. "|r")
            row.slot:SetText(e.equipLoc and _G[e.equipLoc] or "")
            row.price:SetText(Short(price))
            row.vendor:SetText(Short(e.vendor))
            local net = ns.NetCost(e)
            row.ratio:SetText(not net and "" or net <= 0 and ("|cff33ff99" .. (net < 0 and "-" .. Short(-net) or "free") .. "|r")
                or Short(net))
            row.up:SetText(ns.UpgradeText(e.verdict))
            row.buy:SetText(ns.IsFresh(e) and "Buy" or "Check")
            row.buy:SetEnabled(not ns.State().buying)
            row:Show()
        else
            row:Hide()
        end
    end
    p.empty:SetShown(#list == 0 and ns.State().scanDone and ns.State().lookupsLeft == 0)
    p.count:SetText(#list > 0 and (#list .. " found, best value first") or "")
    UpdateBuyTop()
end

function ui.UpdateRepeat(left, idle)
    local p = ui.panel
    if not (p and p:IsShown()) then return end
    p.repeatCheck:SetChecked(ns.DB("contScan") and not idle)
    p.repeatLabel:SetText(left and left > 0 and string.format("Repeat (%ds)", math.ceil(left)) or "Repeat")
end

---------------------------------------------------------------------------
-- Upgrade source dropdown: Auto, each upgrade addon (with its own icon when installed), None.
---------------------------------------------------------------------------

local function Icon(tex) return tex and ("|T" .. tex .. ":16:16|t ") or "" end

function ns.SourceText(key)
    if key == "none" then return "No upgrade check" end
    if key == "auto" then
        local p = ns.Provider()
        for _, s in ipairs(ns.PROVIDERS) do
            if s.id == p then return "Auto: " .. Icon(ns.AddonIcon(s.folder)) .. ns.PROVIDER_NAMES[p] end
        end
        return "Auto: none installed"
    end
    for _, s in ipairs(ns.PROVIDERS) do
        if s.key == key then return Icon(s.ready() and ns.AddonIcon(s.folder)) .. ns.PROVIDER_NAMES[s.id] end
    end
    return key
end

-- Rebuild the dropdown only when its text would change (an addon finished loading, the source changed):
-- rebuilding on every refresh would close it while open.
function ui.UpdateSource()
    local dd = ui.panel and ui.panel.source
    if not (dd and dd.GenerateMenu) then return end
    local text = ns.SourceText(ns.DB("provider"))
    if text ~= ui.sourceText then ui.sourceText = text; dd:GenerateMenu() end
end

function ns.CreateSourceDropdown(p)
    local ok, dd = pcall(CreateFrame, "DropdownButton", nil, p, "WowStyle1DropdownTemplate")
    if not ok or not dd or not dd.SetupMenu then return nil end -- older client: /basement provider still works
    dd:SetWidth(160)
    dd:SetPoint("TOPRIGHT", -12, -28)
    local function IsSelected(key) return ns.DB("provider") == key end
    dd:SetupMenu(function(_, root)
        root:CreateTitle("Upgrades judged by")
        root:CreateRadio(ns.SourceText("auto"), IsSelected, ns.SetProvider, "auto")
        for _, s in ipairs(ns.PROVIDERS) do
            local ok, why = ns.ProviderAvailable(s)
            local text = ok and ns.SourceText(s.key) or ("|cff888888" .. ns.PROVIDER_NAMES[s.id] .. " (" .. why .. ")|r")
            -- SetProvider refuses an unavailable source too, in case the menu lets the click through.
            local r = root:CreateRadio(text, IsSelected, ns.SetProvider, s.key)
            if not ok and r.SetEnabled then r:SetEnabled(false) end
        end
        root:CreateRadio(ns.SourceText("none"), IsSelected, ns.SetProvider, "none")
    end)
    if dd.SetSelectionTranslator then dd:SetSelectionTranslator(function(sel) return ns.SourceText(sel.data) end) end
    dd:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("BiS source")
        GameTooltip:AddLine("Which addon decides what's an upgrade. Auto uses ItemTree, then Pawn, then LootOptimizer Forever, then Forever Leveling BiS. Addons that aren't installed or are disabled can't be picked. Bags are judged by slot count either way.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    dd:SetScript("OnLeave", GameTooltip_Hide)
    return dd
end

---------------------------------------------------------------------------
-- Chat logging dropdown (bottom right): Off, Basic, and Verbose on dev builds or once chosen.
---------------------------------------------------------------------------

local LOG_LABELS = { off = "Off", basic = "Basic", verbose = "Verbose" }

local function ChatLogSetTo(level)
    ns.SetChatLevel(level)
    if ns.Journal then ns.Journal("sm-chatlog", true, "set " .. level) end
end

function ns.CreateChatLogDropdown(p)
    local ok, dd = pcall(CreateFrame, "DropdownButton", nil, p, "WowStyle1DropdownTemplate")
    if not ok or not dd or not dd.SetupMenu then return nil end -- older client: /basement log still works
    dd:SetWidth(140)
    dd:SetPoint("BOTTOMRIGHT", -30, 8)
    dd:SetupMenu(function(_, root)
        root:CreateTitle("Chat logging")
        local function IsSelected(level) return (ns.ChatLevel()) == level end
        local levels = { "off", "basic" }
        if ns.IsDevBuild() or (ns.ChatLevel()) == "verbose" then levels[3] = "verbose" end
        for _, level in ipairs(levels) do root:CreateRadio(LOG_LABELS[level], IsSelected, ChatLogSetTo, level) end
    end)
    if dd.SetSelectionTranslator then
        dd:SetSelectionTranslator(function(sel) return "Chat log: " .. (LOG_LABELS[sel.data] or sel.data) end)
    end
    dd:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Chat logging")
        GameTooltip:AddLine("Basic: when a scan starts and finishes. Verbose: detail for chasing problems. Purchases and warnings always show. Also /basement log.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    dd:SetScript("OnLeave", GameTooltip_Hide)
    return dd
end

function ui.UpdateChatLog()
    local dd = ui.panel and ui.panel.chatLog
    if not (dd and dd.GenerateMenu) then return end
    local level = ns.ChatLevel()
    if level ~= ui.chatLogShown then ui.chatLogShown = level; dd:GenerateMenu() end
end

-- The Bargain Basement page: docked to the right of the AH, opened and closed by its side tab (Tab.lua).
-- Docked to the AH (Tab.lua); before the AH exists (the demo), on its own in the middle of the screen.
local function CreatePanel()
    local ah = AuctionHouseFrame
    local host = ah or UIParent
    local p = CreateFrame("Frame", "BargainBasementFrame", host, "BackdropTemplate")
    p:SetSize(WIDTH, TOP + ROWS * ROW_H + 46)
    if ah then p:SetPoint("TOPLEFT", ah, "TOPRIGHT", 0, 0) else p:SetPoint("CENTER", -150, 40) end
    p:SetFrameLevel(host:GetFrameLevel() + 20)
    p:EnableMouse(true)
    p:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8x8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    p:SetBackdropColor(0.04, 0.04, 0.04, 1)
    p:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    p:Hide()
    local title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -7)
    title:SetText("Bargain Basement")
    p:SetScript("OnShow", function() ns.QueueRefresh() end)

    local close = CreateFrame("Button", nil, p, "UIPanelCloseButton")
    close:SetSize(24, 24)
    close:SetPoint("TOPRIGHT", -2, -1)
    close:SetScript("OnClick", function()
        if p.bbSlot and ns.CloseSideTab then ns.CloseSideTab(p) else p:Hide() end
    end)
    local cog = CreateFrame("Button", nil, p)
    cog:SetSize(18, 18)
    cog:SetPoint("RIGHT", close, "LEFT", -2, 0)
    cog:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    cog:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    cog:SetScript("OnClick", function() ns.OpenOptions() end)
    cog:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Options")
        GameTooltip:AddLine("Price cap, gear levels, upgrade source, spec, bags, Repeat, chat logging. Also /basement config and Options > AddOns.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    cog:SetScript("OnLeave", GameTooltip_Hide)
    p.cog = cog

    local scanBtn = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    scanBtn:SetSize(80, 22)
    scanBtn:SetPoint("TOPLEFT", 10, -28)
    scanBtn:SetText("Scan")
    scanBtn:SetScript("OnClick", function() ns.NoteActivity(); ns.StartScan() end)

    local rc = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    rc:SetSize(22, 22)
    rc:SetPoint("LEFT", scanBtn, "RIGHT", 6, 0)
    rc:SetScript("OnClick", function(b) ns.SetRepeat(b:GetChecked()); ns.QueueRefresh() end)
    p.repeatCheck = rc
    p.repeatLabel = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    p.repeatLabel:SetPoint("LEFT", rc, "RIGHT", 0, 0)
    p.repeatLabel:SetWidth(70)
    p.repeatLabel:SetJustifyH("LEFT")
    p.repeatLabel:SetText("Repeat")

    local bc = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    bc:SetSize(22, 22)
    bc:SetPoint("LEFT", p.repeatLabel, "RIGHT", 2, 0)
    bc:SetScript("OnClick", function(b) ns.SetScanBags(b:GetChecked()) end)
    bc:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Bags")
        GameTooltip:AddLine("Also scan bags of every level, listed when bigger than your smallest bag.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    bc:SetScript("OnLeave", GameTooltip_Hide)
    p.bagsCheck = bc
    local bl = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    bl:SetPoint("LEFT", bc, "RIGHT", 0, 0)
    bl:SetText("Bags")

    p.source = ns.CreateSourceDropdown(p)
    p.spec = ns.CreateSpecDropdown and ns.CreateSpecDropdown(p, p.source)
    -- Labels in a right-aligned column, left of each dropdown.
    local function Label(dd, text)
        if not dd then return nil end
        local l = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        l:SetWidth(64)
        l:SetJustifyH("RIGHT")
        l:SetPoint("RIGHT", dd, "LEFT", -4, 0)
        l:SetText(text)
        return l
    end
    p.sourceLabel = Label(p.source, "BiS source:")
    p.specLabel = Label(p.spec, "Spec:")
    p.warn = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    p.warn:SetPoint("TOPLEFT", 14, -60)
    p.warn:SetPoint("RIGHT", p, "RIGHT", -250, 0)
    p.warn:SetJustifyH("LEFT")
    p.warn:SetTextColor(1, 0.8, 0)

    p.status = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.status:SetPoint("TOPLEFT", bl, "TOPRIGHT", 10, 8)
    if p.sourceLabel then p.status:SetPoint("RIGHT", p.sourceLabel, "LEFT", -6, 0) else p.status:SetPoint("RIGHT", -10, 0) end
    p.status:SetJustifyH("LEFT")

    local header = CreateFrame("Frame", nil, p)
    header:SetSize(WIDTH - 44, 14)
    header:SetPoint("TOPLEFT", 12, -TOP + 16)
    local names = { item = "Item", slot = "Slot", price = "AH price", vendor = "Vendor", ratio = "Net cost", up = "Upgrade %" }
    for k, col in pairs(COLS) do Text(header, col, "GameFontNormalSmall"):SetText(names[k]) end

    p.scroll = CreateFrame("ScrollFrame", nil, p, "FauxScrollFrameTemplate")
    p.scroll:SetPoint("TOPLEFT", 12, -TOP)
    p.scroll:SetPoint("BOTTOMRIGHT", -30, 38)
    p.scroll:SetScript("OnVerticalScroll", function(s, offset)
        FauxScrollFrame_OnVerticalScroll(s, offset, ROW_H, ui.Refresh)
    end)
    p.rows = {}
    for i = 1, ROWS do p.rows[i] = CreateRow(p, i) end

    p.empty = p:CreateFontString(nil, "OVERLAY", "GameFontDisableLarge")
    p.empty:SetPoint("CENTER", 0, -20)
    p.empty:SetText("No bargains under your cap right now.")
    p.count = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    p.chatLog = ns.CreateChatLogDropdown(p)
    if p.chatLog then p.count:SetPoint("RIGHT", p.chatLog, "LEFT", -8, 0) else p.count:SetPoint("BOTTOMRIGHT", -30, 16) end

    -- Buy top: a named button, so /click BargainBasementBuyButton works in a macro and the key binding
    -- can click it. Each press buys at most one listing (or only re-checks it), like a row's Buy.
    local bt = CreateFrame("Button", "BargainBasementBuyButton", p, "UIPanelButtonTemplate")
    bt:SetSize(300, 24)
    bt:SetPoint("BOTTOMLEFT", 12, 10)
    bt:SetText("Buy top")
    bt:SetScript("OnClick", function()
        local su = BargainBasementSkillUpFrame
        if su and su:IsVisible() and ns.SkillUpBuy then return ns.SkillUpBuy(ns.SkillUpNext()) end
        ns.NoteActivity(); ns.BuyEntry(ns.TopEntry())
    end)
    bt:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Buy the top listing")
        GameTooltip:AddLine("One purchase per press. Also: a key in Key Bindings > AddOns, or a macro with /click BargainBasementBuyButton.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    bt:SetScript("OnLeave", GameTooltip_Hide)
    p.buyTop = bt
    ui.panel = p
end

-- The page without the AH (the demo shows it on its own), made once.
function ns.EnsurePanel()
    if not ui.panel then CreatePanel() end
    return ui.panel
end

local function Setup()
    if ui.panel or not AuctionHouseFrame then return end
    CreatePanel()
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, { "ADDON_LOADED", "AUCTION_HOUSE_SHOW" })
-- The side tab is made the first time the AH shows, a frame later (after ATT's, so ATT keeps the top place).
-- The page opens only from its tab (or /basement, the key binding), or with the AH when autoOpenTab is on.
-- db.hidden is from 0.1.0's docked window: cleared.
ev:SetScript("OnEvent", function(_, event, a1)
    if event == "ADDON_LOADED" and a1 ~= "Blizzard_AuctionHouseUI" and a1 ~= ADDON_NAME then return end
    if BargainBasementDB then BargainBasementDB.hidden = nil; Setup() end
    if event == "AUCTION_HOUSE_SHOW" and ui.panel then
        C_Timer.After(0, function()
            ns.CreateTab()
            if ns.DB("autoOpenTab") and AuctionHouseFrame:IsShown() then ns.ShowTab() end
        end)
    end
end)

---------------------------------------------------------------------------
-- Slash commands: /basement (also /bbase). /bb belongs to BetterBags.
---------------------------------------------------------------------------

local HELP = {
    "/basement config - the options window (also: settings, options; Options > AddOns)   /basement settings list - print them",
    "/basement scan - scan the AH (the AH must be open)",
    "/basement cap <x> - pay at most x times the vendor price (now %s)",
    "/basement plus <money> - plus this much on top, e.g. 50s or 0 (now %s)",
    "/basement ahead <n> - also list gear you can wear within n levels (now %s)",
    "/basement below <n>||all - scan gear needing your level down to n levels lower (now %s)",
    "/basement provider auto||pawn||lof||flb||itemtree||none - who judges upgrades (now %s)",
    "/basement spec [auto||<spec>] - which spec upgrades are for (now %s)",
    "/basement all - also list items that aren't upgrades (now %s)",
    "/basement bags - also scan bags, any level (now %s)",
    "/basement hidebought - after buying, hide that slot's other rows until the AH reopens (now %s)",
    "/basement repeat [seconds||idle <minutes>] - continual scanning",
    "/basement show||hide||toggle - the Bargain Basement page   /basement autoopen - open it with the AH (now %s)   /basement skillup - SkillUp Forever's shopping list (/basement margin <percent> - its price cap)   /basement test - self-tests",
    "/basement log off||basic||verbose - chat logging (now %s; /basement debug switches verbose on and off)",
    "/basement demo - a two-minute tour of every feature with made-up listings (next||back||off)   /basement whatsnew - what's new in this version",
}

-- /basement help (or ?): every command, one line each.
function ns.PrintHelp()
    ns.Print("commands (/basement config opens the options):")
    print(HELP[1])
    print(HELP[2])
    print(HELP[3]:format(ns.DB("capMult")))
    print(HELP[4]:format(ns.MoneyShort(ns.DB("capPlus"))))
    print(HELP[5]:format(ns.DB("levelsAhead")))
    local below = tonumber(ns.DB("levelsBelow")) or ns.DEFAULTS.levelsBelow
    print(HELP[6]:format(below < 0 and "all" or below))
    print(HELP[7]:format(ns.DB("provider")))
    print(HELP[8]:format(ns.SpecText(ns.ChosenSpecKey() or "auto")))
    print(HELP[9]:format(ns.DB("showAll") and "on" or "off"))
    print(HELP[10]:format(ns.DB("scanBags") and "on" or "off"))
    print(HELP[11]:format(ns.DB("hideBoughtSlot") and "on" or "off"))
    print(HELP[12])
    print(HELP[13]:format(ns.DB("autoOpenTab") and "on" or "off"))
    print(HELP[14]:format((ns.ChatLevel())))
    print(HELP[15])
end

-- /basement settings list: each setting and the command that changes it (the options window is /basement config).
-- The upgrade source and Bags can also be changed in the window.
function ns.PrintSettings()
    local onoff = function(k) return ns.DB(k) and "on" or "off" end
    local below = tonumber(ns.DB("levelsBelow")) or ns.DEFAULTS.levelsBelow
    local p = ns.Provider()
    ns.Print("settings (change with the command after each):")
    print("  Price cap: " .. ns.CapText() .. "  - /basement cap <x>, /basement plus <money>")
    print("  Gear levels: your level down to " .. (below < 0 and "any" or below) .. " lower, up to "
        .. ns.DB("levelsAhead") .. " higher  - /basement below <n>||all, /basement ahead <n>")
    print("  Bags: " .. onoff("scanBags") .. "  - Bags box in the window, or /basement bags")
    print("  Upgrade source: " .. ns.DB("provider") .. " (now " .. tostring(p and ns.PROVIDER_NAMES[p] or "none")
        .. ")  - BiS source dropdown, or /basement provider auto||pawn||lof||flb||itemtree||none")
    print("  Spec: " .. ns.SpecText(ns.ChosenSpecKey() or "auto") .. "  - Spec dropdown in the window, or /basement spec auto||<spec>")
    print("  Hide a slot after buying for it: " .. onoff("hideBoughtSlot") .. "  - /basement hidebought")
    print("  Open Bargain Basement with the AH: " .. onoff("autoOpenTab") .. "  - /basement autoopen")
    print("  Non-upgrades listed: " .. onoff("showAll") .. "  - /basement all")
    print("  Repeat: " .. onoff("contScan") .. ", every " .. ns.DB("contScanWait") .. "s, stops after "
        .. ns.DB("contScanIdle") .. " idle min  - Repeat box, /basement repeat [seconds||idle <minutes>]")
    local level, chosen = ns.ChatLevel()
    print("  Chat logging: " .. level .. (chosen and "" or " (default)")
        .. "  - Chat log dropdown in the window, or /basement log off||basic||verbose")
end

-- /basement alone: the main thing. With the AH open, show the window; otherwise a short quick start.
function ns.BareCommand()
    if ui.panel and AuctionHouseFrame and AuctionHouseFrame:IsShown() then ns.ShowTab() return end
    ns.Print("finds gear upgrades on the Auction House at or near vendor price.")
    print("  Open the Auction House and click the Bargain Basement icon on its right edge. Click Scan, then Buy (one item per click).")
    print("  New here? /basement demo is a two-minute tour. /basement help lists the commands; /basement config opens the options.")
end

local SETTINGS_WORDS = { settings = true, options = true, config = true }


-- Bags on/off: hides or shows the bag rows at once; a rescan finds bags that weren't scanned.
function ns.SetScanBags(on)
    BargainBasementDB.scanBags = on and true or false
    ns.Print("Bags are " .. (on and "scanned (click Scan to find them)" or "not scanned") .. ".")
    if ns.Reconsider then ns.Reconsider() end
    if ns.RefreshOptions then ns.RefreshOptions() end
end

SLASH_BARGAINBASEMENT1, SLASH_BARGAINBASEMENT2 = "/basement", "/bbase"
SlashCmdList.BARGAINBASEMENT = function(msg)
    local cmd, rest = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    local db = BargainBasementDB
    if cmd == "" then ns.BareCommand()
    elseif cmd == "help" or cmd == "?" then
        ns.PrintHelp()
        if ns.Journal then ns.Journal("sm-help", true, "help") end
    elseif SETTINGS_WORDS[cmd] then if rest == "list" then ns.PrintSettings() else ns.OpenOptions() end
    elseif cmd == "scan" then ns.StartScan()
    elseif cmd == "cap" and tonumber(rest) and tonumber(rest) > 0 then
        ns.SetCapMult(rest); ns.Print("Cap: " .. ns.CapText())
    elseif cmd == "plus" and ns.ParseMoney(rest) then
        ns.SetCapPlus(ns.ParseMoney(rest)); ns.Print("Cap: " .. ns.CapText())
    elseif cmd == "ahead" and tonumber(rest) then
        ns.SetLevelsAhead(math.max(0, tonumber(rest))); ns.Print("Levels ahead: " .. db.levelsAhead)
    elseif cmd == "below" and (rest == "all" or tonumber(rest)) then
        ns.SetLevelsBelow(rest == "all" and -1 or math.max(0, tonumber(rest)))
        ns.Print("Gear scanned: " .. (db.levelsBelow < 0 and "any level" or ("your level down to " .. db.levelsBelow .. " lower"))
            .. ".")
    elseif cmd == "provider" and (rest == "auto" or rest == "pawn" or rest == "lof" or rest == "flb" or rest == "itemtree" or rest == "none") then
        if ns.SetProvider(rest) then
            local p, why = ns.Provider()
            ns.Print("Upgrade check: " .. (p and ns.PROVIDER_NAMES[p] or ("none (" .. why .. ")")))
        end
    elseif cmd == "spec" then
        local specs, file = ns.ClassSpecs()
        if rest ~= "" and (rest == "auto" or ns.FindSpec(file, rest)) then
            ns.SetSpec(rest)
            ns.Print("Spec: " .. ns.SpecText(ns.ChosenSpecKey() or "auto") .. ".")
        else
            local keys = {}
            for _, s in ipairs(specs) do keys[#keys + 1] = s.key end
            ns.Print("Spec: " .. ns.SpecText(ns.ChosenSpecKey() or "auto") .. ". Change: /basement spec auto||" .. table.concat(keys, "||"))
        end
    elseif cmd == "hidebought" then
        ns.SetFlag("hideBoughtSlot", not ns.DB("hideBoughtSlot"))
        ns.Print("After a purchase, that slot's other rows are " .. (db.hideBoughtSlot and "hidden until the AH opens again" or "kept") .. ".")
        ns.QueueRefresh()
    elseif cmd == "bags" then
        ns.SetScanBags(not ns.DB("scanBags"))
    elseif cmd == "all" then
        ns.SetFlag("showAll", not ns.DB("showAll")); ns.Print("Non-upgrades are " .. (db.showAll and "listed" or "hidden") .. ".")
    elseif cmd == "repeat" then
        local a, b = rest:match("^(%S*)%s*(%S*)$")
        if a == "idle" and tonumber(b) then
            ns.SetRepeatIdle(b); ns.Print("Continual scanning stops after " .. db.contScanIdle .. " idle minutes.")
        elseif tonumber(a) then
            ns.SetRepeatWait(a); ns.Print("Continual scanning waits " .. db.contScanWait .. "s between scans.")
        else
            ns.SetRepeat(not ns.DB("contScan")); ns.QueueRefresh(); ns.Print("Continual scanning " .. (db.contScan and "on" or "off") .. ".")
        end
    elseif cmd == "show" or cmd == "hide" or cmd == "toggle" then
        if not (ui.panel and AuctionHouseFrame and AuctionHouseFrame:IsShown()) then ns.Print("Open the Auction House first.")
        elseif cmd == "toggle" then ns.ToggleTab()
        elseif cmd == "show" then ns.ShowTab()
        else ns.HideTab() end
    elseif cmd == "skillup" then
        ns.ShowSkillUp()
    elseif cmd == "margin" then
        if ns.SetSkillUpMargin(rest) then ns.Print("SkillUp list: pay up to SkillUp's price + " .. ns.DB("skillupMargin") .. "%.")
        else ns.Print("SkillUp list cap: SkillUp's price + " .. (tonumber(ns.DB("skillupMargin")) or 10) .. "%. Change: /basement margin <percent>") end
    elseif cmd == "autoopen" then
        ns.SetFlag("autoOpenTab", not ns.DB("autoOpenTab"))
        ns.Print("Bargain Basement " .. (db.autoOpenTab and "opens with the AH" or "opens from its side tab only") .. ".")
    elseif cmd == "log" then
        if rest == "" then
            local level, chosen = ns.ChatLevel()
            ns.Print("Chat logging: " .. level .. (chosen and "" or " (default)") .. ". Change: /basement log off||basic||verbose")
        elseif ns.LOG_LEVELS[rest] then
            ChatLogSetTo(rest)
            ns.Print("Chat logging: " .. (ns.ChatLevel()) .. ".")
            ns.QueueRefresh()
        else
            ns.Print("Chat logging levels: off, basic, verbose.")
        end
    elseif cmd == "debug" then
        -- Old switch, kept: verbose on, or back to the level you had before.
        local level = ns.DebugToggle(BargainBasementDB)
        if level == "default" then ns.SetChatLevel(nil) else ChatLogSetTo(level) end
        ns.Print("Chat logging: " .. (ns.ChatLevel()) .. ".")
        ns.QueueRefresh()
    elseif cmd == "test" then
        if ns.RunTests then ns.RunTests() end
    elseif cmd == "demo" and ns.DemoCommand then
        ns.DemoCommand(rest)
    elseif cmd == "whatsnew" and ns.ShowWhatsNew then
        ns.ShowWhatsNew("whatsnew")
    else
        ns.Print(("Unknown command '%s': /basement help lists them."):format(((msg or ""):match("^%s*(.-)%s*$"))))
    end
end
