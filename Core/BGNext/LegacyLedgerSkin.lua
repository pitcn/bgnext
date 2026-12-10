BG = BG or {}
BG.BGNext = BG.BGNext or {}

-- UITheme and UIStyle are resolved when used, so file load order cannot disable the skin.
local function theme() return BG.BGNext and BG.BGNext.UITheme end
local function style() return BG.BGNext and BG.BGNext.UIStyle end

local M = {}

-- The bill grid cells follow the ledger theme; resolved at call time.
local function syncGrid(themeId)
    local grid = BG.BGNext and BG.BGNext.LedgerGridSkin
    if grid and type(grid.apply) == "function" then pcall(grid.apply, themeId) end
end

-- In-memory classic snapshot. Captured once on the first successful apply and
-- kept only in this run; it is never written to SavedVariables.
local snapshot = nil
local runtimeTheme = "classic"
local runtimeInstalled = false
local warned = false

local function hexRGB(hex)
    local r = tonumber(hex:sub(1, 2), 16) / 255
    local g = tonumber(hex:sub(3, 4), 16) / 255
    local b = tonumber(hex:sub(5, 6), 16) / 255
    return r, g, b
end

-- colorRGBA reads the RGBA of either a Blizzard ColorMixin (production) or a
-- plain table exposing r/g/b/a (tests). It returns nothing when unreadable.
local function colorRGBA(color)
    if type(color) == "table" and color.r ~= nil then
        return color.r, color.g, color.b, color.a
    end
    return nil
end

-- makeColor builds a gradient color argument; it prefers the client's own
-- CreateColor and falls back to a plain table when that global is absent.
local function makeColor(r, g, b, a)
    if type(CreateColor) == "function" then
        return CreateColor(r, g, b, a)
    end
    return { r = r, g = g, b = b, a = a }
end

-- Read helpers return nil when a value cannot be read exactly, so the skin can
-- leave that property untouched rather than guess a classic value.
local function readBorder(frame)
    if type(frame) == "table" and type(frame.GetBackdropBorderColor) == "function" then
        local ok, r, g, b, a = pcall(frame.GetBackdropBorderColor, frame)
        if ok and r ~= nil then return { r, g, b, a } end
    end
    return nil
end

local function readColor(tex)
    if type(tex) == "table" and type(tex.GetColorTexture) == "function" then
        local ok, r, g, b, a = pcall(tex.GetColorTexture, tex)
        if ok and r ~= nil then return { r, g, b, a } end
    end
    return nil
end

local function readAlpha(tex)
    if type(tex) == "table" and type(tex.GetAlpha) == "function" then
        local ok, a = pcall(tex.GetAlpha, tex)
        if ok and a ~= nil then return a end
    end
    return nil
end

local function readGradient(tex)
    if type(tex) == "table" and type(tex.GetGradient) == "function" then
        local ok, minC, maxC = pcall(tex.GetGradient, tex)
        if ok and minC then
            local minR, minG, minB, minA = colorRGBA(minC)
            local maxR, maxG, maxB, maxA = colorRGBA(maxC)
            if minR and maxR then
                return { minR, minG, minB, minA, maxR, maxG, maxB, maxA }
            end
        end
    end
    return nil
end

local function readTextColor(font)
    if type(font) == "table" and type(font.GetTextColor) == "function" then
        local ok, r, g, b, a = pcall(font.GetTextColor, font)
        if ok and r ~= nil then return { r, g, b, a } end
    end
    return nil
end

local function snapshotTexture(tex, fallback)
    fallback = type(fallback) == "table" and fallback or {}
    return {
        color = readColor(tex) or fallback.color,
        alpha = readAlpha(tex) or fallback.alpha,
        gradient = readGradient(tex) or fallback.gradient,
        texture = fallback.texture,
        horizTile = fallback.horizTile,
        vertTile = fallback.vertTile,
    }
end

