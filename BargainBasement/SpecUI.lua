-- The Spec dropdown under the upgrade source dropdown: Auto (your talents) or a spec of your class.
-- Saved per character (Spec.lua). /basement spec does the same.
local ADDON_NAME, ns = ...

-- "auto" or a spec key -> the text shown for it.
function ns.SpecText(key)
    if key == "auto" then
        local s, how = ns.DetectedSpec()
        return "Auto: " .. (s and s.label or "?") .. " (" .. how .. ")"
    end
    local _, file = ns.ClassSpecs()
    local s = ns.FindSpec(file, key)
    return s and s.label or key
end

local function Selected() return ns.ChosenSpecKey() or "auto" end

function ns.CreateSpecDropdown(p, anchor)
    local ok, dd = pcall(CreateFrame, "DropdownButton", nil, p, "WowStyle1DropdownTemplate")
    if not ok or not dd or not dd.SetupMenu then return nil end -- older client: /basement spec still works
    dd:SetWidth(170)
    if anchor then dd:SetPoint("TOPRIGHT", anchor, "BOTTOMRIGHT", 0, -4) else dd:SetPoint("TOPRIGHT", -12, -54) end
    dd:SetupMenu(function(_, root)
        root:CreateTitle("Judge upgrades for")
        local function IsSelected(key) return Selected() == key end
        root:CreateRadio(ns.SpecText("auto"), IsSelected, ns.SetSpec, "auto")
        for _, s in ipairs((ns.ClassSpecs())) do root:CreateRadio(s.label, IsSelected, ns.SetSpec, s.key) end
    end)
    if dd.SetSelectionTranslator then
        dd:SetSelectionTranslator(function(sel) return "Spec: " .. ns.SpecText(sel.data) end)
    end
    dd:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Spec")
        GameTooltip:AddLine("Auto follows your talents (the tree with the most points). Pick a spec to judge upgrades for it instead; saved for this character.", 1, 1, 1, true)
        GameTooltip:AddLine("Pawn: only a scale made for this spec counts. Forever Leveling BiS and LootOptimizer Forever score their own spec: the window warns when it differs.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    dd:SetScript("OnLeave", GameTooltip_Hide)
    return dd
end

-- Rebuild only when the text would change (rebuilding on every refresh would close an open menu).
local lastText
function ns.UpdateSpecDropdown(dd)
    if not (dd and dd.GenerateMenu) then return end
    local text = ns.SpecText(Selected())
    if text ~= lastText then lastText = text; dd:GenerateMenu() end
end
