-- The SkillUp list page: SkillUp Forever's shopping list for your tracked profession routes, docked beside the
-- Auction House and opened by its own side tab (Tab.lua). Only made when SkillUp Forever is loaded.
local ADDON_NAME, ns = ...

local ROWS, ROW_H, WIDTH, TOP = 14, 24, 900, 64
local COLS = { -- x offset, width, justify
    name = { 30, 200, "LEFT" }, missing = { 232, 50, "RIGHT" }, price = { 286, 96, "RIGHT" },
    avg = { 386, 96, "RIGHT" }, total = { 486, 200, "RIGHT" }, vs = { 690, 84, "RIGHT" },
}
local SKILLUP_ICON = "Interface\\Icons\\INV_Misc_Note_01"

local su = { rows = {}, list = {} }
ns.skillup = su

local function Text(parent, col, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fs:SetPoint("LEFT", parent, "LEFT", col[1], 0)
    fs:SetWidth(col[2])
    fs:SetJustifyH(col[3])
    fs:SetWordWrap(false)
    return fs
end

-- The row tooltip (tip: GameTooltip, or a stand-in in the self-test). In the demo it never shows a real item:
-- other addons add your own data to item tooltips.
function ns.SkillUpRowTooltip(row, tip)
    local r = row.entry
    if not r then return end
    tip:SetOwner(row, "ANCHOR_LEFT")
    if ns.demo then
        local name, _, quality = ns.GetItemInfo(r.itemID)
        local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
        tip:SetText(name or ("item " .. r.itemID), color and color.r or 1, color and color.g or 1, color and color.b or 1)
    else
        tip:SetItemByID(r.itemID)
    end
    local profs = {}
    for p in pairs(r.professions or {}) do profs[#profs + 1] = p end
    table.sort(profs)
    tip:AddLine(" ")
    tip:AddLine("SkillUp Forever: " .. r.need .. " needed for " .. table.concat(profs, ", "), 0.6, 0.87, 0.67, true)
    if r.recipe then tip:AddLine("A recipe your SkillUp route plans to buy.", 0.6, 0.87, 0.67, true) end
    if r.otherOnly then
        tip:AddLine((r.gatherMissing or 0) > 0 and "SkillUp plans to gather these; listed in case the AH is as cheap."
            or "SkillUp plans these from a vendor; listed because the AH has them cheaper.", 0.7, 0.7, 0.7, true)
    elseif (r.vendorMissing or 0) > 0 then
        tip:AddLine("SkillUp plans " .. r.vendorMissing .. " of these from a vendor with limited stock; they're counted here so the AH can cover them too.", 0.7, 0.7, 0.7, true)
    end
    if r.have then tip:AddDoubleLine("In your bags and bank", r.have, 1, 1, 1, 1, 1, 1) end
    if (r.pending or 0) > 0 then tip:AddDoubleLine("Bought, in the mail", r.pending, 0.5, 0.8, 1, 0.5, 0.8, 1) end
    for _, a in ipairs(r.alts or {}) do tip:AddDoubleLine(tostring(a.name), tostring(a.count), 0.8, 0.8, 0.8, 0.8, 0.8, 0.8) end
    if (r.altHeld or 0) > 0 then
        tip:AddLine(ns.DB("countAlts") and "Your alts' items come off what's missing." or "Your alts' items aren't counted (Options).", 0.7, 0.7, 0.7, true)
    end
    if r.price and r.priceAge then tip:AddLine(("SkillUp's price is %d days old."):format(r.priceAge), 0.7, 0.7, 0.7) end
    local cap, q = ns.SkillUpRowCap(r), ns.SkillUpQuote(r)
    if cap then tip:AddDoubleLine("Your cap per unit", ns.Money(cap), 1, 1, 1, 1, 1, 1)
    elseif r.price then tip:AddLine("Shown without your limit.", 1, 0.5, 0.25, true)
    else tip:AddLine("SkillUp has no price for it, so there's no cap.", 1, 0.5, 0.25, true) end
    if q and q.units < r.missing then
        tip:AddLine(q.units > 0 and ("Only %d of the %d missing are listed at or under your limit."):format(q.units, r.missing)
            or "None of these are listed at or under your limit.", 1, 0.5, 0.25, true)
    end
    if q and q.units > 0 then
        local diff, pct = ns.SkillUpVsPlan(r.price, q.units, q.cost)
        if diff then
            tip:AddDoubleLine(("vs SkillUp's plan for %d"):format(q.units),
                (diff >= 0 and "+" or "-") .. ns.Money(math.abs(diff)) .. (" (%+d%%)"):format(math.floor(pct + 0.5)), 1, 1, 1, 1, 1, 1)
        end
    end
    if q then
        tip:AddDoubleLine("On the AH now", q.listed .. (q.isCommodity and " units" or " in auctions"), 1, 1, 1, 1, 1, 1)
        if cap then tip:AddDoubleLine("At or under your cap", q.under, 1, 1, 1, 1, 1, 1) end
    end
    tip:Show()
end

local function RowTooltip(row) ns.SkillUpRowTooltip(row, GameTooltip) end

local function CreateRow(parent, i)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(WIDTH - 44, ROW_H)
    row:SetPoint("TOPLEFT", 12, -TOP - (i - 1) * ROW_H)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetPoint("LEFT", 4, 0)
    for k, col in pairs(COLS) do row[k] = Text(row, col) end
    row:SetScript("OnEnter", RowTooltip)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row.buy = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.buy:SetSize(70, 20)
    row.buy:SetPoint("RIGHT", 0, 0)
    row.buy:SetText("Buy")
    -- One click = one AH action: a quote, a confirm, or one auction.
    row.buy:SetScript("OnClick", function() ns.SkillUpBuy(row.entry) end)
    row.buy:SetScript("OnEnter", function(b)
        local r = row.entry
        if not r then return end
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        local label = ns.SkillUpBuyLabel(r.itemID)
        if label == "Confirm" then GameTooltip:SetText("Buy " .. ns.SkillUpConfirmText())
        else
            GameTooltip:SetText("Buy what's missing, under your cap")
            GameTooltip:AddLine("A reagent sold in any amount takes two clicks: the first gets the AH's price, the second (Confirm) buys. An auction takes one click.", 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    row.buy:SetScript("OnLeave", GameTooltip_Hide)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(r, button)
        local e = r.entry
        if not e then return end
        local link = select(2, ns.GetItemInfo(e.itemID))
        if button == "RightButton" and MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(r, function(_, root)
                root:CreateTitle((ns.GetItemInfo(e.itemID)) or "Reagent")
                root:CreateButton(ns.SkillUpBuyLabel(e.itemID) == "Confirm" and "Confirm purchase" or "Buy", function() ns.SkillUpBuy(e) end)
                if link then root:CreateButton("Link in chat", function()
                    if not ChatEdit_InsertLink(link) then ChatFrame_OpenChat(link) end
                end) end
            end)
        elseif link and IsModifiedClick("CHATLINK") then
            if not ChatEdit_InsertLink(link) then ChatFrame_OpenChat(link) end
        end
    end)
    return row
end

-- How well your limit covers the shown list: rows still short under it whose AH listings above it would cover
-- more ("above"), rows the AH doesn't list at all ("unlisted"), rows still being checked.
local function Coverage()
    local above, unlisted, checking = 0, 0, 0
    for _, r in ipairs(su.shown or su.list) do
        local q = ns.SkillUpQuote(r, true)
        if not q then checking = checking + 1
        elseif q.units < r.missing then
            local m = ns.skillupMarket.byItem[r.itemID]
            if (m and m.listed or 0) > q.under then above = above + 1 elseif q.units == 0 then unlisted = unlisted + 1 end
        end
    end
    return above, unlisted, checking
end

-- Buy next: the item waiting for Confirm, else the first row with something under the cap.
function ns.SkillUpNext()
    local sb = ns.skillupBuy
    for _, r in ipairs(su.shown or su.list) do
        if sb and sb.phase and sb.itemID == r.itemID then return r end
    end
    for _, r in ipairs(su.shown or su.list) do
        local q = ns.SkillUpQuote(r)
        if q and q.units > 0 then return r end
    end
end

-- Build the rows again from SkillUp's list: its last one while it's planning (SkillUpAsk.lua), then once more when it's
-- done. Rows without listings from this visit are looked up (all of them when recheck is set).
function su.Reload(recheck)
    -- Hidden page: skip, nobody looks (bag updates, option toggles); OnShow reloads.
    if not (su.page and su.page:IsShown()) then
        su.skips = (su.skips or 0) + 1
        ns.LagCount("skillupSkip", 1)
        return
    end
    local t0 = ns.LagNow()
    local rows, why, routes, only, covered, outdated = ns.SkillUpRows()
    su.list, su.why, su.routes, su.only, su.covered, su.outdated = rows or {}, why, routes or {}, only, covered, outdated
    if recheck then ns.SkillUpCheckPrices(su.list) else ns.SkillUpCheckNew(su.list, su.openedAt) end
    su.UpdateProfessions()
    su.Refresh()
    -- LagLens: SkillUp list reloads (only while its page is shown; hidden ones count as skillupSkip).
    ns.lagSkillupRows = #su.list
    ns.LagCount("skillupReload", 1)
    local ms = ns.LagNow() - t0
    if ns.LagWorst("skillup", ms) then ns.LagMark("skillup reload %.0f ms", ms) end
    ns.SkillUpWhenIdle()
end

-- SkillUp changed: mark the list as from before, and read it again once SkillUp is idle. gone: some of its rows go now.
-- (SkillUp never counts as idle right after a change: this reload only builds the rows from its last answer.) Rows still
-- without a price are looked up again.
function su.Outdated(gone)
    if ns.demo or not su.page then return end
    if not su.page:IsShown() then return ns.LagCount("skillupSkip", 1) end
    local build = gone or not su.outdated
    if su.why then build = ns.skillupAsk.answers.ShoppingList end -- a page that waits: is there an answer to show by now?
    if build then su.Reload() else ns.SkillUpCheckNew(su.list, su.openedAt) end
    ns.SkillUpWhenIdle()
end

-- The Professions menu: All, or one tracked profession (saved per character).
local function ProfessionText()
    if not su.only then return su.why == "loading" and ns.SkillUpChoice() and "Profession: loading..." or "Professions: All" end
    for _, r in ipairs(su.routes or {}) do
        if r.skillLine == su.only then return "Profession: " .. r.name end
    end
    return "Professions: All"
end

function su.UpdateProfessions()
    local dd = su.page and su.page.professions
    if not (dd and dd.GenerateMenu) then return end
    local text = ProfessionText() .. "#" .. #(su.routes or {}) .. (ns.skillupAsk.answers.Professions and "+" or "")
    if text ~= dd.bbText then dd.bbText = text; dd:GenerateMenu() end
end

local function CreateProfessions(p)
    local ok, dd = pcall(CreateFrame, "DropdownButton", nil, p, "WowStyle1DropdownTemplate")
    if not ok or not dd or not dd.SetupMenu then return nil end
    dd:SetWidth(190)
    local ALL = 0 -- menu value for All
    local function IsSelected(v) return (su.only or ALL) == v end
    local function Choose(v) ns.SetSkillUpChoice(v ~= ALL and v or nil) end
    dd:SetupMenu(function(_, root)
        root:CreateTitle("Shop for")
        root:CreateRadio("All tracked professions", IsSelected, Choose, ALL)
        local profs = ns.SkillUpProfessions(su.routes)
        for _, pr in ipairs(profs) do
            local icon = pr.icon and ("|T" .. pr.icon .. ":16:16|t ") or ""
            if pr.tracked then
                root:CreateRadio(icon .. pr.name, IsSelected, Choose, pr.skillLine)
            else
                -- Not tracked in SkillUp yet: picking it tracks it there (its route then shows here).
                root:CreateRadio(icon .. pr.name .. " |cff888888(not tracked: track in SkillUp)|r", IsSelected, function(v)
                    if ns.SkillUpTrack(v) then Choose(v) end
                end, pr.skillLine)
            end
        end
    end)
    if dd.SetSelectionTranslator then dd:SetSelectionTranslator(function() return ProfessionText() end) end
    dd:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Shop for")
        GameTooltip:AddLine("All your tracked SkillUp routes, or one profession. Saved for this character. Picking one that isn't tracked tracks it in SkillUp Forever.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    dd:SetScript("OnLeave", GameTooltip_Hide)
    return dd
end

-- While there's no list yet: how long SkillUp has been at it, and Re-check off, because reading a busy SkillUp stops the
-- game for seconds. Only after PATIENCE seconds is that offered, under its own name.
local PATIENCE = 30
function su.ShowWait()
    local p = su.page
    if not (p and p.check and p:IsShown()) then return end
    local ask, loading = ns.skillupAsk, su.why == "loading" and not ns.demo
    ask.since = loading and (ask.since or GetTime()) or nil
    local waited = loading and ns.SkillUpWaited()
    p.check:SetText(waited and waited >= PATIENCE and "Read now" or "Re-check")
    p.check:SetEnabled(not waited or waited >= PATIENCE)
    if waited then
        local last = ns.skillupAsk.lastWait
        p.status:SetText(("SkillUp Forever is still planning your routes: %d s so far%s. The list comes by itself."):format(
            waited, last and (", %d s last time"):format(last) or ""))
    end
end

function su.Refresh()
    local p = su.page
    if not (p and p:IsShown()) then return end
    local list, waiting = {}, false
    for _, r in ipairs(su.list) do
        local q = (r.recipe or r.otherOnly) and ns.SkillUpQuote(r)
        local hide = (r.recipe and q and q.listed == 0) or (r.otherOnly and q and q.units == 0)
        if not hide then list[#list + 1] = r end
    end
    su.shown = list
    su.ShowWait()
    if su.why == "loading" then -- (its text: ShowWait)
    elseif su.why then p.status:SetText("|cffff8040" .. su.why .. "|r")
    elseif #list == 0 and #(su.routes or {}) == 0 then
        p.status:SetText("Track a route in SkillUp Forever (Professions window, SkillUp tab, Track) to shop for it here.")
    elseif su.outdated then
        p.status:SetText((#list > 0 and #list .. " reagents. " or "") .. "|cffffd200" .. (ns.SkillUpPaused()
            and "SkillUp's plan has changed. Re-check reads it, but can stop the game for a few seconds."
            or "SkillUp Forever is updating its plan; this list follows when it's done.")
            .. (su.noLimit and " Prices without your limit." or "") .. "|r")
    elseif #list == 0 then
        local c, parts = su.covered or {}, {}
        if (c.alts or 0) > 0 then parts[#parts + 1] = c.alts .. " held by your alts (Options: Count what your alts hold)" end
        if (c.mail or 0) > 0 then parts[#parts + 1] = c.mail .. " bought and in the mail" end
        p.status:SetText(#parts > 0 and ("Nothing left to buy: " .. table.concat(parts, "; ") .. ".")
            or "Nothing left to buy: your bags and bank hold the rest, or it comes from a vendor or gathering.")
    elseif su.noLimit then p.status:SetText(#list .. " reagents for your tracked SkillUp routes. |cffffd200Prices without your limit.|r")
    else p.status:SetText(#list .. " reagents for your tracked SkillUp routes. Limit: SkillUp's price + " .. (tonumber(ns.DB("skillupMargin")) or 10) .. "%.") end
    FauxScrollFrame_Update(p.scroll, #list, ROWS, ROW_H)
    local offset = FauxScrollFrame_GetOffset(p.scroll)
    for i = 1, ROWS do
        local row, r = su.rows[i], list[offset + i]
        row.entry = r
        if r then
            local name, _, quality, _, _, _, _, _, _, icon = ns.GetItemInfo(r.itemID)
            if not name then waiting = true end
            local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
            row.icon:SetTexture(icon or 134400)
            row.name:SetText((color and color.hex or "") .. (name or ("item " .. r.itemID)) .. (color and "|r" or "")
                .. ((r.pending or 0) > 0 and (" |cff80ccff(" .. r.pending .. " in the mail)|r") or ""))
            row.missing:SetText(r.missing)
            row.price:SetText(r.price and ns.Money(r.price) or "|cff888888no price yet|r")
            local q = ns.SkillUpQuote(r)
            if not q then
                row.avg:SetText("")
                row.vs:SetText("")
                row.total:SetText("|cff888888checking...|r")
            elseif q.units == 0 then
                row.avg:SetText("")
                row.vs:SetText("")
                row.total:SetText(ns.SkillUpRowCap(r) and "|cffff8040none under your limit|r" or "|cffff8040none listed|r")
            else
                row.avg:SetText(ns.Money(q.avg))
                local diff, pct = ns.SkillUpVsPlan(r.price, q.units, q.cost)
                if not diff then row.vs:SetText("")
                elseif math.abs(pct) < 1 then row.vs:SetText("|cff888888same|r")
                else
                    -- red: dearer than SkillUp planned; green: cheaper. Way off (25%+) is bold-coloured.
                    local far = math.abs(pct) >= 25
                    local color = diff > 0 and (far and "|cffff4040" or "|cffff9080") or (far and "|cff40ff40" or "|cff90e090")
                    row.vs:SetText(color .. (diff > 0 and "+" or "-") .. ns.MoneyShort(math.abs(diff)) .. "|r")
                end
                local short = q.units < r.missing
                local stale = r.price and q.avg > r.price
                row.total:SetText((short and ("|cffff8040" .. q.units .. " of " .. r.missing .. "|r ") or "")
                    .. (stale and "|cffffd200" or "") .. ns.Money(q.cost) .. (stale and "|r" or ""))
            end
            local label = ns.SkillUpBuyLabel(r.itemID)
            row.buy:SetText(label)
            row.buy:SetEnabled(label ~= "..." and (label == "Confirm" or (q and q.units > 0)) and true or false)
            row:Show()
        else
            row:Hide()
        end
    end
    local nxt = ns.SkillUpNext()
    local above, unlisted, checking = Coverage()
    if p.buyNext then
        local confirm = nxt and ns.SkillUpBuyLabel(nxt.itemID) == "Confirm"
        local text
        if nxt then
            text = (confirm and "Confirm: " or "Buy next: ") .. ((ns.GetItemInfo(nxt.itemID)) or ("item " .. nxt.itemID))
                .. (confirm and (" (" .. ns.SkillUpConfirmText() .. ")") or "")
        elseif su.why then text = su.why == "loading" and "Waiting for SkillUp Forever..." or "No shopping list"
        elseif #list == 0 then text = "Nothing on the shopping list"
        elseif checking > 0 then text = "Checking prices..."
        else
            local parts = {}
            if above > 0 then parts[#parts + 1] = above .. (above == 1 and " item" or " items") .. " found above your limit" end
            if unlisted > 0 then parts[#parts + 1] = unlisted .. " not on the AH" end
            text = #parts > 0 and table.concat(parts, ", ") or "Everything bought"
        end
        p.buyNext:SetText(text)
        p.buyNext:SetEnabled(nxt ~= nil)
    end
    -- Re-plan: only when SkillUp Forever can take live prices; gold when the plan is far off.
    if p.replan then
        local far = 0
        for _, r in ipairs(list) do
            local q = ns.SkillUpQuote(r, true)
            local _, pct = q and ns.SkillUpVsPlan(r.price, q.units, q.cost)
            if pct and math.abs(pct) >= 25 then far = far + 1 end
        end
        su.farOff = far > 0 and far or nil
        p.replan:SetShown(ns.SkillUpFeedAPI() ~= nil and #list > 0)
        p.replan:SetText(far > 0 and "|cffffd200Re-plan|r" or "Re-plan")
    end
    -- Rescan without limit: only when your limit doesn't cover the whole list (and while it's on, to go back).
    if p.noLimit then
        p.noLimit:SetShown(su.noLimit or above > 0)
        p.noLimit:SetText(su.noLimit and "Back to your limit" or "Rescan without limit")
    end
    if waiting and not su.retry then
        su.retry = true
        C_Timer.After(0.5, function() su.retry = false; su.Refresh() end)
    end
end

-- Docked to the AH (AddSideTab); before the AH exists (the demo), on its own in the middle of the screen.
local function CreatePage()
    local ah = AuctionHouseFrame
    local host = ah or UIParent
    local p = CreateFrame("Frame", "BargainBasementSkillUpFrame", host, "BackdropTemplate")
    p:SetSize(WIDTH, TOP + ROWS * ROW_H + 46)
    if ah then p:SetPoint("TOPLEFT", ah, "TOPRIGHT", 0, 0) else p:SetPoint("CENTER", -150, 40) end
    p:SetFrameLevel(host:GetFrameLevel() + 20)
    p:EnableMouse(true)
    p:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    p:SetBackdropColor(0.04, 0.04, 0.04, 1)
    p:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    p:Hide()
    local title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -7)
    title:SetText("Bargain Basement: SkillUp list")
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
    cog:SetScript("OnClick", function() if ns.OpenOptions then ns.OpenOptions("skillup") end end)
    cog:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText("SkillUp list settings")
        GameTooltip:AddLine("Your price cap above SkillUp's price, and whether your alts' reagents count.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    cog:SetScript("OnLeave", GameTooltip_Hide)
    p.status = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.status:SetPoint("TOPLEFT", 14, -26)
    p.status:SetWidth(WIDTH - 28)
    p.status:SetJustifyH("LEFT")
    local header = CreateFrame("Frame", nil, p)
    header:SetSize(WIDTH - 44, 14)
    header:SetPoint("TOPLEFT", 12, -TOP + 16)
    for k, label in pairs({ name = "Item", missing = "Missing", price = "SkillUp price", avg = "AH price", total = "Cost of what's missing", vs = "vs plan" }) do
        Text(header, COLS[k], "GameFontNormalSmall"):SetText(label)
    end
    p.scroll = CreateFrame("ScrollFrame", "BargainBasementSkillUpScroll", p, "FauxScrollFrameTemplate")
    p.scroll:SetPoint("TOPLEFT", 12, -TOP)
    p.scroll:SetPoint("BOTTOMRIGHT", -30, 46)
    p.scroll:SetScript("OnVerticalScroll", function(s, offset) FauxScrollFrame_OnVerticalScroll(s, offset, ROW_H, su.Refresh) end)
    for i = 1, ROWS do su.rows[i] = CreateRow(p, i) end
    local check = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    check:SetSize(110, 20)
    check:SetPoint("TOPRIGHT", -12, -22)
    check:SetText("Re-check")
    check:SetScript("OnClick", function()
        -- You asked: read SkillUp again even if that was slow last time; a busy one only as "Read now".
        wipe(ns.skillupAsk.notBefore)
        ns.skillupAsk.now = su.why == "loading" and ns.SkillUpWaited() >= PATIENCE
        su.Reload(true)
    end)
    if check.SetMotionScriptsWhileDisabled then check:SetMotionScriptsWhileDisabled(true) end -- it says why it's off
    p.check = check
    check:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        if su.why == "loading" then
            local now = b:IsEnabled()
            GameTooltip:SetText(now and "Read now" or "Re-check")
            GameTooltip:AddLine(now and "Makes SkillUp Forever plan every tracked route at once: the game stops for a few seconds. If you wait, the list comes by itself."
                or "Nothing to re-check yet: SkillUp Forever plans your routes in the background, so the game stays smooth. The list comes by itself, a few seconds after it's done.", 1, 1, 1, true)
            return GameTooltip:Show()
        end
        GameTooltip:SetText("Re-check")
        GameTooltip:AddLine("Looks up every reagent's price again (one search each). Opening the page does this too. The list follows your bags and SkillUp Forever's changes by itself, a few seconds after SkillUp is done planning.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    check:SetScript("OnLeave", GameTooltip_Hide)
    p.professions = CreateProfessions(p)
    if p.professions then p.professions:SetPoint("RIGHT", check, "LEFT", -8, 0) end
    p.status:SetWidth(WIDTH - (p.professions and 350 or 150))
    -- Buy next: named, so the "Buy top" key binding and /click BargainBasementBuyButton reach it (UI.lua).
    local bn = CreateFrame("Button", "BargainBasementSkillUpBuyButton", p, "UIPanelButtonTemplate")
    bn:SetSize(420, 24)
    bn:SetPoint("BOTTOMLEFT", 12, 10)
    bn:SetScript("OnClick", function() ns.SkillUpBuy(ns.SkillUpNext()) end)
    bn:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_TOP")
        GameTooltip:SetText("Buy the next reagent")
        GameTooltip:AddLine("One AH action per press (a price quote, a Confirm, or one auction). Also the \"Buy top listing\" key in Key Bindings > AddOns.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    bn:SetScript("OnLeave", GameTooltip_Hide)
    p.buyNext = bn
    -- Rescan without limit: shown only when your limit doesn't cover the whole shopping list. It looks every price up
    -- again and shows (and buys) them without your limit, until you go back or leave the page.
    local nl = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    nl:SetSize(170, 24)
    nl:SetPoint("LEFT", bn, "RIGHT", 8, 0)
    nl:SetScript("OnClick", function() su.noLimit = not su.noLimit; su.Reload(true) end)
    nl:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_TOP")
        GameTooltip:SetText(su.noLimit and "Back to your limit" or "Rescan without limit")
        GameTooltip:AddLine(su.noLimit and "Prices and purchases use your limit again (SkillUp's price + your margin)."
            or "Your limit doesn't cover the whole list. This looks every price up again and shows what the rest costs without your limit. Buying still shows the AH's price first (a Confirm click) for reagents sold in any amount. Leaving the page turns it off.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    nl:SetScript("OnLeave", GameTooltip_Hide)
    nl:Hide()
    p.noLimit = nl
    -- Re-plan in SkillUp (SkillUp Forever's API 1.19+): its plan with these live prices.
    local rp = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    rp:SetSize(110, 24)
    rp:SetPoint("BOTTOMRIGHT", -12, 10)
    rp:SetText("Re-plan")
    rp:SetScript("OnClick", function() ns.SkillUpReplan() end)
    rp:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_TOP")
        GameTooltip:SetText("Re-plan in SkillUp Forever")
        GameTooltip:AddLine("Hands SkillUp Forever the live AH prices found here and re-plans " .. (su.only and "this profession" or "your tracked professions")
            .. " with them, like its own Replan button. The list follows the new plan. Prices are for this session only.", 1, 1, 1, true)
        if su.farOff then GameTooltip:AddLine(su.farOff .. " reagents are 25% or more off SkillUp's plan.", 1, 0.82, 0, true) end
        GameTooltip:Show()
    end)
    rp:SetScript("OnLeave", GameTooltip_Hide)
    rp:Hide()
    p.replan = rp
    p:SetScript("OnShow", function() su.openedAt = GetTime(); su.Reload(true) end)
    p:SetScript("OnHide", function() su.noLimit = false end)
    su.page = p
end

-- Made a frame after the AH first shows, after the gear page's tab, and only when SkillUp Forever is there.
function ns.CreateSkillUpTab()
    if (su.page and su.page.bbSlot) or not AuctionHouseFrame or not ns.SkillUpAPI() then return end
    if not su.page then CreatePage() end
    ns.AddSideTab(su.page, { name = "BargainBasementSkillUpSideTab", tooltip = "Bargain Basement: SkillUp list",
        icon = ns.AddonIcon("SkillUpForever") or SKILLUP_ICON })
end

-- The page without the AH (the demo shows it on its own), made once.
function ns.EnsureSkillUpPage()
    if not su.page then CreatePage() end
    return su.page
end

-- /basement skillup
function ns.ShowSkillUp()
    if not ns.SkillUpAPI() then return ns.Print("The SkillUp list needs SkillUp Forever, installed and enabled.") end
    if not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then return ns.Print("Open the Auction House first.") end
    ns.CreateTab()
    ns.CreateSkillUpTab()
    ns.OpenSideTab(su.page)
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, { "AUCTION_HOUSE_SHOW" })
ev:SetScript("OnEvent", function()
    C_Timer.After(0, function() ns.CreateTab(); ns.CreateSkillUpTab() end)
end)
