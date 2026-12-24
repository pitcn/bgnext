local ADDON_NAME = ... or "BGNext"
BG = BG or {}
BG.BGNext = BG.BGNext or {}

local UITheme = BG.BGNext.UITheme
local M = {}
M.BOSS_LABEL_FONT_SIZE = 15
local registeredButtons = setmetatable({}, { __mode = "k" })
local registeredTexts = setmetatable({}, { __mode = "k" })
local registeredUtilityButtons = setmetatable({}, { __mode = "k" })
local repaintSegment
local releaseFlatClose
local captureButtonClassic

-- Preview button palettes follow the UITheme surface ladder of the ACTIVE palette;
-- the accent is the only highlight (selected border). They are derived from the
-- tokens and rebuilt whenever the palette changes, so a live switch repaints.
local paletteStore, paletteFor = {}, nil
local textStore, textFor = {}, nil

local function tokens()
    local preview = UITheme.tokens.preview
    return preview.colors, preview.extra or {}
end

local function buildPalettes()
    local c, x = tokens()
    return {
        normal = { id = "normal", fill = c.control, border = c.border, text = c.accent, alphaLift = 0.14, borderAlpha = 0.95 },
        hover = { id = "hover", fill = c.sky, border = x.hoverBorder or c.border, text = c.text, alphaLift = 0.32, borderAlpha = 0.95 },
        selected = { id = "selected", fill = c.sky, border = c.accent, text = c.text, alphaLift = 0.30, borderAlpha = 0.95 },
        -- Dimmed below textMuted on purpose: unavailable reads as unavailable.
        disabled = { id = "disabled", fill = c.panel, border = c.border, text = x.disabledText or c.textMuted, alphaLift = -0.24, borderAlpha = 0.5 },
        danger = { id = "danger", fill = "2A1018", border = "8F3347", text = c.danger, alphaLift = 0.20, borderAlpha = 0.88 },
        listNormal = { id = "listNormal", fill = c.panel, border = c.border, text = c.textDim, alphaLift = -0.08, borderAlpha = 0.28 },
        listSelected = { id = "listSelected", fill = c.sky, border = c.accent, text = c.text, alphaLift = 0.18, borderAlpha = 0.92 },
    }
end

local function buildTextColors()
    local c = tokens()
    return {
        brand = c.accent, primary = c.text, secondary = c.textDim, muted = c.textMuted,
        onAccent = c.onAccent, success = c.success, warning = c.warning, danger = c.danger,
    }
end

-- Proxies so existing `palettes.x` / `textColors.x` reads always see the active palette.
local palettes = setmetatable({}, { __index = function(_, key)
    local id = UITheme.getPalette and UITheme.getPalette()
    if paletteFor ~= id or not next(paletteStore) then paletteStore, paletteFor = buildPalettes(), id end
    return paletteStore[key]
end })
local textColors = setmetatable({}, { __index = function(_, key)
    local id = UITheme.getPalette and UITheme.getPalette()
    if textFor ~= id or not next(textStore) then textStore, textFor = buildTextColors(), id end
    return textStore[key]
end })

-- Hex strings are parsed once; hover and refresh paths reuse the numbers.
local rgbCache = {}
local function hexRGB(hex)
    local rgb = rgbCache[hex]
    if not rgb then
        rgb = { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255,
            tonumber(hex:sub(5, 6), 16) / 255 }
        rgbCache[hex] = rgb
    end
    return rgb[1], rgb[2], rgb[3]
end

local function boundedAlpha(alpha, lift)
    alpha = UITheme.clampAlpha(alpha)
    return math.max(0, math.min(1, alpha + (lift or 0)))
end

local function fontOf(button)
    if button and type(button.GetFontString) == "function" then
        local ok, font = pcall(button.GetFontString, button)
        if ok then return font end
    end
end

function M.palette(state)
    return palettes[state] or palettes.normal
end

function M.textColor(role)
    return textColors[role] or textColors.primary
end

function M.applyText(region, role)
    if not region or type(region.SetTextColor) ~= "function" then return false end
    local r, g, b = hexRGB(M.textColor(role))
    return pcall(region.SetTextColor, region, r, g, b, 1)
end

function M.registerText(region, role, classicHex)
    if not region then return end
    registeredTexts[region] = {
        role = role or "primary",
        classicHex = classicHex or "FFFFFF",
    }
end

-- styleText(region, role, classicHex): registerText plus an immediate preview
-- paint for lazily created windows. Classic leaves the region untouched.
function M.styleText(region, role, classicHex)
    if not region then return false end
    M.registerText(region, role, classicHex)
    if M.isPreviewActive() then return M.applyText(region, role) end
    return true
end

-- Title-bar text links (设置, 通知移动 …) share the 说明书 voice in preview:
-- textDim at the link's own size and outline, white on hover. One font object.
local utilityLinkFont
local function utilityLink(previewFont)
    if utilityLinkFont or type(CreateFont) ~= "function" or type(previewFont) ~= "table"
        or type(previewFont.GetFont) ~= "function" then return utilityLinkFont or previewFont end
    local ok = pcall(function()
        local path, size, flags = previewFont:GetFont()
        local font = CreateFont("BGNextUtilityLinkFont")
        font:SetFont(path, size, flags or "")
        font:SetTextColor(hexRGB(textColors.secondary))
        utilityLinkFont = font
    end)
    return ok and utilityLinkFont or previewFont
end

function M.registerUtilityButton(button, previewFont, classicFont)
    if not button then return end
    previewFont = utilityLink(previewFont)
    if M.isPreviewActive() and type(button.SetNormalFontObject) == "function"
        and previewFont then pcall(button.SetNormalFontObject, button, previewFont) end
    registeredUtilityButtons[button] = {
        previewFont = previewFont,
        classicFont = classicFont,
    }
end

function M.isPreviewEnabled(root)
    local featureSettings = BG.BGNext.FeatureSettings
    if featureSettings and type(featureSettings.isCurrentEnabled) == "function"
        and not featureSettings.isCurrentEnabled("appearance", BG, root) then return false end
    local theme
    if type(root) == "table" and type(root.settings) == "table" then
        theme = root.settings.uiTheme
    end
    return UITheme.normalize(theme) == "preview"
end

-- Preview button text: control size (13) without an outline, never larger than
-- the button's own classic size. The classic font is remembered per button; a
-- font the owner set while preview is active is adopted as the new classic font
-- (size and flags are compared, not the path, which clients normalise).
local function sameFont(a, b)
    return a and b and math.abs((tonumber(a[2]) or 0) - (tonumber(b[2]) or 0)) < 0.01 and (a[3] or "") == (b[3] or "")
end

local function applyPreviewFont(button)
    local fs = fontOf(button)
    if not fs or type(fs.GetFont) ~= "function" or type(fs.SetFont) ~= "function" then return end
    local path, size, flags = fs:GetFont()
    local now = { path, size, flags or "" }
    if not (button._BGNextFontApplied and sameFont(button._BGNextFontApplied, now)) then
        button._BGNextClassicFont = now
    end
    local classic = button._BGNextClassicFont
    local target = {
        M.fontPath(classic[1]), math.min(tonumber(classic[2]) or M.fontSize("control"), M.fontSize("control")), "",
    }
    if not sameFont(target, now) then fs:SetFont(target[1], target[2], target[3]) end
    button._BGNextFontApplied = target
end

local function restoreClassicFont(button)
    local fs = fontOf(button)
    local saved = button._BGNextClassicFont
    if saved and button._BGNextFontApplied and fs and type(fs.SetFont) == "function" then
        fs:SetFont(saved[1], saved[2], saved[3])
    end
    button._BGNextFontApplied, button._BGNextClassicFont = nil, nil
end

-- Named (not a closure) so hovering a button allocates nothing.
local function paintButton(button, state, alpha)
    local palette = M.palette(state)
    local fillR, fillG, fillB = hexRGB(palette.fill)
    local borderR, borderG, borderB = hexRGB(palette.border)
    local textR, textG, textB = hexRGB(palette.text)
    if type(button.bg.SetColorTexture) == "function" then
        button.bg:SetColorTexture(fillR, fillG, fillB, 1)
    end
    if type(button.bg.SetAlpha) == "function" then
        button.bg:SetAlpha(boundedAlpha(alpha, palette.alphaLift))
    end
    if type(button.SetBackdropBorderColor) == "function" then
        button:SetBackdropBorderColor(borderR, borderG, borderB, palette.borderAlpha)
    end
    applyPreviewFont(button)
    local font = fontOf(button)
    if font and type(font.SetTextColor) == "function" then
        font:SetTextColor(textR, textG, textB, 1)
    end
    button._BGNextVisualState = palette.id
    if repaintSegment then repaintSegment(button, state) end
end

-- Navigation tabs (Ellesmere-derived, preview): no fill or frame, muted text,
-- textDim on hover, white text over a 2px gold underline when selected. The
-- tab ground takes the window colour so the strip reads as one surface; the
-- underline is one texture per tab, created on first preview paint.
local navBars = setmetatable({}, { __mode = "k" })
local buildNavBar -- defined with the shared appliers (geometry lives there)
local navTextKeys = { normal = "muted", hover = "secondary", selected = "primary", disabled = "muted" }

local function paintNavTab(button, state, alpha)
    local id = navTextKeys[state] and state or "normal"
    -- Upstream disables the selected tab and repaints it "hover"/"normal" on
    -- enter/leave; a disabled tab that was selected stays selected.
    if (id == "normal" or id == "hover") and button._BGNextVisualState == "selected"
        and type(button.IsEnabled) == "function" and button:IsEnabled() == false then
        id = "selected"
    end
    local ground = UITheme.tokens.preview.colors[id == "hover" and "panel" or "window"]
    local r, g, b = hexRGB(ground)
    -- The instance tabs (BG.Button<FB>) have no background texture: text and underline only.
    local bg = button.bg
    if bg and type(bg.SetColorTexture) == "function" then bg:SetColorTexture(r, g, b, 1) end
    if bg and type(bg.SetAlpha) == "function" then bg:SetAlpha(boundedAlpha(alpha, 0)) end
    if type(button.SetBackdropBorderColor) == "function" then button:SetBackdropBorderColor(r, g, b, 0) end
    applyPreviewFont(button)
    local font = fontOf(button)
    if font and type(font.SetTextColor) == "function" then
        local tr, tg, tb = hexRGB(textColors[navTextKeys[id]])
        font:SetTextColor(tr, tg, tb, id == "disabled" and 0.7 or 1)
    end
    local bar = navBars[button]
    if not bar and id == "selected" and buildNavBar then
        bar = buildNavBar(button)
        navBars[button] = bar
    end
    if bar then
        bar:SetColorTexture(hexRGB(textColors.brand))
        if id == "selected" then bar:Show() else bar:Hide() end
    end
    button._BGNextVisualState = id
end

function M.applyButton(button, state, alpha)
    if type(button) ~= "table" then return false end
    if button._BGNextNavTab then return (pcall(paintNavTab, button, state, alpha)) end
    if not button.bg then return false end
    return (pcall(paintButton, button, state, alpha))
end

-- clearNavigationTab(tab): classic owns the tab again; the underline hides.
function M.clearNavigationTab(tab)
    local bar = navBars[tab]
    if bar then bar:Hide() end
    restoreClassicFont(tab)
end

-- paintTabs(buttons, selectedKey, alpha): a { key = button } tab group in the
-- navigation-tab look. Preview only; classic buttons are never touched.
function M.paintTabs(buttons, selectedKey, alpha)
    if type(buttons) ~= "table" or not M.isPreviewActive() then return false end
    for key, button in pairs(buttons) do
        if type(button) == "table" then
            button._BGNextNavTab = true
            M.applyButton(button, key == selectedKey and "selected" or "normal", alpha)
        end
    end
    return true
end

function M.setButtonState(button, state, alpha)
    return M.applyButton(button, state, alpha)
end

function M.registerButton(button)
    if not button then return end
    registeredButtons[button] = registeredButtons[button] or (captureButtonClassic and captureButtonClassic(button)) or true
    button._BGNextVisualState = button._BGNextVisualState or "normal"
end

local function makeColor(r, g, b, a)
    if type(CreateColor) == "function" then return CreateColor(r, g, b, a) end
    return { r = r, g = g, b = b, a = a }
end

-- r, g, b, a of a ColorMixin, a plain { r, g, b, a } table, a GetRGBA object or an array.
local function colorParts(color)
    if type(color) ~= "table" then return nil end
    if color.r ~= nil then return color.r, color.g, color.b, color.a or 1 end
    if type(color.GetRGBA) == "function" then
        local ok, r, g, b, a = pcall(color.GetRGBA, color)
        if ok and r ~= nil then return r, g, b, a or 1 end
    end
    if color[1] ~= nil then return color[1], color[2], color[3], color[4] or 1 end
    return nil
