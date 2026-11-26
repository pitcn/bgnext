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
        local r = { text = "" }
        function r:SetAllPoints() end
        function r:SetSize() end
        function r:SetHeight() end
        function r:SetPoint() end
        function r:SetTexture() end
        function r:SetColorTexture() end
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
        function frame:SetBackdrop(backdrop) self.backdrop = backdrop end
        function frame:SetBackdropColor() end
        function frame:SetBackdropBorderColor() end
        function frame:SetClampedToScreen() end
        function frame:EnableMouse(enabled) self.mouseEnabled = enabled end
        function frame:ClearAllPoints() end
        function frame:SetPoint(...) self.point = { ... } end
        function frame:SetHighlightTexture(texture) self.highlight = texture end
        function frame:GetHighlightTexture() return newRegion() end
        function frame:IsShown() return self.shown end
        function frame:IsMouseOver() return self.mouseOver end
        function frame:Show() self.shown = true end
        function frame:Hide()
            local wasShown = self.shown
            self.shown = false
            if wasShown and self.scripts.OnHide then self.scripts.OnHide(self) end
        end
        function frame:CreateTexture() return newRegion() end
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
    local icon = {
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
    local firstButton = rows[1]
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
    local texts = {}
    for _, row in ipairs(rows) do
        if row.shown then texts[#texts + 1] = row.fontStrings[1].text end
    end
    test.eq(table.concat(texts, "|"), "打开金团表格|打开角色总览|设置", "visible entries keep their order and text")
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
end
