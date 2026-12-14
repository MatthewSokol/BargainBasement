-- Dev-only, never packaged (#@do-not-package@ in the .toc, .pkgmeta ignore, package.ps1 leaves it out and
-- tools/verify-zip.js fails on it): /basement demo shots hides the DEMO marker for the listing's screenshots.
-- Players never see a demo without its marker.
local ADDON_NAME, ns = ...

function ns.DemoShots()
    if not ns.demo then return ns.Print("Start the tour first: /basement demo, then /basement demo shots.") end
    ns.demo.shots = not ns.demo.shots
    ns.DemoUpdateMarks()
    local p = _G.BargainBasementTourPanel
    if p then
        ns.demo.panelHidden = ns.demo.shots
        p:SetShown(not ns.demo.shots)
    end
    ns.Print("Screenshot mode " .. (ns.demo.shots
        and "on: no DEMO marker and no tour panel. /basement demo next, back, off, or shots again to bring the panel back."
        or "off.") )
end
