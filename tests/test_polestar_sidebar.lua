-- Auction-log sidebar and shared small controls, preview theme (Polestar sidebar
-- pass 20261206): close buttons, radios, check, search box, dropdowns, selection
-- rings and placeholder icons are flat; classic is restored exactly, toggling
-- never grows anything, and no script of the owner is replaced.
return function(test)
    local mock = dofile("tests/options_skin_mock.lua")()
    BG = { BGNext = { DB = { settings = { uiTheme = "classic" } } }, options = {} }
    BiaoGe = { options = { alpha = 0.8 }, BGNext = BG.BGNext.DB }
    local savedFont = BIAOGE_TEXT_FONT
    BIAOGE_TEXT_FONT = "Fonts\\BG.TTF"
    local Theme = dofile("Core/BGNext/UITheme.lua")
    local Style = dofile("Core/BGNext/UIStyle.lua")
    hooksecurefunc = function(object, method, fn)
        local old = object[method]
        object[method] = function(...) local result = old(...); fn(...); return result end
    end
    local function near(x, y) return math.abs((x or 9) - y) < 0.002 end
    local function sameColor(color, key)
        local r, g, b = Style.rgba(key, 1)
        return color ~= nil and near(color[1], r) and near(color[2], g) and near(color[3], b)
    end
    local function texture(parent, file)
        local t = mock.texture("ARTWORK"); t.objectType = "Texture"; t.desat = false; if file then t:SetTexture(file) end
        function t:SetDesaturated(v) self.desat = v and true or false end
        function t:GetDesaturated() return self.desat or false end
        return t
    end
    local function label(text, size, flags)
        local fs = mock.font(); fs.objectType = "FontString"
        fs.font = { "Fonts\\BG.TTF", size or 15, flags or "OUTLINE" }; fs.color = { 1, 0.82, 0, 1 }
        fs:SetText(text or "")
        return fs
    end

    -- ---- the sidebar, built the way AuctionLog.lua builds it -------------
    local calls = { radio = 0, close = 0, check = 0, drop = 0 }
    local sidebar = mock.frame({ backdrop = true }); sidebar:SetSize(220, 500)
    BG.auctionLogFrame = sidebar
    BG.MainFrame = mock.frame({ backdrop = true })
    local function closeButton(owner)
        local b = mock.frame({ button = true }); b.parent = owner; b:SetSize(32, 32)
        b:SetPoint("TOPLEFT", owner, "TOPLEFT", -5, 0)
        b.normal:SetTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
        b.scripts.OnClick = function() calls.close = calls.close + 1 end
        owner.CloseButton = b
        owner.children[#owner.children + 1] = b
        return b
    end
    local close = closeButton(sidebar)
    BG.CreateCloseButton = function(owner) return closeButton(owner) end
    local group = mock.frame(); group.parent = sidebar; group:SetSize(1, 1)
    local radios = {}
    for index = 1, 3 do
        local r = mock.frame({ button = true, check = true }); r.parent = group; r:SetSize(15, 15)
        r:SetPoint("LEFT", group, "LEFT", (index - 1) * 48, 0)
        r.Text = label("opt" .. index, 15, "OUTLINE")
        r.Text:SetTextColor(1, 0.82, 0)
        r.normal:SetTexture("Interface\\Buttons\\UI-RadioButton")
        r.highlight:SetTexture("Interface\\Buttons\\UI-RadioButton-Highlight")
        r.checked:SetTexture("Interface\\Buttons\\UI-RadioButton-Check")
        r:SetChecked(false)
        radios[index] = r
    end
    radios[1]:SetChecked(true); radios[1].Text:SetTextColor(0, 1, 0)
    local function radioClick(self)
        calls.radio = calls.radio + 1
        for _, r in ipairs(radios) do
            r:SetChecked(r == self)
            if r == self then r.Text:SetTextColor(0, 1, 0) else r.Text:SetTextColor(1, 0.82, 0) end
        end
    end
    for _, r in ipairs(radios) do r.scripts.OnClick = radioClick end
    group.children = radios
    local autoCheck = mock.frame({ button = true, check = true }); autoCheck.parent = sidebar; autoCheck:SetSize(30, 30)
    autoCheck:SetPoint("BOTTOMLEFT", sidebar, "BOTTOMLEFT", 4, 40)
    autoCheck.Text = label("auto", 15, "OUTLINE"); autoCheck.Text:SetTextColor(1, 0.82, 0)
    autoCheck.scripts.OnClick = function() calls.check = calls.check + 1 end
    local edit = mock.frame(); edit.parent = sidebar; edit.objectType = "EditBox"; edit:SetSize(200, 22)
    local editArt = {}
    for index = 1, 3 do editArt[index] = texture(edit, "Interface\\Common\\Search-Border" .. index) end
    edit.searchIcon = texture(edit, "Interface\\Common\\UI-Searchbox-Icon")
    edit.regions = { editArt[1], editArt[2], editArt[3], edit.searchIcon }
    sidebar.serachEdit = edit
    sidebar.notText = label("没有自动拍卖记录。", 15, "OUTLINE"); sidebar.notText:SetTextColor(1, 0, 0)
    sidebar.sumText = label("合计收入：1", 15, "OUTLINE"); sidebar.sumText:SetTextColor(1, 1, 1)
    sidebar.children = { close, group, autoCheck, edit }

    -- A dropdown after BG.SkinDropDown: flat .bg box, arrow texture, text.
    local function dropDown(parent)
        local dd = mock.frame(); dd.parent = parent
        dd.bg = mock.frame({ backdrop = true }); dd.bg.bdColor = { 0, 0, 0, 0.5 }; dd.bg.bdBorder = { 0.3, 0.3, 0.3, 1 }
        dd.Text = label("团队", 12, "")
        dd.Button = mock.frame({ button = true }); dd.Left = mock.frame()
        dd.arrow = texture(dd, "Interface/AddOns/BGNext/Media/textures/arrow.tga")
        dd.regions = { dd.arrow }
        dd.scripts.OnEnter = function() dd.bg:SetBackdropColor(0.2, 0.4, 0.9, 0.3); dd.bg:SetBackdropBorderColor(0.2, 0.4, 0.9, 1) end
        dd.scripts.OnLeave = function() dd.bg:SetBackdropColor(0, 0, 0, 0.5); dd.bg:SetBackdropBorderColor(0.3, 0.3, 0.3, 1) end
        return dd
    end
    BG.SkinDropDown = function() end
    local channel = dropDown(BG.MainFrame)
    BG.MainFrame.children = { channel }
    local lateWindow = mock.frame({ backdrop = true })
    lateWindow.children = {}

    -- selection ring and placeholder icon of the equipment-filter shortcuts
    local ring = texture(nil, "Interface/ChatFrame/UI-ChatIcon-BlinkHilight")
    ring:SetSize(40, 40); ring:SetPoint("CENTER"); ring:SetVertexColor(1, 1, 1, 1)
    local placeholder = texture(nil, "Interface\\Icons\\INV_Misc_QuestionMark")
    local specIcon = texture(nil, "Interface\\Icons\\Spell_Nature_Lightning")
    local function isPlaceholder(tex)
        local file = tex:GetTexture()
        return type(file) == "string" and file:lower():find("questionmark", 1, true) ~= nil
    end

    local classicCounts
    local function snapshot()
        local out = {}
        local function add(...) for i = 1, select("#", ...) do out[#out + 1] = tostring((select(i, ...))) end end
        local function frameState(f)
            add(f:GetWidth(), f:GetHeight(), f:GetAlpha())
            for _, p in ipairs(f.points) do add(unpack(p, 1, 5)) end
            if f.GetNormalTexture then add(f.normal:GetAlpha(), f.pushed:GetAlpha(), f.highlight:GetAlpha(), f.disabled:GetAlpha()) end
            if f.GetCheckedTexture then add(f.checked:GetAlpha()) end
        end
        frameState(close)
        for _, r in ipairs(radios) do
            frameState(r); add(r.Text:GetFont()); add(r.Text:GetTextColor()); add(r:GetChecked())
        end
        frameState(autoCheck); add(autoCheck.Text:GetFont()); add(autoCheck.Text:GetTextColor())
        for _, t in ipairs(editArt) do add(t:GetAlpha()) end
        add(edit.searchIcon:GetAlpha(), edit.searchIcon.desat); add(edit.searchIcon:GetVertexColor())
        add(sidebar.notText:GetFont()); add(sidebar.notText:GetTextColor())
        add(sidebar.sumText:GetFont()); add(sidebar.sumText:GetTextColor())
        add(channel.bg:GetBackdropColor()); add(channel.bg:GetBackdropBorderColor()); add(channel.Text:GetFont())
        add(channel.Text:GetTextColor()); add(channel.arrow:GetVertexColor()); add(channel.arrow.desat)
        add(ring:GetTexture(), ring:GetWidth(), ring:GetHeight()); add(ring:GetVertexColor()); add(unpack(ring.points[1]))
        add(placeholder.desat); add(placeholder:GetVertexColor()); add(specIcon.desat); add(specIcon:GetVertexColor())
        return table.concat(out, ",")
    end
    local function counts()
        local n = 0
        for _, f in ipairs({ close, autoCheck, edit, channel, channel.bg, sidebar }) do n = n + #f.textures + #f.fonts end
        for _, r in ipairs(radios) do n = n + #r.textures + #r.fonts end
        return n
    end

    -- ---- load the skin (UIStyle may not even be asked yet) ----------------
    local initFns, init2Fns = {}, {}
    BG.Init = function(fn) initFns[#initFns + 1] = fn end
    BG.Init2 = function(fn) init2Fns[#init2Fns + 1] = fn end
    local Skin = dofile("Core/BGNext/SidebarSkin.lua")
    test.eq(type(Skin) == "table" and type(Skin.skinPass) == "function", true, "SidebarSkin exposes skinPass")
    test.eq(#initFns, 1, "SidebarSkin registers exactly one init callback")
    for _, fn in ipairs(initFns) do fn() end
    for _, fn in ipairs(init2Fns) do fn() end
    Skin.skinPass()
    -- Hooked upstream functions keep working and a window created later is skinned too.
    local lateClose = BG.CreateCloseButton(lateWindow)
    BG.SkinDropDown(channel)
    local lateDrop = dropDown(lateWindow); lateWindow.children[#lateWindow.children + 1] = lateDrop
    BG.MainFrame.children[#BG.MainFrame.children + 1] = lateWindow
    Skin.skinPass()
    Style.applyRing(ring)
    Style.applyMutedArt(placeholder, { when = isPlaceholder, onSetTexture = true })
    Style.applyMutedArt(specIcon, { when = isPlaceholder, onSetTexture = true })

    test.eq(counts(), 0, "classic creates no preview textures or fonts on the sidebar widgets")
    local classic = snapshot()

    -- ---- preview ----------------------------------------------------------
    BG.BGNext.DB.settings.uiTheme = "preview"
    Style.refreshAll("preview", 0.8)

    -- no old Blizzard art is visible on any restyled widget
    for _, b in ipairs({ close, lateClose }) do
        test.eq(b.normal:GetAlpha() + b.pushed:GetAlpha() + b.highlight:GetAlpha() + b.disabled:GetAlpha(), 0,
            "close button native art is hidden")
    end
    for _, r in ipairs(radios) do
        test.eq(r.normal:GetAlpha() + r.pushed:GetAlpha() + r.highlight:GetAlpha() + r.disabled:GetAlpha(), 0, "radio native art hidden")
        test.eq(r.checked:GetAlpha(), 0, "radio native check mark hidden")
        test.eq(select(3, r.Text:GetFont()), "", "radio label has no outline")
        test.eq(select(2, r.Text:GetFont()) <= 13, true, "radio label never larger than 13")
        test.eq(r:GetWidth() .. "x" .. r:GetHeight(), "15x15", "radio keeps its size")
    end
    test.eq(autoCheck.normal:GetAlpha() + autoCheck.pushed:GetAlpha() + autoCheck.highlight:GetAlpha(), 0, "check native art hidden")
    test.eq(autoCheck.checked:GetAlpha(), 0, "check native yellow tick hidden")
    test.eq(autoCheck:GetHeight(), 18, "sidebar check becomes the shared capsule toggle")
    test.eq(select(3, autoCheck.Text:GetFont()), "", "check label has no outline")
    for _, t in ipairs(editArt) do test.eq(t:GetAlpha(), 0, "search box native border art hidden") end
    test.eq(edit.searchIcon:GetAlpha() > 0, true, "search magnifier stays")
    test.eq(edit.searchIcon.desat, true, "search magnifier is muted")

    -- close glyph and hover
    local function glyphOf(b) for _, fs in ipairs(b.fonts) do if fs.text == "×" then return fs end end end
    local glyph = glyphOf(close)
    test.eq(glyph ~= nil and glyph.shown, true, "close shows a × glyph")
    test.eq(sameColor(glyph.color, "textDim"), true, "close glyph is dim at rest")
    close.scripts.OnEnter()
    test.eq(sameColor(glyph.color, "text"), true, "close glyph brightens on hover")
    close.scripts.OnLeave()
    test.eq(sameColor(glyph.color, "textDim"), true, "close glyph dims on leave")
    test.eq(close.points[1][2], sidebar, "close keeps its owner's anchor")
    test.eq(close.points[1][1] .. close.points[1][4], "TOPLEFT-5", "close is not moved")
    test.eq(glyphOf(lateClose) ~= nil and glyphOf(lateClose).shown, true, "a window created after the skin is covered too")

    -- radios: 1px square, gold dot when selected, label colours follow the selection
    local function dotOf(r) for _, t in ipairs(r.textures) do if t.dot then return t end end end
    local function shownBoxes(r)
        local n = 0
        for _, t in ipairs(r.textures) do if t:IsShown() then n = n + 1 end end
        return n
    end
    test.eq(shownBoxes(radios[1]), 3, "selected radio: edge, ground and dot")
    test.eq(shownBoxes(radios[2]), 2, "unselected radio: edge and ground only")
    test.eq(sameColor(radios[1].textures[1].color, "accent"), true, "selected radio has a gold edge")
    test.eq(sameColor(radios[2].textures[1].color, "controlEdge"), true, "unselected radio has a quiet edge")
    test.eq(sameColor(radios[1].textures[3].color, "accent"), true, "selected radio has a gold dot")
    test.eq(sameColor(radios[1].Text.color, "text"), true, "selected label is bright")
    test.eq(sameColor(radios[2].Text.color, "textDim"), true, "other labels are dim")
    radios[2].scripts.OnClick(radios[2])
    test.eq(calls.radio, 1, "the owner's OnClick still runs")
    test.eq(shownBoxes(radios[2]), 3, "clicked radio gains the dot")
    test.eq(shownBoxes(radios[1]), 2, "previous radio loses the dot")
    test.eq(sameColor(radios[2].Text.color, "text"), true, "clicked label is bright")
    test.eq(sameColor(radios[1].Text.color, "textDim"), true, "previous label is dim again")
    radios[3].scripts.OnEnter()
    test.eq(sameColor(radios[3].textures[1].color, "textDim"), true, "hover lifts an unselected radio edge")
    radios[3].scripts.OnLeave()

    -- empty-state text is muted, never red; sum text is plain
    test.eq(sameColor(sidebar.notText.color, "textMuted"), true, "empty state is muted")
    test.eq(sameColor(sidebar.notText.color, "danger"), false, "empty state is not the danger colour")
    test.eq(select(3, sidebar.notText:GetFont()), "", "empty state has no outline")
    test.eq(select(2, sidebar.notText:GetFont()) <= 13, true, "empty state is at most 13")
    test.eq(sameColor(sidebar.sumText.color, "text"), true, "sum text uses the primary text colour")
    test.eq(sidebar.sumText.text, "合计收入：1", "sum text content is untouched")

    -- dropdown
    test.eq(sameColor({ channel.bg:GetBackdropBorderColor() }, "accent"), false, "dropdown rests with a quiet edge")
    test.eq(sameColor({ channel.bg:GetBackdropColor() }, "control"), true, "dropdown ground is the control surface")
    test.eq(select(3, channel.Text:GetFont()), "", "dropdown text has no outline")
    test.eq(select(2, channel.Text:GetFont()) <= 12, true, "dropdown text never larger than before")
    test.eq(sameColor(channel.Text.color, "text"), true, "dropdown text is primary")
    test.eq(channel.arrow.desat, true, "dropdown arrow is muted")
    channel.scripts.OnEnter()
    test.eq(sameColor({ channel.bg:GetBackdropBorderColor() }, "accent"), true, "hover turns the dropdown edge gold over the owner's colour")
    channel.scripts.OnLeave()
    test.eq(sameColor({ channel.bg:GetBackdropBorderColor() }, "accent"), false, "leave removes the gold edge")
    test.eq(sameColor({ lateDrop.bg:GetBackdropColor() }, "control"), true, "a dropdown found by the scan is flat too")

    -- selection ring and placeholder
    test.eq(ring.file, nil, "ring is a flat colour in preview")
    test.eq(sameColor(ring.color, "accent"), true, "ring is gold")
    test.eq(ring:GetWidth(), 29, "ring is a thin 2px frame around a 25px button")
    test.eq(placeholder.desat, true, "the red ? placeholder is muted")
    test.eq(sameColor({ placeholder:GetVertexColor() }, "textMuted"), true, "placeholder tint is muted")
    test.eq(specIcon.desat, false, "a real spec icon keeps its colours")
    placeholder:SetTexture("Interface\\Icons\\Spell_Nature_Lightning")
    test.eq(placeholder.desat, false, "an icon that turns real regains its colours")
    placeholder:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    test.eq(placeholder.desat, true, "and a placeholder again is muted again")

    -- classic restores everything exactly, owner scripts intact
    local afterFirst = counts()
    Style.refreshAll("classic", 0.8)
    radios[1]:SetChecked(true); radios[2]:SetChecked(false)
    radios[1].Text:SetTextColor(0, 1, 0); radios[2].Text:SetTextColor(1, 0.82, 0)
    test.eq(snapshot(), classic, "classic restores the sidebar widgets exactly")
    test.eq(shownBoxes(radios[1]) + shownBoxes(radios[2]), 0, "classic hides every preview box")
    test.eq(glyphOf(close).shown, false, "classic hides the close glyph")
    radios[2].scripts.OnClick(radios[2])
    test.eq(calls.radio, 2, "classic radio click still reaches the owner")
    test.eq(sameColor({ radios[2].Text:GetTextColor() }, "text"), false, "classic radio colours come from the owner")
    close.scripts.OnClick()
    test.eq(calls.close, 1, "close OnClick untouched")
    autoCheck.scripts.OnClick()
    test.eq(calls.check, 1, "check OnClick untouched")
    radios[1]:SetChecked(true); radios[2]:SetChecked(false)
    radios[1].Text:SetTextColor(0, 1, 0); radios[2].Text:SetTextColor(1, 0.82, 0)

    -- a selection made while preview is active survives the switch back
    BG.BGNext.DB.settings.uiTheme = "preview"
    Style.refreshAll("preview", 0.8)
    radios[3].scripts.OnClick(radios[3])
    Style.refreshAll("classic", 0.8)
    test.eq(sameColor({ radios[3].Text:GetTextColor() }, "text"), false, "classic selected label is the owner's green, not a preview colour")
    local r3, g3, b3 = radios[3].Text:GetTextColor()
    test.eq(r3 == 0 and g3 == 1 and b3 == 0, true, "classic selected label is green")
    local r1, g1, b1 = radios[1].Text:GetTextColor()
    test.eq(r1 == 1 and near(g1, 0.82) and b1 == 0, true, "classic unselected label is gold")
    radios[1]:SetChecked(true); radios[3]:SetChecked(false)
    radios[1].Text:SetTextColor(0, 1, 0); radios[3].Text:SetTextColor(1, 0.82, 0)

    -- 50 toggles: nothing grows, classic stays exact
    for _ = 1, 50 do
        Style.refreshAll("preview", 0.8); Skin.skinPass()
        Style.refreshAll("classic", 0.8); Skin.skinPass()
    end
    test.eq(counts(), afterFirst, "50 theme toggles create nothing new")
    test.eq(snapshot(), classic, "classic is exact after 50 toggles")
    test.eq(autoCheck.points[1][5], 40, "check anchor does not drift over 50 toggles")
    Style.refreshAll("preview", 0.8)
    test.eq(autoCheck:GetHeight(), 18, "preview still applies after 50 toggles")
    test.eq(shownBoxes(radios[1]), 3, "radio state still correct after 50 toggles")
    Style.refreshAll("classic", 0.8)

    -- close skins hand over cleanly to the shared close button skin
    local owned = closeButton(lateWindow)
    Style.applyFlatClose(owned)
    Style.applyCloseButton(owned, { size = 18, inset = 2 })
    Style.refreshAll("preview", 0.8)
    local glyphs = 0
    for _, fs in ipairs(owned.fonts) do if fs.text == "×" and fs.shown then glyphs = glyphs + 1 end end
    test.eq(glyphs, 1, "a close button owned by the shared skin shows one glyph only")
    Style.applyFlatClose(owned)
    glyphs = 0
    for _, fs in ipairs(owned.fonts) do if fs.text == "×" and fs.shown then glyphs = glyphs + 1 end end
    test.eq(glyphs, 1, "the sidebar skin does not claim an already styled close button")
    -- the main window close belongs to the ledger skin
    local mainClose = closeButton(BG.MainFrame)
    Skin.skinPass()
    test.eq(#mainClose.fonts, 0, "the main window close button is left to the ledger skin")
    Style.refreshAll("classic", 0.8)

    -- combat: a protected frame is never touched mid-combat
    InCombatLockdown = function() return true end
    local locked = closeButton(sidebar)
    locked.IsProtected = function() return true end
    Style.applyFlatClose(locked)
    Style.refreshAll("preview", 0.8)
    test.eq(locked.normal:GetAlpha(), 1, "a protected frame is not restyled in combat")
    InCombatLockdown = nil
    Style.refreshAll("classic", 0.8)

    -- nil safety
    test.eq(Style.applyFlatClose(nil), false, "applyFlatClose(nil) is a no-op")
    test.eq(Style.applyFlatRadio(nil), false, "applyFlatRadio(nil) is a no-op")
    test.eq(Style.applyFlatDropdown(nil), false, "applyFlatDropdown(nil) is a no-op")
    test.eq(Style.applyRing(nil), false, "applyRing(nil) is a no-op")
    test.eq(Style.applyMutedArt(nil), false, "applyMutedArt(nil) is a no-op")
    BG.auctionLogFrame = nil
    Skin.skinPass()

    -- source rules: hook and skin only, no timers, no update handlers, no SetScript
    local f = assert(io.open("Core/BGNext/SidebarSkin.lua", "rb")); local source = f:read("*a"); f:close()
    test.eq(source:find("OnUpdate", 1, true), nil, "sidebar skin has no update handler")
    test.eq(source:find("C_Timer", 1, true), nil, "sidebar skin has no timers")
    test.eq(source:find("SetScript", 1, true), nil, "sidebar skin never replaces a script")
    local ef = assert(io.open("Core/BGNext/EquipmentFilterUI.lua", "rb")); local efText = ef:read("*a"); ef:close()
    for _, needle in ipairs({ "applyRing(selected)", "applyMutedArt(icon", "applySquareControl(settings", "applyMutedArt(settings:GetNormalTexture())" }) do
        test.eq(efText:find(needle, 1, true) ~= nil, true, "equipment filter shortcuts use " .. needle)
    end
    test.eq(efText:find("color = \"danger\"", 1, true), nil, "the no-filter × is not painted as a danger action")
    local toc = assert(io.open("BGLite.toc", "rb")); local tocText = toc:read("*a"); toc:close()
    test.eq(tocText:find("Core\\BGNext\\SidebarSkin.lua", 1, true) ~= nil, true, "toc loads the sidebar skin")
    local style = assert(io.open("Core/BGNext/UIStyle.lua", "rb")); local styleText = style:read("*a"); style:close()
    test.eq(styleText:find("OnUpdate", 1, true), nil, "style layer has no update handler")
    test.eq(styleText:find("C_Timer", 1, true), nil, "style layer has no timers")
    hooksecurefunc, BIAOGE_TEXT_FONT = nil, savedFont
end