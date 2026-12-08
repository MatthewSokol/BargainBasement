-- The SkillUp list page: SkillUp Forever's shopping list for your tracked profession routes, docked beside the
-- Auction House and opened by its own side tab (Tab.lua). Only made when SkillUp Forever is loaded.
local ADDON_NAME, ns = ...

local ROWS, ROW_H, WIDTH, TOP = 14, 24, 560, 64
local COLS = { -- x offset, width, justify
    name = { 30, 220, "LEFT" }, missing = { 254, 60, "RIGHT" }, price = { 318, 90, "RIGHT" }, total = { 412, 100, "RIGHT" },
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

local function RowTooltip(row)
    local r = row.entry
    if not r then return end
    GameTooltip:SetOwner(row, "ANCHOR_LEFT")
    GameTooltip:SetItemByID(r.itemID)
    local profs = {}
    for p in pairs(r.professions) do profs[#profs + 1] = p end
    table.sort(profs)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("SkillUp Forever: " .. r.need .. " needed for " .. table.concat(profs, ", "), 0.6, 0.87, 0.67, true)
    if r.have then GameTooltip:AddDoubleLine("In your bags and bank", r.have, 1, 1, 1, 1, 1, 1) end
    for _, a in ipairs(r.alts) do GameTooltip:AddDoubleLine(tostring(a.name), tostring(a.count), 0.8, 0.8, 0.8, 0.8, 0.8, 0.8) end
    if r.altHeld > 0 then
        GameTooltip:AddLine(ns.DB("countAlts") and "Your alts' items come off what's missing." or "Your alts' items aren't counted (Options).", 0.7, 0.7, 0.7, true)
    end
    if r.price and r.priceAge then GameTooltip:AddLine(("SkillUp's price is %d days old."):format(r.priceAge), 0.7, 0.7, 0.7) end
    GameTooltip:Show()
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
    row:SetScript("OnEnter", RowTooltip)
    row:SetScript("OnLeave", GameTooltip_Hide)
    return row
end

-- Read SkillUp's list again (on show, on its change notice, and while item names are still loading).
function su.Reload()
    local rows, why = ns.SkillUpRows()
    su.list, su.why = rows or {}, why
    su.Refresh()
end

function su.Refresh()
    local p = su.page
    if not (p and p:IsShown()) then return end
    local list, waiting = su.list, false
    if su.why == "loading" then p.status:SetText("SkillUp Forever is still planning; this fills in a moment.")
    elseif su.why then p.status:SetText("|cffff8040" .. su.why .. "|r")
    elseif #list == 0 then p.status:SetText("Track a route in SkillUp Forever (Professions window, SkillUp tab, Track) to shop for it here.")
    else p.status:SetText(#list .. " reagents to buy for your tracked SkillUp routes, the most expensive first.") end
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
            row.name:SetText((color and color.hex or "") .. (name or ("item " .. r.itemID)) .. (color and "|r" or ""))
            row.missing:SetText(r.missing)
            row.price:SetText(r.price and ns.Money(r.price) or "|cff888888no price yet|r")
            row.total:SetText(r.price and ns.Money(r.price * r.missing) or "")
            row:Show()
        else
            row:Hide()
        end
    end
    if waiting and not su.retry then
        su.retry = true
        C_Timer.After(0.5, function() su.retry = false; su.Refresh() end)
    end
end

local function CreatePage()
    local ah = AuctionHouseFrame
    local p = CreateFrame("Frame", "BargainBasementSkillUpFrame", ah, "BackdropTemplate")
    p:SetSize(WIDTH, TOP + ROWS * ROW_H + 20)
    p:SetPoint("TOPLEFT", ah, "TOPRIGHT", 0, 0)
    p:SetFrameLevel(ah:GetFrameLevel() + 20)
    p:EnableMouse(true)
    p:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    p:SetBackdropColor(0.04, 0.04, 0.04, 0.97)
    p:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    p:Hide()
    local title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -7)
    title:SetText("Bargain Basement: SkillUp list")
    p.status = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.status:SetPoint("TOPLEFT", 14, -26)
    p.status:SetWidth(WIDTH - 28)
    p.status:SetJustifyH("LEFT")
    local header = CreateFrame("Frame", nil, p)
    header:SetSize(WIDTH - 44, 14)
    header:SetPoint("TOPLEFT", 12, -TOP + 16)
    for k, label in pairs({ name = "Item", missing = "Missing", price = "SkillUp price", total = "Planned cost" }) do
        Text(header, COLS[k], "GameFontNormalSmall"):SetText(label)
    end
    p.scroll = CreateFrame("ScrollFrame", "BargainBasementSkillUpScroll", p, "FauxScrollFrameTemplate")
    p.scroll:SetPoint("TOPLEFT", 12, -TOP)
    p.scroll:SetPoint("BOTTOMRIGHT", -30, 20)
    p.scroll:SetScript("OnVerticalScroll", function(s, offset) FauxScrollFrame_OnVerticalScroll(s, offset, ROW_H, su.Refresh) end)
    for i = 1, ROWS do su.rows[i] = CreateRow(p, i) end
    p:SetScript("OnShow", su.Reload)
    su.page = p
end

-- Made a frame after the AH first shows, after the gear page's tab, and only when SkillUp Forever is there.
function ns.CreateSkillUpTab()
    if su.page or not AuctionHouseFrame or not ns.SkillUpAPI() then return end
    CreatePage()
    ns.AddSideTab(su.page, { name = "BargainBasementSkillUpSideTab", tooltip = "Bargain Basement: SkillUp list",
        icon = ns.AddonIcon("SkillUpForever") or SKILLUP_ICON })
    ns.SkillUpWatch(su.Reload)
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
