-- Encore-Reskin: LFG Forever (the /lfg group finder window).
-- Its window (LFGForeverFrame) is a bare frame holding a PortraitFrameTemplate panel (.Content) that draws the
-- border and title; it is built the first time it opens. The skin dresses that panel as an Encore window, then its
-- buttons, tabs, search boxes and insets, again on every open for parts built later. The side tabs that link to
-- the game's own Group Finder keep the game's look.
local _, ns = ...
local R = ns.R

local function sideTab(f) return f.Icon ~= nil and f.SetChecked ~= nil end

R.Register("lfgforever", {
    name = "LFG Forever",
    addons = { "LFGForever" },
    about = "The /lfg window: frame, buttons, tabs and search boxes.",
    apply = function()
        R.WhenGlobal("LFGForeverFrame", function(frame)
            local content = frame.Content or frame
            R.Window(content, { close = frame.CloseButton })
            R.Walk(frame, sideTab)
            frame:HookScript("OnShow", function(self) R.Walk(self, sideTab) end)
        end)
    end,
})
