-- The Bargain Basement side tab: an icon on the Auction House's right edge, like All The Things' tab.
-- Clicking it opens the Bargain Basement page docked to the right of the AH (and the side tabs move to the
-- page's right edge); clicking it again closes the page. The side bar is shared with other addons:
-- AuctionHouseFrameTabSideBar, its .Tabs list and .selTab (the open tab's index, 0 = none), the same
-- convention ATT uses, so opening one addon's tab closes the other's.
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
local function MakeButton(bar)
    local ok, tab = pcall(CreateFrame, "Frame", "BargainBasementSideTab", bar, "QuestLogTabButtonTemplate")
    if ok and tab and tab.SetChecked then
        tab.tooltipText = "Bargain Basement"
        return tab, true
    end
    tab = CreateFrame("Button", "BargainBasementSideTab", bar)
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
        GameTooltip:SetText("Bargain Basement")
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", GameTooltip_Hide)
    return tab, false
end

local function SetIcon(tab, checked)
    tab:SetChecked(checked)
    if tab.Icon then -- the template swaps its own art on SetChecked; put ours back
        tab.Icon:SetTexture(ICON)
        tab.Icon:SetSize(24, 24)
    end
end

-- Open or close the page; opening closes whichever other side tab is open.
local function SetOpen(open)
    local ui, ah = ns.ui, AuctionHouseFrame
    local p, tab, bar = ui.panel, ui.tab, ui.sideBar
    if not (p and tab and bar) then return end
    bar:ClearAllPoints()
    if open then
        for i, other in ipairs(bar.Tabs) do
            if i ~= tab.bbIndex and bar.selTab == i then
                local close = other.GetScript and other:GetScript("OnMouseUp")
                ui.closingOther = true
                if close then pcall(close, other, "LeftButton", true) end
                ui.closingOther = nil
            end
        end
        bar.selTab = tab.bbIndex
        p:Show()
        bar:SetPoint("TOPLEFT", p, "TOPRIGHT")
        bar:SetPoint("BOTTOMLEFT", p, "BOTTOMRIGHT")
    else
        if bar.selTab == tab.bbIndex then bar.selTab = 0 end
        p:Hide()
        bar:SetPoint("TOPLEFT", ah, "TOPRIGHT")
        bar:SetPoint("BOTTOMLEFT", ah, "BOTTOMRIGHT")
    end
    SetIcon(tab, open)
end

-- Another addon's side tab opened: close ours.
local function WatchOthers()
    local ui = ns.ui
    for _, other in ipairs(ui.sideBar.Tabs) do
        if other ~= ui.tab and not other.bbWatched and other.HookScript then
            other.bbWatched = true
            other:HookScript("OnMouseUp", function()
                if ui.closingOther or not (ui.panel and ui.panel:IsShown()) then return end
                if ui.sideBar.selTab ~= ui.tab.bbIndex then SetOpen(false) end
            end)
        end
    end
end

-- Made once, the first time the AH shows (a frame later, so ATT's tab is already first in the list).
function ns.CreateTab()
    local ui, ah = ns.ui, AuctionHouseFrame
    local p = ui and ui.panel
    if ui.tab or not (ah and p) then return end
    local bar = SideBar(ah)
    local tab, templated = MakeButton(bar)
    local index = #bar.Tabs + 1
    bar.Tabs[index] = tab
    tab.bbIndex = index
    local prev = bar.Tabs[index - 1]
    if prev then
        tab:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -GAP)
    else
        tab:SetPoint("TOPLEFT", bar, "TOPRIGHT", -2, TOP_Y)
    end
    ui.tab, ui.sideBar = tab, bar
    local function Toggle() SetOpen(not p:IsShown()) end
    if templated and tab.SetCustomOnMouseUpHandler then
        tab:SetCustomOnMouseUpHandler(Toggle)
    else
        tab:SetScript(templated and "OnMouseUp" or "OnClick", Toggle)
    end
    SetIcon(tab, false)
    tab:Show()
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", ah, "TOPRIGHT", 0, 0)
    WatchOthers()
    ah:HookScript("OnHide", function() SetOpen(false) end)
end

function ns.ShowTab()
    local ui = ns.ui
    if ui.panel and not ui.panel:IsShown() and ui.tab then WatchOthers() SetOpen(true) end
end

function ns.HideTab()
    local ui = ns.ui
    if ui.panel and ui.panel:IsShown() then SetOpen(false) end
end

function ns.ToggleTab()
    local ui = ns.ui
    if ui.panel and ui.panel:IsShown() then ns.HideTab() else ns.ShowTab() end
end
