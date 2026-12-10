BG = BG or {}
BG.BGNext = BG.BGNext or {}

local M = {}
M.tokens = {
    classic = { id = "classic" },
    preview = {
        id = "preview",
        -- Surface ladder (darkest to lightest), one gold accent, three text
        -- levels and status colours. Cyan is retired as an accent.
        -- Filled in place from the active palette below (setPalette); the table
        -- identity never changes, so every reference sees a palette switch.
        colors = {},
        -- Palette-only extras that are not colour tokens (see PALETTES).
        extra = {},
        -- White overlays expressed as alpha over the surface below.
        overlays = { hairline = 0.10, edge = 0.14, hover = 0.06, selected = 0.11, band = 0.03 },
        -- Window ground opacity: large windows 94%, dialogs and menus 97%. Any ground
        -- that carries body text never drops below minBodyAlpha.
        windowAlpha = 0.94, popupAlpha = 0.97, minBodyAlpha = 0.85,
        defaultAlpha = 0.94,
        type = {
            windowTitle = 18, sectionTitle = 15, heading = 14, body = 13,
            control = 13, table = 12, caption = 12,
        },
        spacing = {
            xs = 4, sm = 8, md = 12, lg = 16,
            windowPadding = 16, cardGap = 24, listRow = 28, settingRow = 36,
            button = 28, header = 28, headerCompact = 22, accentBar = 2, hairline = 1,
            toggleWidth = 36, toggleHeight = 18, toggleKnob = 14,
            scrollTrack = 4,
        },
        localAlphaLift = 0.14,
    },
}

-- Preview palettes. DEFAULT_PALETTE is the single place that names the default;
-- every reader (normalizePalette, the initial colour set, startup, the settings
-- page) derives from it. Classic never reads a palette.
M.DEFAULT_PALETTE = "black"

local PALETTES = {
    -- Deep blue: exactly the colours shipped before palettes existed.
    blue = {
        colors = {
            side = "0B1220", window = "101A2C", panel = "15223A",
            control = "1C2B47", sky = "22345A",
            -- Non-text edge of off-state controls and tracks: 3:1 on window/panel.
            controlEdge = "5A7099",
            accent = "F5B230", gold = "F5B230", onAccent = "0A0D14",
            text = "F2F6FB", textDim = "BAC6D8", textMuted = "9AA7BD",
            success = "38C878", warning = "FF9F5A", danger = "FF8098",
            -- Aliases consumed by the legacy ledger skin.
            surface = "15223A", raised = "1C2B47", secondaryText = "BAC6D8",
            border = "2E4366",
        },
        extra = { hoverBorder = "3C5580", disabledText = "7D8AA3", mainBorder = { 0.141, 0.267, 0.369 } },
    },
    -- Black: near-black grounds, cyan accent (gold is only an alias and follows it).
    black = {
        colors = {
            side = "0E0E0E", window = "141414", panel = "1E1E1E",
            control = "262626", sky = "2E2E2E",
            controlEdge = "6B6B6B",
            accent = "3BA3C4", gold = "3BA3C4", onAccent = "0A0D14",
            text = "F2F2F2", textDim = "BBBBBB", textMuted = "9C9C9C",
            success = "38C878", warning = "FF9F5A", danger = "FF8098",
            surface = "1E1E1E", raised = "262626", secondaryText = "BBBBBB",
            border = "333333",
        },
        extra = { hoverBorder = "444444", disabledText = "888888", mainBorder = { 0.2, 0.2, 0.2 } },
    },
}

local activePalette

local function fill(target, source)
    for key in pairs(target) do
        if source[key] == nil then target[key] = nil end
    end
    for key, value in pairs(source) do target[key] = value end
end

-- Only "blue" and "black" are choices; nil, "" and anything else is the default.
function M.normalizePalette(value)
    if value == "blue" or value == "black" then return value end
    return M.DEFAULT_PALETTE
end

-- Swaps the active colour set in place (no allocation); returns the normalised id.
function M.setPalette(id)
    id = M.normalizePalette(id)
    fill(M.tokens.preview.colors, PALETTES[id].colors)
    fill(M.tokens.preview.extra, PALETTES[id].extra)
    activePalette = id
    return id
end

function M.getPalette()
    return activePalette
end

-- readPalette reads the saved choice without writing (nothing is ever written on load).
function M.readPalette(root)
    local value
    if type(root) == "table" and type(root.settings) == "table" then value = root.settings.uiPalette end
    return M.normalizePalette(value)
