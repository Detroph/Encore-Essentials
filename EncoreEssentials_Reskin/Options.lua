-- Encore-Reskin: its page in Options > AddOns > Encore Essentials, one switch per skin (all off until turned on),
-- and /ereskin, which opens that page. Only skins for installed addons are listed.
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
    end
end
if #list == 1 then
    list[#list + 1] = { kind = "header", text = "None of the addons Encore-Reskin dresses is installed." }
end

if Encore and Encore.AddOptionsPage then
    R.optionsCategory = Encore:AddOptionsPage("Encore-Reskin", list)
end

SLASH_ENCORERESKIN1 = "/ereskin"
SlashCmdList.ENCORERESKIN = function()
    if Encore and Encore.OpenOptions then Encore:OpenOptions(R.optionsCategory) end
end
