-- Test journal: a short log in BargainBasementDB.journal of what happened in game, each entry tagged with the
-- build version and the TESTING.md step id it proves. tools/release-check.js reads it after the game
-- exits, so those steps get ticked without anyone's word. Counts and kinds only: never item, character
-- or player names. Capped, so it's harmless in a release.
local ADDON_NAME, ns = ...

local JOURNAL_MAX = 200
local GetMeta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
local VERSION = (GetMeta and GetMeta(ADDON_NAME, "Version")) or "?"

function ns.Journal(step, ok, info)
    if not BargainBasementDB then return end
    BargainBasementDB.journal = BargainBasementDB.journal or {}
    local j = BargainBasementDB.journal
    ok = ok and true or false
    -- One entry per step and result for this build (the latest, with a count), so frequent events such
    -- as repeat scans can't push older proofs out of the cap.
    local n = 0
    for i = #j, 1, -1 do
        local e = j[i]
        if e.step == step and e.v == VERSION and e.ok == ok then n = e.n or 1; table.remove(j, i) break end
    end
    j[#j + 1] = { t = time(), v = VERSION, step = step, ok = ok, info = info, n = n + 1 }
    while #j > JOURNAL_MAX do table.remove(j, 1) end
end

-- The self-tests are read-only and quick: run them once per login, so the journal (and Mechanic's
-- snapshot, when it's loaded) always has this build's results.
local f = CreateFrame("Frame")
ns.RegisterEvents(f, { "PLAYER_LOGIN" })
f:SetScript("OnEvent", function()
    C_Timer.After(5, function()
        if not ns.tests then return end
        local passed, total = ns.tests.runAll()
        ns.Journal("smoke-selftest", passed == total, passed .. "/" .. total)
        -- Chat logging: the level in effect, and whether it's the build's default (basic on dev builds).
        local level, chosen = ns.ChatLevel()
        ns.Journal("sm-chatlog", chosen or level == ns.DefaultChatLevel(),
            level .. (chosen and " (chosen)" or " (default)") .. (ns.IsDevBuild() and ", dev build" or ", release build"))
        if ns.DebugSink then ns.DebugSink(string.format("Self-test at login: %d/%d passed", passed, total)) end
    end)
end)