end

-- applySavedPalette: root defaults to the saved variables' BGNext table.
function M.applySavedPalette(root)
    if root == nil and type(BiaoGe) == "table" then root = BiaoGe.BGNext end
    return M.setPalette(M.readPalette(root))
end

M.setPalette(M.DEFAULT_PALETTE)

-- nil or empty: the current default (preview). An explicit "classic" or any
-- unknown saved value stays classic, so a chosen classic look is never lost.
function M.normalize(value)
    if value == nil or value == "" then return "preview" end
    return value == "preview" and "preview" or "classic"
end

function M.clampAlpha(value)
    value = tonumber(value)
    if value == nil then return 0.8 end
    if value < 0 then return 0 end
    if value > 1 then return 1 end
    return value
end

-- compositeAlpha(tex, parent): the on-screen opacity of a solid colour
-- texture, colour-alpha x region alpha x the parent frame's effective alpha.
-- GetColorTexture and GetVertexColor are the same slot when SetColorTexture
-- writes the vertex colour; only one of them is used.
function M.compositeAlpha(tex, parent)
    if type(tex) ~= "table" then return nil end
    local colorA
    if type(tex.GetColorTexture) == "function" then
        local ok, _, _, _, a = pcall(tex.GetColorTexture, tex)
        if ok and type(a) == "number" then colorA = a end
    end
    if colorA == nil and type(tex.GetVertexColor) == "function" then
        local ok, _, _, _, a = pcall(tex.GetVertexColor, tex)
        if ok and type(a) == "number" then colorA = a end
    end
    if colorA == nil then colorA = 1 end
    local regionA = 1
    if type(tex.GetAlpha) == "function" then
        local ok, a = pcall(tex.GetAlpha, tex)
        if ok and type(a) == "number" then regionA = a end
    end
    local parentA = 1
    local frame = parent
    if frame == nil and type(tex.GetParent) == "function" then
        local ok, p = pcall(tex.GetParent, tex)
        if ok then frame = p end
    end
    if type(frame) == "table" then
        if type(frame.GetEffectiveAlpha) == "function" then
            local ok, a = pcall(frame.GetEffectiveAlpha, frame)
            if ok and type(a) == "number" then parentA = a end
        elseif type(frame.GetAlpha) == "function" then
            local ok, a = pcall(frame.GetAlpha, frame)
            if ok and type(a) == "number" then parentA = a end
        end
    end
    return colorA * regionA * parentA
end

local previewBgApplying = false
local guardedBackgrounds = setmetatable({}, { __mode = "k" })

local function hexRGB(hex)
    hex = tostring(hex or "")
    local n = tonumber(hex, 16)
    if not n then return 0, 0, 0 end
    return math.floor(n / 65536) / 255, math.floor(n / 256) % 256 / 255, n % 256 / 255
end

function M.beginPreviewBackgroundWrite()
    previewBgApplying = true
end

function M.endPreviewBackgroundWrite()
    previewBgApplying = false
end

-- Colour alpha is forced to 1 so region GetAlpha (the slider) is the composite.
function M.paintPreviewBackground(bg, windowHex, alpha)
    if type(bg) ~= "table" then return end
    previewBgApplying = true
    if type(bg.SetVertexColor) == "function" then pcall(bg.SetVertexColor, bg, 1, 1, 1, 1) end
    if type(bg.SetColorTexture) == "function" then
        local r, g, b = hexRGB(windowHex)
        bg:SetColorTexture(r, g, b, 1)
    end
    if alpha ~= nil and type(bg.SetAlpha) == "function" then bg:SetAlpha(alpha) end
    previewBgApplying = false
end

