-- Bargain Basement's side tabs: icons on the Auction House's right edge, like All The Things' tab. Each opens
-- its page docked to the right of the AH (and the side tabs move to the page's right edge); clicking it again
-- closes the page. Two pages use it: gear upgrades (ns.ui.panel) and, with SkillUp Forever, its shopping list.
-- The side bar is shared with other addons: AuctionHouseFrameTabSideBar, its .Tabs list and .selTab (the open
-- tab's index, 0 = none), the same convention ATT uses, so opening one tab closes whichever other one is open.
local ADDON_NAME, ns = ...

local ICON = "Interface\\AddOns\\BargainBasement\\Media\\Icon"
local TOP_Y, GAP = -52, 4 -- ATT's first tab sits 52 below the AH's top right corner

local function SideBar(ah)
    local bar = _G.AuctionHouseFrameTabSideBar
    if not bar then -- the same frame ATT makes, so whichever addon comes first creates it
        bar = CreateFrame("Frame", nil, ah, "")
        bar:SetWidth(1)
        bar:SetPoint("TOPLEFT", ah, "TOPRIGHT")
        bar:SetPoint("BOTTOMLEFT", ah, "BOTTOMRIGHT")
        bar.Tabs, bar.selTab = {}, 0
        _G.AuctionHouseFrameTabSideBar = bar
    end
    bar.Tabs = bar.Tabs or {}
    bar.selTab = bar.selTab or 0
    return bar
end

-- QuestLogTabButtonTemplate is what ATT uses; without it, a plain icon button that looks close enough.
local function MakeButton(bar, name, tooltip)
    local ok, tab = pcall(CreateFrame, "Frame", name, bar, "QuestLogTabButtonTemplate")
    if ok and tab and tab.SetChecked then
        tab.tooltipText = tooltip
        return tab, true
    end
    tab = CreateFrame("Button", name, bar)
    tab:SetSize(32, 32)
    tab.Icon = tab:CreateTexture(nil, "ARTWORK")
    tab.Icon:SetPoint("CENTER")
    local glow = tab:CreateTexture(nil, "OVERLAY")
    glow:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    glow:SetBlendMode("ADD")
    glow:SetAllPoints()
    glow:Hide()
    tab:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    function tab:SetChecked(on) glow:SetShown(on) end
    tab:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(tooltip)
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", GameTooltip_Hide)
    return tab, false
end

local slots = {} -- every side tab of ours: { page, tab, icon }
local closingOther = false

local function SetIcon(slot, checked)
    slot.tab:SetChecked(checked)
    if slot.tab.Icon then -- the template swaps its own art on SetChecked; put ours back
        slot.tab.Icon:SetTexture(slot.icon)
        slot.tab.Icon:SetSize(24, 24)
    end
end

-- Open or close a slot's page; opening closes whichever other side tab is open (ours or another addon's).
local function SetOpen(slot, open)
    local ah, bar = AuctionHouseFrame, slot.bar
    bar:ClearAllPoints()
    if open then
        for i, other in ipairs(bar.Tabs) do
            if i ~= slot.tab.bbIndex and bar.selTab == i then
                local close = other.GetScript and other:GetScript("OnMouseUp")
                closingOther = true
                if close then pcall(close, other, "LeftButton", true) end
                closingOther = false
            end
        end
        bar:ClearAllPoints()
        bar.selTab = slot.tab.bbIndex
        slot.page:Show()
        bar:SetPoint("TOPLEFT", slot.page, "TOPRIGHT")
        bar:SetPoint("BOTTOMLEFT", slot.page, "BOTTOMRIGHT")
    else
        if bar.selTab == slot.tab.bbIndex then bar.selTab = 0 end
        slot.page:Hide()
        bar:SetPoint("TOPLEFT", ah, "TOPRIGHT")
        bar:SetPoint("BOTTOMLEFT", ah, "BOTTOMRIGHT")
    end
    SetIcon(slot, open)
end

-- Another side tab opened (another addon's, or our other one): close this slot's page.
local function WatchOthers(slot)
    for _, other in ipairs(slot.bar.Tabs) do
        if other ~= slot.tab and other.HookScript and not (other.bbWatchedBy and other.bbWatchedBy[slot]) then
            other.bbWatchedBy = other.bbWatchedBy or {}
            other.bbWatchedBy[slot] = true
            other:HookScript("OnMouseUp", function()
                if closingOther or not slot.page:IsShown() then return end
                if slot.bar.selTab ~= slot.tab.bbIndex then SetOpen(slot, false) end
            end)
        end
    end
end

-- Adds a side tab for a page (once). Returns the slot, or nil before the AH exists.
-- opts: name (frame name), tooltip, icon.
function ns.AddSideTab(page, opts)
    local ah = AuctionHouseFrame
    if not (ah and page) then return nil end
    if page.bbSlot then return page.bbSlot end
    local bar = SideBar(ah)
    local tab, templated = MakeButton(bar, opts.name, opts.tooltip)
    local index = #bar.Tabs + 1
    bar.Tabs[index] = tab
    tab.bbIndex = index
    local prev = bar.Tabs[index - 1]
    if prev then
        tab:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -GAP)
    else
        tab:SetPoint("TOPLEFT", bar, "TOPRIGHT", -2, TOP_Y)
    end
    local slot = { page = page, tab = tab, bar = bar, icon = opts.icon or ICON }
    page.bbSlot = slot
    slots[#slots + 1] = slot
    local function Toggle() SetOpen(slot, not page:IsShown()) end
    if templated and tab.SetCustomOnMouseUpHandler then
        tab:SetCustomOnMouseUpHandler(Toggle)
    else
        tab:SetScript(templated and "OnMouseUp" or "OnClick", Toggle)
    end
    SetIcon(slot, false)
    tab:Show()
    if page:GetParent() ~= ah then -- made before the AH existed (the demo): dock it now
        page:Hide()
        page:SetParent(ah)
        page:SetFrameLevel(ah:GetFrameLevel() + 20)
    end
    page:ClearAllPoints()
    page:SetPoint("TOPLEFT", ah, "TOPRIGHT", 0, 0)
    for _, s in ipairs(slots) do WatchOthers(s) end
    ah:HookScript("OnHide", function() SetOpen(slot, false) end)
    return slot
end

function ns.OpenSideTab(page)
    local slot = page and page.bbSlot
    if slot and not page:IsShown() then
        for _, s in ipairs(slots) do WatchOthers(s) end
        SetOpen(slot, true)
    end
end

function ns.CloseSideTab(page)
    local slot = page and page.bbSlot
    if slot and page:IsShown() then SetOpen(slot, false) end
end

-- The gear page: made a frame after the first AUCTION_HOUSE_SHOW, so ATT's tab is already first in the list.
function ns.CreateTab()
    local ui = ns.ui
    if not (ui and ui.panel) or ui.panel.bbSlot then return end
    local slot = ns.AddSideTab(ui.panel, { name = "BargainBasementSideTab", tooltip = "Bargain Basement" })
    if slot then ui.tab, ui.sideBar = slot.tab, slot.bar end
end

function ns.ShowTab() ns.OpenSideTab(ns.ui.panel) end
function ns.HideTab() ns.CloseSideTab(ns.ui.panel) end

function ns.ToggleTab()
    local p = ns.ui.panel
    if p and p:IsShown() then ns.HideTab() else ns.ShowTab() end
end
