-- The item-level number on weapon / trinket / owned-item icons is a font string
-- of the icon button itself, so it draws above the icon texture.
return function(test)
    local function build(previewTokens)
        local env = setmetatable({ BG = { BGNext = {} }, BIAOGE_TEXT_FONT = "font" }, { __index = _G })
        if not previewTokens then
            env.BG.BGNext.UIStyle = { isPreviewActive = function() return false end }
        else
            env.BG.BGNext.UIStyle = {
                isPreviewActive = function() return true end,
                rgba = function() return 0.5, 0.5, 0.5, 1 end,
                overlay = function() return 0.05 end,
            }
        end
        local h = { env = env, objects = {}, fromFrame = 0, fromButton = 0, cached = {}, queries = {}, callbacks = {} }
        local function widget(kind)
            local value = { kind = kind, shown = true }
            function value:SetText(text) self.text = text end
            function value:GetStringWidth() return #(self.text or "") * 7 end
            function value:SetPoint(...) self.point = { ... } end
            function value:SetJustifyH(j) self.justifyH = j end
            function value:SetFont(_, size) self.fontSize = size end
            function value:SetTextColor(r, g, b) self.color = { r, g, b } end
            function value:Hide() self.shown = false end
            function value:Show() self.shown = true end
            function value:IsShown() return self.shown end
            function value:GetFrameLevel() return 1 end
            function value:CreateFontString()
                local fs = widget("text")
                fs.owner = self
                if self.kind == "button" then h.fromButton = h.fromButton + 1 else h.fromFrame = h.fromFrame + 1 end
                return fs
            end
            function value:CreateTexture() return widget("texture") end
            setmetatable(value, { __index = function(_, key)
                if type(key) == "string" and key:sub(1, 2) == "__" then return nil end
                return function() end
            end })
            h.objects[#h.objects + 1] = value
            return value
        end
        env.CreateFrame = function() return widget("button") end
        env.GetItemIcon = function() return 134400 end
        h.getInfo = function(key)
            h.queries[#h.queries + 1] = key
            return "Item", "link", 4, h.cached[key]
        end
        env.GetItemInfo = function(key) return h.getInfo(key) end
        env.Item = { CreateFromItemID = function()
            return { ContinueOnItemLoad = function(_, callback) h.callbacks[#h.callbacks + 1] = callback end }
        end }
        local function load(path)
            local chunk = assert(loadfile(path)); setfenv(chunk, env); return chunk()
        end
        load("Core/BGNext/OwnCharactersAdapters.lua")
        h.catalog = load("Core/BGNext/OwnCharactersCatalog.lua")
        h.view = load("Core/BGNext/OwnCharactersView.lua")
        h.ui = load("Core/BGNext/OwnCharactersUI.lua")
        h.target = widget("frame")
        h.ui.SetFrame(h.target)
        function h.draw(snapshot)
            h.ui.Draw(h.ui.layout(h.view.project({ family = "titan", catalog = h.catalog.forFamily("titan"),
                snapshots = { snapshot }, currentRealmId = 1, now = 1000 })))
        end
        -- Visible number strings owned by item buttons, in creation order.
        function h.numbers()
            local result = {}
            for _, object in ipairs(h.objects) do
                if object.kind == "text" and object.owner and object.owner.kind == "button"
                    and object.shown and type(object.text) == "string" and object.text ~= "" then
                    result[#result + 1] = object
                end
            end
            return result
        end
        function h.texts()
            local list = {}
            for _, n in ipairs(h.numbers()) do list[#list + 1] = n.text end
            return list
        end
        return h
    end

    for _, themeName in ipairs({ "classic", "preview" }) do
        local label = themeName .. ": "
        local h = build(themeName == "preview")
        local snapshot = {
            realmId = 1, player = "Test", level = 80,
            items = { ["upgrade:265340"] = 33 },
            equipment = { [16] = { itemId = 1234, itemLevel = 226 }, [13] = { itemId = 4321 } },
        }
        local before = { 226, 33 }
        h.draw(snapshot)
        local numbers = h.numbers()
        test.eq(h.fromButton >= 1, true, label .. "the number font string is created from the icon button")
        for _, n in ipairs(numbers) do
            test.eq(n.owner ~= h.target, true, label .. "numbers never belong to the parent frame")
            test.eq(n.fontSize, 11, label .. "number uses size 11")
            test.eq(n.justifyH == "RIGHT", true, label .. "number is right aligned")
            test.eq(n.point[1], "BOTTOMRIGHT", label .. "number anchors bottom right of its icon")
            test.eq(n.point[2], n.owner, label .. "number anchors to its own button")
        end
        local joined = table.concat(h.texts(), ",")
        test.eq(joined:find("226", 1, true) ~= nil, true, label .. "weapon with stored level shows it")
        test.eq(joined:find("?", 1, true) ~= nil, true, label .. "trinket without level or cache shows ?")
        test.eq(joined:find("33", 1, true) ~= nil, true, label .. "upgrade stack shows quantity")
        local questionMarks = 0
        for _, t in ipairs(h.texts()) do if t == "?" then questionMarks = questionMarks + 1 end end
        test.eq(questionMarks, 1, label .. "only the trinket shows ?; the stack does not")
        test.eq(snapshot.equipment[16].itemLevel, before[1], label .. "snapshot equipment unchanged")
        test.eq(snapshot.equipment[13].itemLevel, nil, label .. "no level written back")
        test.eq(snapshot.items["upgrade:265340"], before[2], label .. "snapshot items unchanged")

        -- Fallbacks: link, itemId, then "item:ID".
        h.cached["item:4321"] = 245
        h.draw(snapshot)
        test.eq(table.concat(h.texts(), ","):find("245", 1, true) ~= nil, true,
            label .. "the item:ID lookup supplies the level")
        h.cached["item:4321"] = nil
        h.cached[4321] = 250
        h.draw(snapshot)
        test.eq(table.concat(h.texts(), ","):find("250", 1, true) ~= nil, true, label .. "itemId lookup supplies the level")
        h.cached[4321] = nil
        snapshot.equipment[13].link = "|Hitem:4321|h[Trinket]|h"
        h.cached[snapshot.equipment[13].link] = 260
        h.draw(snapshot)
        test.eq(table.concat(h.texts(), ","):find("260", 1, true) ~= nil, true, label .. "link lookup is tried first")
        test.eq(snapshot.equipment[13].itemLevel, nil, label .. "fallback never writes to the snapshot")
        snapshot.equipment[13].link = nil

        -- Late load fills the question mark.
        h.draw(snapshot)
        local count = #h.callbacks
        test.eq(count >= 1, true, label .. "a missing level schedules an item-data callback")
        h.cached["item:4321"] = 270
        h.callbacks[#h.callbacks]()
        test.eq(table.concat(h.texts(), ","):find("270", 1, true) ~= nil, true, label .. "callback fills the number")

        -- Reused buttons never show stale numbers.
        h.cached["item:4321"] = nil
        h.draw({ realmId = 1, player = "Test", level = 80, equipment = {} })
        test.eq(#h.numbers(), 0, label .. "buttons from the earlier draw show no stale numbers")
    end
end