-- After the owner (the opacity slider or a later 黑夜 paint) writes the
-- texture, remember the write for classic restore and re-paint so the
-- slider is again the composite. No-ops outside preview and during our
-- own writes.
function M.guardPreviewComposite(bg, windowHex, hooks)
    hooks = hooks or {}
    -- windowHex may be a function so a later palette switch is followed.
    local function ground()
        if type(windowHex) == "function" then return windowHex() end
        return windowHex
    end
    if type(bg) ~= "table" or guardedBackgrounds[bg] then return end
    guardedBackgrounds[bg] = true
    local function after(name, fn)
        if type(bg[name]) ~= "function" then return end
        if type(hooksecurefunc) == "function" then
            hooksecurefunc(bg, name, fn)
            return
        end
        local orig = bg[name]
        bg[name] = function(self, ...)
            orig(self, ...)
            fn(self, ...)
        end
    end
    after("SetColorTexture", function(_, r, g, b, a)
        if previewBgApplying then return end
        if type(hooks.isPreview) == "function" and not hooks.isPreview() then return end
        if type(hooks.rememberColor) == "function" then hooks.rememberColor(r, g, b, a) end
        local slider
        if type(hooks.currentAlpha) == "function" then slider = hooks.currentAlpha() end
        M.paintPreviewBackground(bg, ground(), slider)
    end)
    after("SetAlpha", function(_, a)
        if previewBgApplying then return end
        if type(hooks.isPreview) == "function" and not hooks.isPreview() then return end
        if type(hooks.rememberAlpha) == "function" then hooks.rememberAlpha(a) end
        M.paintPreviewBackground(bg, ground(), a)
    end)
end

-- The shipped classic slider default. Preview uses tokens.preview.defaultAlpha
-- (0.94) only when the options default mechanism fills in a missing value.
M.CLASSIC_SLIDER_ALPHA = 0.8

-- defaultSliderAlpha(root): first-time / right-click-restore value of
-- 背景材质透明度. An unset theme is preview; classic stays 0.8. A saved alpha
-- is never decided here; the caller must leave any stored number alone.
function M.defaultSliderAlpha(root)
    local theme
    if type(root) == "table" and type(root.settings) == "table" then
        theme = root.settings.uiTheme
    end
    if M.normalize(theme) ~= "preview" then return M.CLASSIC_SLIDER_ALPHA end
    local feature = BG.BGNext and BG.BGNext.FeatureSettings
    if feature and type(feature.isCurrentEnabled) == "function"
        and not feature.isCurrentEnabled("appearance", BG, root) then
        return M.CLASSIC_SLIDER_ALPHA
    end
    return M.tokens.preview.defaultAlpha
end

-- ensureOptionsAlpha(options, legacyAlpha, themeRoot): the existing
-- "if not set, write the default" path. A number already on options.alpha is
-- returned unchanged (including a saved 0.8). A legacy BiaoGe.Alpha is treated
-- as an explicit saved value when options.alpha is missing. Otherwise the
-- theme-aware slider default is written. Returns (alpha, reset).
function M.ensureOptionsAlpha(options, legacyAlpha, themeRoot)
    if type(options) ~= "table" then options = {} end
    local reset = M.defaultSliderAlpha(themeRoot)
    if type(options.alpha) == "number" then return options.alpha, reset end
    local legacy = tonumber(legacyAlpha)
    if legacy ~= nil then
        options.alpha = legacy
        return options.alpha, reset
    end
    options.alpha = reset
    return options.alpha, reset
end

local function pointSnapshot(frame)
    local points = {}
    local count = tonumber(frame:GetNumPoints()) or 0
    for index = 1, count do
        local point, relativeTo, relativePoint, x, y = frame:GetPoint(index)
        points[index] = { point, relativeTo, relativePoint, x, y }
    end
    return points
end

function M.captureGeometry(frames)
    local snapshot = {}
    for key, frame in pairs(frames or {}) do
        if frame and frame.GetParent and frame.GetNumPoints and frame.GetPoint
            and frame.GetWidth and frame.GetHeight then
            snapshot[key] = {
                parent = frame:GetParent(), points = pointSnapshot(frame),
                width = frame:GetWidth(), height = frame:GetHeight(),
            }
        end
    end
    return snapshot
end

local function samePoints(left, right)
    if #left ~= #right then return false end
    for index = 1, #left do
        for field = 1, 5 do
            if left[index][field] ~= right[index][field] then return false end
        end
    end
    return true
end

function M.geometryMatches(snapshot, frames)
    for key, before in pairs(snapshot or {}) do
        local frame = frames and frames[key]
        if not frame then return false end
        local now = M.captureGeometry({ value = frame }).value
        if not now or before.parent ~= now.parent or before.width ~= now.width
            or before.height ~= now.height or not samePoints(before.points, now.points) then
            return false
        end
    end
    return true
end

-- First Init callback: saved variables exist now, nothing has painted yet.
if type(BG.Init) == "function" then
    BG.Init(function() M.applySavedPalette() end)
end

BG.BGNext.UITheme = M
return M
