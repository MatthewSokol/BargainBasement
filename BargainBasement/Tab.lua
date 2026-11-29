-- The "Bargain Basement" tab at the bottom of the Auction House, next to Buy / Sell / Auctions (and other
-- addons' tabs). Clicking it shows the Bargain Basement page inside the AH; Blizzard's tabs (or another
-- addon's) hide it again. With Auctioneer loaded, its shared AddTab lines the tab up with its own tabs;
-- otherwise the tab goes after the AH's last tab. The same pattern as VendorFlip's Flipper tab.
local ADDON_NAME, ns = ...

-- Blizzard's own pages, hidden while ours shows.
local BLIZZARD_PAGES = { "CategoriesList", "SearchBar", "BrowseResultsFrame", "CommoditiesBuyFrame", "ItemBuyFrame",
    "WoWTokenResults" }

local function SetTabChecked(tab, checked)
    if tab.LeftActive then tab.LeftActive:SetShown(checked) end
    if tab.MiddleActive then tab.MiddleActive:SetShown(checked) end
    if tab.RightActive then tab.RightActive:SetShown(checked) end
    if tab.Left then tab.Left:SetShown(not checked) end
    if tab.Middle then tab.Middle:SetShown(not checked) end
    if tab.Right then tab.Right:SetShown(not checked) end
end

function ns.CreateTab()
    local ui, ah = ns.ui, AuctionHouseFrame
    local p = ui and ui.panel
    if ui.tab or not (ah and p) then return end
    local tab = CreateFrame("Button", "AuctionFrameTabBargainBasement", ah, "AuctionHouseFrameTabTemplate")
    tab:SetText("Bargain Basement")
    if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, tab, 0) end
    ui.tab = tab
    local function ShowPage()
        if _G.AucAdvanced and AucAdvanced.HideAllRetailTabs then pcall(AucAdvanced.HideAllRetailTabs) end
        p:Show()
        ns.QueueRefresh()
    end

    if _G.AucAdvanced and AucAdvanced.AddTab then
        tab:SetScript("OnClick", ShowPage)
        p:ClearAllPoints()
        AucAdvanced.AddTab(tab, p) -- positions the tab and page, and hides the page on other tabs
        return
    end

    -- Without Auctioneer: our own tab after the last built-in one, our page over Blizzard's.
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", ah, "TOPLEFT", 12, -12)
    local last = ah.Tabs and ah.Tabs[#ah.Tabs]
    if last then tab:SetPoint("LEFT", last, "RIGHT", 2, 0) else tab:SetPoint("BOTTOMLEFT", ah, "BOTTOMLEFT", 256, -22) end
    tab:SetFrameLevel(ah:GetFrameLevel() + 5)
    SetTabChecked(tab, false)
    tab:SetScript("OnClick", function()
        for _, t in ipairs(ah.Tabs or {}) do PanelTemplates_DeselectTab(t) end
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
        SetTabChecked(tab, true)
        pcall(function() ah:SetDisplayMode("") end) -- hides Blizzard's own pages
        for _, name in ipairs(BLIZZARD_PAGES) do
            local f = ah[name]
            if f and f:IsShown() then pcall(f.Hide, f) end
        end
        ShowPage()
    end)
    -- Back on a Blizzard tab: hide our page.
    hooksecurefunc(ah, "SetDisplayMode", function(_, mode)
        if mode and mode ~= "" then
            SetTabChecked(tab, false)
            p:Hide()
        end
    end)
    ah:HookScript("OnHide", function() SetTabChecked(tab, false) p:Hide() end)
end

-- Open the Bargain Basement tab (the AH must be open).
function ns.ShowTab()
    local ui = ns.ui
    if ui.panel and not ui.panel:IsShown() and ui.tab then ui.tab:Click() end
end

-- Leave it: back to the AH's first tab (Buy).
function ns.HideTab()
    local ui, ah = ns.ui, AuctionHouseFrame
    if not (ui.panel and ui.panel:IsShown()) then return end
    local first = ah and ah.Tabs and ah.Tabs[1]
    if first then first:Click() else ui.panel:Hide() end
end

function ns.ToggleTab()
    local ui = ns.ui
    if ui.panel and ui.panel:IsShown() then ns.HideTab() else ns.ShowTab() end
end
