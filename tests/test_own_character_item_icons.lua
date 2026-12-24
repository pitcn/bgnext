-- Exercise the real overview Draw with strict texture setters and pooled buttons.
return function(test)
    local function build(preview)
        local env = setmetatable({ BG = { BGNext = {} }, BIAOGE_TEXT_FONT = "font",
            GetItemIcon = false, C_Item = false }, { __index = _G })
        env.BG.BGNext.UIStyle = {
            isPreviewActive = function() return preview end,
            rgba = function() return 0.5, 0.5, 0.5, 1 end,
            overlay = function() return 0.05 end,
        }
        local h = { env = env, objects = {}, buttons = {}, assignments = {} }
        local function widget(kind)
            local w = { kind = kind, shown = true, scripts = {} }
            function w:SetText(text) self.text = text end
            function w:GetStringWidth() return #(self.text or "") * 7 end
            function w:GetFrameLevel() return 1 end
            function w:Show() self.shown = true end
            function w:Hide() self.shown = false end
            function w:IsShown() return self.shown end
            function w:SetScript(key, fn) self.scripts[key] = fn end
            function w:CreateFontString() return widget("text") end
            function w:CreateTexture() return widget("texture") end
            function w:SetTexture(value) self.texture = value end
            function w:GetNormalTexture() return self.normal end
            function w:SetNormalTexture(value)
                local valid = type(value) == "number" and value > 0 and value < math.huge
                    or type(value) == "string" and value ~= ""
                assert(valid, "invalid SetNormalTexture argument: " .. tostring(value))
                h.assignments[#h.assignments + 1] = value
                if not self.normal then
                    self.normal = widget("texture")
                    h.buttons[#h.buttons + 1] = self
                end
                self.normal:SetTexture(value)
            end
            setmetatable(w, { __index = function(_, key)
                if key:sub(1, 2) == "__" or key == "normal" then return nil end
                return function() end
            end })
            h.objects[#h.objects + 1] = w
            return w
        end
        env.CreateFrame = function() return widget("button") end
        local chunk = assert(loadfile("Core/BGNext/OwnCharactersUI.lua"))
        setfenv(chunk, env)
        h.ui = chunk()
        h.ui.SetFrame(widget("frame"))
        function h.draw(item)
            h.ui.Draw({ width = 600, height = 220, sections = {
                { key = "resource", title = "Items", hint = "", nameHeader = "Name",
                    titleY = -8, headerY = -30, addX = 120, totalsY = -110, totals = { money = 770000 },
                    columns = {
                        { id = "equipment", title = "Items", kind = "items", x = 160, width = 100 },
                        { id = "money", title = "Gold", kind = "money", x = 270, width = 100 },
                    },
                    rows = {
                        { display = "First", y = -50, cells = {
                            { state = "items", items = { item } }, { text = "11", value = 110000 },
                        } },
                        { display = "Later row", y = -80, cells = {
                            { state = "items", items = { { icon = 9876, itemId = 987 } } },
                            { text = "66", value = 660000 },
                        } },
                    },
                },
            } })
        end
        function h.itemButton(item)
            for _, w in ipairs(h.objects) do
                if w.kind == "button" and w.__item == item then return w end
            end
        end
        function h.hasText(text)
            for _, w in ipairs(h.objects) do
                if w.kind == "text" and w.shown and w.text == text then return true end
            end
            return false
        end
        return h
    end

    for _, preview in ipairs({ false, true }) do
        local h = build(preview)
        local item = { itemId = 123, count = 2 }
        h.draw(item)
        test.eq(h.itemButton(item) ~= nil, true, "missing old API does not abort the item binding")
        test.eq(h.hasText("Later row"), true, "later rows finish after an unknown icon")
        test.eq(h.hasText("77g"), true, "totals finish after an unknown icon")
        test.eq(h.assignments[1], 9876, "unknown icon never reaches the setter")

        h.env.C_Item = { GetItemIconByID = function(id)
            test.eq(id, 123, "modern lookup receives the valid ID")
            return 4567
        end }
        h.draw(item)
        test.eq(h.itemButton(item).normal.texture, 4567, "modern-only API supplies the icon")

        local linked = { link = "|cffa335ee|Hitem:321:0:0|h[Test]|h|r" }
        h.env.C_Item.GetItemIconByID = function(key)
            test.eq(key, linked.link, "link-only item is queried using its item link")
            return "Interface\\Icons\\Test"
        end
        h.draw(linked)
        test.eq(h.itemButton(linked).normal.texture, "Interface\\Icons\\Test", "valid link-only icon")

        local invalid = {
            {}, { value = false }, { value = true }, { value = "" }, { value = "   " },
            { value = 0 }, { value = -1 }, { value = math.huge }, { value = 0 / 0 },
            { value = 1.5 }, { value = {} }, { value = function() end },
        }
        for _, case in ipairs(invalid) do
            h.env.C_Item = { GetItemIconByID = function() return case.value end }
            h.env.GetItemIcon = function() return case.value end
            local bad = { itemId = 123, icon = case.value }
            h.draw(bad)
            local button = h.itemButton(bad)
            test.eq(button ~= nil, true, "invalid values do not interrupt binding")
            test.eq(button.normal and rawget(button.normal, "texture"), nil, "invalid icon clears old texture")
            test.eq(h.hasText("66g"), true, "remaining cells draw after invalid icon")
            test.eq(h.hasText("77g"), true, "totals draw after invalid icon")
        end

        local calls = 0
        h.env.C_Item = { GetItemIconByID = function() calls = calls + 1; return 7654 end }
        h.env.GetItemIcon = function() calls = calls + 1; return 7654 end
        for _, case in ipairs(invalid) do
            h.draw({ itemId = case.value, link = "not an item" })
        end
        for _, link in ipairs({ "", "spell:123", "item:0", "item:-1", "item:abc", "item:123bad" }) do
            h.draw({ link = link })
        end
        test.eq(calls, 0, "invalid IDs and links never reach either icon API")

        for _, icon in ipairs({ 4567, "Interface\\Icons\\Preserved" }) do
            local valid = { itemId = 123, icon = icon }
            h.draw(valid)
            test.eq(h.itemButton(valid).normal.texture, icon, "existing valid icon stays unchanged")
        end
        test.eq(calls, 0, "valid stored icons skip queries")

        local order = {}
        h.env.C_Item = { GetItemIconByID = function()
            order[#order + 1] = "modern"; error("lookup failure")
        end }
        h.env.GetItemIcon = function()
            order[#order + 1] = "legacy"; return 7654
        end
        h.draw(item)
        test.eq(table.concat(order, ","), "modern,legacy", "modern errors fall back to legacy")
        test.eq(h.itemButton(item).normal.texture, 7654, "legacy fallback survives modern error")
        h.env.C_Item.GetItemIconByID = function() return false end
        h.draw(item)
        test.eq(h.itemButton(item).normal.texture, 7654, "invalid modern result falls back to legacy")
        h.env.C_Item = false
        h.draw(item)
        test.eq(h.itemButton(item).normal.texture, 7654, "legacy-only API stays functional")

        local previous = h.itemButton(item)
        local cold = { itemId = 456, count = 3 }
        local clearedBeforeQuery = false
        h.env.C_Item = { GetItemIconByID = function()
            clearedBeforeQuery = previous.__item == nil and rawget(previous.normal, "texture") == nil
            return nil
        end }
        h.env.GetItemIcon = function() error("legacy lookup failure") end
        h.draw(cold)
        test.eq(clearedBeforeQuery, true, "old item and texture clear before lookup")
        test.eq(h.itemButton(cold), previous, "same button reused for cold item")
        test.eq(rawget(previous.normal, "texture"), nil, "cold cache never shows previous icon")
        test.eq(h.itemButton(item), nil, "previous item no longer bound")
        test.eq(h.hasText("3"), true, "quantity still draws for unknown icon")
        test.eq(h.hasText("77g"), true, "both API failures still allow totals")
        h.env.C_Item.GetItemIconByID = function() error("modern lookup failure") end
        h.draw(cold)
        test.eq(h.hasText("77g"), true, "both APIs throwing still allow totals")
        h.env.C_Item.GetItemIconByID = function() return 5432 end
        h.draw(cold)
        test.eq(previous.normal.texture, 5432, "later refresh resolves a now-ready cache")
        h.ui.Draw({ width = 600, height = 100, sections = {} })
        test.eq(previous.__item, nil, "unused pooled button drops item binding")
        test.eq(previous.__row, nil, "unused pooled button drops row binding")
        test.eq(previous.__section, nil, "unused pooled button drops section binding")
        test.eq(rawget(previous.normal, "texture"), nil, "unused pooled button drops texture")
    end
end
