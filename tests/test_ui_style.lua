return function(test)
    BG = { BGNext = {} }
    BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
    local Style = dofile("Core/BGNext/UIStyle.lua")

    local function read(path)
        local file = assert(io.open(path, "rb"))
        local source = file:read("*a")
        file:close()
        return source
    end

    local selected = Style.palette("selected")
    test.eq(selected.fill, "22345A", "selected fill is the lifted sky surface")
    test.eq(selected.border, "F5B230", "selected border is the gold accent")
    test.eq(selected.text, "F2F6FB", "selected primary text")
    test.eq(Style.palette("normal").fill, "1C2B47", "normal fill is the control surface")
    test.eq(Style.palette("normal").text, "F5B230", "normal buttons keep the legacy gold label")
    test.eq(Style.palette("disabled").text, "7D8AA3", "disabled text is dimmed")
    test.eq(Style.palette("future").id, "normal", "unknown state is normal")
    test.eq(Style.objectBudget(), 4, "price decoration budget is bounded")
    test.eq(Style.textColor("brand"), "F5B230", "brand text is gold")
    test.eq(Style.textColor("primary"), "F2F6FB", "primary text is neutral")
    test.eq(Style.textColor("secondary"), "BAC6D8", "secondary text stays readable over the game world")
    test.eq(Style.textColor("muted"), "9AA7BD", "muted text role")
    test.eq(Style.textColor("onAccent"), "0A0D14", "text on gold is near-black")
    test.eq(Style.textColor("success"), "38C878", "success text role")
    test.eq(Style.textColor("warning"), "FF9F5A", "warning text role")
    test.eq(Style.BOSS_LABEL_FONT_SIZE, 15, "boss labels keep the readable baseline size")
    test.eq(Style.textColor("danger"), "FF8098", "danger text is restrained pink")
    test.eq(Style.textColor("unknown"), "F2F6FB", "unknown text role is primary")
    test.eq(Style.palette("listNormal").borderAlpha < Style.palette("normal").borderAlpha, true,
        "ordinary list rows have a quieter border")
    test.eq(Style.palette("listSelected").border, "F5B230", "selected list row uses the gold accent")
    for _, state in ipairs({ "normal", "hover", "selected", "disabled", "danger", "listNormal", "listSelected" }) do
        local p = Style.palette(state)
        test.eq(p.fill ~= "00E6FF" and p.border ~= "00E6FF" and p.text ~= "00E6FF", true,
            state .. " palette no longer uses retired cyan")
    end

    local function fakeButton(enabled)
        local font = { color = {} }
        function font:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
        local bg = { color = {}, alpha = 1 }
        function bg:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
        function bg:SetAlpha(alpha) self.alpha = alpha end
        local button = { bg = bg, enabled = enabled ~= false, border = {} }
        function button:SetBackdropBorderColor(r, g, b, a) self.border = { r, g, b, a } end
        function button:GetFontString() return font end
        function button:IsEnabled() return self.enabled end
        return button, bg, font
    end

    local button, bg, font = fakeButton(true)
    for _, state in ipairs({ "normal", "hover", "selected", "disabled", "danger", "listNormal", "listSelected" }) do
        test.eq(Style.applyButton(button, state, 0.58), true, state .. " applies")
        local palette = Style.palette(state)
        test.eq(button._BGNextVisualState, state, state .. " records logical state")
        test.eq(bg.alpha, math.min(1, 0.58 + palette.alphaLift), state .. " applies bounded alpha")
        test.eq(button.border[4], palette.borderAlpha, state .. " sets the intended border emphasis")
        test.eq(#font.color, 4, state .. " sets a text color")
    end

    test.eq(Style.setButtonState(button, "selected", 0.58), true, "setButtonState applies")
    local firstColor = table.concat(bg.color, ",") .. ":" .. table.concat(button.border, ",")
    test.eq(Style.setButtonState(button, "selected", 0.58), true, "repeat selected applies")
    test.eq(table.concat(bg.color, ",") .. ":" .. table.concat(button.border, ","), firstColor,
        "repeat selected is idempotent")

    test.eq(Style.isPreviewEnabled({ settings = { uiTheme = "preview" } }), true,
        "preview preference is recognized")
    test.eq(Style.isPreviewEnabled({ settings = { uiTheme = "classic" } }), false,
        "classic preference is recognized")
    test.eq(Style.isPreviewEnabled({ settings = {} }), true,
        "missing preference is preview")
    test.eq(Style.isPreviewEnabled({}), true, "no settings table is preview")

    local label = { color = {} }
    function label:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
    Style.registerText(label, "secondary", "00FF00")
    Style.refreshButtons("preview", 0.58)
    test.eq(label.color[3] > label.color[1], true, "preview refresh applies semantic text")
    Style.refreshButtons("classic", 0.58)
    test.eq(label.color[1], 0, "classic refresh restores text red")
    test.eq(label.color[2], 1, "classic refresh restores text green")
    test.eq(label.color[3], 0, "classic refresh restores text blue")

    local previewFont, classicFont = {}, {}
    local utility = {}
    function utility:SetNormalFontObject(value) self.normalFont = value end
    Style.registerUtilityButton(utility, previewFont, classicFont)
    Style.refreshButtons("preview", 0.58)
    test.eq(utility.normalFont, previewFont, "preview refresh applies utility font")
    Style.refreshButtons("classic", 0.58)
    test.eq(utility.normalFont, classicFont, "classic refresh restores utility font")

    -- Preview buttons use the 13px control size without an outline; classic keeps
    -- the native font, and a button never grows past its own classic size.
    BIAOGE_TEXT_FONT = "Fonts\\BGN.TTF"
    local function fontButton(size, flags)
        local b, _, f = fakeButton(true)
        f.fontData = { "Fonts\\BGN.TTF", size, flags }
        function f:GetFont() return unpack(self.fontData) end
        function f:SetFont(path, s, fl) self.fontData = { path, s, fl } end
        Style.registerButton(b)
        return b, f
    end
    local big, bigFont = fontButton(15, "OUTLINE")
    Style.refreshButtons("classic", 0.58)
    test.eq(table.concat(bigFont.fontData, "|"), "Fonts\\BGN.TTF|15|OUTLINE", "classic leaves the native button font")
    Style.applyButton(big, "normal", 0.58)
    test.eq(bigFont.fontData[2], 13, "preview button font is the 13px control size")
    test.eq(bigFont.fontData[3], "", "preview button font has no outline")
    Style.applyButton(big, "hover", 0.58)
    test.eq(bigFont.fontData[2], 13, "hover keeps the control size")
    Style.refreshButtons("classic", 0.58)
    test.eq(table.concat(bigFont.fontData, "|"), "Fonts\\BGN.TTF|15|OUTLINE", "classic restores the native button font")
    local small, smallFont = fontButton(11, "OUTLINE")
    Style.applyButton(small, "normal", 0.58)
    test.eq(smallFont.fontData[2], 11, "a small button never grows in preview")
    Style.refreshButtons("classic", 0.58)
    test.eq(table.concat(smallFont.fontData, "|"), "Fonts\\BGN.TTF|11|OUTLINE", "classic restores the small button font")
    Style.applyButton(big, "normal", 0.58)
    bigFont:SetFont("Fonts\\BGN.TTF", 12, "OUTLINE")
    Style.applyButton(big, "normal", 0.58)
    test.eq(bigFont.fontData[2], 12, "an owner font change in preview is respected")
    Style.refreshButtons("classic", 0.58)
    test.eq(table.concat(bigFont.fontData, "|"), "Fonts\\BGN.TTF|12|OUTLINE", "classic restores the owner's latest font")

    local source = read("Core/BGNext/UIStyle.lua")
    local marker = source:find("-- BGNext shared appliers", 1, true)
    test.eq(marker ~= nil, true, "shared appliers live in a marked section of UIStyle")
    -- The ledger-facing part (palettes, buttons, refresh) never touches geometry.
    local ledgerPart = source:sub(1, (marker or #source + 1) - 1)
    for _, token in ipairs({ "SetPoint", "SetSize", "SetWidth", "SetHeight" }) do
        test.eq(ledgerPart:find(token, 1, true), nil, "ledger style section forbids " .. token)
    end
    -- Event hooks drive options controls; no new scripts, timers, reparenting, messaging,
    -- masks or texture files (solid colours only).
    for _, token in ipairs({
        "SetParent", "SetScript", "OnUpdate", "C_Timer",
        "SendAddonMessage", "SendChatMessage", "BiaoGe.BGNext.settings =",
        "SetMask", ".tga", ".blp", "SetRotation",
    }) do
        test.eq(source:find(token, 1, true), nil, "style source forbids " .. token)
    end
    -- The only mask allowed is the toggle's: the shipped circle mask file (already used by
    -- Core/function1.lua), attached to solid-colour textures.
    local _, maskCalls = source:gsub("AddMaskTexture%(", "")
    test.eq(maskCalls, 1, "exactly one AddMaskTexture call (the round toggle pieces)")
    test.eq(source:find('"Interface/CharacterFrame/TempPortraitAlphaMaskSmall"', 1, true) ~= nil, true,
        "the toggle uses the shipped circle mask file")
    local applierPart = source:sub(marker or #source)
    local _, gradientCalls = applierPart:gsub('M%.setGradient%(opts%.titleBg', "")
    test.eq(gradientCalls, 1, "only classic title restoration uses a gradient")
    test.eq(applierPart:gsub('M%.setGradient%(opts%.titleBg', ""):find("SetGradient", 1, true), nil,
        "preview appliers never use gradients")
    test.eq(applierPart:find("SetBackdrop(", 1, true), nil,
        "shared appliers only recolour an existing backdrop, never replace it")
    test.eq(applierPart:find("SetColorTexture", 1, true) ~= nil, true, "shared appliers paint solid colours")

    local helpers = read("Core/function2.lua")
    local main = read("Core/BiaoGe.lua")
    test.eq(helpers:find("UIStyle.registerButton(bt)", 1, true) ~= nil, true,
        "shared button factory registers buttons")
    test.eq(helpers:find('UIStyle.setButtonState(bt, "hover"', 1, true) ~= nil, true,
        "shared button hover uses BGNext state")
    test.eq(helpers:find("bt._BGNextVisualState", 1, true) ~= nil, true,
        "shared button leave restores its logical state")
    test.eq(helpers:find("bt.bg:SetGradient", 1, true) ~= nil, true,
        "shared button keeps classic gradient fallback")
    test.eq(helpers:find('t:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")', 1, true) ~= nil, true,
        "ordinary shared buttons use the readable 15px size")
    test.eq(main:find("UIStyle.applyNavigationTab", 1, true) ~= nil, true,
        "module navigation delegates preview colors")
    test.eq(main:find('"selected"', 1, true) ~= nil, true,
        "module navigation declares selected state")
    test.eq(main:find('"normal"', 1, true) ~= nil, true,
        "module navigation declares inactive state")
    test.eq(main:find('UIStyle.applyText(t, "secondary")', 1, true) ~= nil, true,
        "top utility text uses the modern secondary hierarchy")
    test.eq(main:find('UIStyle.applyText(t, "primary")', 1, true) ~= nil, true,
        "top utility hover uses primary text")
    test.eq(main:find("UIStyle.registerUtilityButton", 1, true) ~= nil, true,
        "top utility buttons participate in live theme refresh")

    local ledger = read("Core/FBUI/FBUIfunction.lua")
    test.eq(ledger:find("UIStyle.applyText", 1, true) ~= nil, true,
        "ledger boss labels delegate preview semantic colour")
    test.eq(ledger:find("bossLabelRole", 1, true) ~= nil, true,
        "ledger boss labels classify structural roles")
    test.eq(ledger:find("UIStyle.BOSS_LABEL_FONT_SIZE", 1, true) ~= nil, true,
        "ledger boss labels use the shared readable font size")

    -- Regressions from the phase-2 review: live text and solid native lines.
    local function fakeText(text)
        local fs = { text = text, font = { "Fonts\\X.ttf", 13, "OUTLINE" }, color = { 1, 1, 1, 1 } }
        function fs:GetText() return self.text end
        function fs:SetText(value) self.text = value end
        function fs:GetFont() return unpack(self.font) end
        function fs:SetFont(a, b, c) self.font = { a, b, c } end
        function fs:GetTextColor() return unpack(self.color) end
        function fs:SetTextColor(r, g, b, a) self.color = { r, g, b, a } end
        return fs
    end
    local counter = fakeText("1 / 100")
    Style.applyLabel(counter, { role = "caption", color = "textDim" })
    Style.refreshAll("preview")
    counter:SetText("2 / 100")
    Style.refreshAll("classic")
    test.eq(counter.text, "2 / 100", "switching back keeps a counter updated during preview")
    test.eq(counter.font[2], 13, "switching back restores the classic font size")

    local overlays = {}
    local parent = {}
    function parent:CreateLine()
        local line = { shown = true, points = {} }
        function line:SetStartPoint(...) self.points.start = { ... } end
        function line:SetEndPoint(...) self.points.finish = { ... } end
        function line:SetColorTexture(...) self.color = { ... } end
        function line:SetThickness(value) self.thickness = value end
        function line:Show() self.shown = true end
        function line:Hide() self.shown = false end
        function line:SetShown(value) self.shown = value and true or false end
        overlays[#overlays + 1] = line
        return line
    end
    local native = { alpha = 1, colorCalls = 0 }
    function native:GetParent() return parent end
    function native:GetObjectType() return "Line" end
    function native:GetStartPoint() return "TOPLEFT", parent, 5, -40 end
    function native:GetEndPoint() return "TOPLEFT", parent, 600, -40 end
    function native:GetAlpha() return self.alpha end
    function native:SetAlpha(value) self.alpha = value end
    function native:IsShown() return true end
    function native:SetColorTexture() self.colorCalls = self.colorCalls + 1 end
    function native:SetTexture() self.colorCalls = self.colorCalls + 1 end
    Style.applyHairline(native)
    Style.refreshAll("preview")
    test.eq(native.alpha, 0, "preview hides the native solid line")
    test.eq(overlays[1] and overlays[1].shown, true, "preview draws its own hairline")
    test.eq(overlays[1].points.start[4], -40, "hairline follows the native endpoints")
    Style.refreshAll("classic")
    test.eq(native.alpha, 1, "classic shows the native line again")
    test.eq(native.colorCalls, 0, "the native solid colour is never overwritten")
    test.eq(overlays[1].shown, false, "classic hides the preview hairline")
    Style.refreshAll("preview"); Style.refreshAll("classic")
    test.eq(#overlays, 1, "repeated switches reuse one hairline")
    -- Consistency lint: white-overlay alphas come from the overlay tokens.
    for _, path in ipairs({ "Core/BGNext/UIStyle.lua", "Core/BGNext/LegacyLedgerSkin.lua", "Core/BGNext/OwnCharactersUI.lua" }) do
        local source = read(path)
        test.eq(source:find('"white", 0%.%d'), nil, path .. " uses overlay tokens, not literal white alphas")
    end
    test.eq(Style.overlay("hairline"), 0.10, "hairline overlay token")
    test.eq(Style.overlay("hover"), 0.06, "hover overlay token")
    test.eq(Style.overlay("unknown"), 0.10, "unknown overlay falls back to hairline")

    BG = nil
end