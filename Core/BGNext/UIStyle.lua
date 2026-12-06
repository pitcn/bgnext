BG = BG or {}
BG.BGNext = BG.BGNext or {}

local UITheme = BG.BGNext.UITheme
local M = {}
M.BOSS_LABEL_FONT_SIZE = 15
local registeredButtons = setmetatable({}, { __mode = "k" })
local registeredTexts = setmetatable({}, { __mode = "k" })
local registeredUtilityButtons = setmetatable({}, { __mode = "k" })

-- Preview button palettes follow the UITheme surface ladder; gold is the only
-- accent (selected border), cyan is retired.
local palettes = {
    normal = {
        id = "normal", fill = "1C2B47", border = "2E4366", text = "F5B230", alphaLift = 0.14, borderAlpha = 0.95,
    },
    hover = {
        id = "hover", fill = "22345A", border = "3C5580", text = "F2F6FB", alphaLift = 0.32, borderAlpha = 0.95,
    },
    selected = {
        id = "selected", fill = "22345A", border = "F5B230", text = "F2F6FB", alphaLift = 0.30, borderAlpha = 0.95,
    },
    disabled = {
        id = "disabled", fill = "15223A", border = "2E4366", text = "8C99B0", alphaLift = -0.16, borderAlpha = 0.72,
    },
    danger = {
        id = "danger", fill = "2A1018", border = "8F3347", text = "FF8098", alphaLift = 0.20, borderAlpha = 0.88,
    },
    listNormal = {
        id = "listNormal", fill = "15223A", border = "2E4366", text = "BAC6D8", alphaLift = -0.08, borderAlpha = 0.28,
    },
    listSelected = {
        id = "listSelected", fill = "22345A", border = "F5B230", text = "F2F6FB", alphaLift = 0.18, borderAlpha = 0.92,
    },
}

local textColors = {
    brand = "F5B230",
    primary = "F2F6FB",
    secondary = "BAC6D8",
    muted = "8C99B0",
    onAccent = "0A0D14",
    success = "38C878",
    warning = "FF9F5A",
    danger = "FF8098",
}

local function hexRGB(hex)
    return tonumber(hex:sub(1, 2), 16) / 255,
        tonumber(hex:sub(3, 4), 16) / 255,
        tonumber(hex:sub(5, 6), 16) / 255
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

function M.registerUtilityButton(button, previewFont, classicFont)
    if not button then return end
    registeredUtilityButtons[button] = {
        previewFont = previewFont,
        classicFont = classicFont,
    }
end

function M.isPreviewEnabled(root)
    local featureSettings = BG.BGNext.FeatureSettings
    if featureSettings and type(featureSettings.isCurrentEnabled) == "function"
        and not featureSettings.isCurrentEnabled("appearance", BG, root) then return false end
    return type(root) == "table" and type(root.settings) == "table"
        and root.settings.uiTheme == "preview"
end

function M.applyButton(button, state, alpha)
    if not button or not button.bg then return false end
    local palette = M.palette(state)
    local fillR, fillG, fillB = hexRGB(palette.fill)
    local borderR, borderG, borderB = hexRGB(palette.border)
    local textR, textG, textB = hexRGB(palette.text)
    local ok = pcall(function()
        if type(button.bg.SetColorTexture) == "function" then
            button.bg:SetColorTexture(fillR, fillG, fillB, 1)
        end
        if type(button.bg.SetAlpha) == "function" then
            button.bg:SetAlpha(boundedAlpha(alpha, palette.alphaLift))
        end
        if type(button.SetBackdropBorderColor) == "function" then
            button:SetBackdropBorderColor(borderR, borderG, borderB, palette.borderAlpha)
        end
        local font = fontOf(button)
        if font and type(font.SetTextColor) == "function" then
            font:SetTextColor(textR, textG, textB, 1)
        end
        button._BGNextVisualState = palette.id
    end)
    return ok
end

function M.setButtonState(button, state, alpha)
    return M.applyButton(button, state, alpha)
end

function M.registerButton(button)
    if not button then return end
    registeredButtons[button] = true
    button._BGNextVisualState = button._BGNextVisualState or "normal"
end

local function makeColor(r, g, b, a)
    if type(CreateColor) == "function" then return CreateColor(r, g, b, a) end
    return { r = r, g = g, b = b, a = a }
end

local function applyClassicButton(button, alpha)
    if not button or not button.bg then return end
    local enabled = true
    if type(button.IsEnabled) == "function" then
        local ok, value = pcall(button.IsEnabled, button)
        if ok then enabled = value end
    end
    if type(button.bg.SetGradient) == "function" then
        if enabled then
            button.bg:SetGradient("VERTICAL", makeColor(0, 0, 0, 0.7), makeColor(0.3, 0.3, 0.3, 0.7))
        else
            button.bg:SetGradient("VERTICAL", makeColor(0, 0, 0, 0.3), makeColor(0.5, 0.5, 0.5, 0.7))
        end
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
--     1px hairlines; no gradients, masks, texture files, scripts or timers;
--   * nothing is created while classic is active; preview textures are created
--     once per frame on first use and reused on every later switch;
--   * entering preview captures exactly what will be changed; switching back to
--     classic restores that capture and hides the preview textures;
--   * every styled frame sits in a weak registry so refreshAll can switch live.

local registries = {}
local activeTheme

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

function M.fontSize(role)
    return previewTokens().type[role] or previewTokens().type.body
end

function M.space(key)
    return previewTokens().spacing[key]
end

function M.fontPath(fallback)
    return BIAOGE_TEXT_FONT or fallback or STANDARD_TEXT_FONT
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
    if object and type(object[method]) == "function" then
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