local function snapshotMain(frame, fallback)
    fallback = type(fallback) == "table" and fallback or {}
    return { border = readBorder(frame) or fallback.border }
end

local function fontOf(tab)
    if type(tab) == "table" and type(tab.GetFontString) == "function" then
        local ok, font = pcall(tab.GetFontString, tab)
        if ok then return font end
    end
    return nil
end

local function snapshotTab(tab, fallback)
    fallback = type(fallback) == "table" and fallback or {}
    local bg = type(tab) == "table" and tab.bg or nil
    return {
        bg = snapshotTexture(bg, fallback.bg),
        text = readTextColor(fontOf(tab)) or fallback.text,
        border = readBorder(tab) or fallback.border,
    }
end

local function mapTabs(tabs, fallbacks)
    if type(tabs) ~= "table" then return {} end
    local out = {}
    for index, tab in ipairs(tabs) do
        out[index] = snapshotTab(tab, fallbacks and fallbacks[index])
    end
    return out
end

local function captureSnapshot(registry)
    local classic = type(registry.classic) == "table" and registry.classic or {}
    return {
        main = snapshotMain(registry.main, classic.main),
        background = snapshotTexture(registry.background, classic.background),
        title = snapshotTexture(registry.title, classic.title),
        titleText = registry.titleText and {font = {registry.titleText:GetFont()}, color = readTextColor(registry.titleText)},
        version = registry.version and {font = {registry.version:GetFont()}, color = readTextColor(registry.version)},
        line = readColor(registry.line) or (registry.line and classic.main and classic.main.border),
        moduleTabs = mapTabs(registry.moduleTabs, classic.moduleTabs),
        raidTabs = mapTabs(registry.raidTabs, classic.raidTabs),
    }
end

local function restoreBorder(frame, state)
    if type(frame) ~= "table" or type(state) ~= "table" or not state.border then return end
    if type(frame.SetBackdropBorderColor) ~= "function" then return end
    local b = state.border
    pcall(frame.SetBackdropBorderColor, frame, b[1], b[2], b[3], b[4])
end

local function restoreTexture(tex, state)
    if type(tex) ~= "table" or type(state) ~= "table" then return end
    if state.texture and type(tex.SetTexture) == "function" then
        pcall(tex.SetTexture, tex, state.texture, "REPEAT", "REPEAT")
        if state.horizTile and type(tex.SetHorizTile) == "function" then
            pcall(tex.SetHorizTile, tex, true)
        end
        if state.vertTile and type(tex.SetVertTile) == "function" then
            pcall(tex.SetVertTile, tex, true)
        end
    elseif state.gradient and (type(tex.SetGradient) == "function" or type(tex.SetGradientAlpha) == "function") then
        if type(tex.SetTexture) == "function" then tex:SetTexture("Interface\\Buttons\\WHITE8x8") end
        local g = state.gradient
        -- One helper knows every client's gradient signature (and the solid fallback).
        if style() then
            style().setGradient(tex, { r = g[1], g = g[2], b = g[3], a = g[4] },
                { r = g[5], g = g[6], b = g[7], a = g[8] })
        end
    elseif state.color and type(tex.SetColorTexture) == "function" then
        local c = state.color
        pcall(tex.SetColorTexture, tex, c[1], c[2], c[3], c[4])
    end
    if state.alpha ~= nil and type(tex.SetAlpha) == "function" then
        pcall(tex.SetAlpha, tex, state.alpha)
    end
end

local function restoreTab(tab, state)
    if type(tab) ~= "table" or type(state) ~= "table" then return end
    restoreBorder(tab, state)
    restoreTexture(tab.bg, state.bg)
    if state.text then
        local font = fontOf(tab)
        if type(font) == "table" and type(font.SetTextColor) == "function" then
            local t = state.text
            pcall(font.SetTextColor, font, t[1], t[2], t[3], t[4])
        end
    end
    tab._BGNextVisualState = nil
    if style() and style().clearNavigationTab then style().clearNavigationTab(tab) end
