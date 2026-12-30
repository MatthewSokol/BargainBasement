-- Which spec upgrades are judged for. Auto (the default) follows your talents: the tree with the most points,
-- or your class's usual starting spec before you have any. You can pick a spec instead (Spec dropdown in the
-- window, or /basement spec <name>); the choice is saved per character.
--
-- The upgrade addons use it like this (Upgrade.lua):
--   Pawn: only the results of a visible scale made for this spec count. If Pawn shows no such scale, the
--         scales it does show count, and the window says so.
--   Forever Leveling BiS: scores its own main spec; the window says so when that isn't this spec.
--   LootOptimizer Forever: follows your talents; the window says so when you picked a different spec.
local ADDON_NAME, ns = ...

-- Per class, in talent-tree order: key (Forever Leveling BiS's spec key), tree (talent tab), pawn (Pawn's
-- SpecID for the class: druids have Balance 1, Feral 2, Guardian 3, Restoration 4), label.
local function S(key, tree, label, pawn) return { key = key, tree = tree, label = label, pawn = pawn or tree } end
local SPECS = {
    WARRIOR = { S("arms", 1, "Arms"), S("fury", 2, "Fury"), S("protection", 3, "Protection") },
    PALADIN = { S("holy", 1, "Holy"), S("protection", 2, "Protection"), S("retribution", 3, "Retribution") },
    HUNTER = { S("beastmastery", 1, "Beast Mastery"), S("marksmanship", 2, "Marksmanship"), S("survival", 3, "Survival"),
        S("survivalmelee", 3, "Survival (melee)") },
    ROGUE = { S("assassination", 1, "Assassination"), S("combat", 2, "Combat"), S("subtlety", 3, "Subtlety") },
    PRIEST = { S("discipline", 1, "Discipline"), S("holy", 2, "Holy"), S("shadow", 3, "Shadow") },
    SHAMAN = { S("elemental", 1, "Elemental"), S("enhancement", 2, "Enhancement"), S("restoration", 3, "Restoration") },
    MAGE = { S("arcane", 1, "Arcane"), S("fire", 2, "Fire"), S("frost", 3, "Frost") },
    WARLOCK = { S("affliction", 1, "Affliction"), S("demonology", 2, "Demonology"), S("destruction", 3, "Destruction") },
    DRUID = { S("balance", 1, "Balance"), S("feral", 2, "Feral (cat)"), S("bear", 2, "Feral (bear)", 3),
        S("restoration", 3, "Restoration", 4) },
}
ns.SPECS = SPECS

-- Each spec's icon: the game's own spell icons (the classic talent-tree icons, present on Forever).
local ICONS = {
    WARRIOR = { arms = "Ability_Warrior_SavageBlow", fury = "Ability_Warrior_InnerRage", protection = "INV_Shield_06" },
    PALADIN = { holy = "Spell_Holy_HolyBolt", protection = "Spell_Holy_DevotionAura", retribution = "Spell_Holy_AuraOfLight" },
    HUNTER = { beastmastery = "Ability_Hunter_BeastTaming", marksmanship = "Ability_Marksmanship",
        survival = "Ability_Hunter_SwiftStrike", survivalmelee = "Ability_Hunter_SwiftStrike" },
    ROGUE = { assassination = "Ability_Rogue_Eviscerate", combat = "Ability_BackStab", subtlety = "Ability_Stealth" },
    PRIEST = { discipline = "Spell_Holy_WordFortitude", holy = "Spell_Holy_HolyBolt", shadow = "Spell_Shadow_ShadowWordPain" },
    SHAMAN = { elemental = "Spell_Nature_Lightning", enhancement = "Spell_Nature_LightningShield",
        restoration = "Spell_Nature_MagicImmunity" },
    MAGE = { arcane = "Spell_Holy_MagicalSentry", fire = "Spell_Fire_FireBolt02", frost = "Spell_Frost_FrostBolt02" },
    WARLOCK = { affliction = "Spell_Shadow_DeathCoil", demonology = "Spell_Shadow_Metamorphosis",
        destruction = "Spell_Shadow_RainOfFire" },
    DRUID = { balance = "Spell_Nature_StarFall", feral = "Ability_Druid_CatForm", bear = "Ability_Racial_BearForm",
        restoration = "Spell_Nature_HealingTouch" },
}
-- ItemTree's spec keys, where they differ from ours.
local IT_KEYS = { beastmastery = "beast_mastery", survivalmelee = "survival", feral = "feral_dps", bear = "feral_tank" }
for file, specs in pairs(SPECS) do
    for _, s in ipairs(specs) do
        local name = ICONS[file] and ICONS[file][s.key]
        s.icon = name and ("Interface\\Icons\\" .. name) or nil
        s.it = IT_KEYS[s.key] or s.key
    end
end

-- Before any talent points: the usual levelling spec.
local STARTER = {
    WARRIOR = "arms", PALADIN = "retribution", HUNTER = "marksmanship", ROGUE = "combat", PRIEST = "shadow",
    SHAMAN = "enhancement", MAGE = "frost", WARLOCK = "affliction", DRUID = "feral",
}
ns.STARTER_SPECS = STARTER

function ns.ClassSpecs()
    local _, file, classID = UnitClass("player")
    return SPECS[file] or {}, file, classID
end