end

-- setGradient(tex, low, high, orientation, noSolid): one place that knows the gradient
-- signatures. Clients that merged SetGradientAlpha take colour objects; older ones take
-- SetGradientAlpha(orientation, 8 numbers) or SetGradient(orientation, 6 numbers). Each
-- form is tried under pcall (a wrong signature raises), and a client with none of them
-- gets the midpoint as a solid colour unless noSolid. Returns "color", "alpha", "rgb",
-- "solid" or false. Which family each client is in is unverified in game.
function M.setGradient(tex, low, high, orientation, noSolid)
    if type(tex) ~= "table" and type(tex) ~= "userdata" then return false end
    local lr, lg, lb, la = colorParts(low)
    local hr, hg, hb, ha = colorParts(high)
    if not lr or not hr then return false end
    orientation = orientation or "VERTICAL"
    if type(tex.SetGradient) == "function"
        and pcall(tex.SetGradient, tex, orientation, makeColor(lr, lg, lb, la), makeColor(hr, hg, hb, ha)) then
        return "color"
    end
    if type(tex.SetGradientAlpha) == "function"
        and pcall(tex.SetGradientAlpha, tex, orientation, lr, lg, lb, la, hr, hg, hb, ha) then
        return "alpha"
    end
    if type(tex.SetGradient) == "function"
        and pcall(tex.SetGradient, tex, orientation, lr, lg, lb, hr, hg, hb) then
        return "rgb"
    end
    if not noSolid and type(tex.SetColorTexture) == "function"
        and pcall(tex.SetColorTexture, tex, (lr + hr) / 2, (lg + hg) / 2, (lb + hb) / 2, (la + ha) / 2) then
        return "solid"
    end
    return false
end

local function applyClassicButton(button, alpha)
    if not button or not button.bg then return end
    restoreClassicFont(button)
    local enabled = true
    if type(button.IsEnabled) == "function" then
        local ok, value = pcall(button.IsEnabled, button)
        if ok then enabled = value end
    end
    local gradient
    if enabled then
        gradient = M.setGradient(button.bg, { r = 0, g = 0, b = 0, a = 0.7 }, { r = 0.3, g = 0.3, b = 0.3, a = 0.7 }, nil, true)
    else
        gradient = M.setGradient(button.bg, { r = 0, g = 0, b = 0, a = 0.3 }, { r = 0.5, g = 0.5, b = 0.5, a = 0.7 }, nil, true)
    end
    if gradient then
        -- painted by the client's own gradient signature
    elseif type(button.bg.SetColorTexture) == "function" then
        button.bg:SetColorTexture(0.01, 0.01, 0.01, 1)
        if type(button.bg.SetAlpha) == "function" then button.bg:SetAlpha(UITheme.clampAlpha(alpha)) end
    end
    if type(button.SetBackdropBorderColor) == "function" then
        button:SetBackdropBorderColor(0, 0, 0, 1)
    end
    local font = fontOf(button)
    if font and type(font.SetTextColor) == "function" then
        if enabled then font:SetTextColor(1, 0.82, 0, 1) else font:SetTextColor(0.5, 0.5, 0.5, 1) end
    end
end

function M.refreshButtons(themeId, alpha)
    for button in pairs(registeredButtons) do
        if themeId == "preview" then
            M.applyButton(button, button._BGNextVisualState or "normal", alpha)
        else
            applyClassicButton(button, alpha)
        end
    end
    if themeId ~= "preview" then
        for _, bar in pairs(navBars) do bar:Hide() end
    end
    for region, info in pairs(registeredTexts) do
        if themeId == "preview" then
            M.applyText(region, info.role)
        else
            local r, g, b = hexRGB(info.classicHex)
            pcall(region.SetTextColor, region, r, g, b, 1)
        end
    end
    for button, info in pairs(registeredUtilityButtons) do
        local font = themeId == "preview" and info.previewFont or info.classicFont
        if font and type(button.SetNormalFontObject) == "function" then
            pcall(button.SetNormalFontObject, button, font)
        end
    end
end

function M.applyNavigationTab(tab, state, alpha)
    if type(tab) == "table" then tab._BGNextNavTab = true end
    return M.applyButton(tab, state, alpha)
end

function M.applySurface(frame, variant, alpha)
    if not frame or type(frame.SetBackdrop) ~= "function" then return false end
    local colors = UITheme.tokens.preview.colors
    local fill = variant == "raised" and colors.raised or colors.surface
    local r, g, b = hexRGB(fill)
    local br, bg, bb = hexRGB(colors.border)
    local ok = pcall(function()
        frame:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            edgeSize = 1,
        })
        if type(frame.SetBackdropColor) == "function" then
            frame:SetBackdropColor(r, g, b, boundedAlpha(alpha, 0))
        end
        if type(frame.SetBackdropBorderColor) == "function" then
            frame:SetBackdropBorderColor(br, bg, bb, 0.72)
        end
    end)
    return ok
end

function M.objectBudget()
    return 4
end

-- BGNext shared appliers ------------------------------------------------------
-- Preview-aware, reversible skins for BGNext-owned frames. Rules:
--   * solid colours only (SetColorTexture on WHITE textures), square corners,
--     1px hairlines; no gradients, masks or timers (only the toggle's own textures);
--   * nothing is created while classic is active; preview textures are created
--     once per frame on first use and reused on every later switch;
--   * entering preview captures exactly what will be changed; switching back to
--     classic restores that capture and hides the preview textures;
--   * every styled frame sits in a weak registry so refreshAll can switch live.

-- Navigation-tab underline: 2px, inset 6px, one per tab (see paintNavTab).
buildNavBar = function(button)
    if type(button.CreateTexture) ~= "function" then return nil end
    local bar = button:CreateTexture(nil, "OVERLAY", nil, 7)
    bar:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 6, 1)
    bar:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -6, 1)
    bar:SetHeight(2)
    return bar
end

local registries = {}
local activeTheme
-- Bumped by every theme refresh so cached per-row paints are redone once.
local paintGeneration = 0

local function previewTokens()
    return UITheme.tokens.preview
end

local function tokenHex(key)
    return previewTokens().colors[key] or previewTokens().colors.text
end

function M.rgba(key, alpha)
    local r, g, b = hexRGB(key == "white" and "FFFFFF" or tokenHex(key))
    return r, g, b, alpha == nil and 1 or alpha
end

-- overlay(key): the shared white-overlay alpha (hairline, edge, hover, selected).
function M.overlay(key)
    return previewTokens().overlays[key] or previewTokens().overlays.hairline
end

function M.fontSize(role)
    return previewTokens().type[role] or previewTokens().type.body
end

-- alpha(role): window or popup ground opacity token. bodyAlpha(value) lifts a
-- ground to the readable floor for panels that carry body text.
function M.alpha(role)
    local tokens = previewTokens()
    return role == "popup" and tokens.popupAlpha or tokens.windowAlpha
end

function M.bodyAlpha(value)
    local tokens = previewTokens()
    value = tonumber(value) or tokens.windowAlpha
    return math.max(value, tokens.minBodyAlpha)
end

local function userAlpha()
    if type(BiaoGe) == "table" and type(BiaoGe.options) == "table" then
        return tonumber(BiaoGe.options.alpha)
    end
end

local function panelAlpha(opts)
    local value
    if opts.followUserAlpha then value = userAlpha() end
    if opts.alphaRole then
        value = M.alpha(opts.alphaRole)
    elseif value == nil then
        value = opts.alpha or previewTokens().defaultAlpha
    end
    if opts.body or opts.alphaRole then value = M.bodyAlpha(value) end
    return value
end

function M.space(key)
    return previewTokens().spacing[key]
end

function M.fontPath(fallback)
    return BIAOGE_TEXT_FONT or fallback or STANDARD_TEXT_FONT
end

-- tooltipLine(tooltip, role, text, wrap, r, g, b): one vocabulary for tooltip
-- lines. Preview paints title, body, hint, warn and danger from the tokens;
-- classic (and an unknown role) passes the caller's colour through the same
-- AddLine call, so classic tooltips are unchanged.
local tooltipRoleColors = {
    title = "text", body = "textDim", hint = "textMuted", warn = "warning", danger = "danger",
}

function M.tooltipLine(tooltip, role, text, wrap, r, g, b)
    if type(tooltip) ~= "table" or type(tooltip.AddLine) ~= "function" then return end
    local key = tooltipRoleColors[role]
    if key and M.isPreviewActive() then
        r, g, b = M.rgba(key, 1)
    end
    tooltip:AddLine(text, r, g, b, wrap)
end

-- isPreviewActive reports the live theme: the last refreshAll choice in this
-- session, otherwise the saved preference.
function M.isPreviewActive()
    if activeTheme then return activeTheme == "preview" end
    return M.isPreviewEnabled(BG.BGNext and BG.BGNext.DB)
end

local function paint(tex, key, alpha)
    tex:SetColorTexture(M.rgba(key, alpha))
end

local function newTexture(frame, layer, sublevel)
    return frame:CreateTexture(nil, layer, nil, sublevel)
end

local function showAll(list, shown)
    for _, region in pairs(list) do
        if shown then region:Show() else region:Hide() end
    end
end

local function hairlineBox(frame)
    local top, bottom = newTexture(frame, "BORDER", 7), newTexture(frame, "BORDER", 7)
    local left, right = newTexture(frame, "BORDER", 7), newTexture(frame, "BORDER", 7)
    top:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    top:SetHeight(1)
    bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    bottom:SetHeight(1)
    left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
    left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    left:SetWidth(1)
    right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
    right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
    right:SetWidth(1)
    return { top, bottom, left, right }
end

local function call(object, method, ...)
    if (type(object) == "table" or type(object) == "userdata") and type(object[method]) == "function" then
        return object[method](object, ...)
    end
end

local function captureAlphas(regions)
    local saved = {}
    for key, region in pairs(regions) do
        if region and type(region.GetAlpha) == "function" then saved[key] = region:GetAlpha() end
    end
    return saved
end

local function setAlphas(regions, alpha)
    for _, region in pairs(regions) do call(region, "SetAlpha", alpha) end
end

local function restoreAlphas(regions, saved)
    for key, region in pairs(regions) do
        if saved[key] ~= nil then call(region, "SetAlpha", saved[key]) end
    end
end

local function buttonArt(button)
    return {
        normal = call(button, "GetNormalTexture"),
        pushed = call(button, "GetPushedTexture"),
        highlight = call(button, "GetHighlightTexture"),
        disabled = call(button, "GetDisabledTexture"),
        disabledChecked = call(button, "GetDisabledCheckedTexture"),
    }
end

local function captureTexture(tex)
    local points = {}
    for index = 1, (call(tex, "GetNumPoints") or 0) do
        points[index] = { tex:GetPoint(index) }
    end
    local layer, sublevel = call(tex, "GetDrawLayer")
    return {
        file = call(tex, "GetTexture"), coords = { call(tex, "GetTexCoord") },
        vertex = { call(tex, "GetVertexColor") }, layer = layer, sublevel = sublevel,
        points = points, width = call(tex, "GetWidth"), height = call(tex, "GetHeight"),
    }
end

local function restoreTexture(tex, saved)
    tex:SetTexture(saved.file)
    if #saved.coords == 8 or #saved.coords == 4 then tex:SetTexCoord(unpack(saved.coords)) end
    if #saved.vertex >= 3 then tex:SetVertexColor(unpack(saved.vertex)) end
    if saved.layer then call(tex, "SetDrawLayer", saved.layer, saved.sublevel) end
    tex:ClearAllPoints()
    for _, point in ipairs(saved.points) do tex:SetPoint(unpack(point)) end
    if saved.width and saved.width > 0 then call(tex, "SetWidth", saved.width) end
    if saved.height and saved.height > 0 then call(tex, "SetHeight", saved.height) end
end

local function captureFont(fs)
    if not fs or type(fs.GetFont) ~= "function" then return nil end
    return { font = { fs:GetFont() }, color = { call(fs, "GetTextColor") } }
end

local function styleFont(fs, role, colorKey, plain)
    if not fs or type(fs.SetFont) ~= "function" then return end
    local path, _, flags = fs:GetFont()
    fs:SetFont(M.fontPath(path), M.fontSize(role), plain and "" or flags or "")
    -- colorKey false keeps the owner's colour (disabled greys, status colours).
    if colorKey ~= false then call(fs, "SetTextColor", M.rgba(colorKey)) end
end

