-- Encore-Reskin: LFG Forever (the /lfg group finder window) in the Encore look.
-- Its window (LFGForeverFrame) is a bare frame holding a PortraitFrameTemplate panel (.Content) that draws the
-- border and title; it is built the first time it opens. The skin dresses that panel as an Encore window, then its
-- tabs, buttons (Search as the main, red one), tick boxes, search boxes and insets, the filter sections (titles in the
-- kit's title font, copper rules) and the rows of its lists (warm fill, copper hover), again on every open for parts
-- built later. LFG Forever keeps its own layout; the side tabs that link to the game's own Group Finder keep the
-- game's look.
local _, ns = ...
local R = ns.R

local function sideTab(f) return f.Icon ~= nil and f.SetChecked ~= nil end

-- every list in the window: its ScrollBox rows get the Encore row tints
local function lists(root, depth)
    depth = depth or 0
    if depth > 10 or not root.GetChildren then return end
    for _, child in ipairs({ root:GetChildren() }) do
        if child.ScrollBox then R.ScrollRows(child.ScrollBox) end
        if child.SearchButton then R.Button(child.SearchButton, true) end
        lists(child, depth + 1)
    end
end

local function dress(frame)
    lists(frame)
    R.Walk(frame, sideTab)
end

R.Register("lfgforever", {
    name = "LFG Forever",
    addons = { "LFGForever" },
    about = "The /lfg window in the Encore look: frame, tabs, buttons, tick boxes, filter sections and list rows.",
    apply = function()
        R.WhenGlobal("LFGForeverFrame", function(frame)
            local content = frame.Content or frame
            R.Window(content, { close = frame.CloseButton })
            dress(frame)
            frame:HookScript("OnShow", function(self) C_Timer.After(0, function() dress(self) end) end)
        end)
    end,
})
