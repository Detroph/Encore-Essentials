-- Encore Essentials: the game's Options > AddOns tab.
-- One "Encore Essentials" category for the hub and minimap button, with a subcategory per module.
-- Modules add their own pages through Encore:AddOptionsPage (Encore-Stonks: Stonks Options.lua).
--
-- Uses the game's Settings API (vertical layout, proxy settings). Every setting reads and writes the same saved
-- values as the right-click menus, so both stay in step. If the client has no Settings API, nothing is added.
local _, ns = ...
local L = ns.L
local Encore = ns.Encore

local S = _G.Settings
local available = type(S) == "table" and S.RegisterVerticalLayoutCategory and S.RegisterProxySetting
    and S.RegisterAddOnCategory and S.CreateCheckbox

local VAR = (S and S.VarType) or { Boolean = "boolean", Number = "number", String = "string" }

local root -- the "Encore Essentials" category

-- Options built from a short description list, so modules don't each repeat the Settings boilerplate.
--   { kind = "header", text = ... }
--   { kind = "checkbox", key = ..., name = ..., tooltip = ..., get = fn, set = fn(value), default = bool,
--     parent = key of a checkbox this one depends on (greyed out while that one is off) }
--   { kind = "dropdown", key = ..., name = ..., tooltip = ..., get = fn, set = fn(value), default = v,
--     options = { { value, label }, ... }, varType = "number" | "string" }
--   { kind = "slider", key = ..., name = ..., tooltip = ..., get = fn, set = fn(value), default = n, min, max, step,
--     format = fn(value) -> label }
--   { kind = "button", name = ..., text = ..., tooltip = ..., onClick = fn }
local function build(category, layout, list)
    local byKey = {}
    for _, o in ipairs(list) do
        if o.kind == "header" then
            if CreateSettingsListSectionHeaderInitializer then
                layout:AddInitializer(CreateSettingsListSectionHeaderInitializer(o.text))
            end
        elseif o.kind == "checkbox" then
            local setting = S.RegisterProxySetting(category, "EncoreEssentials_" .. o.key, VAR.Boolean, o.name,
                o.default == true, function() return o.get() == true end, function(v) o.set(v == true) end)
            local init = S.CreateCheckbox(category, setting, o.tooltip)
            byKey[o.key] = { init = init, get = o.get }
            local parent = o.parent and byKey[o.parent]
            if parent and init and init.SetParentInitializer then
                init:SetParentInitializer(parent.init, function() return parent.get() == true end)
            end
        elseif o.kind == "dropdown" and S.CreateDropdown then
            local setting = S.RegisterProxySetting(category, "EncoreEssentials_" .. o.key,
                o.varType == "string" and VAR.String or VAR.Number, o.name, o.default, o.get, o.set)
            local function options()
                local container = S.CreateControlTextContainer()
                for _, choice in ipairs(o.options) do container:Add(choice[1], choice[2]) end
                return container:GetData()
            end
            S.CreateDropdown(category, setting, options, o.tooltip)
        elseif o.kind == "slider" and S.CreateSlider and S.CreateSliderOptions then
            local setting = S.RegisterProxySetting(category, "EncoreEssentials_" .. o.key, VAR.Number, o.name, o.default,
                o.get, o.set)
            local opts = S.CreateSliderOptions(o.min, o.max, o.step)
            local mixin = _G.MinimalSliderWithSteppersMixin
            if o.format and opts.SetLabelFormatter and mixin and mixin.Label then
                opts:SetLabelFormatter(mixin.Label.Right, o.format)
            end
            S.CreateSlider(category, setting, opts, o.tooltip)
        elseif o.kind == "button" and CreateSettingsButtonInitializer then
            layout:AddInitializer(CreateSettingsButtonInitializer(o.name or "", o.text, o.onClick, o.tooltip, true))
        end
    end
end

-- Adds a module page under "Encore Essentials". Returns the subcategory, or nil without a Settings API.
function Encore:AddOptionsPage(name, list)
    if not root then return nil end
    local ok, result = pcall(function()
        local category, layout = S.RegisterVerticalLayoutSubcategory(root, name)
        build(category, layout, list)
        S.RegisterAddOnCategory(category)
        return category
    end)
    if not ok then
        geterrorhandler()(result)
        return nil
    end
    return result
end

