-- Test-only shim that runs suites against the 外观预览 (preview) theme.
-- Most suites build `BG = { BGNext = {} }` and never load UIStyle, so the
-- preview branches in Core files would be skipped. In "preview" mode this
-- wraps dofile/loadfile so that UIStyle is injected before any Core chunk
-- runs and always reports preview as enabled and active.
local M = {}

-- Suites that already drive both themes explicitly (plus this shim's own test,
-- which installs and removes the shim itself).
M.excluded = {
    ["test_ui_theme"] = true,
    ["test_ui_style"] = true,
    ["test_ui_style_appliers"] = true,
    ["test_ui_tooltip_roles"] = true,
    ["test_ux_focus"] = true,
    ["test_ui_surfaces_preview"] = true,
    ["test_legacy_ledger_skin"] = true,
    ["test_ledger_scrollbars"] = true,
    ["test_polestar_ledger_grid"] = true,
    ["test_polestar_ellesmere2"] = true,
    ["test_ui_theme_settings"] = true,
    ["test_options_skin"] = true,
    ["test_raid_welcome_panel"] = true,
    ["test_ui_palette"] = true,
    ["test_ui_toggle"] = true,
    ["test_polestar_options"] = true,
    ["test_polestar_sidebar"] = true,
    ["test_polestar_popups"] = true,
    ["test_polestar_popups2"] = true,
    ["test_polestar_regress_stress"] = true,
    ["test_polestar_regress_late"] = true,
    ["test_polestar_ellesmere5"] = true,
    ["test_polestar_ellesmere5_ledger"] = true,
    ["test_polestar_ellesmere6"] = true,
    ["test_polestar_alpha_default"] = true,
    ["test_polestar_ellesmere7"] = true,
    ["test_polestar_alpha_true"] = true,
    ["test_polestar_polish9"] = true,
    ["test_polestar_auction_skin"] = true,
    ["test_polestar_equipment_filter_skin"] = true,
    ["test_polestar_wishlist_skin"] = true,
    ["test_polestar_leader_tools_skin"] = true,
    ["test_polestar_robustness"] = true,
    ["test_polestar_compat"] = true,
    ["test_polestar_compat2"] = true,
    ["test_polestar_era_client"] = true,
    ["test_entry_menu_runtime"] = true,
    ["test_feature_runtime_gates"] = true,
    ["test_theme_shim"] = true,
}

local function norm(path)
    return (tostring(path):gsub("\\", "/"))
end

function M.isExcluded(path)
    local name = norm(path):match("([^/]+)$") or ""
    name = name:gsub("%.lua$", "")
    return M.excluded[name] == true
end

local STYLE_PATH = "Core/BGNext/UIStyle.lua"
local THEME_PATH = "Core/BGNext/UITheme.lua"

local original
local installed = false

local function endsWith(s, suffix)
    return #s >= #suffix and s:sub(-#suffix) == suffix
end

local function patch(style)
    if type(style) == "table" then
        style.isPreviewEnabled = function() return true end
        style.isPreviewActive = function() return true end
    end
    return style
end

-- Run a Core file with the original loader inside env.
local function runIn(env, path)
    local chunk = assert(original.loadfile(path))
    setfenv(chunk, env)
    return chunk()
end

local function ensure(env)
    local bg = env.BG
    if type(bg) ~= "table" or type(bg.BGNext) ~= "table" then return end
    if bg.BGNext.UIStyle ~= nil then return end    if bg.BGNext.UITheme == nil then runIn(env, THEME_PATH) end
    patch(runIn(env, STYLE_PATH))
    if bg.BGNext.UIStyle == nil then error("theme_shim: UIStyle did not register") end
end

function M.install(mode)
    if mode ~= "preview" or installed then return end
    installed = true
    original = { dofile = dofile, loadfile = loadfile }

    local function wrapChunk(path, chunk)
        local p = norm(path)
        local isStyle = endsWith(p, STYLE_PATH)
        local isTheme = endsWith(p, THEME_PATH)
        local core = p:find("Core/", 1, true) ~= nil
        if not core then return chunk end
        local wrapper
        wrapper = function(...)
            local env = getfenv(wrapper)
            if not isStyle and not isTheme then ensure(env) end
            setfenv(chunk, env)
            local result = chunk(...)
            if isStyle then patch(result) end
            return result
        end
        return wrapper
    end

    dofile = function(path)
        if path == nil then return original.dofile() end
        local chunk, err = original.loadfile(path)
        if not chunk then error(err, 2) end
        return wrapChunk(path, chunk)()
    end
    loadfile = function(path, ...)
        local chunk, err = original.loadfile(path, ...)
        if not chunk or path == nil then return chunk, err end
        return wrapChunk(path, chunk)
    end
end

function M.uninstall()
    if not installed then return end
    dofile = original.dofile
    loadfile = original.loadfile
    installed = false
end

return M
