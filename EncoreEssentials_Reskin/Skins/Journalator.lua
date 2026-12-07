-- Encore-Reskin: Journalator (its main window, JNRView, a ButtonFrameTemplate window built the first time it opens).
local _, ns = ...
local R = ns.R

R.Register("journalator", {
    name = "Journalator",
    addons = { "Journalator", "Journalator_Display" },
    about = "Journalator's window: frame, tabs, buttons, filters and search box.",
    apply = function()
        R.WhenGlobal("JNRView", function(frame)
            R.Window(frame)
            R.Walk(frame)
            frame:HookScript("OnShow", function(self) R.Walk(self) end)
        end)
    end,
})
