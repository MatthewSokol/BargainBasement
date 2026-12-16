-- Welcome and What's new: one small popup the first time Bargain Basement loads after a fresh install (Welcome)
-- or an upgrade with highlights since the version you last saw (What's new). Both offer the demo tour.
-- lastSeenVersion (BargainBasementDB, account-wide) is written when the popup closes, or straight away when
-- there's nothing to show. Dev builds compare their X.Y.Z part only. /basement whatsnew shows it again.
local ADDON_NAME, ns = ...

-- Newest first. A version's lines come from its changelog's ### Added / ### Changed bold leads, added when its
-- candidate is made; a fix-only patch adds none. At most three per version, each under 90 characters.
ns.WhatsNew = {
    { v = "1.2.0",
        "A two-minute tour: /basement demo, with made-up listings; nothing is bought.",
        "SkillUp list: live prices go to SkillUp Forever, and Re-plan uses them.",
        "Every profession in the menu, with icons; vendor reagents only when the AH is cheaper." },
    { v = "1.1.0",
        "SkillUp list: shop the AH for your tracked SkillUp Forever routes.",
        "Live reagent prices, capped at SkillUp's price + 10%; one click per purchase.",
        "Options window: the cog, /basement config or Options > AddOns." },
    { v = "0.1.1",
        "The page opens from its icon on the AH's right edge, beside the AH." },
    { v = "0.1.0",
        "Gear upgrades on the AH at or near vendor price, best value first.",
        "Upgrades judged by ItemTree, Pawn, LootOptimizer Forever or Forever Leveling BiS.",
        "One click per purchase: a row's Buy, Buy top, a key or a macro." },
}

-- Installs from before these popups have no lastSeenVersion: they count as having seen this one.
local BEFORE_POPUPS = "1.1.0"
local MAX_LINES = 8

local function Parts(v)
    local a, b, c = tostring(v or ""):match("(%d+)%.(%d+)%.(%d+)")
    if a then return tonumber(a), tonumber(b), tonumber(c) end
end

-- 1 if a is newer than b, -1 if older, 0 if the same (or either can't be read).
function ns.CompareVersions(a, b)
    local a1, a2, a3 = Parts(a)
    local b1, b2, b3 = Parts(b)
    if not (a1 and b1) then return 0 end
    if a1 ~= b1 then return a1 > b1 and 1 or -1 end
    if a2 ~= b2 then return a2 > b2 and 1 or -1 end
    if a3 ~= b3 then return a3 > b3 and 1 or -1 end
    return 0
end

-- The running build's X.Y.Z ("1.2.0" from "v1.2.0" or "v1.2.0-3-gabc1234"), or nil (an unfilled version).
function ns.RunningVersion()
    local Get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local a, b, c = Parts(Get and Get(ADDON_NAME, "Version"))
    return a and (a .. "." .. b .. "." .. c) or nil
end

-- Highlight lines of every version after `since` up to `upto` (nil: no limit), newest first, as display lines.
function ns.WhatsNewLines(since, upto)
    local out, more = {}, false
    for _, e in ipairs(ns.WhatsNew) do
        if (not since or ns.CompareVersions(e.v, since) > 0) and (not upto or ns.CompareVersions(e.v, upto) <= 0) then
            if #out + 1 + math.min(#e, 3) > MAX_LINES then more = true break end
            out[#out + 1] = "|cffffd200" .. e.v .. "|r"
            for i = 1, math.min(#e, 3) do out[#out + 1] = "  - " .. e[i] end
        end
    end
    if more then out[#out + 1] = "and more: see the changelog" end
    return out
end

-- The newest entry What's new shows after `since` up to `upto` (nil: none).
local function NewestShown(since, upto)
    for _, e in ipairs(ns.WhatsNew) do
        if (not since or ns.CompareVersions(e.v, since) > 0) and (not upto or ns.CompareVersions(e.v, upto) <= 0) then return e.v end
    end
end

-- The version the popup's title names: the newest entry shown when it's newer than the running X.Y.Z (a dev build
-- runs the last tag's number with newer notes); a release keeps its own number.
function ns.WhatsNewTitleVersion(since, upto)
    local v, newest = ns.RunningVersion(), NewestShown(since, upto)
    if newest and (not v or ns.CompareVersions(newest, v) > 0) then return newest end
    return v
end

-- Up to which version What's new lists: the running one, or every entry on a dev build (its X.Y.Z is the last tag).
local function Upto()
    if ns.IsDevBuild and ns.IsDevBuild() then return nil end
    return ns.RunningVersion()
end

local popup

local function Popup()
    if popup then return popup end
    local f = CreateFrame("Frame", "BargainBasementWhatsNewFrame", UIParent, "BackdropTemplate")
    f:SetSize(400, 200)
    f:SetPoint("CENTER", 0, 120)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(0.04, 0.04, 0.04, 1)
    f:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    tinsert(UISpecialFrames, "BargainBasementWhatsNewFrame") -- Esc closes it
    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetSize(32, 32)
    icon:SetPoint("TOPLEFT", 12, -12)
    icon:SetTexture("Interface\\AddOns\\BargainBasement\\Media\\Icon")
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 8, -1)
    f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -2)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.text:SetPoint("TOPLEFT", 14, -54)
    f.text:SetWidth(372)
    f.text:SetJustifyH("LEFT")
    f.tour = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.tour:SetSize(120, 22)
    f.tour:SetPoint("BOTTOMLEFT", 12, 12)
    f.tour:SetText("Take the tour")
    f.tour:SetScript("OnClick", function() f:Hide(); if ns.StartDemo then ns.StartDemo() end end)
    f.close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.close:SetSize(80, 22)
    f.close:SetPoint("BOTTOMRIGHT", -12, 12)
    f.close:SetText("Close")
    f.close:SetScript("OnClick", function() f:Hide() end)
    f:SetScript("OnHide", function()
        local v = ns.RunningVersion()
        if v and BargainBasementDB then BargainBasementDB.lastSeenVersion = v end
    end)
    f:Hide()
    popup = f
    return f
end

-- kind "welcome" or "whatsnew"; lines for What's new.
function ns.ShowWhatsNew(kind, lines)
    local f = Popup()
    local v = ns.RunningVersion()
    f.title:SetText(kind == "welcome" and "Welcome to Bargain Basement" or "Bargain Basement: what's new")
    local tv = kind == "welcome" and v or ns.WhatsNewTitleVersion(nil, Upto())
    f.sub:SetText(tv and ("Version " .. tv) or "")
    local body
    if kind == "welcome" then
        body = "Finds gear upgrades on the Auction House listed at or near vendor price.\n\n"
            .. "Open the Auction House and click Bargain Basement's icon on its right edge, then Scan. "
            .. "/basement help lists the commands."
    else
        lines = lines or ns.WhatsNewLines(nil, Upto())
        body = table.concat(lines, "\n")
    end
    f.text:SetText(body .. "\n\nNew here? Take the tour: about two minutes, nothing is bought.")
    f:SetHeight(54 + f.text:GetStringHeight() + 46)
    f:Show()
end

-- After login settles, never in combat: Welcome on a fresh install, What's new after an upgrade with highlights.
local function Decide()
    local db, v = BargainBasementDB, ns.RunningVersion()
    if not (db and v) then return end
    if ns.freshInstall then db.lastSeenVersion = v; return ns.ShowWhatsNew("welcome") end
    local seen = db.lastSeenVersion or BEFORE_POPUPS
    local lines = ns.CompareVersions(v, seen) > 0 and ns.WhatsNewLines(seen, v) or {}
    if #lines > 0 then ns.ShowWhatsNew("whatsnew", lines)
    elseif ns.CompareVersions(v, seen) ~= 0 then db.lastSeenVersion = v end
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, { "PLAYER_ENTERING_WORLD" })
ev:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_ENTERING_WORLD" then
        self:UnregisterEvent("PLAYER_ENTERING_WORLD")
        C_Timer.After(4, function()
            if InCombatLockdown() then ns.RegisterEvents(self, { "PLAYER_REGEN_ENABLED" }) else Decide() end
        end)
    elseif event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        Decide()
    end
end)