local function restoreFont(fs, saved)
    if not saved then return end
    if saved.font[1] then fs:SetFont(unpack(saved.font)) end
    if #saved.color >= 3 then call(fs, "SetTextColor", unpack(saved.color)) end
end

-- BG.CreateButton registers before painting its saved preview preference.
-- Retain that native appearance for the appearance-tab segment wrapper.
captureButtonClassic = function(button)
    return {font = captureFont(fontOf(button)), bgAlpha = call(button.bg, "GetAlpha"),
        edge = {call(button, "GetBackdropBorderColor")}}
end

-- applySquareBox(frame, ground, line): square solid ground plus a 1px hairline
-- for BGNext-owned popups that are square in every theme (the minimap menu).
-- ground and line are { r, g, b, a }. Texture-only: one ground texture and the
-- hairline box are created once per frame and recoloured on every call.
local squareBoxes = setmetatable({}, { __mode = "k" })

function M.applySquareBox(frame, ground, line)
    if type(frame) ~= "table" or type(ground) ~= "table" or type(line) ~= "table" then return false end
    return (pcall(function()
        local box = squareBoxes[frame]
        if not box then
            -- Stored before building so a failed build is never repeated.
            box = {}
            squareBoxes[frame] = box
            box.ground = newTexture(frame, "BACKGROUND", -8)
            box.ground:SetAllPoints(frame)
            box.lines = hairlineBox(frame)
        end
        if not box.lines then error("square box incomplete") end
        box.ground:SetColorTexture(unpack(ground))
        for _, tex in ipairs(box.lines) do tex:SetColorTexture(unpack(line)) end
    end))
end

local kinds = {}

local function pointsOf(frame)
    local points = {}
    for i = 1, call(frame, "GetNumPoints") or 0 do points[i] = { call(frame, "GetPoint", i) } end
    return points
end

local function restorePoints(frame, points)
    call(frame, "ClearAllPoints")
    for _, point in ipairs(points) do call(frame, "SetPoint", unpack(point)) end
end

-- Text registered by the options skin captures the actual font, colour and
-- markup rather than assuming that classic was white.
kinds.label = {
    build = function() return {} end,
    -- Only properties the preview actually changes are captured, so live
    -- counters and layout updated while preview is on survive a switch back.
    capture = function(frame, entry)
        local opts = entry and entry.opts or {}
        local saved = { font = captureFont(frame) }
        if opts.text or opts.stripMarkup then saved.text = call(frame, "GetText") end
        if opts.alpha then saved.alpha = call(frame, "GetAlpha") end
        if opts.width then saved.width = call(frame, "GetWidth"); saved.wrap = call(frame, "CanWordWrap") end
        if opts.after or opts.anchor then saved.points = pointsOf(frame) end
        return saved
    end,
    preview = function(frame, entry)
        local opts = entry.opts
        local color = opts.color or "text"
        if opts.keepColor then color = false end
        styleFont(frame, opts.role or "body", color, opts.plain)
        if opts.text then call(frame, "SetText", opts.text)
        elseif opts.stripMarkup then
            local text = entry.saved.text
            if text then call(frame, "SetText", (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))) end
        end
        if opts.alpha then call(frame, "SetAlpha", opts.alpha) end
        if opts.width then call(frame, "SetWidth", opts.width); call(frame, "SetWordWrap", true) end
        if opts.after then
            call(frame, "ClearAllPoints"); call(frame, "SetPoint", "LEFT", opts.after, "RIGHT", 4, 0)
        elseif opts.anchor then
            call(frame, "ClearAllPoints"); call(frame, "SetPoint", unpack(opts.anchor))
        end
    end,
    restore = function(frame, _, saved)
        restoreFont(frame, saved.font)
        if saved.text then call(frame, "SetText", saved.text) end
        if saved.alpha then call(frame, "SetAlpha", saved.alpha) end
        if saved.width then call(frame, "SetWidth", saved.width) end
        if saved.wrap ~= nil then call(frame, "SetWordWrap", saved.wrap) end
        if saved.points then restorePoints(frame, saved.points) end
    end,
}

-- Font-only text: the settings pages' own labels keep their colour and text;
-- preview drops the heavy outline and caps the size at the heading step.
kinds.fontOnly = {
    build = function() return {} end,
    capture = function(frame) return { font = { call(frame, "GetFont") } } end,
    preview = function(frame, entry)
        local font = entry.saved.font
        if not font[1] then return end
        local cap = entry.opts.cap or M.fontSize("heading")
        call(frame, "SetFont", M.fontPath(font[1]), math.min(tonumber(font[2]) or cap, cap), "")
    end,
    restore = function(frame, _, saved)
        if saved.font[1] then call(frame, "SetFont", unpack(saved.font, 1, 3)) end
    end,
}

-- Settings buttons (BG.CreateButton): the flat palette comes from
-- refreshButtons; this applier hides native glow art (LockHighlight squares)
-- and draws the selected state as the gold palette plus a 2px gold base bar.
local glowArt = function(button)
    return { highlight = call(button, "GetHighlightTexture"), pushed = call(button, "GetPushedTexture") }
end

local function buttonAlpha()
    local options = type(BiaoGe) == "table" and BiaoGe.options
    return type(options) == "table" and options.alpha or nil
end

local function paintSelection(frame, entry)
    if entry.selected == nil or not frame.bg then return end
    local state = entry.selected and "selected" or (call(frame, "IsEnabled") == false and "disabled" or "normal")
    if frame._BGNextRestState ~= nil then
        -- Hovered: the shared leave handler restores this state afterwards.
        frame._BGNextRestState = state
    else
        M.applyButton(frame, state, buttonAlpha())
    end
end

kinds.settingsButton = {
    build = function(frame)
        local bar = newTexture(frame, "OVERLAY", 7)
        bar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 1, 1)
        bar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -1, 1)
        bar:SetHeight(2)
        bar:Hide()
        return { bar = bar }
    end,
    capture = function(frame) return { art = captureAlphas(glowArt(frame)) } end,
    preview = function(frame, entry)
        setAlphas(glowArt(frame), 0)
        paint(entry.parts.bar, "accent", 1)
        entry.parts.bar:SetShown(entry.selected == true)
        paintSelection(frame, entry)
    end,
    restore = function(frame, entry, saved)
        entry.parts.bar:Hide()
        restoreAlphas(glowArt(frame), saved.art)
    end,
}

kinds.tab = {
    build = function(frame)
        local bar = newTexture(frame, "OVERLAY", 7)
        bar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 8, 0)
        bar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -8, 0)
        bar:SetHeight(2)
        return { bar = bar }
    end,
    capture = function(frame)
        return { font = captureFont(fontOf(frame)), highlight = captureAlphas({call(frame, "GetHighlightTexture")}) }
    end,
    preview = function(frame, entry)
        local selected = call(frame, "IsEnabled") == false
        call(call(frame, "GetHighlightTexture"), "SetAlpha", 0)
        call(fontOf(frame), "SetTextColor", M.rgba((selected or entry.hovered) and "text" or "textDim"))
        -- Selected: gold bar. Hovered but not selected: a quiet hint line.
        paint(entry.parts.bar, selected and "accent" or "controlEdge", 1)
        entry.parts.bar:SetShown(selected or entry.hovered == true)
    end,
    restore = function(frame, entry, saved)
        entry.parts.bar:Hide()
        restoreAlphas({call(frame, "GetHighlightTexture")}, saved.highlight)
        -- Classic tabs take their look from the per-state font objects, so the
        -- current selection decides the font rather than the captured one.
        local fs = fontOf(frame)
        local object = call(frame, call(frame, "IsEnabled") == false and "GetDisabledFontObject" or "GetNormalFontObject")
        if fs and object and type(object.GetFont) == "function" then
            call(fs, "SetFontObject", object)
            local path, size, flags = object:GetFont()
            if path then fs:SetFont(path, size, flags or "") end
            local r, g, b, a = call(object, "GetTextColor")
            if r then call(fs, "SetTextColor", r, g, b, a or 1) end
        else
            restoreFont(fs, saved.font)
        end
    end,
}

kinds.sectionRule = {
    build = function(frame)
        local parent = call(frame, "GetParent")
        local rule = newTexture(parent, "BORDER", 1)
        rule:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, -4)
        rule:SetPoint("RIGHT", parent, "RIGHT", -15, 0)
        rule:SetHeight(1)
        return {rule = rule}
    end,
    capture = function() return {} end,
    preview = function(_, entry)
        paint(entry.parts.rule, "white", M.overlay("hairline")); entry.parts.rule:SetShown(not entry.hidden)
    end,
    restore = function(_, entry) entry.parts.rule:Hide() end,
}

