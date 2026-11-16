-- Optional Mechanic integration. Mechanic (github.com/Falkicon/Mechanic) is an addon developer's tool that
-- most players won't have. When it's installed, Bargain Basement shows up in its Tests tab (the same self-tests
-- as /basement test), its debug lines go to Mechanic's console (whether or not /vf debug is on), and its Tools
-- tab gets a Bargain Basement status panel. Without Mechanic this file does nothing.

local ADDON_NAME, ns = ...

local BUFFER_MAX = 200 -- debug lines kept for Mechanic's console snapshot (it saves the last 50)

local function MechanicLib()
    local LibStub = _G.LibStub
    return LibStub and LibStub("MechanicLib-1.0", true)
end

-- Tools tab: what Bargain Basement is doing right now. Read-only.
local function StatusText()
    local s = ns.State and ns.State() or {}
    local provider, why = ns.Provider and ns.Provider()
    local lines = {
        "Scan: " .. (s.scanActive and (s.scanDone and "done" or "running") or "none") ..
            "   pages " .. tostring(s.pages or 0) .. "   gear groups " .. tostring(s.groups or 0) ..
            "   tracked " .. tostring(s.tracked or 0),
        "Listing look-ups: " .. tostring(s.lookupsDone or 0) .. " done, " .. tostring(s.lookupsLeft or 0) .. " left",
        "Upgrade check: " .. (provider or ("none - " .. tostring(why))) .. "   cap: " .. (ns.CapText and ns.CapText() or "?"),
        "Session: " .. tostring(s.bought or 0) .. " bought for " .. ns.Money(s.spent or 0) ..
            "   repeat: " .. (s.repeatOn and "on" or "off"),
    }
    local missing = {}
    for e in pairs(ns.missingEvents) do missing[#missing + 1] = e end
    if #missing > 0 then
        table.sort(missing)
        lines[#lines + 1] = "|cffff4040Events this client doesn't have:|r " .. table.concat(missing, ", ")
    end
    return table.concat(lines, "\n")
end

local function CreatePanel(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints()
    local text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("TOPLEFT", 12, -12)
    text:SetPoint("RIGHT", -12, 0)
    text:SetJustifyH("LEFT")
    text:SetSpacing(4)
    local function Update() text:SetText(StatusText()) end
    local btn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    btn:SetSize(100, 22)
    btn:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -12)
    btn:SetText("Refresh")
    btn:SetScript("OnClick", Update)
    f:SetScript("OnShow", Update)
    Update()
    return f
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(self)
    self:UnregisterEvent("PLAYER_LOGIN")
    local ML = MechanicLib()
    if not ML then return end

    local buffer = {}
    local category = ML.Categories and ML.Categories.CORE
    ns.DebugSink = function(msg)
        buffer[#buffer + 1] = date("%H:%M:%S ") .. msg
        if #buffer > BUFFER_MAX then table.remove(buffer, 1) end
        ML:Log(ADDON_NAME, msg, category)
    end

    local GetMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    ML:Register(ADDON_NAME, {
        version = GetMetadata and GetMetadata(ADDON_NAME, "Version") or "?",
        getDebugBuffer = function() return buffer end,
        clearDebugBuffer = function() wipe(buffer) end,
        tests = ns.tests,
        tools = { createPanel = CreatePanel },
    })
    ns.DebugSink("Registered with Mechanic")
    -- Journal.lua runs the self-tests once at login, so Mechanic's saved snapshot always has results
    -- to read (tools/mechanic-report.js), not only after someone clicks Run All.
end)
