-- The own-character overview keeps the level / item level visible no matter how
-- long the character name is: the number is its own right-aligned font string
-- and only the name is truncated.
return function(test)
    local function build(previewTokens)
        local env = setmetatable({ BG = { BGNext = {} }, BIAOGE_TEXT_FONT = "font" }, { __index = _G })
        if not previewTokens then
            -- Explicit classic: the theme shim must not inject the preview style.
            env.BG.BGNext.UIStyle = { isPreviewActive = function() return false end }
        else
            local palette = { hint = { 0.1, 0.2, 0.3 }, textMuted = { 0.4, 0.5, 0.6 },
                textDim = { 0.7, 0.8, 0.9 }, text = { 1, 1, 1 }, success = { 0, 1, 0 },
                white = { 1, 1, 1 } }
            env.BG.BGNext.UIStyle = {
                isPreviewActive = function() return true end,
                rgba = function(key, alpha)
                    local c = palette[key] or palette.text
                    return c[1], c[2], c[3], alpha or 1
                end,
                overlay = function() return 0.05 end,
                tooltipLine = function(tooltip, role, text) tooltip:AddLine(role .. ":" .. text) end,
            }
        end
        local objects = {}
        local function widget(kind)
            local value = { kind = kind, shown = true, scripts = {} }
            function value:SetText(text) self.text = text end
            function value:GetStringWidth() return #(self.text or "") * 7 end
            function value:SetPoint(...) self.point = { ... } end
            function value:SetSize(w, h) self.width, self.height = w, h end
            function value:SetWidth(w) self.width = w end
            function value:SetJustifyH(j) self.justifyH = j end
            function value:SetFont(_, size) self.fontSize = size end
            function value:SetTextColor(r, g, b) self.color = { r, g, b } end
            function value:SetWordWrap(w) self.wordWrap = w end
            function value:SetFrameLevel(l) self.level = l end
            function value:SetScript(name, fn) self.scripts[name] = fn end
            function value:Hide() self.shown = false end
            function value:Show() self.shown = true end
            function value:IsShown() return self.shown end
            function value:GetFrameLevel() return 1 end
            function value:CreateFontString() return widget("text") end
            function value:CreateTexture() return widget("texture") end
            setmetatable(value, { __index = function(_, key)
                if type(key) == "string" and key:sub(1, 2) == "__" then return nil end
                return function() end
            end })
            objects[#objects + 1] = value
            return value
        end
        env.CreateFrame = function() return widget("button") end
        local function load(path)
            local chunk = assert(loadfile(path)); setfenv(chunk, env); return chunk()
        end
        load("Core/BGNext/OwnCharactersAdapters.lua")
        local catalog = load("Core/BGNext/OwnCharactersCatalog.lua")
        local view = load("Core/BGNext/OwnCharactersView.lua")
        local ui = load("Core/BGNext/OwnCharactersUI.lua")
        local target = widget("frame")
        ui.SetFrame(target)
        return { env = env, objects = objects, view = view, ui = ui, catalog = catalog, target = target }
    end

    local function drawWith(h, snapshots)
        h.ui.Draw(h.ui.layout(h.view.project({ family = "titan", catalog = h.catalog.forFamily("titan"),
            snapshots = snapshots, currentRealmId = 1, now = 1000 })))
    end

    local function texts(h, wanted)
        local result = {}
        for _, object in ipairs(h.objects) do
            if object.kind == "text" and object.shown and object.text == wanted then
                result[#result + 1] = object
            end
        end
        return result
    end

    for _, themeName in ipairs({ "classic", "preview" }) do
        local h = build(themeName == "preview")
        local m = h.ui.metrics
        test.eq(m.nameColumnWidth, 156, themeName .. ": name column is 156 wide")
        test.eq(h.view.metrics.nameColumnWidth, m.nameColumnWidth, themeName .. ": view and ui share the width")
        test.eq(m.levelWidth, 28, "level width")
        test.eq(m.levelGap, 4, "level gap")
        test.eq(m.nameTrailingPad, 4, "trailing pad")
        test.eq(h.view.metrics.levelWidth, 28, "view levelWidth")
        test.eq(h.view.metrics.levelGap, 4, "view levelGap")
        test.eq(h.view.metrics.nameTrailingPad, 4, "view nameTrailingPad")

        test.eq(h.ui.nameTextWidth(true), 156 - 28 - 4 - 4, "name width leaves room for the level")
        test.eq(h.ui.nameTextWidth(false), 156 - 4, "name width without a level")
        test.eq(h.ui.rowLevelText("raid", { itemLevel = 230.75, level = 70 }), "230", "raid uses item level")
        test.eq(h.ui.rowLevelText("resource", { itemLevel = 230, level = 70 }), "70", "resource uses level")
        test.eq(h.ui.rowLevelText("raid", { level = 70 }), nil, "no item level, no text")
        test.eq(h.ui.rowLevelText("raid", nil), nil, "no row, no text")

        local longName = "Averyveryverylongcharactername"
        local snapshots = {
            { realmId = 1, player = longName, class = "MAGE", level = 70, itemLevel = 123, realmName = "Realm A" },
            { realmId = 1, player = "Short", class = "MAGE", level = 69 },
        }
        drawWith(h, snapshots)
        local m2 = h.ui.metrics
        -- Level font strings: the raid section shows the item level, the resource section the level.
        local levels = texts(h, "123")
        test.eq(#levels, 1, themeName .. ": the item level is drawn once as its own font string")
        local level = levels[1]
        test.eq(level.justifyH, "RIGHT", "level is right aligned")
        test.eq(level.width, m2.levelWidth, "level has its own width")
        test.eq(level.fontSize, 11, "level uses size 11")
        test.eq(level.point[1], "RIGHT", "level anchors by its right edge")
        test.eq(level.point[3], "TOPLEFT", "level anchors to the frame")
        test.eq(level.point[4], m2.padding + m2.nameColumnWidth - m2.nameTrailingPad,
            "level right edge sits at the name column edge minus the trailing pad")
        local hint = h.ui.colors.hint
        test.eq(level.color[1], hint.r, themeName .. ": level uses the muted hint colour")
        test.eq(level.color[2], hint.g, "level muted green")
        test.eq(level.color[3], hint.b, "level muted blue")
        if themeName == "preview" then
            test.eq(hint.r, 0.4, "preview hint is the muted token")
        else
            test.eq(hint.r, 0.56, "classic hint is restored")
        end

        -- Name string: width fixed, no level suffix, full name text.
        local names = texts(h, longName)
        test.eq(#names, 2, "the name is drawn once per section without a level suffix")
        for _, name in ipairs(names) do
            test.eq(name.width, h.ui.nameTextWidth(true), "name leaves room for the level")
            test.eq(name.width, 156 - 28 - 4 - 4, "name width is 120")
            test.eq(name.justifyH, "LEFT", "name is left aligned")
            test.eq(name.wordWrap, false, "name does not wrap")
        end
        for _, object in ipairs(h.objects) do
            if object.kind == "text" and type(object.text) == "string" then
                test.eq(object.text:find(longName .. " (", 1, true), nil, "no name carries a parenthesised level")
            end
        end
        test.eq(levels[1].text, "123", "a very long name leaves the level untouched")

        -- Short name row in the resource section has a level and still uses the shorter name width.
        local resourceLevel = texts(h, "69")
        test.eq(#resourceLevel >= 1, true, "resource section shows the plain level number")

        -- Row without a level: no level font string, the name uses the wide width.
        drawWith(h, { { realmId = 1, player = "NoLevel", class = "MAGE" } })
        local bare = texts(h, "NoLevel")
        test.eq(#bare >= 1, true, "name drawn")
        for _, object in ipairs(bare) do
            test.eq(object.width, h.ui.nameTextWidth(false), "levelless name uses the full width")
        end
        local numeric = 0
        for _, object in ipairs(h.objects) do
            if object.kind == "text" and object.shown and object.fontSize == 11
                and object.justifyH == "RIGHT" and object.width == 28 and object.text ~= nil
                and object.text ~= "" and object.point and object.point[1] == "RIGHT" then
                numeric = numeric + 1
            end
        end
        test.eq(numeric, 0, "no level font string is shown for a row without a level")
    end

    -- Tooltip content is pure and never truncated.
    local h = build(false)
    local info = h.ui.nameTooltipLines("raid", { player = "Averyverylongname", display = "Realm-Averyverylongname",
        realmName = "Realm A", itemLevel = 231.5, level = 70 })
    test.eq(info.title, "Averyverylongname", "tooltip title is the full character name")
    test.eq(info.lines[1], "服务器：Realm A", "realm line")
    test.eq(info.lines[2], "装等：231", "raid tooltip shows item level")
    local resource = h.ui.nameTooltipLines("resource", { player = "A", realmName = "R", itemLevel = 231, level = 70 })
    test.eq(resource.lines[2], "等级：70", "resource tooltip shows level")
    local fallback = h.ui.nameTooltipLines("raid", { display = "OnlyDisplay" })
    test.eq(fallback.title, "OnlyDisplay", "falls back to display name")
    test.eq(#fallback.lines, 0, "no realm and no level means no detail lines")
    local noRealm = h.ui.nameTooltipLines("raid", { player = "X", realmName = "", itemLevel = 200 })
    test.eq(#noRealm.lines, 1, "empty realm is skipped")

    -- The pooled name hit button sits above the row button and forwards right clicks.
    local forwarded = {}
    h.ui.SetRowHandler(function(section, row) forwarded[#forwarded + 1] = { section, row } end)
    drawWith(h, { { realmId = 1, player = "Clicker", class = "MAGE", level = 70, itemLevel = 100 } })
    local nameButton
    for _, object in ipairs(h.objects) do
        if object.kind == "button" and object.shown and object.__nameButton then nameButton = object break end
    end
    test.eq(nameButton ~= nil, true, "a name hit button exists")
    test.eq(nameButton.level, h.target:GetFrameLevel() + 2, "name button sits above the row button")
    test.eq(nameButton.width, h.ui.metrics.nameColumnWidth, "name button covers the name column")
    nameButton.scripts.OnMouseDown(nameButton, "RightButton")
    test.eq(#forwarded, 1, "right click is forwarded to the row handler")
    test.eq(forwarded[1][1], "raid", "forwarded section")
end