local function Find(file, key)
    for _, s in ipairs(SPECS[file] or {}) do if s.key == key then return s end end
end
ns.FindSpec = Find

-- The talent tree with the most points (the first on a tie); nil when no points are spent.
function ns.PickTree(points)
    local best, most = nil, 0
    for i, n in ipairs(points or {}) do
        if (n or 0) > most then best, most = i, n end
    end
    return best
end

local function Try(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, ...)
    if ok then return a end
end

-- Points per talent tree, in talent-window order (Forever's C_ClassTalents / C_Traits), or nil.
function ns.TalentPoints()
    local CT, T = _G.C_ClassTalents, _G.C_Traits
    if not (CT and T) then return nil end
    local configID = Try(CT.GetActiveConfigID)
    local info = type(configID) == "number" and Try(T.GetConfigInfo, configID)
    local treeID = type(info) == "table" and type(info.treeIDs) == "table" and info.treeIDs[1]
    local groups = type(treeID) == "number" and Try(T.GetGroupDisplayInfoByTreeID, treeID)
    if type(groups) ~= "table" or #groups == 0 then return nil end
    local ids = {}
    for _, g in ipairs(groups) do if type(g) == "table" and type(g.groupID) == "number" then ids[#ids + 1] = g.groupID end end
    local spent = {}
    for _, c in ipairs(Try(T.GetGroupCurrencyInfo, configID, ids) or {}) do
        local first = type(c) == "table" and type(c.currencyInfos) == "table" and c.currencyInfos[1]
        if type(c.traitNodeGroupID) == "number" and type(first) == "table" then spent[c.traitNodeGroupID] = tonumber(first.spent) or 0 end
    end
    local points = {}
    for _, id in ipairs(ids) do points[#points + 1] = spent[id] or 0 end
    return points
end

-- The spec your talents point to: entry, "talents" | "class default".
function ns.DetectedSpec()
    local specs, file = ns.ClassSpecs()
    local tree = ns.PickTree(ns.TalentPoints())
    if tree then
        for _, s in ipairs(specs) do if s.tree == tree then return s, "talents" end end
    end
    return Find(file, STARTER[file]) or specs[1], "class default"
end

-- Saved per character, keyed by the character's GUID (no names).
local function CharKey() return UnitGUID("player") or "?" end

function ns.ChosenSpecKey()
    local t = BargainBasementDB and BargainBasementDB.specByChar
    return t and t[CharKey()]
end

-- The spec in effect: entry, "chosen" | "talents" | "class default".
function ns.CurrentSpec()
    local _, file = ns.ClassSpecs()
    local chosen = Find(file, ns.ChosenSpecKey())
    if chosen then return chosen, "chosen" end
    return ns.DetectedSpec()
end

-- key: a spec key of your class, or "auto" (follow talents). Judges everything again.
function ns.SetSpec(key)
    BargainBasementDB.specByChar = BargainBasementDB.specByChar or {}
    local _, file = ns.ClassSpecs()
    BargainBasementDB.specByChar[CharKey()] = (key ~= "auto" and Find(file, key)) and key or nil
    if ns.Recheck then ns.Recheck(true, nil, "spec") end
    if ns.QueueRefresh then ns.QueueRefresh() end
end

-- Pawn: is a visible scale made for this spec there? Then only its results count (Upgrade.lua).
function ns.PawnSpecScales(spec)
    local _, _, classID = ns.ClassSpecs()
    local scales = _G.PawnCommon and PawnCommon.Scales
    if type(scales) ~= "table" or not spec or type(_G.PawnIsScaleVisible) ~= "function" then return nil end
    local found
    for name, s in pairs(scales) do
        if s.ClassID == classID and s.SpecID == spec.pawn and PawnIsScaleVisible(name) then
            found = found or {}
            found[name] = true
        end
    end
    return found
end

-- A warning for the status line when the upgrade addon isn't judging for this spec, or nil.
function ns.SpecWarning(provider)
    local spec, source = ns.CurrentSpec()
    if not spec then return nil end
    if provider == "Pawn" and not ns.PawnSpecScales(spec) then
        return "Pawn shows no " .. spec.label .. " scale: using the scales it shows (/pawn, Scale tab)."
    elseif provider == "FLB" then
        local F = _G.ForeverLevelingBiS_API
        if not (F and type(F.GetSpec) == "function") then return nil end
        local ok, theirs = pcall(F.GetSpec)
        local _, file = ns.ClassSpecs()
        if ok and theirs and theirs ~= spec.key then
            local s = Find(file, theirs)
            return "Forever Leveling BiS scores " .. (s and s.label or theirs) .. ": set " .. spec.label .. " as its main spec (/bis)."
        end
    elseif provider == "LOF" and source == "chosen" then
        local detected = ns.DetectedSpec()
        if detected and detected.tree ~= spec.tree then
            return "LootOptimizer Forever follows your talents (" .. detected.label .. "), not " .. spec.label .. "."
        end
    end
end

-- Talents changed: on Auto, what counts as an upgrade may have changed.
local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, { "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED" })
local queued = false
ev:SetScript("OnEvent", function()
    if queued or ns.ChosenSpecKey() then return end
    queued = true
    C_Timer.After(1, function()
        queued = false
        if ns.Recheck then ns.Recheck(true, nil, "talent") end
        if ns.QueueRefresh then ns.QueueRefresh() end
    end)
end)
