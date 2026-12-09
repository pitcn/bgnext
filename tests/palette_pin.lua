-- Shared test helper: pin the preview palette for a whole suite.
--
-- The default palette is black (UITheme.DEFAULT_PALETTE). Suites that assert the
-- deep-blue literals (101A2C, 15223A, 1C2B47, 22345A, F5B230 ...) must not be
-- weakened, so they run with blue pinned: every Core/BGNext/UITheme.lua loaded
-- while the suite runs is switched to the pinned palette right after loading.
-- Each load is a fresh module instance, and when the suite ends every instance it
-- created is put back to the default so nothing leaks into later suites.
local M = {}

local function isTheme(path)
    return tostring(path):gsub("\\", "/"):match("Core/BGNext/UITheme%.lua$") ~= nil
end

function M.wrap(id, suite)
    return function(test, ...)
        local loaded = {}
        local originalDofile, originalLoadfile = dofile, loadfile
        local function track(theme)
            if type(theme) == "table" and type(theme.setPalette) == "function" then
                theme.setPalette(id)
                loaded[#loaded + 1] = theme
            end
            return theme
        end
        dofile = function(path, ...)
            local result = originalDofile(path, ...)
            if isTheme(path) then track(result) end
            return result
        end
        loadfile = function(path, ...)
            local chunk, err = originalLoadfile(path, ...)
            if not chunk or not isTheme(path) then return chunk, err end
            return function(...) return track(chunk(...)) end
        end
        local ok, err = pcall(suite, test, ...)
        dofile, loadfile = originalDofile, originalLoadfile
        for _, theme in ipairs(loaded) do theme.setPalette(theme.DEFAULT_PALETTE) end
        if not ok then error(err, 0) end
    end
end

-- Suites that assert deep-blue literals.
M.bluePinned = {}
for _, name in ipairs({
    "test_ui_theme", "test_ui_style", "test_ui_style_appliers", "test_ux_focus", "test_options_skin",
    "test_ui_surfaces_preview", "test_polestar_auction_skin", "test_polestar_equipment_filter_skin",
    "test_legacy_ledger_skin",
}) do M.bluePinned[name] = true end

return M