kinds.slider = {
    build = function(frame)
        local track = newTexture(frame, "ARTWORK", 0)
        track:SetPoint("LEFT", frame, "LEFT", 0, 0)
        track:SetPoint("RIGHT", frame, "RIGHT", 0, 0)
        track:SetHeight(4)
        -- Filled segment: left end to the thumb centre. Anchored to the thumb
        -- texture, so the client moves it with the value; no script is needed.
        local thumb = call(frame, "GetThumbTexture")
        local fill
        if thumb then
            fill = newTexture(frame, "ARTWORK", 1)
            fill:SetPoint("LEFT", frame, "LEFT", 0, 0)
            fill:SetPoint("RIGHT", thumb, "CENTER", 0, 0)
            fill:SetHeight(4)
            fill:Hide()
        end
        return {track = track, fill = fill}
    end,
    capture = function(frame, entry)
        local cover = {bar = frame.bar}
        for i, region in ipairs({call(frame, "GetRegions")}) do
            if region ~= call(frame, "GetThumbTexture") and region ~= entry.parts.track and region ~= entry.parts.fill
                and call(region, "GetObjectType") == "Texture" then cover[i] = region end
        end
        return { thumb = captureTexture(frame:GetThumbTexture()), title = captureFont(frame.Text),
            low = captureFont(frame.Low), high = captureFont(frame.High), titleText = call(frame.Text, "GetText"),
            cover = cover, alphas = captureAlphas(cover),
            fill = {call(frame, "GetBackdropColor")}, edge = {call(frame, "GetBackdropBorderColor")} }
    end,
    preview = function(frame, entry)
        paint(entry.parts.track, "controlEdge", 1); entry.parts.track:Show()
        if entry.parts.fill then paint(entry.parts.fill, "accent", 1); entry.parts.fill:Show() end
        local thumb = frame:GetThumbTexture()
        paint(thumb, "accent", 1); call(thumb, "SetSize", 10, 16)
        setAlphas(entry.saved.cover, 0)
        if #entry.saved.fill >= 3 then call(frame, "SetBackdropColor", 0, 0, 0, 0) end
        if #entry.saved.edge >= 3 then call(frame, "SetBackdropBorderColor", 0, 0, 0, 0) end
        styleFont(frame.Text, "body", "text")
        if entry.saved.titleText then
            call(frame.Text, "SetText", (entry.saved.titleText:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
        end
        styleFont(frame.Low, "caption", "textMuted"); styleFont(frame.High, "caption", "textMuted")
    end,
    restore = function(frame, entry, saved)
        entry.parts.track:Hide(); if entry.parts.fill then entry.parts.fill:Hide() end
        restoreTexture(frame:GetThumbTexture(), saved.thumb)
        restoreFont(frame.Text, saved.title); restoreFont(frame.Low, saved.low); restoreFont(frame.High, saved.high)
        if saved.titleText then call(frame.Text, "SetText", saved.titleText) end
        restoreAlphas(saved.cover, saved.alphas)
        if #saved.fill >= 3 then call(frame, "SetBackdropColor", unpack(saved.fill)) end
        if #saved.edge >= 3 then call(frame, "SetBackdropBorderColor", unpack(saved.edge)) end
    end,
}

-- Native lines are often solid colours (SetColorTexture), which cannot be read
-- back. Preview hides the native line and draws its own hairline on the same
-- endpoints, so classic is restored by simply showing the original again.
local function copyLinePoint(source, target, getter, setter, parent)
    local point, relativeTo, x, y = call(source, getter)
    if point then target[setter](target, point, relativeTo or parent, x or 0, y or 0) end
end

kinds.line = {
    build = function(frame)
        local parent = call(frame, "GetParent")
        if not parent or type(parent.CreateLine) ~= "function" then return {} end
        local ok, overlay = pcall(parent.CreateLine, parent, nil, call(frame, "GetDrawLayer") or "ARTWORK")
        if not ok or not overlay then return {} end
        copyLinePoint(frame, overlay, "GetStartPoint", "SetStartPoint", parent)
        copyLinePoint(frame, overlay, "GetEndPoint", "SetEndPoint", parent)
        overlay:Hide()
        return { overlay = overlay }
    end,
    capture = function(frame)
        return { alpha = call(frame, "GetAlpha"), texture = captureTexture(frame), thickness = call(frame, "GetThickness") }
    end,
    preview = function(frame, entry)
        local overlay = entry.parts.overlay
        if overlay then
            paint(overlay, "white", M.overlay("hairline")); call(overlay, "SetThickness", 1)
            overlay:SetShown(call(frame, "IsShown") ~= false)
            call(frame, "SetAlpha", 0)
        else
            paint(frame, "white", M.overlay("hairline")); call(frame, "SetThickness", 1)
        end
    end,
    restore = function(frame, entry, saved)
        local overlay = entry.parts.overlay
        if overlay then
            overlay:Hide(); call(frame, "SetAlpha", saved.alpha or 1)
            return
        end
        -- Line endpoints are independent of Texture anchors and never move.
        if saved.texture.file then call(frame, "SetTexture", saved.texture.file) end
        if #saved.texture.vertex >= 3 then call(frame, "SetVertexColor", unpack(saved.texture.vertex)) end
        call(frame, "SetThickness", saved.thickness)
    end,
}

-- Capsules made from a few solid blocks (a centre block plus two stepped
-- ends), not one texture per scan line: a 36x18 capsule is five textures
-- instead of eighteen. No imported art, no recurring work.
local CAPSULE_STEPS = 2

local function capsuleSpecs(width, height)
    local radius = height / 2
    local specs = { { x = radius, y = 0, w = width - radius * 2, h = height } }
    local column = radius / CAPSULE_STEPS
    for step = 1, CAPSULE_STEPS do
        local rise = radius - (step - 0.5) * column
        local tall = 2 * math.sqrt(radius * radius - rise * rise)
        local y = (height - tall) / 2
        specs[#specs + 1] = { x = (step - 1) * column, y = y, w = column, h = tall }
        specs[#specs + 1] = { x = width - step * column, y = y, w = column, h = tall }
    end
    return specs
end

local function placeCapsule(frame, strips, x, y)
    for _, strip in ipairs(strips) do
        strip.tex:ClearAllPoints()
        strip.tex:SetPoint("TOPLEFT", frame, "TOPLEFT", x + strip.x, -(y + strip.y))
        strip.tex:SetSize(strip.w, strip.h)
    end
end

local function capsule(frame, width, height, layer, inset)
    local strips = {}
    for _, spec in ipairs(capsuleSpecs(width, height)) do
        strips[#strips + 1] = { tex = newTexture(frame, layer, 1), x = spec.x, y = spec.y, w = spec.w, h = spec.h }
    end
    placeCapsule(frame, strips, inset or 0, inset or 0)
    return strips
end

-- Round pill/knob: our own anti-aliased white TGAs (generated by
-- tools/gen-toggle-textures.py), tinted with vertex colours. Each piece is a single
-- texture, so it is a one-element strip that placeCapsule/hideCapsule handle as usual.
local TEXTURE_DIR = "Interface/AddOns/" .. ADDON_NAME .. "/Media/textures/"
local PILL_FILE = TEXTURE_DIR .. "toggle-pill.tga"
local KNOB_FILE = TEXTURE_DIR .. "toggle-knob.tga"

-- Quality settings are optional client features: each call is guarded.
local function setSmoothTexture(tex, file)
    if not pcall(tex.SetTexture, tex, file, nil, nil, "TRILINEAR") then tex:SetTexture(file) end
    if type(tex.SetSnapToPixelGrid) == "function" then pcall(tex.SetSnapToPixelGrid, tex, false) end
    if type(tex.SetTexelSnappingBias) == "function" then pcall(tex.SetTexelSnappingBias, tex, 0) end
end

local function texturedPiece(frame, file, layer, width, height, inset, created)
    local tex = newTexture(frame, layer, 1)
    created[#created + 1] = tex
    setSmoothTexture(tex, file)
    local strips = { { tex = tex, x = 0, y = 0, w = width, h = height, textured = true } }
    placeCapsule(frame, strips, inset, inset)
    return strips
end

-- fade (0..1) blends the colour toward the window ground at full opacity: overlapping
-- round pieces must never be dimmed through alpha, or the overlap would show.
local function paintCapsule(strips, key, alpha, shown, fade)
    for _, strip in ipairs(strips) do
        if strip.textured then
            local r, g, b, a = M.rgba(key, alpha)
            if fade then
                local wr, wg, wb = M.rgba("window")
                r, g, b, a = r + (wr - r) * fade, g + (wg - g) * fade, b + (wb - b) * fade, 1
            end
            strip.tex:SetVertexColor(r, g, b, a)
        elseif fade then
            local r, g, b = M.rgba(key)
            local wr, wg, wb = M.rgba("window")
            strip.tex:SetColorTexture(r + (wr - r) * fade, g + (wg - g) * fade, b + (wb - b) * fade, 1)
        else
            paint(strip.tex, key, alpha)
        end
        strip.tex:SetShown(shown ~= false)
    end
end

local function hideCapsule(strips)
    for _, strip in ipairs(strips) do strip.tex:Hide() end
end

local TOGGLE_PARTS = { "edge", "track", "knob" }
local LABEL_GAP = 8

-- The toggle's own text (CheckButton .Text / .text), only if it can be re-anchored.
local function toggleLabel(frame)
    local label = frame.Text or frame.text
    if type(label) == "table" and type(label.SetPoint) == "function"
        and type(label.ClearAllPoints) == "function" and type(label.GetNumPoints) == "function" then
        return label
    end
end

kinds.optionsToggle = {
    build = function(frame)
        local created = {}
        local ok, parts = pcall(function()
            return { round = true,
                edge = texturedPiece(frame, PILL_FILE, "BACKGROUND", 36, 18, 0, created),
                track = texturedPiece(frame, PILL_FILE, "BORDER", 34, 16, 1, created),
                knob = texturedPiece(frame, KNOB_FILE, "OVERLAY", 14, 14, 2, created) }
        end)
        if ok then return parts end
        -- No half-built pill: hide what was created and draw the stepped capsule.
        for _, tex in ipairs(created) do tex:Hide() end
        return { edge = capsule(frame, 36, 18, "BACKGROUND"),
            track = capsule(frame, 34, 16, "BORDER", 1), knob = capsule(frame, 14, 14, "OVERLAY", 2) }
    end,
    capture = function(frame)
        local label = toggleLabel(frame)
        return {width = call(frame, "GetWidth"), height = call(frame, "GetHeight"),
            points = pointsOf(frame), label = label, labelPoints = label and pointsOf(label) or nil,
            hit = {call(frame, "GetHitRectInsets")}, alpha = call(frame, "GetAlpha"),
            art = captureAlphas(buttonArt(frame)), checked = call(call(frame, "GetCheckedTexture"), "GetAlpha")}
    end,
    preview = function(frame, entry)
        local saved, on = entry.saved, call(frame, "GetChecked")
        local delta = ((saved.height or 30) - 18) / 2
        local points = {}
        for i, point in ipairs(saved.points) do
            points[i] = {unpack(point)}
            if point[1]:find("TOP") then points[i][5] = (point[5] or 0) - delta
            elseif point[1]:find("BOTTOM") then points[i][5] = (point[5] or 0) + delta end
        end
        restorePoints(frame, points); call(frame, "SetSize", 36, 18)
        if #saved.hit == 4 then
            -- The click rectangle stays exactly the classic one: the capsule grows from
            -- the anchored side, so the inset on that side absorbs the width change.
            local grow = 36 - (saved.width or 30)
            local anchor = saved.points[1] and saved.points[1][1] or "CENTER"
            local left, right = saved.hit[1], saved.hit[2]
            if anchor:find("LEFT") then right = right + grow
            elseif anchor:find("RIGHT") then left = left + grow
            else left, right = left + grow / 2, right + grow / 2 end
            -- The label moves right by LABEL_GAP, so the clickable area grows with it.
            if saved.label then right = right - LABEL_GAP end
            call(frame, "SetHitRectInsets", left, right, saved.hit[3] - delta, saved.hit[4] - delta)
        end
        -- Label: left edge 8px right of the pill, centred on its height (pill = frame).
        if saved.label then
            pcall(function()
                saved.label:ClearAllPoints()
                saved.label:SetPoint("LEFT", frame, "RIGHT", LABEL_GAP, 0)
            end)
        end
        setAlphas(buttonArt(frame), 0); call(call(frame, "GetCheckedTexture"), "SetAlpha", 0)
        local disabled = call(frame, "IsEnabled") == false
        local parts = entry.parts
        -- Round pieces overlap, so the textured toggle fades by colour; stepped strips by alpha.
        local fade = parts.round and disabled and 0.55 or nil
        call(frame, "SetAlpha", (saved.alpha or 1) * ((disabled and not parts.round) and 0.45 or 1))
        -- Off keeps a 3:1 outline; hover brightens it (not while disabled).
        local lit = entry.hovered and not disabled
        paintCapsule(parts.edge, lit and "text" or (on and "accent" or "controlEdge"), 1, true, fade)
        paintCapsule(parts.track, on and "accent" or "control", 1, true, fade)
        placeCapsule(frame, parts.knob, on and 20 or 2, 2)
        paintCapsule(parts.knob, on and "text" or "textDim", 1, true, fade)
    end,
    restore = function(frame, entry, saved)
        for _, name in ipairs(TOGGLE_PARTS) do hideCapsule(entry.parts[name]) end
        restorePoints(frame, saved.points); call(frame, "SetSize", saved.width, saved.height)
        if #saved.hit == 4 then call(frame, "SetHitRectInsets", unpack(saved.hit)) end
        if saved.label and saved.labelPoints then pcall(restorePoints, saved.label, saved.labelPoints) end
        call(frame, "SetAlpha", saved.alpha)
        restoreAlphas(buttonArt(frame), saved.art)
        call(call(frame, "GetCheckedTexture"), "SetAlpha", saved.checked)
    end,
}

-- Panel / card: square ground + 1px hairlines, optional header band and title.
kinds.panel = {
    build = function(frame, entry)
        local parts = { ground = newTexture(frame, "BACKGROUND", -8) }
        parts.ground:SetAllPoints(frame)
        -- opts.lite: ground only, for pooled list rows (one texture each).
        if not entry.opts.lite then parts.lines = hairlineBox(frame) end
        if entry.opts.header and not entry.opts.lite then
            local height = M.space("header")
            parts.band = newTexture(frame, "BACKGROUND", -7)
            parts.band:SetPoint("TOPLEFT", frame, "TOPLEFT", 1, -1)
            parts.band:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -1, -1)
            parts.band:SetHeight(height)
            parts.bandLine = newTexture(frame, "BORDER", 6)
            parts.bandLine:SetPoint("TOPLEFT", parts.band, "BOTTOMLEFT", 0, 0)
            parts.bandLine:SetPoint("TOPRIGHT", parts.band, "BOTTOMRIGHT", 0, 0)
            parts.bandLine:SetHeight(1)
        end
        return parts
    end,
    capture = function(frame, entry)
        local saved = { title = captureFont(entry.opts.title), cover = captureAlphas(entry.opts.cover or {}) }
        if type(frame.GetBackdropColor) == "function" then saved.fill = { frame:GetBackdropColor() } end
        if type(frame.GetBackdropBorderColor) == "function" then saved.edge = { frame:GetBackdropBorderColor() } end
        return saved
    end,
    preview = function(frame, entry)
        local parts, opts, saved = entry.parts, entry.opts, entry.saved
        local hairline = previewTokens().overlays.hairline
        paint(parts.ground, opts.surface or "panel", panelAlpha(opts))
        -- Colour alpha already holds the slider; keep the region fully opaque
        -- so the composite equals the slider.
        if opts.followUserAlpha and type(parts.ground.SetAlpha) == "function" then
            parts.ground:SetAlpha(1)
        end
        parts.ground:Show()
        for _, line in ipairs(parts.lines or {}) do paint(line, "white", hairline); line:Show() end
        if parts.band then
            paint(parts.band, "sky", 1)
            paint(parts.bandLine, "white", hairline)
            parts.band:Show()
            parts.bandLine:Show()
        end
        entry.applying = true
        if saved.fill and saved.fill[1] then
            call(frame, "SetBackdropColor", saved.fill[1], saved.fill[2], saved.fill[3], 0)
        end
        if saved.edge and saved.edge[1] then
            call(frame, "SetBackdropBorderColor", saved.edge[1], saved.edge[2], saved.edge[3], 0)
        end
        entry.applying = nil
        setAlphas(opts.cover or {}, 0)
        styleFont(opts.title, opts.titleRole or "windowTitle", opts.titleColor or "text", opts.titlePlain)
    end,
    restore = function(frame, entry, saved)
        local parts = entry.parts
        parts.ground:Hide()
        showAll(parts.lines or {}, false)
        if parts.band then parts.band:Hide(); parts.bandLine:Hide() end
        entry.applying = true
        if saved.fill and saved.fill[1] then call(frame, "SetBackdropColor", unpack(saved.fill)) end
        if saved.edge and saved.edge[1] then call(frame, "SetBackdropBorderColor", unpack(saved.edge)) end
        entry.applying = nil
        restoreAlphas(entry.opts.cover or {}, saved.cover or {})
        restoreFont(entry.opts.title, saved.title)
    end,
}

-- Row: hover wash, selected wash and a 2px gold bar; three textures per row.
-- Buttons get their hover from the engine's HIGHLIGHT layer; other frames
-- show it through setRowHover from their existing enter/leave handlers.
kinds.row = {
    build = function(frame)
        local buttonLike = type(frame.SetHighlightTexture) == "function"
        -- One texture per row up front; the selected wash and gold bar are
        -- created only the first time a row is actually selected.
        local parts = {
            hover = buttonLike and newTexture(frame, "HIGHLIGHT") or newTexture(frame, "BACKGROUND", 2),
            buttonLike = buttonLike,
        }
        parts.hover:SetAllPoints(frame)
        return parts
    end,
    capture = function(_, entry) return { cover = captureAlphas(entry.opts.cover or {}) } end,
    preview = function(frame, entry)
        local parts, overlays = entry.parts, previewTokens().overlays
        -- Hover fires constantly: an unchanged state in the same theme pass is a no-op.
        local key = paintGeneration * 8 + (entry.hovered and 1 or 0) + (entry.selected and 2 or 0) + (entry.band and 4 or 0)
        if entry.paintKey == key then return end
        entry.paintKey = key
        setAlphas(entry.opts.cover or {}, 0)
        if entry.opts.hover == "accent" then
            paint(parts.hover, "accent", 1)
        else
            paint(parts.hover, "white", overlays.hover)
        end
        if entry.selected and not parts.wash then
            parts.wash = newTexture(frame, "BACKGROUND", 1)
            parts.wash:SetAllPoints(frame)
            parts.bar = newTexture(frame, "BORDER", 1)
            parts.bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
            parts.bar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
            parts.bar:SetWidth(M.space("accentBar"))
        end
        if parts.wash then
            paint(parts.wash, "white", overlays.selected)
            paint(parts.bar, "accent", 1)
            if entry.selected then parts.wash:Show(); parts.bar:Show() else parts.wash:Hide(); parts.bar:Hide() end
        end
        if parts.buttonLike or entry.hovered then parts.hover:Show() else parts.hover:Hide() end
        -- Row bands (Ellesmere-derived): every other row a 3% lift instead of a
        -- separator line. Created the first time a row is banded.
        if entry.band and not parts.band then
            parts.band = newTexture(frame, "BACKGROUND", 0)
            parts.band:SetAllPoints(frame)
        end
        if parts.band then
            paint(parts.band, "white", M.overlay("band"))
            if entry.band then parts.band:Show() else parts.band:Hide() end
        end
    end,
    restore = function(_, entry, saved)
        local parts = entry.parts
        entry.paintKey = nil
        parts.hover:Hide()
        if parts.band then parts.band:Hide() end
        if parts.wash then parts.wash:Hide(); parts.bar:Hide() end
        restoreAlphas(entry.opts.cover or {}, saved and saved.cover or {})
    end,
}

-- Toggle: a CheckButton drawn as a 36x18 square-cornered track with a knob.
-- The native checked texture is repainted gold so the engine keeps driving
-- the on/off state (including programmatic SetChecked) without any script.
kinds.toggle = {
    build = function(frame)
        local knob = M.space("toggleKnob")
        local parts = {
            track = newTexture(frame, "BACKGROUND", 0),
            offKnob = newTexture(frame, "BORDER", 0),
            onKnob = newTexture(frame, "OVERLAY", 7),
        }
        parts.track:SetAllPoints(frame)
        parts.offKnob:SetSize(knob, knob)
        parts.offKnob:SetPoint("LEFT", frame, "LEFT", 2, 0)
        parts.onKnob:SetSize(knob, knob)
        parts.onKnob:SetPoint("RIGHT", frame, "RIGHT", -2, 0)
        return parts
    end,
    capture = function(frame)
        local checked = call(frame, "GetCheckedTexture")
        return {
            width = call(frame, "GetWidth"), height = call(frame, "GetHeight"),
            art = captureAlphas(buttonArt(frame)),
            checked = checked and captureTexture(checked),
        }
    end,
    preview = function(frame, entry)
        local parts = entry.parts
        frame:SetSize(M.space("toggleWidth"), M.space("toggleHeight"))
        setAlphas(buttonArt(frame), 0)
        local checked = call(frame, "GetCheckedTexture")
        if checked then
            paint(checked, "accent", 1)
            call(checked, "SetTexCoord", 0, 1, 0, 1)
            call(checked, "SetVertexColor", 1, 1, 1, 1)
            call(checked, "SetDrawLayer", "ARTWORK", 0)
            checked:ClearAllPoints()
            checked:SetAllPoints(frame)
        end
        paint(parts.track, "control", 1)
        paint(parts.offKnob, "textMuted", 1)
        paint(parts.onKnob, "onAccent", 1)
        showAll({ parts.track, parts.offKnob, parts.onKnob }, true)
    end,
    restore = function(frame, entry, saved)
        local parts = entry.parts
        showAll({ parts.track, parts.offKnob, parts.onKnob }, false)
        if saved.width and saved.height then frame:SetSize(saved.width, saved.height) end
        restoreAlphas(buttonArt(frame), saved.art)
        local checked = call(frame, "GetCheckedTexture")
        if checked and saved.checked then restoreTexture(checked, saved.checked) end
    end,
}

-- Close button: native art hidden, a text glyph in dim text, white hover wash.
kinds.close = {
    build = function(frame)
        local parts = { glyph = frame:CreateFontString(nil, "OVERLAY"), hover = newTexture(frame, "HIGHLIGHT") }
        parts.glyph:SetPoint("CENTER", frame, "CENTER", 0, 0)
        parts.hover:SetAllPoints(frame)
        return parts
    end,
    capture = function(frame)
        local points = {}
        for i = 1, call(frame, "GetNumPoints") or 0 do
            points[i] = { call(frame, "GetPoint", i) }
        end
        return {
            art = captureAlphas(buttonArt(frame)), points = points,
            width = call(frame, "GetWidth"), height = call(frame, "GetHeight"),
        }
    end,
    preview = function(frame, entry)
        local parts = entry.parts
        -- Keep the glyph and its hover wash inside the hairline corner.
        frame:ClearAllPoints()
        local inset, size = entry.opts.inset or 4, entry.opts.size or 24
        frame:SetPoint("TOPRIGHT", call(frame, "GetParent"), "TOPRIGHT", -inset, -inset)
        frame:SetSize(size, size)
        setAlphas(buttonArt(frame), 0)
        parts.glyph:SetFont(M.fontPath(), M.fontSize("sectionTitle"), "")
        parts.glyph:SetText("×")
        -- Same ladder as the overview control glyphs: dim at rest, bright on hover.
        parts.glyph:SetTextColor(M.rgba(entry.hovered and "text" or "textDim"))
        paint(parts.hover, "white", previewTokens().overlays.hover)
        parts.glyph:Show()
        parts.hover:Show()
    end,
    restore = function(frame, entry, saved)
        entry.parts.glyph:Hide()
        entry.parts.hover:Hide()
        restoreAlphas(buttonArt(frame), saved.art)
        if saved.points and #saved.points > 0 then
            frame:ClearAllPoints()
            for _, p in ipairs(saved.points) do frame:SetPoint(unpack(p, 1, 5)) end
        end
        if saved.width and saved.height then frame:SetSize(saved.width, saved.height) end
    end,
}

-- Scroll bar: thin track and muted thumb; bar geometry itself is unchanged.
local function arrowButtons(bar)
    local name = call(bar, "GetName")
    return {
        up = bar.ScrollUpButton or (name and _G[name .. "ScrollUpButton"]),
        down = bar.ScrollDownButton or (name and _G[name .. "ScrollDownButton"]),
    }
end

kinds.scroll = {
    build = function(frame)
        local thumb = frame:GetThumbTexture()
        local parts = { track = newTexture(frame, "BACKGROUND", 0), hover = newTexture(frame, "HIGHLIGHT") }
        parts.track:SetPoint("TOP", frame, "TOP", 0, 0)
        parts.track:SetPoint("BOTTOM", frame, "BOTTOM", 0, 0)
        parts.track:SetWidth(M.space("scrollTrack"))
        parts.hover:SetAllPoints(thumb)
        return parts
    end,
    capture = function(frame, entry)
        local thumb = frame:GetThumbTexture()
        return {
            thumb = captureTexture(thumb), thumbAlpha = call(thumb, "GetAlpha"),
            arrows = captureAlphas(arrowButtons(frame)),
            cover = captureAlphas(entry.opts.cover or {}),
        }
    end,
    preview = function(frame, entry)
        local parts, thumb = entry.parts, frame:GetThumbTexture()
        paint(thumb, "textMuted", 1)
        thumb:SetWidth(M.space("scrollTrack"))
        setAlphas(arrowButtons(frame), 0)
        setAlphas(entry.opts.cover or {}, 0)
        paint(parts.track, "white", previewTokens().overlays.hover)
        paint(parts.hover, "textDim", 1)
        parts.track:Show()
        parts.hover:Show()
    end,
    restore = function(frame, entry, saved)
        local thumb = frame:GetThumbTexture()
        entry.parts.track:Hide()
        entry.parts.hover:Hide()
        restoreTexture(thumb, saved.thumb)
        if saved.thumbAlpha then call(thumb, "SetAlpha", saved.thumbAlpha) end
        restoreAlphas(arrowButtons(frame), saved.arrows)
        restoreAlphas(entry.opts.cover or {}, saved.cover)
    end,
}

-- Protected frames cannot be restyled in combat without taint risk. Addon
-- frames are never protected, but a surface may sit on a secure parent: such
-- frames are skipped and caught up on PLAYER_REGEN_ENABLED.
local deferred = {}
local deferFrame, resync
local function protectedInCombat(frame)
    return type(InCombatLockdown) == "function" and InCombatLockdown() and call(frame, "IsProtected") == true
end

local function defer(frame, entry)
    deferred[frame] = entry
    if deferFrame or type(CreateFrame) ~= "function" then return end
    deferFrame = CreateFrame("Frame")
    deferFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    deferFrame:HookScript("OnEvent", function()
        for held, heldEntry in pairs(deferred) do
            deferred[held] = nil
            pcall(resync, held, heldEntry)
        end
    end)
end

local function sync(frame, entry)
    local spec = kinds[entry.kind]
    if entry.broken then return end
    if protectedInCombat(frame) then return defer(frame, entry) end
    if M.isPreviewActive() then
        if not entry.parts then
            entry.broken = true -- set first: a build that throws is never retried
            entry.parts = spec.build(frame, entry)
            entry.broken = nil
        end
        entry.saved = entry.saved or spec.capture(frame, entry)
        spec.preview(frame, entry)
    elseif entry.saved then
        spec.restore(frame, entry, entry.saved)
        entry.saved = nil
    end
end

resync = sync

local function entryOf(kind, frame)
    local registry = registries[kind]
    return registry and registry[frame]
end

local function register(kind, frame, opts)
    if type(frame) ~= "table" then return false end
    registries[kind] = registries[kind] or setmetatable({}, { __mode = "k" })
    local entry = registries[kind][frame]
    if not entry then
        entry = { kind = kind, opts = {} }
        registries[kind][frame] = entry
    end
    if opts then entry.opts = opts; entry.paintKey = nil end
    return (pcall(sync, frame, entry))
end

-- applyPanel(frame, opts): window/popup/menu ground. opts.surface (colour
-- token, default "panel"), opts.alpha (default 0.94), opts.header (true for a
-- 28px sky band), opts.title (font string; opts.titleRole picks its size role,
-- default windowTitle), opts.closeButton (button), opts.cover (list of existing
-- classic ground regions to hide while preview is active, restored exactly).
function M.applyPanel(frame, opts)
    opts = opts or {}
    if type(frame) ~= "table" then return false end
    if opts.closeButton then M.applyCloseButton(opts.closeButton) end
    local result = register("panel", frame, opts)
    -- followUserAlpha: the owner (the opacity slider) writes the live alpha
    -- through SetBackdropColor; preview keeps the native fill hidden and
    -- repaints the navy ground at that alpha. The latest colour is remembered
    -- so classic restores it exactly.
    local entry = entryOf("panel", frame)
    if entry and opts.followUserAlpha and not entry.alphaHooked and type(hooksecurefunc) == "function"
        and type(frame.SetBackdropColor) == "function" then
        entry.alphaHooked = true
        hooksecurefunc(frame, "SetBackdropColor", function(self, r, g, b, a)
            if entry.applying then return end
            if entry.saved and entry.saved.fill then
                entry.saved.fill = { r, g, b, a }
            end
            if M.isPreviewActive() then
                entry.applying = true
                call(self, "SetBackdropColor", r, g, b, 0)
                entry.applying = nil
                pcall(sync, self, entry)
            end
        end)
    end
    return result
end

-- applyCard(frame, opts): opaque panel-coloured block without a header.
function M.applyCard(frame, opts)
    opts = opts or {}
    return register("panel", frame, {
        surface = opts.surface or "panel", alpha = opts.alpha or 1, title = opts.title,
    })
end

-- applyRow(row, opts): list row hover/selected treatment. opts.hover =
-- "accent" paints a full gold hover (menus); default is a 6% white wash.
function M.applyRow(row, opts)
    return register("row", row, opts)
end

function M.setRowSelected(row, selected)
    local entry = entryOf("row", row)
    if not entry then return false end
    entry.selected = selected and true or false
    return (pcall(sync, row, entry))
end

-- setRowBand(row, banded): alternate-row band for a row already registered
-- with applyRow. Pooled rows call it whenever their slot moves.
function M.setRowBand(row, banded)
    local entry = entryOf("row", row)
    if not entry then return false end
    banded = banded and true or false
    if entry.band == banded then return true end
    entry.band = banded
    return (pcall(sync, row, entry))
end

function M.setRowHover(row, hovered)
    local entry = entryOf("row", row)
    if not entry then return false end
    entry.hovered = hovered and true or false
    return (pcall(sync, row, entry))
end

-- applyToggle(checkButton): 36x18 track + knob, gold when checked.
function M.applyToggle(checkButton, opts)
    if type(checkButton) ~= "table" or type(checkButton.GetCheckedTexture) ~= "function" then return false end
    if opts and opts.keepCenter then
        local prior = entryOf("optionsToggle", checkButton)
        if opts.reanchored and prior and prior.saved then prior.saved.points = pointsOf(checkButton) end
        local result = register("optionsToggle", checkButton, opts)
        local entry = entryOf("optionsToggle", checkButton)
        if entry and not entry.hooked and type(checkButton.HookScript) == "function" then
            entry.hooked = true
            for _, event in ipairs({"OnClick", "OnShow", "OnEnable", "OnDisable"}) do
                checkButton:HookScript(event, function() if M.isPreviewActive() then pcall(sync, checkButton, entry) end end)
            end
            for _, event in ipairs({"OnEnter", "OnLeave"}) do
                checkButton:HookScript(event, function()
                    entry.hovered = event == "OnEnter"
                    if M.isPreviewActive() then pcall(sync, checkButton, entry) end
                end)
            end
        end
        return result
    end
    return register("toggle", checkButton)
end

function M.applyLabel(region, opts) return register("label", region, opts) end

function M.applyTextTab(button)
    local result = register("tab", button)
    local entry = entryOf("tab", button)
    if entry and not entry.hooked then
        entry.hooked = true
        -- Only called for the addon's own OptionsCreateTab buttons.
        if type(hooksecurefunc) == "function" and type(button.SetEnabled) == "function" then
            hooksecurefunc(button, "SetEnabled", function()
                if M.isPreviewActive() then pcall(sync, button, entry) end
            end)
        end
        for _, event in ipairs({"OnEnter", "OnLeave"}) do
            call(button, "HookScript", event, function()
                entry.hovered = event == "OnEnter"
                if M.isPreviewActive() then pcall(sync, button, entry) end
            end)
        end
    end
    return result
end

function M.applySlider(slider)
    if not call(slider, "GetThumbTexture") then return false end
    return register("slider", slider)
end

function M.applyHairline(line) return register("line", line) end

-- applyFontOnly(fontString, opts): outline-free font capped at opts.cap
-- (default heading 14); colour, text and anchors stay with the owner.
function M.applyFontOnly(region, opts)
    if type(region) ~= "table" then return false end
    return register("fontOnly", region, opts or {})
end

-- applySettingsButton(button): glow-free BG.CreateButton inside settings.
function M.applySettingsButton(button)
    if type(button) ~= "table" then return false end
    return register("settingsButton", button, entryOf("settingsButton", button) and nil or {})
end

-- setButtonSelected(button, selected): the current choice of a button group
-- (sort order, mode). Classic is untouched; preview paints it gold.
function M.setButtonSelected(button, selected)
    if type(button) ~= "table" then return false end
    if not entryOf("settingsButton", button) then M.applySettingsButton(button) end
    local entry = entryOf("settingsButton", button)
    if not entry then return false end
    entry.selected = selected and true or false
    if not M.isPreviewActive() then return true end
    return (pcall(sync, button, entry))
end

-- isStyled(frame): true when any applier already owns the frame.
function M.isStyled(frame)
    for _, registry in pairs(registries) do
        if registry[frame] then return true end
    end
    return false
end
function M.applySectionRule(heading)
    local entry = entryOf("sectionRule", heading)
    if entry then entry.hidden = nil end -- a pooled heading shown again
    return register("sectionRule", heading)
end
function M.hideSectionRule(heading)
    local entry = entryOf("sectionRule", heading)
    if entry then entry.hidden = true; if entry.parts then entry.parts.rule:Hide() end end
end

-- SquareBox itself is also used by the always-square minimap menu. Wrap it
-- here so settings art and preview boxes are fully reversible.
kinds.squareControl = {
    build = function() return {} end,
    capture = function(_, entry) return {art = captureAlphas(entry.opts.cover or {})} end,
    preview = function(frame, entry)
        M.applySquareBox(frame, {M.rgba("control")}, {M.rgba("white", M.overlay("hairline"))})
        local box = squareBoxes[frame]
        if box and box.lines then box.ground:Show(); showAll(box.lines, true) end
        setAlphas(entry.opts.cover or {}, 0)
    end,
    restore = function(frame, entry, saved)
        local box = squareBoxes[frame]
        if box and box.lines then box.ground:Hide(); showAll(box.lines, false) end
        restoreAlphas(entry.opts.cover or {}, saved.art)
    end,
}
function M.applySquareControl(frame, opts) return register("squareControl", frame, opts) end

kinds.segment = {
    build = function(frame)
        local bar = newTexture(frame, "OVERLAY", 7)
        bar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
        bar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
        bar:SetHeight(2)
        return {bar = bar}
    end,
    capture = function(frame, entry)
        if entry.classic then return entry.classic end
        local native = registeredButtons[frame]
        if type(native) ~= "table" then native = captureButtonClassic(frame) end
        return {points = pointsOf(frame), width = call(frame, "GetWidth"),
            height = call(frame, "GetHeight"), bgAlpha = native.bgAlpha,
            art = captureAlphas(buttonArt(frame)), font = native.font, edge = native.edge}
    end,
    preview = function(frame, entry)
        call(frame, "SetSize", 120, 28)
        if entry.opts.after then
            call(frame, "ClearAllPoints"); call(frame, "SetPoint", "LEFT", entry.opts.after, "RIGHT", 0, 0)
        end
        local selected = entry.opts.selected
        M.applySquareBox(frame, {M.rgba(selected and "sky" or "control")}, {M.rgba("white", M.overlay("hairline"))})
        local box = squareBoxes[frame]
        if box and box.lines then box.ground:Show(); showAll(box.lines, true) end
        call(frame.bg, "SetAlpha", 0); setAlphas(buttonArt(frame), 0)
        call(frame, "SetBackdropBorderColor", 0, 0, 0, 0)
        call(fontOf(frame), "SetTextColor", M.rgba((selected or entry.hovered) and "text" or "textDim"))
        paint(entry.parts.bar, "accent", 1); entry.parts.bar:SetShown(selected)
    end,
    restore = function(frame, entry, saved)
        restorePoints(frame, saved.points); call(frame, "SetSize", saved.width, saved.height)
        call(frame.bg, "SetAlpha", saved.bgAlpha); restoreAlphas(buttonArt(frame), saved.art)
        restoreFont(fontOf(frame), saved.font)
        if #saved.edge >= 3 then call(frame, "SetBackdropBorderColor", unpack(saved.edge)) end
        entry.parts.bar:Hide()
        local box = squareBoxes[frame]
        if box and box.lines then box.ground:Hide(); showAll(box.lines, false) end
    end,
}
function M.applySegment(frame, opts)
    local result = register("segment", frame, opts)
    local entry = entryOf("segment", frame)
    if entry and not entry.classic and not M.isPreviewActive() then
        -- Capture before refreshButtons paints the ordinary button palette.
        entry.classic = kinds.segment.capture(frame, entry)
    end
    return result
end

repaintSegment = function(frame, state)
    local entry = entryOf("segment", frame)
    if entry and M.isPreviewActive() then
        entry.hovered = state == "hover"
        pcall(sync, frame, entry)
    end
end

-- applyCloseButton(button): text glyph close control with a hover wash.
function M.applyCloseButton(button, opts)
    if type(button) == "table" then pcall(releaseFlatClose, button) end
    local result = register("close", button, opts)
    local entry = entryOf("close", button)
    -- Hover brightens the glyph. HookScript only, on the addon's own close
    -- buttons; the hook does nothing unless preview is active.
    if entry and not entry.hooked and type(button.HookScript) == "function" then
        entry.hooked = true
        for _, event in ipairs({"OnEnter", "OnLeave"}) do
            call(button, "HookScript", event, function()
                entry.hovered = event == "OnEnter"
                if M.isPreviewActive() then pcall(sync, button, entry) end
            end)
        end
    end
    return result
end

-- Only the native 22px title strip is painted; no content anchors change.
function M.findTitleLine(frame)
    if type(frame) ~= "table" and type(frame) ~= "userdata" then return end
    if type(frame.GetRegions) ~= "function" then return end
    for _, region in ipairs({frame:GetRegions()}) do
        if call(region, "GetObjectType") == "Line" then
            -- GetStartPoint returns point, relativeTo, offsetX, offsetY.
            local _, _, _, y = call(region, "GetStartPoint")
            if y == -21 then return region end
        end
    end
end

kinds.titleBand = {
    build = function() return {} end,
    capture = function(_, entry)
        local opts = entry.opts
        local r, g, b = 1, 1, 1
        if type(UnitClass) == "function" and type(GetClassColor) == "function" then
            local _, class = UnitClass("player")
            if class then r, g, b = GetClassColor(class) end
        end
        local low, high = call(opts.titleBg, "GetGradient")
        local line = {call(opts.line, "GetColorTexture")}
        if not line[1] then line = {r, g, b, BG.borderAlpha or 1} end
        -- BG.CreateMainFrame's classic recipe: gradient getters are not
        -- available on every client. Never infer the recipe from preview art.
        return {title = captureFont(opts.title), alpha = call(opts.titleBg, "GetAlpha"),
            low = low or makeColor(r,g,b,.2), high = high or makeColor(r,g,b,0), line = line}
    end,
    preview = function(_, entry)
        local opts = entry.opts
        call(opts.titleBg, "SetColorTexture", M.rgba("sky"))
        call(opts.titleBg, "SetAlpha", 1)
        styleFont(opts.title, "sectionTitle", "text")
        local path = call(opts.title, "GetFont")
        if path then call(opts.title, "SetFont", path, M.fontSize("sectionTitle"), "") end
        call(opts.line, "SetColorTexture", 1, 1, 1, M.overlay("hairline"))
    end,
    restore = function(_, entry, saved)
        local opts = entry.opts
        call(opts.titleBg, "SetTexture", "Interface\\Buttons\\WHITE8x8")
        M.setGradient(opts.titleBg, saved.low, saved.high)
        if saved.alpha then call(opts.titleBg, "SetAlpha", saved.alpha) end
        call(opts.line, "SetColorTexture", unpack(saved.line))
        restoreFont(opts.title, saved.title)
    end,
}

function M.applyTitleBand(frame, opts)
    opts = opts or {}
    opts.line = opts.line or M.findTitleLine(frame)
    if opts.closeButton then M.applyCloseButton(opts.closeButton, {size=18, inset=2}) end
    return register("titleBand", frame, opts)
end

kinds.controlGlyph = {
    build = function() return {} end,
    capture = function(frame)
        return {font=captureFont(fontOf(frame)), vertex={call(call(frame,"GetNormalTexture"),"GetVertexColor")}}
    end,
    preview = function(frame, entry)
        local color = entry.hovered and "text" or "textDim"
        call(fontOf(frame), "SetTextColor", M.rgba(color))
        call(call(frame,"GetNormalTexture"), "SetVertexColor", M.rgba(color))
    end,
    restore = function(frame, _, saved)
        restoreFont(fontOf(frame), saved.font)
        if #saved.vertex >= 3 then call(call(frame,"GetNormalTexture"),"SetVertexColor",unpack(saved.vertex)) end
    end,
}

function M.applyControlGlyph(button) return register("controlGlyph", button) end
function M.setControlGlyphHover(button, hovered)
    local entry = entryOf("controlGlyph", button)
    if entry then entry.hovered = hovered; return pcall(sync, button, entry) end
end

-- findScrollBarFill(bar): the solid fill BG.CreateSrollBarBackdrop anchors
-- from the up button to the down button. A solid colour cannot be read back,
-- so it is identified by its anchor.
function M.findScrollBarFill(bar)
    local found = {}
    if type(bar) ~= "table" or not bar.ScrollUpButton or type(bar.GetRegions) ~= "function" then return found end
    for _, region in ipairs({bar:GetRegions()}) do
        if call(region, "GetObjectType") == "Texture" then
            local _, relativeTo = call(region, "GetPoint", 1)
            if relativeTo == bar.ScrollUpButton then found[#found + 1] = region end
        end
    end
    return found
end

-- applyScrollBar(scrollFrameOrBar): thin muted thumb. Bars without a thumb
-- texture (modern minimal scroll bars) are left untouched and return false.
function M.applyScrollBar(target, opts)
    if type(target) ~= "table" then return false end
    local bar = target
    if type(bar.GetThumbTexture) ~= "function" then
        bar = target.ScrollBar
        if type(bar) ~= "table" then
            local name = call(target, "GetName")
            bar = name and _G[name .. "ScrollBar"]
        end
    end
    if type(bar) ~= "table" or type(bar.GetThumbTexture) ~= "function" then return false end
    if not bar:GetThumbTexture() then return false end
    return register("scroll", bar, opts)
end

-- Auction and settlement surfaces (preview only).
-- tint: recolour an existing solid texture in place; nothing is created.
-- opts.color/opts.alpha pick the preview token. Colour textures restore the
-- caller's classic constant (opts.classic, the same value the surface set);
-- vertex-coloured art (opts.mode = "vertex") restores the captured vertex.
kinds.tint = {
    build = function() return {} end,
    capture = function(frame, entry)
        return {alpha = call(frame, "GetAlpha"),
            vertex = entry.opts.mode == "vertex" and {call(frame, "GetVertexColor")} or nil}
    end,
    preview = function(frame, entry)
        local opts = entry.opts
        if opts.mode == "vertex" then
            call(frame, "SetVertexColor", M.rgba(opts.color or "textMuted", opts.alpha))
        else
            call(frame, "SetColorTexture", M.rgba(opts.color or "white", opts.alpha))
        end
    end,
    restore = function(frame, entry, saved)
        local opts = entry.opts
        if opts.mode == "vertex" then
            if saved.vertex and #saved.vertex >= 3 then call(frame, "SetVertexColor", unpack(saved.vertex)) end
        elseif type(opts.classic) == "table" then
            call(frame, "SetColorTexture", unpack(opts.classic))
        end
        if saved.alpha then call(frame, "SetAlpha", saved.alpha) end
    end,
}
function M.applyTint(texture, opts)
    if type(texture) ~= "table" then return false end
    return register("tint", texture, opts or {})
end

-- input: template edit-box art hidden, square Control ground and hairline,
-- 4px text insets so typed text clears the line. Geometry is unchanged.
-- A focused input shows the gold accent on its hairline; the same four lines
-- are recoloured, so focus costs no extra texture.
local function paintInputEdge(frame, entry)
    local box = squareBoxes[frame]
    if entry.opts.lite or not (box and box.lines) then return end
    for _, tex in ipairs(box.lines) do
        if entry.focused then tex:SetColorTexture(M.rgba("accent", 1))
        else tex:SetColorTexture(M.rgba("white", previewTokens().overlays.hairline)) end
    end
end

kinds.input = {
    build = function(frame, entry)
        -- opts.lite (pooled rows): one ground texture, no hairline box.
        if entry.opts.lite then
            local ground = newTexture(frame, "BACKGROUND", -8)
            ground:SetAllPoints(frame)
            return {ground = ground}
        end
        return {}
    end,
    capture = function(frame, entry)
        return {art = captureAlphas(entry.opts.cover), insets = {call(frame, "GetTextInsets")}}
    end,
    preview = function(frame, entry)
        if entry.parts.ground then
            paint(entry.parts.ground, "control", 1); entry.parts.ground:Show()
        else
            M.applySquareBox(frame, {M.rgba("control")}, {M.rgba("white", previewTokens().overlays.hairline)})
            local box = squareBoxes[frame]
            if box and box.lines then box.ground:Show(); showAll(box.lines, true) end
            paintInputEdge(frame, entry)
        end
        setAlphas(entry.opts.cover, 0)
        local i = entry.saved.insets
        if #i == 4 then call(frame, "SetTextInsets", math.max(i[1], 4), math.max(i[2], 4), i[3], i[4]) end
    end,
    restore = function(frame, entry, saved)
        if entry.parts.ground then entry.parts.ground:Hide() end
        local box = squareBoxes[frame]
        if box and box.lines then box.ground:Hide(); showAll(box.lines, false) end
        restoreAlphas(entry.opts.cover, saved.art)
        if #saved.insets == 4 then call(frame, "SetTextInsets", unpack(saved.insets)) end
    end,
}
function M.applyInput(edit, opts)
    if type(edit) ~= "table" then return false end
    local entry = entryOf("input", edit)
    local cover = entry and entry.opts.cover
    if not cover then
        -- Collected once, before any preview texture exists on the box.
        cover = {}
        for _, region in ipairs({call(edit, "GetRegions")}) do
            -- opts.keep: art the owner wants to stay visible (the search magnifier).
            local kept = type(opts) == "table" and opts.keep or nil
            if call(region, "GetObjectType") == "Texture" and not (kept and kept[region]) then cover[#cover + 1] = region end
        end
    end
    local result = register("input", edit, {cover = cover, lite = type(opts) == "table" and opts.lite or nil})
    local added = entryOf("input", edit)
    if added and not added.lite and not added.opts.lite and not added.hooked then
        added.hooked = true
        for _, event in ipairs({"OnEditFocusGained", "OnEditFocusLost"}) do
            call(edit, "HookScript", event, function()
                added.focused = event == "OnEditFocusGained"
                if M.isPreviewActive() then pcall(paintInputEdge, edit, added) end
            end)
        end
    end
    return result
end

-- ink: preview size and colour for a font string whose text the surface
-- rewrites at runtime. Unlike label it never captures or restores the text.
kinds.ink = {
    build = function() return {} end,
    capture = function(frame) return {font = captureFont(frame)} end,
    preview = function(frame, entry)
        local color = entry.opts.color
        if color == nil then color = "text" end
        styleFont(frame, entry.opts.role or "body", color, entry.opts.plain)
    end,
    restore = function(frame, entry, saved)
        -- Font-only ink never owns the colour, including on a live theme switch.
        local color = entry.opts.color == false and {call(frame, "GetTextColor")} or nil
        restoreFont(frame, saved.font)
        if color and #color >= 3 then call(frame, "SetTextColor", unpack(color)) end
    end,
}
function M.applyInk(region, opts)
    if type(region) ~= "table" then return false end
    return register("ink", region, opts or {})
end

-- rule: one 1px hairline along the bottom edge of a header strip.
kinds.rule = {
    build = function(frame)
        local line = newTexture(frame, "BORDER", 6)
        line:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
        line:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
        line:SetHeight(1)
        return {line = line}
    end,
    capture = function() return {} end,
    preview = function(_, entry)
        paint(entry.parts.line, "white", previewTokens().overlays.hairline); entry.parts.line:Show()
    end,
    restore = function(_, entry) entry.parts.line:Hide() end,
}
function M.applyRule(frame, opts)
    if type(frame) ~= "table" or type(frame.CreateTexture) ~= "function" then return false end
    return register("rule", frame, opts)
end

-- paintSelected(buttons, selectedKey, alpha): preview-only selected state for
-- a { key = button } group. Classic buttons are never touched.
function M.paintSelected(buttons, selectedKey, alpha)
    if type(buttons) ~= "table" or not M.isPreviewActive() then return false end
    for key, button in pairs(buttons) do
        M.setButtonState(button, key == selectedKey and "selected" or "normal", alpha)
    end
    return true
end

-- keepRowHover(row, children): the engine unlights a button row when the
-- pointer moves onto one of its inner buttons. In preview the row's highlight
-- is held while the pointer is anywhere inside it. Each hook is a no-op in
-- classic (and releases a hold left over from a live switch).
function M.keepRowHover(row, children)
    if type(row) ~= "table" or type(row.HookScript) ~= "function" then return false end
    local function sync()
        if M.isPreviewActive() and call(row, "IsMouseOver") then
            call(row, "LockHighlight"); row._bgnHoverHeld = true
        elseif row._bgnHoverHeld then
            call(row, "UnlockHighlight"); row._bgnHoverHeld = nil
        end
    end
    row:HookScript("OnLeave", sync)
    for _, child in ipairs(children or {}) do
        if type(child) == "table" and type(child.HookScript) == "function" then
            child:HookScript("OnEnter", sync)
            child:HookScript("OnLeave", sync)
        end
    end
    return true
end

-- ---------------------------------------------------------------------------
-- Sidebar pass (Polestar 20261206): small shared controls for windows the
-- addon does not draw itself. Every applier is preview-only and reversible,
-- hooks scripts with HookScript / hooksecurefunc only, and creates a fixed
-- handful of textures per control.
-- ---------------------------------------------------------------------------

-- Hover repaint: a no-op unless preview is active. One hook pair per control.
local function hookHover(frame, entry)
    if entry.hoverHooked or type(frame.HookScript) ~= "function" then return end
    entry.hoverHooked = true
    for _, event in ipairs({"OnEnter", "OnLeave"}) do
        call(frame, "HookScript", event, function()
            entry.hovered = event == "OnEnter"
            if M.isPreviewActive() then pcall(sync, frame, entry) end
        end)
    end
end

-- flatClose: native close art hidden, a thin × glyph, a hover wash. Geometry
-- and anchors stay with the owner (unlike the title-band close, which moves
-- itself into the corner), so windows that anchor it top-left keep working.
kinds.flatClose = {
    build = function(frame)
        local parts = { glyph = frame:CreateFontString(nil, "OVERLAY"), hover = newTexture(frame, "HIGHLIGHT") }
        parts.glyph:SetPoint("CENTER", frame, "CENTER", 0, 0)
        parts.hover:SetPoint("CENTER", frame, "CENTER", 0, 0)
        parts.hover:SetSize(20, 20)
        return parts
    end,
    capture = function(frame) return { art = captureAlphas(buttonArt(frame)) } end,
    preview = function(frame, entry)
        local parts = entry.parts
        setAlphas(buttonArt(frame), 0)
        parts.glyph:SetFont(M.fontPath(), M.fontSize("sectionTitle"), "")
        parts.glyph:SetText("×")
        parts.glyph:SetTextColor(M.rgba(entry.hovered and "text" or "textDim"))
        paint(parts.hover, "white", previewTokens().overlays.hover)
        parts.glyph:Show(); parts.hover:Show()
    end,
    restore = function(frame, entry, saved)
        entry.parts.glyph:Hide(); entry.parts.hover:Hide()
        restoreAlphas(buttonArt(frame), saved.art)
    end,
}

function M.applyFlatClose(button)
    if type(button) ~= "table" or type(button.CreateTexture) ~= "function" then return false end
    -- The title-band close owns the frame already; never paint two glyphs.
    if entryOf("close", button) then return false end
    local result = register("flatClose", button)
    local entry = entryOf("flatClose", button)
    if entry then hookHover(button, entry) end
    return result
end

-- A shared title-band close takes over a frame the sidebar skin styled first.
releaseFlatClose = function(button)
    local entry = entryOf("flatClose", button)
    if not entry then return end
    if entry.parts then entry.parts.glyph:Hide(); entry.parts.hover:Hide() end
    if entry.saved then restoreAlphas(buttonArt(button), entry.saved.art); entry.saved = nil end
    entry.broken = true -- never painted again
end

-- flatRadio: native radio art hidden; a 13px square, 1px edge, 5px gold dot
-- when selected. opts.text overrides button.Text; opts.classicColor(on)
-- returns the owner's own label colour so classic is restored from the live
-- selection rather than from a stale snapshot.
kinds.flatRadio = {
    build = function(frame, entry)
        -- opts.box / opts.markSize: larger squares for the 30px check buttons.
        -- Only textures are sized; the button itself is never resized or moved.
        local box = entry.opts.box or 13
        local parts = {
            edge = newTexture(frame, "BACKGROUND", 1), ground = newTexture(frame, "BACKGROUND", 2),
            dot = newTexture(frame, "OVERLAY", 7),
        }
        parts.edge:SetPoint("CENTER", frame, "CENTER", 0, 0); parts.edge:SetSize(box, box)
        parts.ground:SetPoint("CENTER", frame, "CENTER", 0, 0); parts.ground:SetSize(box - 2, box - 2)
        parts.dot:SetPoint("CENTER", frame, "CENTER", 0, 0); parts.dot:SetSize(entry.opts.markSize or 5, entry.opts.markSize or 5)
        return parts
    end,
    capture = function(frame, entry)
        return { art = captureAlphas(buttonArt(frame)), checked = call(call(frame, "GetCheckedTexture"), "GetAlpha"),
            font = (not entry.opts.keepText) and captureFont(entry.opts.text or frame.Text) or nil }
    end,
    preview = function(frame, entry)
        local parts = entry.parts
        local on = call(frame, "GetChecked") and true or false
        setAlphas(buttonArt(frame), 0)
        call(call(frame, "GetCheckedTexture"), "SetAlpha", 0)
        local enabled = call(frame, "IsEnabled") ~= false
        local lit = entry.hovered and enabled
        local fade = enabled and 1 or 0.45
        paint(parts.edge, on and "accent" or (lit and "textDim" or "controlEdge"), fade)
        paint(parts.ground, "control", 1)
        paint(parts.dot, "accent", fade)
        parts.edge:Show(); parts.ground:Show(); parts.dot:SetShown(on)
        local text = entry.opts.text or frame.Text
        -- keepText: the owner colours and sizes its own label; leave it alone.
        if text and not entry.opts.keepText then styleFont(text, "control", on and "text" or "textDim", true) end
    end,
    restore = function(frame, entry, saved)
        showAll(entry.parts, false)
        restoreAlphas(buttonArt(frame), saved.art)
        call(call(frame, "GetCheckedTexture"), "SetAlpha", saved.checked)
        local text = entry.opts.text or frame.Text
        if text and saved.font and saved.font.font[1] then
            text:SetFont(unpack(saved.font.font))
            local on = call(frame, "GetChecked") and true or false
            local classic = type(entry.opts.classicColor) == "function" and {entry.opts.classicColor(on)} or saved.font.color
            if #classic >= 3 then call(text, "SetTextColor", unpack(classic)) end
        end
    end,
}

function M.applyFlatRadio(button, opts)
    if type(button) ~= "table" or type(button.CreateTexture) ~= "function" then return false end
    local result = register("flatRadio", button, opts or {})
    local entry = entryOf("flatRadio", button)
    if entry then
        hookHover(button, entry)
        if not entry.stateHooked then
            entry.stateHooked = true
            local function resync() if M.isPreviewActive() then pcall(sync, button, entry) end end
            call(button, "HookScript", "OnClick", resync)
            if type(hooksecurefunc) == "function" and type(button.SetChecked) == "function" then
                hooksecurefunc(button, "SetChecked", resync)
            end
            -- The owner recolours the labels after SetChecked; repaint after it.
            for _, method in ipairs({"Enable", "Disable", "SetEnabled"}) do
                if type(hooksecurefunc) == "function" and type(button[method]) == "function" then
                    hooksecurefunc(button, method, resync)
                end
            end
            local text = entry.opts.text or button.Text
            if not entry.opts.keepText and type(hooksecurefunc) == "function" and type(text) == "table" and type(text.SetTextColor) == "function" then
                hooksecurefunc(text, "SetTextColor", function()
                    if entry.painting or not M.isPreviewActive() then return end
                    entry.painting = true
                    pcall(sync, button, entry)
                    entry.painting = nil
                end)
            end
        end
    end
    return result
end

-- flatDropdown: the flat .bg box BG.SkinDropDown builds, recoloured with the
-- control surface and a quiet edge (gold on hover); text capped at its own
-- size; arrow muted. The owner's hover hook runs first, ours repaints after.
local function dropDownArrow(frame)
    for _, region in ipairs({call(frame, "GetRegions")}) do
        if call(region, "GetObjectType") == "Texture" then
            local file = call(region, "GetTexture")
            if type(file) == "string" and file:lower():find("arrow", 1, true) then return region end
        end
    end
end

kinds.flatDropdown = {
    build = function(frame) return { arrow = dropDownArrow(frame) } end,
    capture = function(frame, entry)
        local arrow = entry.parts.arrow
        return { font = captureFont(frame.Text), vertex = arrow and {call(arrow, "GetVertexColor")},
            desat = arrow and call(arrow, "GetDesaturated") }
    end,
    preview = function(frame, entry)
        local bg, arrow = frame.bg, entry.parts.arrow
        local disabled = frame.isDisabled
        local hovered = entry.hovered and not disabled
        if bg then
            call(bg, "SetBackdropColor", M.rgba(hovered and "sky" or "control", 0.9))
            if hovered then call(bg, "SetBackdropBorderColor", M.rgba("accent", 1))
            else call(bg, "SetBackdropBorderColor", M.rgba("white", M.overlay("edge"))) end
        end
        local text = frame.Text
        if text and entry.saved.font and entry.saved.font.font[1] then
            local font = entry.saved.font.font
            call(text, "SetFont", M.fontPath(font[1]), math.min(tonumber(font[2]) or M.fontSize("control"), M.fontSize("control")), "")
            call(text, "SetTextColor", M.rgba(disabled and "textMuted" or "text"))
        end
        if arrow then
            call(arrow, "SetDesaturated", true)
            call(arrow, "SetVertexColor", M.rgba(hovered and "accent" or "textMuted"))
        end
    end,
    restore = function(frame, entry, saved)
        local bg, arrow = frame.bg, entry.parts.arrow
        -- BG.SkinDropDown's own rest colours.
        if bg then
            call(bg, "SetBackdropColor", 0, 0, 0, 0.5)
            call(bg, "SetBackdropBorderColor", 0.3, 0.3, 0.3, 1)
        end
        restoreFont(frame.Text, saved.font)
        if arrow then
            call(arrow, "SetDesaturated", saved.desat and true or false)
            if saved.vertex and #saved.vertex >= 3 then call(arrow, "SetVertexColor", unpack(saved.vertex)) end
        end
    end,
}

function M.applyFlatDropdown(dropDown)
    if type(dropDown) ~= "table" or type(dropDown.bg) ~= "table" or not dropDown.Text then return false end
    local result = register("flatDropdown", dropDown)
    local entry = entryOf("flatDropdown", dropDown)
    if entry then hookHover(dropDown, entry) end
    return result
end

-- ring: the selection halo of an icon button (a blurry native glow) becomes a
-- flat gold frame, 2px wider than the 25px icon on each side. Visibility stays
-- with the owner (SetShown on the same texture).
kinds.ring = {
    build = function() return {} end,
    capture = function(frame) return captureTexture(frame) end,
    preview = function(frame, entry)
        local size = entry.opts.size or 29
        call(frame, "SetColorTexture", M.rgba("accent", 1))
        call(frame, "SetSize", size, size)
    end,
    restore = function(frame, _, saved) restoreTexture(frame, saved) end,
}

function M.applyRing(texture, opts)
    if type(texture) ~= "table" or type(texture.SetColorTexture) ~= "function" then return false end
    return register("ring", texture, opts or {})
end

-- mutedArt: a native icon texture desaturated and tinted textMuted (the gear,
-- the red ? placeholder). opts.when(texture) limits it to some contents (a
-- real spec icon keeps its colours); opts.onSetTexture re-evaluates when the
-- owner changes the texture.
kinds.mutedArt = {
    build = function() return {} end,
    capture = function(frame)
        return { vertex = {call(frame, "GetVertexColor")}, desat = call(frame, "GetDesaturated") }
    end,
    preview = function(frame, entry)
        local when = entry.opts.when
        local applies = type(when) ~= "function" or when(frame)
        if applies then
            call(frame, "SetDesaturated", true)
            call(frame, "SetVertexColor", M.rgba("textMuted", 1))
        else
            call(frame, "SetDesaturated", entry.saved.desat and true or false)
            if #entry.saved.vertex >= 3 then call(frame, "SetVertexColor", unpack(entry.saved.vertex)) end
        end
    end,
    restore = function(frame, _, saved)
        call(frame, "SetDesaturated", saved.desat and true or false)
        if #saved.vertex >= 3 then call(frame, "SetVertexColor", unpack(saved.vertex)) end
    end,
}

function M.applyMutedArt(texture, opts)
    if type(texture) ~= "table" or type(texture.SetVertexColor) ~= "function" then return false end
    local result = register("mutedArt", texture, opts or {})
    local entry = entryOf("mutedArt", texture)
    if entry and entry.opts.onSetTexture and not entry.setHooked and type(hooksecurefunc) == "function"
        and type(texture.SetTexture) == "function" then
        entry.setHooked = true
        hooksecurefunc(texture, "SetTexture", function()
            if M.isPreviewActive() then pcall(sync, texture, entry) end
        end)
    end
    return result
end
-- Popup pass ----------------------------------------------------------------
-- flatButton: Blizzard UIPanelButtonTemplate buttons (glossy red art) drawn as
-- a flat control with a hairline edge. Native art is only faded, never
-- replaced; scripts and geometry stay with the owner.
local function panelButtonArt(button)
    local art = buttonArt(button)
    for _, key in ipairs({"Left", "Middle", "Right", "Center"}) do
        if type(button[key]) == "table" then art[key] = button[key] end
    end
    return art
end

kinds.flatButton = {
    build = function() return {} end,
    capture = function(frame)
        return { art = captureAlphas(panelButtonArt(frame)), font = captureFont(fontOf(frame)) }
    end,
    preview = function(frame, entry)
        local enabled = call(frame, "IsEnabled") ~= false
        local lit = entry.hovered and enabled
        setAlphas(panelButtonArt(frame), 0)
        local line = lit and {M.rgba("textDim")} or {M.rgba("white", previewTokens().overlays.edge)}
        M.applySquareBox(frame, {M.rgba(lit and "sky" or "control")}, line)
        local box = squareBoxes[frame]
        if box and box.ground then
            box.ground:Show()
            showAll(box.lines or {}, true)
        end
        styleFont(fontOf(frame), "control", enabled and (lit and "text" or "textDim") or "textMuted", true)
    end,
    restore = function(frame, _, saved)
        local box = squareBoxes[frame]
        if box then
            if box.ground then box.ground:Hide() end
            showAll(box.lines or {}, false)
        end
        restoreAlphas(panelButtonArt(frame), saved.art)
        restoreFont(fontOf(frame), saved.font)
    end,
}

function M.applyFlatButton(button)
    if type(button) ~= "table" or type(button.CreateTexture) ~= "function" then return false end
    local result = register("flatButton", button, {})
    local entry = entryOf("flatButton", button)
    if entry then
        hookHover(button, entry)
        if not entry.stateHooked then
            entry.stateHooked = true
            local function resync() if M.isPreviewActive() then pcall(sync, button, entry) end end
            for _, method in ipairs({"Enable", "Disable", "SetEnabled"}) do
                if type(hooksecurefunc) == "function" and type(button[method]) == "function" then
                    hooksecurefunc(button, method, resync)
                end
            end
        end
    end
    return result
end
-- onRefresh(fn): fn(themeId) runs after every refreshAll, once the appliers
-- have synced. Used by windows that must redraw their own contents.
local refreshListeners = {}

function M.onRefresh(fn)
    if type(fn) ~= "function" then return false end
    refreshListeners[#refreshListeners + 1] = fn
    return true
end

-- refreshAll switches every registered button, text and applier live.
function M.refreshAll(themeId, alpha)
    activeTheme = UITheme.normalize(themeId)
    paintGeneration = paintGeneration + 1
    M.refreshButtons(activeTheme, alpha)
    for _, registry in pairs(registries) do
        for frame, entry in pairs(registry) do pcall(sync, frame, entry) end
    end
    for _, fn in ipairs(refreshListeners) do pcall(fn, activeTheme) end
end

BG.BGNext.UIStyle = M
return M
