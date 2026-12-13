return function(test)
    local mainShown = false
    local mainToggleCount = 0
    BG = {
        BGNext = {},
        dropDown = {},
        MainFrame = {
            IsVisible = function() return mainShown end,
            SetShown = function(_, shown)
                mainShown = shown
                mainToggleCount = mainToggleCount + 1
            end,
        },
        PlaySound = function() end,
    }
    dofile("Core/BGNext/EntryInteractions.lua")
    dofile("Core/BGNext/EntryMenuLifecycle.lua")
    local hoverEnterCalls = {}
    local hoverLeaveCalls = 0
    BG.BGNext.RoleOverviewEntry = {
        canOpen = function() return true end,
        isPinned = function() return false end,
        togglePinned = function() end,
        hoverEnter = function(source, kind)
            hoverEnterCalls[#hoverEnterCalls + 1] = { source = source, kind = kind }
        end,
        hoverLeave = function() hoverLeaveCalls = hoverLeaveCalls + 1 end,
    }

    UIParent = { GetEffectiveScale = function() return 1 end }
    BiaoGe = { options = { miniMap = 1 } }
    C_Timer = { After = function() end }
    GetCursorPosition = function() return 400, 300 end

    local frames = {}
    UISpecialFrames = {}
    local function newRegion()
        local r = { text = "", shown = true }
        function r:Show() self.shown = true end
        function r:Hide() self.shown = false end
        function r:IsShown() return self.shown end
        function r:ClearAllPoints() end
        function r:SetTexCoord(...) self.texCoord = { ... } end
        function r:SetDesaturated(v) self.desaturated = v end
        function r:SetVertexColor(...) self.vertex = { ... } end
        function r:SetAllPoints() end
        function r:SetSize() end
        function r:SetHeight() end
        function r:SetWidth() end
        function r:SetPoint() end
        function r:SetTexture(path) self.texture = path end
        function r:SetColorTexture(...) self.colorTexture = { ... } end
        function r:SetJustifyH() end
        function r:SetTextColor(...) self.color = { ... } end
        function r:SetText(text) self.text = text end
        function r:GetStringWidth() return #self.text * 6 end
        function r:SetBlendMode() end
        return r
    end
    function CreateFrame(_, name, parent, template)
        local frame = {
            scripts = {}, parent = parent, shown = false, mouseOver = false,
            name = name, template = template, raiseCount = 0, level = 0,
        }
        function frame:SetScript(event, callback) self.scripts[event] = callback end
        function frame:RegisterEvent() end
        function frame:SetSize(width, height) self.width, self.height = width, height end
        function frame:SetWidth(width) self.width = width end
        function frame:SetHeight(height) self.height = height end
        function frame:SetFrameStrata(strata) self.strata = strata end
        function frame:SetToplevel(value) self.toplevel = value end
        function frame:SetFrameLevel(level) self.level = level end
        function frame:Raise() self.raiseCount = self.raiseCount + 1 end
        function frame:SetBackdrop() self.backdropCalls = (self.backdropCalls or 0) + 1 end
        function frame:SetBackdropColor() self.backdropCalls = (self.backdropCalls or 0) + 1 end
        function frame:SetBackdropBorderColor() self.backdropCalls = (self.backdropCalls or 0) + 1 end
        function frame:SetClampedToScreen() end
        function frame:EnableMouse(enabled) self.mouseEnabled = enabled end
        function frame:ClearAllPoints() end
        function frame:SetPoint(...) self.point = { ... } end
        function frame:SetHighlightTexture(texture) self.highlight = texture end
        function frame:GetHighlightTexture()
            -- One persistent native highlight so alpha changes can be observed.
            if not self.nativeHighlight then
                self.nativeHighlight = newRegion()
                self.nativeHighlight.alpha = 1
                function self.nativeHighlight:SetAlpha(a) self.alpha = a end
            end
            return self.nativeHighlight
        end
        function frame:IsShown() return self.shown end
        function frame:IsMouseOver() return self.mouseOver end
        function frame:Show() self.shown = true end
        function frame:Hide()
            local wasShown = self.shown
            self.shown = false
            if wasShown and self.scripts.OnHide then self.scripts.OnHide(self) end
        end
        function frame:CreateTexture()
            local t = newRegion()
            self.textures = self.textures or {}
            self.textures[#self.textures + 1] = t
            return t
        end
        function frame:CreateFontString()
            local fs = newRegion()
            self.fontStrings = self.fontStrings or {}
            self.fontStrings[#self.fontStrings + 1] = fs
            return fs
        end
        frames[#frames + 1] = frame
        return frame
    end
    local function findFrame(predicate)
        for _, frame in ipairs(frames) do
            if predicate(frame) then return frame end
        end
    end

    local plugin
    local broker = {}
    function broker:NewDataObject(_, value)
        plugin = value
        return value
    end

    local minimapButton = { IsMouseOver = function() return false end }
    local lockCalls, unlockCalls = 0, 0
    local icon = {
        Lock = function() lockCalls = lockCalls + 1; BiaoGe.lock = true end,
        Unlock = function() unlockCalls = unlockCalls + 1; BiaoGe.lock = nil end,
        Register = function() end,
        GetMinimapButton = function() return minimapButton end,
        Hide = function() end,
    }
    local requestedSharedDropdown = false
    local sharedCloseCalls = 0
    local globalCloseCalls = 0
    CloseDropDownMenus = function() globalCloseCalls = globalCloseCalls + 1 end
    local sharedDropdown = {
        CloseDropDownMenus = function() sharedCloseCalls = sharedCloseCalls + 1 end,
    }
    local libStub = {}
    function libStub:GetLibrary(name)
        if name == "LibDataBroker-1.1" then return broker end
        if name == "BiaoGe-LibUIDropDownMenu-4.0" then
            requestedSharedDropdown = true
            return sharedDropdown
        end
    end
    setmetatable(libStub, {
        __call = function(_, name)
            if name == "LibDBIcon-1.0" then return icon end
        end,
    })
    LibStub = libStub

    C_AddOns = { GetAddOnMetadata = function(_, field)
        if field == "X-BGNext-Version" then return "9.9.9" end
    end }
    BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
    BG.BGNext.DB = { settings = { uiTheme = "classic" } }
    BG.BGNext.UIStyle = dofile("Core/BGNext/UIStyle.lua")
    test.loadClientCompat()
    local chunk = assert(loadfile("Core/Module/minimap.lua"))
    chunk("BGNext", { L = setmetatable({}, { __index = function(_, key) return key end }) })
    test.eq(#frames, 1, "loading the module defers private menu controls until login")
    frames[1].scripts.OnEvent()

    local entryMenu = findFrame(function(f) return f.name == "BGNextEntryMenu" end)
    test.eq(entryMenu ~= nil, true, "the named entry menu is created at login")
    local watcher = findFrame(function(f) return f ~= frames[1] and f ~= entryMenu and f.parent == nil end)
    local rows = {}
    for _, f in ipairs(frames) do
        if f.parent == entryMenu then rows[#rows + 1] = f end
    end
    local function rowById(id)
        for _, row in ipairs(rows) do
            if row.rowId == id then return row end
        end
    end
    local function visibleTexts()
        local out = {}
        for _, row in ipairs(rows) do
            if row.shown then out[#out + 1] = row.fontStrings[1].text end
        end
        return table.concat(out, "|")
    end
    local function countDividers()
        local n = 0
        for _, t in ipairs(entryMenu.textures or {}) do
            if t.colorTexture and t.colorTexture[4] == 0.15 and t.shown then n = n + 1 end
        end
        return n
    end
    local firstButton = rowById("main")
    local lockRow = rowById("lock")
    test.eq(entryMenu.template, nil, "no backdrop template is requested when the mixin is absent")
    local inSpecial = false
    for _, n in ipairs(UISpecialFrames) do
        if n == "BGNextEntryMenu" then inSpecial = true end
    end
    test.eq(inSpecial, true, "the menu closes on Esc through UISpecialFrames")

    plugin:OnClick("RightButton")
    test.eq(requestedSharedDropdown, false, "the entry menu never requests the shared dropdown library")
    test.eq(entryMenu:IsShown(), true, "right click opens the private entry menu")
    test.eq(entryMenu.strata, "FULLSCREEN_DIALOG", "the menu sits above DIALOG minimap flyouts")
    test.eq(entryMenu.toplevel, true, "the menu is toplevel")
    test.eq(entryMenu.level >= 100, true, "the menu uses a high frame level")
    test.eq(entryMenu.raiseCount, 1, "opening raises the menu")
    test.eq(visibleTexts(), "打开金团表格|打开角色总览|设置|锁定小地图图标", "visible entries keep their order and text")
    test.eq(countDividers(), 2, "title divider plus one group divider are drawn")
    test.eq(entryMenu.fontStrings[2].text, "9.9.9", "the version is shown beside the title")
    test.eq(lockRow.check.shown, false, "an unlocked menu hides the checkmark")
    test.eq(lockRow.icon.desaturated, true, "row icons are desaturated")
    test.eq(rowById("main").icon.texture, "Interface\\Icons\\INV_Misc_Coin_01", "main row uses the coin icon")
    test.eq(entryMenu.width >= 150, true, "the menu keeps its minimum width")
    test.eq(entryMenu.parent, UIParent, "the private entry menu has its own UIParent owner")
    test.eq(entryMenu.mouseEnabled, true, "the private menu absorbs clicks on its padding and row gaps")
    test.eq(type(watcher.scripts.OnUpdate), "function", "opening the entry menu arms its watcher")

    entryMenu.mouseOver = true
    watcher.scripts.OnUpdate(watcher, 1)
    test.eq(entryMenu:IsShown(), true, "the private entry menu remains open while the pointer is inside")

    entryMenu.mouseOver = false
    watcher.scripts.OnUpdate(watcher, 0.3)
    test.eq(entryMenu:IsShown(), false, "moving outside dismisses the private entry menu")
    test.eq(globalCloseCalls, 0, "outside dismissal never invokes Blizzard's global dropdown closer")
    test.eq(sharedCloseCalls, 0, "outside dismissal never invokes the shared addon's dropdown closer")
    test.eq(watcher.scripts.OnUpdate, nil, "the watcher stops after dismissing the entry menu")

    plugin:OnClick("RightButton")
    plugin:OnClick("RightButton")
    test.eq(entryMenu:IsShown(), false, "a second right click closes the private entry menu")
    test.eq(watcher.scripts.OnUpdate, nil, "a second right click stops the watcher immediately")

    plugin:OnClick("RightButton")
    test.eq(entryMenu.raiseCount >= 3, true, "every open raises the menu again")
    firstButton.scripts.OnClick()
    test.eq(mainToggleCount, 1, "selecting an entry action executes it exactly once")
    test.eq(entryMenu:IsShown(), false, "selecting an entry action closes the private menu")
    test.eq(watcher.scripts.OnUpdate, nil, "a menu action leaves no background watcher")

    -- The lock row toggles through LibDBIcon and keeps the menu open.
    plugin:OnClick("RightButton")
    test.eq(entryMenu:IsShown(), true, "menu reopens for the lock toggle")
    lockRow.scripts.OnClick()
    test.eq(lockCalls, 1, "clicking lock calls Lock once")
    test.eq(lockRow.check.shown, true, "the checkmark shows once locked")
    test.eq(entryMenu:IsShown(), true, "the menu stays open after toggling lock")
    test.eq(type(watcher.scripts.OnUpdate), "function", "the watcher keeps running after toggling lock")
    lockRow.scripts.OnClick()
    test.eq(unlockCalls, 1, "clicking lock again calls Unlock once")
    test.eq(lockRow.check.shown, false, "the checkmark hides once unlocked")
    test.eq(mainToggleCount, 1, "toggling lock never triggers other actions")
    lockRow.scripts.OnEnter()
    test.eq(lockRow.icon.vertex[1], 1, "hover tints the icon gold")
    lockRow.scripts.OnLeave()
    test.eq(lockRow.icon.vertex[1], 0.9, "leaving restores the icon tint")
    entryMenu:Hide()

    -- Every open re-reads the lock state from BiaoGe.lock.
    BiaoGe.lock = true
    plugin:OnClick("RightButton")
    test.eq(lockRow.check.shown, true, "opening reads the locked state")
    entryMenu:Hide()
    BiaoGe.lock = nil
    plugin:OnClick("RightButton")
    test.eq(lockRow.check.shown, false, "opening reads the unlocked state")
    entryMenu:Hide()

    -- Square look in the classic theme: solid ground and a 1px hairline, no
    -- tooltip artwork, original dark ground colour.
    test.eq(entryMenu.backdropCalls, nil, "menu sets no backdrop of any kind")
    local menuGround, menuLines = entryMenu.textures[1], { unpack(entryMenu.textures, 2, 5) }
    test.eq(#menuLines, 4, "menu has four square hairline textures")
    test.eq(menuGround.colorTexture[1] == 0.05 and menuGround.colorTexture[4] == 0.96, true, "classic keeps the dark ground")
    for _, line in ipairs(menuLines) do
        test.eq(line.colorTexture[1] == 1 and line.colorTexture[4] == 0.14, true, "classic hairline is 14% white")
    end
    for _, tex in ipairs(entryMenu.textures) do
        test.eq(tex.texture == nil or not tostring(tex.texture):find("Tooltip", 1, true), true, "menu uses no tooltip artwork")
    end
    local menuTextureCount = #entryMenu.textures

    -- Preview theme: tokens, a soft hover band with a 2px gold left marker.
    BG.BGNext.DB.settings.uiTheme = "preview"
    local Style = BG.BGNext.UIStyle
    local function near(a, b) return math.abs(a - b) < 1e-6 end
    local function isToken(color, key, label)
        local r, g, b = Style.rgba(key)
        test.eq(color ~= nil and near(color[1], r) and near(color[2], g) and near(color[3], b), true, label)
    end
    local mainRow = rowById("main")
    test.eq(mainRow.hoverBg, nil, "classic opens allocate no preview hover texture")
    plugin:OnClick("RightButton")
    isToken(menuGround.colorTexture, "panel", "preview ground uses the panel token")
    test.eq(near(menuGround.colorTexture[4], 0.97), true, "preview ground uses the popup opacity")
    test.eq(near(menuLines[1].colorTexture[4], 0.14), true, "preview hairline is 14% white")
    test.eq(entryMenu.backdropCalls, nil, "preview menu still sets no backdrop")
    isToken(entryMenu.fontStrings[1].color, "text", "preview header text uses the text token")
    isToken(entryMenu.fontStrings[2].color, "textMuted", "preview version uses the muted token")
    isToken(mainRow.icon.vertex, "textDim", "preview icons use the dim token")
    isToken(mainRow.label.color or mainRow.fontStrings[1].color, "text", "preview row text uses the text token")
    test.eq(mainRow.nativeHighlight.alpha, 0, "preview hides the native row highlight")
    test.eq(mainRow.hoverBg ~= nil and mainRow.hoverBg.shown == false, true, "preview hover row starts hidden")
    local overlays = BG.BGNext.UITheme.tokens.preview.overlays
    local band = mainRow.hoverBg.colorTexture
    test.eq(band[1] == 1 and band[2] == 1 and band[3] == 1 and near(band[4], overlays.selected), true,
        "preview hover is a soft white band, not a full gold row")
    test.eq(mainRow.hoverMark ~= nil and mainRow.hoverMark.shown == false, true, "gold marker starts hidden")
    isToken(mainRow.hoverMark.colorTexture, "accent", "hover marker is gold")
    mainRow.scripts.OnEnter()
    test.eq(mainRow.hoverBg.shown, true, "hovering shows the band")
    test.eq(mainRow.hoverMark.shown, true, "hovering shows the gold left marker")
    isToken(mainRow.fontStrings[1].color, "text", "hover text stays primary")
    isToken(mainRow.icon.vertex, "accent", "hover icon turns gold")
    mainRow.scripts.OnLeave()
    test.eq(mainRow.hoverBg.shown, false, "leaving hides the band")
    test.eq(mainRow.hoverMark.shown, false, "leaving hides the marker")
    isToken(mainRow.icon.vertex, "textDim", "leaving restores the dim icon")
    local rowTextures = #mainRow.textures
    entryMenu:Hide()
    plugin:OnClick("RightButton")
    test.eq(#mainRow.textures, rowTextures, "reopening reuses the hover texture")
    test.eq(entryMenu.strata == "FULLSCREEN_DIALOG" and entryMenu.toplevel == true and entryMenu.level == 100, true,
        "preview keeps strata, toplevel and frame level")
    entryMenu:Hide()

    -- Stress: 150 opens across preview, classic and preview again, hovering a row
    -- each time. Nothing may grow and the owner's row scripts stay the same.
    local stressMenuTextures, stressRowTextures = #entryMenu.textures, #mainRow.textures
    local enterScript, leaveScript = mainRow.scripts.OnEnter, mainRow.scripts.OnLeave
    for _, theme in ipairs({ "preview", "classic", "preview" }) do
        BG.BGNext.DB.settings.uiTheme = theme
        Style.refreshAll(theme)
        for _ = 1, 50 do
            plugin:OnClick("RightButton")
            mainRow.scripts.OnEnter(); mainRow.scripts.OnLeave()
            entryMenu:Hide()
        end
    end
    test.eq(#entryMenu.textures, stressMenuTextures, "150 menu opens never add ground textures")
    test.eq(#mainRow.textures, stressRowTextures, "150 menu opens never add row textures")
    test.eq(mainRow.scripts.OnEnter == enterScript and mainRow.scripts.OnLeave == leaveScript, true, "the row scripts are never rewrapped")
    test.eq(mainRow.hoverBg.shown == false and mainRow.hoverMark.shown == false, true, "no hover band is left behind after closing")

    -- Live switch back to classic on the next open restores the original look.
    BG.BGNext.DB.settings.uiTheme = "classic"
    Style.refreshAll("classic")
    plugin:OnClick("RightButton")
    test.eq(menuGround.colorTexture[1] == 0.05 and menuGround.colorTexture[4] == 0.96, true, "classic ground returns on switch")
    test.eq(#entryMenu.textures, menuTextureCount, "reopening never adds ground textures")
    test.eq(mainRow.fontStrings[1].color[1] == 1 and mainRow.fontStrings[1].color[2] == 1, true,
        "classic row text returns to white")
    test.eq(entryMenu.fontStrings[1].color[2], 0.82, "classic header text returns to gold")
    test.eq(mainRow.nativeHighlight.alpha, 1, "classic restores the native row highlight")
    mainRow.scripts.OnEnter()
    test.eq(mainRow.hoverBg.shown, false, "classic never shows the preview hover row")
    test.eq(mainRow.hoverMark.shown, false, "classic never shows the gold marker")
    test.eq(mainRow.fontStrings[1].color[2], 0.82, "classic hover text stays gold")
    mainRow.scripts.OnLeave()
    entryMenu:Hide()

    -- Entering preview through refreshAll("preview") (no DB change) also works.
    Style.refreshAll("preview")
    plugin:OnClick("RightButton")
    isToken(menuGround.colorTexture, "panel", "refreshAll(preview) drives the menu ground")
    test.eq(mainRow.nativeHighlight.alpha, 0, "refreshAll(preview) hides the native row highlight")
    entryMenu:Hide()
    Style.refreshAll("classic")
    plugin:OnClick("RightButton")
    test.eq(menuGround.colorTexture[1] == 0.05 and menuGround.colorTexture[4] == 0.96, true,
        "refreshAll(classic) returns the dark ground")
    entryMenu:Hide()
    BG.BGNext.UIStyle = nil

    -- Without Lock/Unlock the row disappears and nothing errors.
    local savedLock, savedUnlock = icon.Lock, icon.Unlock
    icon.Lock, icon.Unlock = nil, nil
    plugin:OnClick("RightButton")
    -- The earlier entry click left the main window shown, so its row reads 关闭.
    test.eq(visibleTexts(), "关闭金团表格|打开角色总览|设置", "lock row hidden when the library lacks Lock")
    test.eq(countDividers(), 2, "dividers stay consistent without the lock row")
    entryMenu:Hide()
    icon.Lock, icon.Unlock = savedLock, savedUnlock

    -- Hovering the minimap button delegates to the shared role-overview entry
    -- so the preview, timer and window stay in one place.
    -- LibDBIcon calls data-object callbacks with a dot call:
    -- obj.OnEnter(minimapButton). Match that exact contract so an accidental
    -- extra method parameter cannot turn the real hover source into nil.
    plugin.OnEnter(minimapButton)
    test.eq(#hoverEnterCalls, 1, "hovering the minimap delegates to the shared entry")
    test.eq(hoverEnterCalls[1].source, minimapButton, "the minimap button is the shared hover source")
    test.eq(hoverEnterCalls[1].kind, "minimap", "the minimap passes its anchor kind")

    plugin.OnLeave(minimapButton)
    test.eq(hoverLeaveCalls, 1, "leaving the minimap delegates to the shared entry")

    -- With no style layer the menu still gets one opaque ground texture.
    BG.BGNext.UIStyle = nil
    local firstNew = #frames + 1
    local bare = assert(loadfile("Core/Module/minimap.lua"))
    bare("BGNext", { L = setmetatable({}, { __index = function(_, key) return key end }) })
    frames[firstNew].scripts.OnEvent()
    local bareMenu
    for index = #frames, firstNew, -1 do
        if frames[index].name == "BGNextEntryMenu" then bareMenu = frames[index] break end
    end
    local fallback = bareMenu and bareMenu.textures and bareMenu.textures[1]
    test.eq(fallback ~= nil and fallback.colorTexture ~= nil and fallback.colorTexture[1] == 0.05
        and fallback.colorTexture[4] == 0.96, true, "without UIStyle the menu has an opaque ground")
end
