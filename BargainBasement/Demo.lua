-- The demo tour (/basement demo): made-up listings in the real Bargain Basement frames, one tour step per main
-- feature, explained in a small tour panel and in chat. Started only by the player (the command, or Take the tour).
-- While it runs:
--   * nothing is bought or looked up: every action starts with ns.DemoBlocked (Core.lua), so no button, key
--     binding or macro gets past it; Repeat's scans pause;
--   * settings and saved data are an in-memory copy: BargainBasementDB is swapped for a copy and put back when
--     the demo ends, and before the game saves (PLAYER_LOGOUT), so nothing of the demo is ever saved;
--   * every frame it shows carries a DEMO marker (screenshot mode, a dev-only file, hides it).
-- The steps and their made-up data are in DemoTour.lua (ns.DEMO_STEPS); this file is the engine.
local ADDON_NAME, ns = ...

local panel
local marked = {}

local function Copy(t, seen)
    if type(t) ~= "table" then return t end
    seen = seen or {}
    if seen[t] then return seen[t] end
    local out = {}
    seen[t] = out
    for k, v in pairs(t) do out[Copy(k, seen)] = Copy(v, seen) end
    return out
end
ns.DemoCopy = Copy

-- Stand in for tbl[key] while the demo runs; the real value comes back when it ends.
function ns.DemoSwap(tbl, key, value)
    local d = ns.demo
    if not d then return end
    d.seen[tbl] = d.seen[tbl] or {}
    if not d.seen[tbl][key] then
        d.seen[tbl][key] = true
        d.swaps[#d.swaps + 1] = { tbl, key, tbl[key] }
    end
    tbl[key] = value
end

-- The DEMO marker on a frame: shown while the demo runs (not in screenshot mode).
function ns.DemoMark(f, point, x, y)
    if not f then return end
    if not f.bbDemoMark then
        local t = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        t:SetPoint(point or "TOPLEFT", x or 10, y or -6)
        t:SetTextColor(1, 0.3, 0.3)
        t:SetText("DEMO")
        f.bbDemoMark = t
        marked[#marked + 1] = f
    end
    f.bbDemoMark:SetShown(ns.demo ~= nil and not ns.demo.shots)
end

local function UpdateMarks() for _, f in ipairs(marked) do ns.DemoMark(f) end end
ns.DemoUpdateMarks = UpdateMarks

local function Button(p, text, w)
    local b = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
    b:SetSize(w, 22)
    b:SetText(text)
    return b
end

local function Panel()
    if panel then return panel end
    local p = CreateFrame("Frame", "BargainBasementTourPanel", UIParent, "BackdropTemplate")
    p:SetSize(300, 120)
    p:SetFrameStrata("DIALOG")
    p:SetClampedToScreen(true)
    p:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    p:SetBackdropColor(0.04, 0.04, 0.04, 1)
    p:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    p:EnableMouse(true)
    p:SetMovable(true)
    if p.SetDontSavePosition then p:SetDontSavePosition(true) end
    p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart", p.StartMoving)
    p:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if ns.demo then ns.demo.dragged = true end -- the player put it there: it stays for this tour
    end)
    local title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -8)
    title:SetText("Bargain Basement tour")
    p.count = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    p.count:SetPoint("TOPRIGHT", -10, -9)
    p.text = p:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    p.text:SetPoint("TOPLEFT", 12, -28)
    p.text:SetWidth(276)
    p.text:SetJustifyH("LEFT")
    p.back = Button(p, "Back", 70)
    p.back:SetPoint("BOTTOMLEFT", 10, 10)
    p.back:SetScript("OnClick", function() ns.DemoStep(-1) end)
    p.next = Button(p, "Next", 70)
    p.next:SetPoint("BOTTOMRIGHT", -10, 10)
    p.next:SetScript("OnClick", function() ns.DemoStep(1) end)
    p.stop = Button(p, "End tour", 90)
    p.stop:SetPoint("BOTTOM", 0, 10)
    p.stop:SetScript("OnClick", function() ns.EndDemo() end)
    ns.DemoMark(p, "TOPLEFT", 10, -6)
    -- Not in UISpecialFrames, and hiding it doesn't end the tour: Esc closes every special window at once (the
    -- options window the tour opens, the AH), and Alt+Z hides the whole UI, so either would end it by accident.
    -- The tour ends with End tour, Done, /basement demo off, or the AH opening or closing.
    panel = p
    return p
end

-- Beside the right edge of the frame the step shows (moving with it), or at the top center.
local function Place(frame)
    if ns.demo.dragged then return end
    panel:ClearAllPoints()
    if frame and frame:IsShown() then panel:SetPoint("TOPLEFT", frame, "TOPRIGHT", 6, 0)
    else panel:SetPoint("TOP", UIParent, "TOP", 0, -120) end
end

local function Lines(s) return type(s.lines) == "function" and s.lines() or s.lines or {} end