local function styleFont(fs, role, colorKey)
    if not fs or type(fs.SetFont) ~= "function" then return end
    local path, _, flags = fs:GetFont()
    fs:SetFont(M.fontPath(path), M.fontSize(role), flags or "")
    call(fs, "SetTextColor", M.rgba(colorKey))
end

local function restoreFont(fs, saved)
    if not saved then return end
    if saved.font[1] then fs:SetFont(unpack(saved.font)) end
    if #saved.color >= 3 then call(fs, "SetTextColor", unpack(saved.color)) end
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

-- Panel / card: square ground + 1px hairlines, optional header band and title.
kinds.panel = {
    build = function(frame, entry)
        local parts = { ground = newTexture(frame, "BACKGROUND", -8) }
        parts.ground:SetAllPoints(frame)
        parts.lines = hairlineBox(frame)
        if entry.opts.header then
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
        paint(parts.ground, opts.surface or "panel", opts.alpha or previewTokens().defaultAlpha)
        parts.ground:Show()
        for _, line in ipairs(parts.lines) do paint(line, "white", hairline); line:Show() end
        if parts.band then
            paint(parts.band, "sky", 1)
            paint(parts.bandLine, "white", hairline)
            parts.band:Show()
            parts.bandLine:Show()
        end
        if saved.fill and saved.fill[1] then
            frame:SetBackdropColor(saved.fill[1], saved.fill[2], saved.fill[3], 0)
        end
        if saved.edge and saved.edge[1] then
            frame:SetBackdropBorderColor(saved.edge[1], saved.edge[2], saved.edge[3], 0)
        end
        setAlphas(opts.cover or {}, 0)
        styleFont(opts.title, opts.titleRole or "windowTitle", "text")
    end,
    restore = function(frame, entry, saved)
        local parts = entry.parts
        parts.ground:Hide()
        showAll(parts.lines, false)
        if parts.band then parts.band:Hide(); parts.bandLine:Hide() end
        if saved.fill and saved.fill[1] then frame:SetBackdropColor(unpack(saved.fill)) end
        if saved.edge and saved.edge[1] then frame:SetBackdropBorderColor(unpack(saved.edge)) end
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
        local parts = {
            hover = buttonLike and newTexture(frame, "HIGHLIGHT") or newTexture(frame, "BACKGROUND", 2),
            wash = newTexture(frame, "BACKGROUND", 1),
            bar = newTexture(frame, "BORDER", 1),
            buttonLike = buttonLike,
        }
        parts.hover:SetAllPoints(frame)
        parts.wash:SetAllPoints(frame)
        parts.bar:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
        parts.bar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
        parts.bar:SetWidth(M.space("accentBar"))
        return parts
    end,
    capture = function() return {} end,
    preview = function(_, entry)
        local parts, overlays = entry.parts, previewTokens().overlays
        if entry.opts.hover == "accent" then
            paint(parts.hover, "accent", 1)
        else
            paint(parts.hover, "white", overlays.hover)
        end
        paint(parts.wash, "white", overlays.selected)
        paint(parts.bar, "accent", 1)
        if parts.buttonLike or entry.hovered then parts.hover:Show() else parts.hover:Hide() end
        if entry.selected then parts.wash:Show(); parts.bar:Show() else parts.wash:Hide(); parts.bar:Hide() end
    end,
    restore = function(_, entry)
        local parts = entry.parts
        parts.hover:Hide(); parts.wash:Hide(); parts.bar:Hide()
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
        frame:SetPoint("TOPRIGHT", call(frame, "GetParent"), "TOPRIGHT", -4, -4)
        frame:SetSize(24, 24)
        setAlphas(buttonArt(frame), 0)
        parts.glyph:SetFont(M.fontPath(), M.fontSize("sectionTitle"), "")
        parts.glyph:SetText("×")
        parts.glyph:SetTextColor(M.rgba("textDim"))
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
    capture = function(frame)
        local thumb = frame:GetThumbTexture()
        return {
            thumb = captureTexture(thumb), thumbAlpha = call(thumb, "GetAlpha"),
            arrows = captureAlphas(arrowButtons(frame)),
        }
    end,
    preview = function(frame, entry)
        local parts, thumb = entry.parts, frame:GetThumbTexture()
        paint(thumb, "textMuted", 1)
        thumb:SetWidth(M.space("scrollTrack"))
        setAlphas(arrowButtons(frame), 0)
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
    end,
}

local function sync(frame, entry)
    local spec = kinds[entry.kind]
    if entry.broken then return end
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
    if opts then entry.opts = opts end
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
    return register("panel", frame, opts)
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

function M.setRowHover(row, hovered)
    local entry = entryOf("row", row)
    if not entry then return false end
    entry.hovered = hovered and true or false
    return (pcall(sync, row, entry))
end

-- applyToggle(checkButton): 36x18 track + knob, gold when checked.
function M.applyToggle(checkButton)
    if type(checkButton) ~= "table" or type(checkButton.GetCheckedTexture) ~= "function" then return false end
    return register("toggle", checkButton)
end

-- applyCloseButton(button): text glyph close control with a hover wash.
function M.applyCloseButton(button)
    return register("close", button)
end

-- applyScrollBar(scrollFrameOrBar): thin muted thumb. Bars without a thumb
-- texture (modern minimal scroll bars) are left untouched and return false.
function M.applyScrollBar(target)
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
    return register("scroll", bar)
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
    M.refreshButtons(activeTheme, alpha)
    for _, registry in pairs(registries) do
        for frame, entry in pairs(registry) do pcall(sync, frame, entry) end
    end
    for _, fn in ipairs(refreshListeners) do pcall(fn, activeTheme) end
end

BG.BGNext.UIStyle = M
return M
