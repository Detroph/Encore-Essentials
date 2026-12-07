-- Encore-Reskin: Journalator in the Encore look. Its main window (JNRView) is a ButtonFrameTemplate window built the
-- first time it opens; each view holds an Auctionator results table. The skin dresses the window, its two rows of
-- tabs, the filters and search box, Export results as the main (red) button, and every table: column headers dark
-- with a copper underline and copper captions, rows with a faint warm fill and a copper hover. Views shown later are
-- dressed when they first show. Journalator keeps its own layout and every number it shows.
local _, ns = ...
local R = ns.R

local function dress(frame)
    if frame.ExportCSV then R.Button(frame.ExportCSV, true) end
    R.Walk(frame)
end

R.Register("journalator", {
    name = "Journalator",
    addons = { "Journalator", "Journalator_Display" },
    about = "Journalator's window in the Encore look: frame, tabs, filters, Export results as the main button, and its tables (headers and rows).",
    apply = function()
        R.WhenGlobal("JNRView", function(frame)
            R.Window(frame)
            dress(frame)
            frame:HookScript("OnShow", function(self) C_Timer.After(0, function() dress(self) end) end)
            -- the views (Summary, Auction house, ...) build their tables when first shown
            for _, view in ipairs(frame.Views or {}) do
                view:HookScript("OnShow", function() C_Timer.After(0, function() dress(frame) end) end)
            end
        end)
    end,
})