-- Option rows for the feature-window features of one tab ("pvp" or "professions"): a header per section and an on/off
-- switch per feature. Their settings stay in the feature window; each module's page adds a button that opens it.
function Encore.FeatureRows(tab)
    local Q, rows, section = _G.EncoreQoL, {}, nil
    for _, f in ipairs(Q and Q.order or {}) do
        if f.tab == tab then
            if f.section ~= section then
                section = f.section
                rows[#rows + 1] = { kind = "header", text = section }
            end
            rows[#rows + 1] = { kind = "checkbox", key = "Feature_" .. f.id, name = f.name, default = false,
                tooltip = (f.desc or "") .. "\n\n" .. L.OPT_FEATURE_TIP,
                get = function() return Q.ready and f:Saved().on == true end,
                set = function(v) Q:SetEnabled(f.id, v) end }
        end
    end
    return rows
end

-- Opens Options > AddOns > Encore Essentials (or a module page from AddOptionsPage).
function Encore:OpenOptions(category)
    category = category or root
    if not category then
        self:Print(L.OPTIONS_MISSING)
        return
    end
    if S.OpenToCategory then S.OpenToCategory(category:GetID()) end
end

---------------------------------------------------------------------------
-- Encore Essentials (hub and minimap button)
---------------------------------------------------------------------------
local function minimap() return Encore.db.settings.minimap end

local MAIN = {
    { kind = "header", text = L.OPT_GENERAL },
    { kind = "dropdown", key = "Look", name = L.OPT_LOOK, tooltip = L.OPT_LOOK_TIP, default = "encore", varType = "string",
        options = { { "encore", L.LOOK_ENCORE }, { "modern", L.LOOK_MODERN } },
        get = function() return Encore.db.settings.look == "modern" and "modern" or "encore" end,
        set = function(v) Encore:SetLook(v) end },
    { kind = "dropdown", key = "MinimapClick", name = L.OPT_MINIMAP_CLICK, tooltip = L.OPT_MINIMAP_CLICK_TIP, default = "fan",
        varType = "string", options = { { "fan", L.OPT_CLICK_FAN }, { "window", L.OPT_CLICK_WINDOW } },
        get = function() return Encore.db.settings.minimapClick == "window" and "window" or "fan" end,
        set = function(v) Encore.db.settings.minimapClick = v ~= "fan" and v or nil end },
    { kind = "button", text = L.MENU_HUB, tooltip = L.OPT_HUB_TIP, onClick = function()
        HideUIPanel(SettingsPanel)
        Encore:ToggleHub()
    end },
    { kind = "button", text = L.OPT_SETUP, tooltip = L.OPT_SETUP_TIP, onClick = function()
        HideUIPanel(SettingsPanel)
        Encore:ShowSetup()
    end },
    { kind = "header", text = L.OPT_SHARE },
    { kind = "button", text = L.OPT_EXPORT, onClick = function()
        HideUIPanel(SettingsPanel)
        Encore:ShowExport()
    end },
    { kind = "button", text = L.OPT_IMPORT, onClick = function()
        HideUIPanel(SettingsPanel)
        Encore:ShowImport()
    end },
    { kind = "header", text = L.OPT_MINIMAP },
    { kind = "checkbox", key = "MinimapShown", name = L.OPT_MINIMAP_SHOWN, tooltip = L.OPT_MINIMAP_SHOWN_TIP, default = true,
        get = function() return not minimap().hide end,
        set = function(v) Encore:SetMinimapButtonShown(v) end },
    { kind = "slider", key = "MinimapScale", name = L.OPT_MINIMAP_SCALE, tooltip = L.OPT_MINIMAP_SCALE_TIP, default = 100,
        min = 100, max = 200, step = 10,
        format = function(v) return ("%d%%"):format(v) end,
        get = function() return math.floor((tonumber(minimap().scale) or 1) * 100 + 0.5) end,
        set = function(v) Encore:SetMinimapButtonScale(v / 100) end },
    { kind = "checkbox", key = "MinimapDetached", name = L.OPT_MINIMAP_DETACHED, tooltip = L.OPT_MINIMAP_DETACHED_TIP, default = false,
        parent = "MinimapShown",
        get = function() return minimap().detached end,
        set = function(v)
            if v == (minimap().detached == true) then return end
            if v then Encore:DetachMinimapButton(false) else Encore:ReattachMinimapButton() end
        end },
    { kind = "checkbox", key = "MinimapLocked", name = L.MENU_LOCK_BUTTON, tooltip = L.OPT_MINIMAP_LOCKED_TIP, default = false,
        parent = "MinimapDetached",
        get = function() return minimap().locked end,
        set = function(v) Encore:SetMinimapButtonLocked(v) end },
    { kind = "checkbox", key = "MinimapSquare", name = L.MENU_SQUARE_BUTTON, tooltip = L.OPT_MINIMAP_SQUARE_TIP, default = false,
        parent = "MinimapDetached",
        get = function() return minimap().square end,
        set = function(v) Encore:SetMinimapButtonSquare(v) end },
}

---------------------------------------------------------------------------
-- Registration
---------------------------------------------------------------------------
if available then
    local ok, err = pcall(function()
        local category, layout = S.RegisterVerticalLayoutCategory("Encore Essentials")
        build(category, layout, MAIN)
        S.RegisterAddOnCategory(category)
        root = category
        Encore.optionsCategory = category
    end)
    if not ok then
        root = nil
        geterrorhandler()(err)
    end
end