local function Show(i)
    local d, steps = ns.demo, ns.DEMO_STEPS or {}
    i = math.max(1, math.min(i, #steps))
    d.step = i
    local s = steps[i]
    if s.enter then s.enter() end
    local lines = Lines(s)
    -- The tour's lines always print, whatever the chat-logging level: the player asked for them.
    for n, l in ipairs(lines) do ns.Print((n == 1 and ("Tour " .. i .. "/" .. #steps .. ": ") or "") .. l) end
    local p = Panel()
    p.text:SetText(table.concat(lines, "\n"))
    p:SetHeight(28 + p.text:GetStringHeight() + 44)
    p.count:SetText(i .. "/" .. #steps)
    p.back:SetEnabled(i > 1)
    p.next:SetText(i == #steps and "Done" or "Next")
    if d.shots then p:Hide() else p:Show() end -- screenshot mode hides the panel
    Place(s.frame and s.frame())
    UpdateMarks()
    ns.QueueRefresh()
end

function ns.DemoStep(delta)
    local d = ns.demo
    if not d then return ns.Print("The tour isn't running: /basement demo starts it.") end
    if delta > 0 and d.step >= #(ns.DEMO_STEPS or {}) then return ns.EndDemo() end
    Show(d.step + delta)
end

function ns.DemoCurrent()
    local d = ns.demo
    return d and (ns.DEMO_STEPS or {})[d.step]
end

local function Find(name)
    for i, s in ipairs(ns.DEMO_STEPS or {}) do if s.key == name then return i end end
end

function ns.StartDemo(name)
    if not (ns.DEMO_STEPS and #ns.DEMO_STEPS > 0) then return ns.Print("The tour has no steps in this build.") end
    local at = name and Find(name)
    if name and not at then return ns.Print("No demo scenario '" .. name .. "': /basement demo list names them.") end
    if ns.demo then ns.EndDemo(true) end
    local d = { swaps = {}, seen = {}, refused = 0, realDB = BargainBasementDB, step = 1,
        atAH = AuctionHouseFrame and AuctionHouseFrame:IsShown() or false, wasShown = {} }
    for _, name in ipairs({ "BargainBasementFrame", "BargainBasementSkillUpFrame" }) do
        d.wasShown[name] = _G[name] and _G[name]:IsShown() or false
    end
    ns.demo = d
    BargainBasementDB = Copy(d.realDB or {})
    if ns.DemoStage then ns.DemoStage() end
    ns.Print("Demo: everything shown is made up, and nothing can be bought. End tour (or /basement demo off) ends it.")
    Show(at or 1)
end

function ns.EndDemo(quiet)
    local d = ns.demo
    if not d then return end
    for i = #d.swaps, 1, -1 do local s = d.swaps[i]; s[1][s[2]] = s[3] end
    BargainBasementDB = d.realDB
    ns.demo = nil
    if panel then panel:Hide() end
    UpdateMarks()
    -- Close the pages the tour opened (beside the AH too); one that was open before stays, with real data again.
    for _, name in ipairs({ "BargainBasementFrame", "BargainBasementSkillUpFrame" }) do
        local f = _G[name]
        if f and f:IsShown() and not (d.wasShown or {})[name] then
            if f.bbSlot and ns.CloseSideTab then ns.CloseSideTab(f) else f:Hide() end
        end
    end
    -- An end step that fails is reported (BugGrabber), never silent, and the others still run.
    for _, f in ipairs(d.onEnd or {}) do
        local ok, err = pcall(f)
        if not ok then geterrorhandler()(err) end
    end
    if ns.RefreshOptions then ns.RefreshOptions() end
    ns.QueueRefresh()
    if not quiet then ns.Print("Demo over: your real settings and listings are back. /basement demo replays it.") end
end

-- /basement demo [next||back||off||list||shots||<scenario>]
function ns.DemoCommand(rest)
    rest = rest or ""
    if rest == "" then return ns.StartDemo() end
    if rest == "next" then return ns.DemoStep(1) end
    if rest == "back" then return ns.DemoStep(-1) end
    if rest == "off" or rest == "end" or rest == "stop" then
        if not ns.demo then return ns.Print("The tour isn't running.") end
        return ns.EndDemo()
    end
    if rest == "list" then
        local names = {}
        for _, s in ipairs(ns.DEMO_STEPS or {}) do names[#names + 1] = s.key end
        return ns.Print("Demo scenarios: " .. table.concat(names, ", ") .. " (/basement demo <name>).")
    end
    if rest == "shots" and ns.DemoShots then return ns.DemoShots() end
    ns.StartDemo(rest)
end

local ev = CreateFrame("Frame")
ns.RegisterEvents(ev, { "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "PLAYER_LOGOUT" })
ev:SetScript("OnEvent", function(_, event)
    local d = ns.demo
    if not d then return end
    if event == "PLAYER_LOGOUT" then
        BargainBasementDB = d.realDB -- the game saves the real settings, never the demo's copy
    -- The tour runs beside the AH (started there) or on its own (anywhere else): the real AH opening, or the AH it
    -- ran beside closing, ends it, so made-up listings never sit next to a real AH you could buy from unmarked.
    elseif event == "AUCTION_HOUSE_SHOW" and not d.atAH then
        ns.EndDemo(true)
        ns.Print("The Auction House opened, so the tour ended: its pages show real listings now. /basement demo replays it.")
    elseif event == "AUCTION_HOUSE_CLOSED" and d.atAH then
        ns.EndDemo(true)
        ns.Print("The tour ended with the Auction House. /basement demo starts it again.")
    end
end)
