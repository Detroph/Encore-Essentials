-- Encore-Reskin: its page in Options > AddOns > Encore Essentials, one switch per skin (all off until turned on),
-- the same switches as its window (Window.lua). Only skins for installed addons are listed here.
-- /ereskin opens the window; /ereskin options opens this page.
local _, ns = ...
local R, Encore = ns.R, ns.Encore

local list = {
    { kind = "header", text = "Skins (each takes effect after a reload)" },
}
for _, key in ipairs(R.order) do
    local def = R.skins[key]
    if R.Installed(def) then
        list[#list + 1] = { kind = "checkbox", key = "Reskin_" .. key, name = def.name, default = false,
            tooltip = def.about .. "\n\nIt follows the look picked for Encore (Encore or Soft).",
            get = function() return R.IsOn(key) end,
            set = function(v) R.SetOn(key, v) end }
        if key == "pallypower" and R.PALLY_STYLES then
            list[#list + 1] = { kind = "dropdown", key = "Reskin_pallyStyle", name = "PallyPower style", default = "bar",
                varType = "string", options = R.PALLY_STYLES,
                tooltip = "Icon bar: one row of small class tiles. Status list: an Encore panel with a row per class. Compact grid: big class tiles three across. Takes effect after a reload.",
                get = function() return R.PallyStyle() end,
                set = function(v) R.SetPallyStyle(v) end }
        end
    end
end
if #list == 1 then
    list[#list + 1] = { kind = "header", text = "None of the addons Encore-Reskin dresses is installed." }
end
list[#list + 1] = { kind = "button", text = "Encore-Reskin window", tooltip = "Every skin with what it does, also for addons you don't have yet (/ereskin).",
    onClick = function() HideUIPanel(SettingsPanel); R.Show() end }

if Encore and Encore.AddOptionsPage then
    R.optionsCategory = Encore:AddOptionsPage("Encore-Reskin", list)
end

SLASH_ENCORERESKIN1 = "/ereskin"
SlashCmdList.ENCORERESKIN = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "options" or msg == "config" then
        if Encore and Encore.OpenOptions then Encore:OpenOptions(R.optionsCategory) end
        return
    end
    R.Toggle()
end