end

local refreshClassicRaidTabs -- defined below, after the tab painters

local function restoreSnapshot(registry, snap)
    if theme() and theme().beginPreviewBackgroundWrite then theme().beginPreviewBackgroundWrite() end
    restoreBorder(registry.main, snap.main)
    restoreTexture(registry.background, snap.background)
    restoreTexture(registry.title, snap.title)
    for _, key in ipairs({"titleText", "version"}) do
        local region, saved = registry[key], snap[key]
        if region and saved then
            if saved.font[1] then region:SetFont(unpack(saved.font)) end
            if saved.color then region:SetTextColor(unpack(saved.color)) end
        end
    end
    if registry.line and snap.line then registry.line:SetColorTexture(unpack(snap.line)) end
    for index, tab in ipairs(registry.moduleTabs or {}) do
        restoreTab(tab, snap.moduleTabs and snap.moduleTabs[index])
    end
    local bare = {}
    for index, tab in ipairs(registry.raidTabs or {}) do
        restoreTab(tab, snap.raidTabs and snap.raidTabs[index])
        if type(tab) == "table" and type(tab.bg) ~= "table" then bare[#bare + 1] = tab end
    end
    -- Instance tabs without a background take their classic colour from the
    -- current selection, not from the first-paint snapshot.
    if #bare > 0 and refreshClassicRaidTabs then pcall(refreshClassicRaidTabs, bare) end
    if theme() and theme().endPreviewBackgroundWrite then theme().endPreviewBackgroundWrite() end
end

local function buildGeometryFrames(registry)
    local frames = { main = registry.main }
    for index, tab in ipairs(registry.moduleTabs or {}) do
        frames["moduleTab" .. index] = tab
    end
    for index, tab in ipairs(registry.raidTabs or {}) do
        frames["raidTab" .. index] = tab
    end
    return frames
end

local function styleTabs(tabs, alpha, snapTabs)
    if type(tabs) ~= "table" then return end
    for index, tab in ipairs(tabs) do
        if type(tab) == "table" then
            local enabled = true
            if type(tab.IsEnabled) == "function" then
                local ok, e = pcall(tab.IsEnabled, tab)
                if ok then enabled = e end
            end
            local snapTab = snapTabs and snapTabs[index]
            local snapBg = snapTab and snapTab.bg
            local hasRestorableBackground = snapBg and (snapBg.color or snapBg.texture or snapBg.gradient)
            local hasRestorableBorder = type(tab.SetBackdropBorderColor) ~= "function"
                or (snapTab and snapTab.border)
            local bare = type(tab.bg) ~= "table"
            if style() and snapTab and snapTab.text and (bare or (hasRestorableBackground and hasRestorableBorder)) then
                style().applyNavigationTab(tab, enabled and "normal" or "selected", alpha)
            end
        end
    end
end

local function applyPreview(registry, alpha)
    local tokens = theme().tokens.preview
    local colors = tokens.colors

    local main = registry.main
    if snapshot and snapshot.main and snapshot.main.border
        and type(main) == "table" and type(main.SetBackdropBorderColor) == "function" then
        local mb = tokens.extra and tokens.extra.mainBorder or { 0.141, 0.267, 0.369 }
        main:SetBackdropBorderColor(mb[1], mb[2], mb[3], 1)
    end

    local bg = registry.background
    if type(bg) == "table" and snapshot and snapshot.background then
        if snapshot.background.color or snapshot.background.texture or snapshot.background.alpha ~= nil then
            if theme() and theme().paintPreviewBackground then
                theme().paintPreviewBackground(bg, colors.window, alpha)
            end
        end
        if theme() and theme().guardPreviewComposite then
            theme().guardPreviewComposite(bg, function() return colors.window end, {
                isPreview = function() return runtimeTheme == "preview" end,
                rememberColor = function(r, g, b, a)
                    if snapshot and snapshot.background then
                        snapshot.background.color = { r, g, b, a == nil and 1 or a }
                    end
                end,
                rememberAlpha = function(a)
                    if snapshot and snapshot.background then snapshot.background.alpha = a end
                end,
                currentAlpha = function()
                    return snapshot and snapshot.background and snapshot.background.alpha
                end,
            })
        end
    end

    local title = registry.title
    if type(title) == "table" and snapshot and snapshot.title then
        local titleAlpha = 1
        if snapshot.title.gradient and type(title.SetColorTexture) == "function" then
            local r, g, b = hexRGB(colors.sky)
            title:SetColorTexture(r, g, b, 1)
            if type(title.SetAlpha) == "function" then
                title:SetAlpha(titleAlpha)
            end
        elseif snapshot.title.color and type(title.SetColorTexture) == "function" then
            local r, g, b = hexRGB(colors.sky)
            title:SetColorTexture(r, g, b, 1)
            if type(title.SetAlpha) == "function" then
                title:SetAlpha(titleAlpha)
            end
        end
    end

    for _, key in ipairs({"titleText", "version"}) do
        local region, saved = registry[key], snapshot[key]
        if region and saved and saved.font[1] then
            region:SetFont(saved.font[1], key == "titleText" and tokens.type.sectionTitle or 12, "")
            region:SetTextColor(style().rgba(key == "titleText" and "text" or "textDim"))
        end
    end
    if registry.line and snapshot.line then registry.line:SetColorTexture(1, 1, 1, style().overlay("hairline")) end

    styleTabs(registry.moduleTabs, alpha, snapshot and snapshot.moduleTabs)
    styleTabs(registry.raidTabs, alpha, snapshot and snapshot.raidTabs)
end

function M.refreshNavigation(registry, legacyAlpha)
    if runtimeTheme ~= "preview" or type(registry) ~= "table" or snapshot == nil then
        return false, "ledger-not-ready"
    end
    local frames = buildGeometryFrames(registry)
    local geometryBefore = theme().captureGeometry(frames)
    local alpha = theme().clampAlpha(legacyAlpha)
    local ok = pcall(function()
        styleTabs(registry.moduleTabs, alpha, snapshot.moduleTabs)
        styleTabs(registry.raidTabs, alpha, snapshot.raidTabs)
    end)
    if not ok or not theme().geometryMatches(geometryBefore, frames) then
        restoreSnapshot(registry, snapshot)
        runtimeTheme = "classic"
        return false, ok and "geometry-mismatch" or "apply-error"
    end
    return true
end

refreshClassicRaidTabs = function(tabs)
    for _, tab in ipairs(tabs or {}) do
        local enabled = true
        if type(tab.IsEnabled) == "function" then
            local ok, value = pcall(tab.IsEnabled, tab)
            if ok then enabled = value end
        end
        local font = fontOf(tab)
        if type(font) == "table" and type(font.SetTextColor) == "function" then
            if enabled then
                pcall(font.SetTextColor, font, 0, 0.75, 1, 1)
            else
                pcall(font.SetTextColor, font, 1, 1, 1, 1)
            end
        end
        tab._BGNextVisualState = enabled and "normal" or "selected"
    end
end

function M.refreshRaidSelection(registry, legacyAlpha)
    if registry == nil then
        registry = M.buildRuntimeRegistry()
    end
    if type(registry) ~= "table" then
        return false, "ledger-not-ready"
    end
    if runtimeTheme == "preview" then
        local grid = BG.BGNext and BG.BGNext.LedgerGridSkin
        if grid and type(grid.skin) == "function" then pcall(grid.skin, BG.FB1) end
        return M.refreshNavigation(registry, legacyAlpha)
    end

    local frames = buildGeometryFrames(registry)
    local geometryBefore = theme().captureGeometry(frames)
    local ok = pcall(refreshClassicRaidTabs, registry.raidTabs)
    if not ok or not theme().geometryMatches(geometryBefore, frames) then
        return false, ok and "geometry-mismatch" or "apply-error"
    end
    return true
end

function M.apply(themeId, registry, legacyAlpha)
    if not theme() then return false, "theme-missing" end
    themeId = theme().normalize(themeId)
    if type(registry) ~= "table" or registry.main == nil
        or registry.background == nil or registry.title == nil then
        runtimeTheme = "classic"
        return false, "ledger-not-ready"
    end
    if snapshot == nil then
        snapshot = captureSnapshot(registry)
    end

    if themeId == "classic" then
        restoreSnapshot(registry, snapshot)
        runtimeTheme = "classic"
        syncGrid("classic")
        return true
    end

    local alpha = theme().clampAlpha(legacyAlpha)
    local frames = buildGeometryFrames(registry)
    local geometryBefore = theme().captureGeometry(frames)

    local ok = pcall(applyPreview, registry, alpha)
    if not ok then
        restoreSnapshot(registry, snapshot)
        runtimeTheme = "classic"
        syncGrid("classic")
        return false, "apply-error"
    end

    if not theme().geometryMatches(geometryBefore, frames) then
        restoreSnapshot(registry, snapshot)
        runtimeTheme = "classic"
        syncGrid("classic")
        return false, "geometry-mismatch"
    end

    runtimeTheme = "preview"
    syncGrid("preview")
    return true
end

local ledgerScrollsSkinned = false
function M.buildRuntimeRegistry()
    if type(BG) ~= "table" then return nil, "ledger-not-ready" end
    local main = BG.MainFrame
    local background = type(main) == "table" and main.Bg or nil
    local title = type(main) == "table" and main.titleBg or nil
    if not (main and background and title) then
        return nil, "ledger-not-ready"
    end
    if style() and style().applyCloseButton and main.CloseButton then
        style().applyCloseButton(main.CloseButton, {size=18, inset=2})
    end
    if not ledgerScrollsSkinned then -- one scan per session once lists exist
        local ok, count = pcall(M.skinLedgerScrollBars)
        ledgerScrollsSkinned = ok and (count or 0) > 0
    end

    local moduleTabs = {}
    if type(BG.tabButtons) == "table" then
        for _, v in ipairs(BG.tabButtons) do
            if type(v) == "table" and v.button then
                moduleTabs[#moduleTabs + 1] = v.button
            end
        end
    end

    local raidTabs = {}
    if type(BG.FBtable2) == "table" then
        for _, v in ipairs(BG.FBtable2) do
            if type(v) == "table" and v.FB then
                local btn = BG["Button" .. v.FB]
                if btn then
                    raidTabs[#raidTabs + 1] = btn
                end
            end
        end
    end

    local classic = {}
    local legacyAlpha = nil
    local backgroundSetting = nil
    if type(BiaoGe) == "table" and type(BiaoGe.options) == "table" then
        legacyAlpha = theme().clampAlpha(BiaoGe.options.alpha)
        backgroundSetting = BiaoGe.options.bg
    end

    if type(backgroundSetting) == "string" and backgroundSetting:find(",", 1, true) then
        local values = {}
        for value in backgroundSetting:gmatch("[^,]+") do
            values[#values + 1] = tonumber(value)
        end
        if values[1] and values[2] and values[3] then
            classic.background = {
                color = { values[1], values[2], values[3], 1 },
                alpha = legacyAlpha,
            }
        end
    elseif type(backgroundSetting) == "string" and backgroundSetting ~= "" then
        classic.background = {
            texture = backgroundSetting,
            horizTile = true,
            vertTile = true,
            alpha = legacyAlpha,
        }
    end

    if type(UnitClass) == "function" and type(GetClassColor) == "function" then
        local _, class = UnitClass("player")
        if class then
            local ok, r, g, b = pcall(GetClassColor, class)
            if ok and r ~= nil then
                classic.main = { border = { r, g, b, BG.borderAlpha or 0.5 } }
                classic.title = {
                    gradient = { r, g, b, 0.2, r, g, b, 0.0 },
                    alpha = 1,
                }
                classic.moduleTabs = {}
                for index, tab in ipairs(moduleTabs) do
                    local enabled = true
                    if type(tab.IsEnabled) == "function" then
                        local stateOK, state = pcall(tab.IsEnabled, tab)
                        if stateOK then enabled = state end
                    end
                    classic.moduleTabs[index] = {
                        bg = enabled
                            and { color = { 0.01, 0.01, 0.01, 1 }, alpha = legacyAlpha }
                            or { color = { r, g, b, 1 }, alpha = 1 },
                    }
                end
            end
        end
    end

    return {
        main = main,
        background = background,
        title = title,
        titleText = BG.Title,
        version = BG.VerText,
        line = style() and style().findTitleLine(main),
        moduleTabs = moduleTabs,
        raidTabs = raidTabs,
        classic = classic,
    }, nil
end

function M.applySavedPreference()
    local themeId = "classic"
    local legacyAlpha = nil
    if type(BiaoGe) == "table" then
        if type(BiaoGe.BGNext) == "table" and type(BiaoGe.BGNext.settings) == "table" then
            themeId = theme().normalize(BiaoGe.BGNext.settings.uiTheme)
        end
        if type(BiaoGe.options) == "table" then
            legacyAlpha = BiaoGe.options.alpha
        end
    end
    -- The saved palette first, so nothing paints in the default colours before it.
    if type(theme().applySavedPalette) == "function" then
        theme().applySavedPalette(type(BiaoGe) == "table" and BiaoGe.BGNext or nil)
    end
    local registry, err = M.buildRuntimeRegistry()
    if not registry then
        return false, err
    end
    return M.apply(themeId, registry, legacyAlpha)
end

function M.getRuntimeTheme()
    return runtimeTheme
end

local function productionWarn()
    if type(BG) == "table" and type(BG.SendSystemMessage) == "function" then
        BG.SendSystemMessage("BGNext 预览外观加载失败，已安全恢复经典外观。")
    end
end

-- Bill-table scroll bars (one per boss list, created lazily per raid by
-- BG.CreateFBScrollFrame, all built at load by BiaoGe.lua) get the thin
-- preview bar when the runtime registry is built; classic is untouched.
function M.skinLedgerScrollBars()
    if not (style() and style().applyScrollBar and style().findScrollBarFill) or type(BG) ~= "table" then return 0 end
    local count = 0
    for key, frame in pairs(BG) do
        if type(key) == "string" and type(frame) == "table" and (key:match("^Frame%u") or key:match("^ReceiveFrame%u")) then
            for childKey, child in pairs(frame) do
                local scroll = type(childKey) == "string" and childKey:match("^scrollFrame%d+$") and type(child) == "table" and child.owner
                if type(scroll) == "table" and scroll.ScrollBar then
                    style().applyScrollBar(scroll, {cover = style().findScrollBarFill(scroll.ScrollBar)})
                    count = count + 1
                end
            end
        end
    end
    return count
end


-- installRuntime registers exactly one PLAYER_ENTERING_WORLD callback through
-- the supplied init2 function and, on failure, warns at most once per login.
function M.installRuntime(init2, warn)
    if runtimeInstalled or type(init2) ~= "function" then
        return
    end
    runtimeInstalled = true
    init2(function()

        local ok = M.applySavedPreference()
        if not ok and not warned and type(warn) == "function" then
            warned = true
            warn()
        end
    end)
end

if type(BG) == "table" and type(BG.Init2) == "function" then
    M.installRuntime(BG.Init2, productionWarn)
end

BG.BGNext.LegacyLedgerSkin = M
return M
