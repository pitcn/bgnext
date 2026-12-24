return function(test)
    local globals = {}
    for key, value in pairs(_G) do globals[key] = value end
    local ok, err = pcall(function()
        local frames = {}
        local function frame()
            local f = { scripts = {}, hooks = {} }
            function f:SetScript(k, fn) self.scripts[k] = fn end
            function f:HookScript(k, fn) self.hooks[k] = fn end
            function f:SetPoint(...) self.point = {...} end
            function f:ClearAllPoints() self.point = nil end
            function f:SetText(s) self.text = s end
            function f:GetText() return self.text or "" end
            function f:GetTextWidth() return #(self.text or "") * 6 end
            function f:SetSize(w, h) self.width, self.height = w, h end
            function f:SetWidth(w) self.width = w end
            function f:GetWidth() return self.width or 0 end
            function f:GetStringWidth() return #(self.text or "") * 6 end
            function f:SetChecked(value) self.checked = value end
            function f:GetChecked() return self.checked end
            function f:CreateFontString() return frame() end
            setmetatable(f, { __index = function(_, key)
                if key == "Text" or key == "Low" or key == "High" then
                    local child = frame(); rawset(f, key, child); return child
                end
                return function() end
            end })
            frames[#frames + 1] = f
            return f
        end
        CreateFrame = frame
        local enabled = true
        BG = { BGNext = { DB = {},
            OwnCharactersAdapters = { detect = function() return "forever" end },
            OwnCharactersCatalog = { forFamily = function()
                return { raidColumns = {}, resourceColumns = {} }
            end },
            OwnCharactersRuntime = {
                isEnabled = function() return enabled end,
                setEnabled = function(_, value) enabled = value end,
            },
        }, Init2 = function(fn) fn() end, CreateButton = frame,
            STC_g1 = function(s) return s end }
        local model = dofile("Core/BGNext/OwnCharacters.lua")
        local settings = dofile("Core/BGNext/RoleOverviewSettings.lua")
        local root = BG.BGNext.DB
        BG.BGNext.RoleOverviewEntry = { confirmDelete = function(context, _, onDeleted)
            model.delete(root, context.family, context.realmId, context.player)
            onDeleted()
        end }
        local parent = frame()
        settings.BuildPanel(parent)
        local function find(label)
            for _, f in ipairs(frames) do
                local text = rawget(f, "Text")
                if f.text == label or (text and text.text == label) then return f end
            end
            error("missing control: " .. label)
        end
        local whole = find("只看满级角色（两个区域）")
        local raid = find("团本区显示未满级角色")
        local module = find("启用角色总览")
        local family, all = find("清空当前版本角色数据"), find("清空全部角色数据")
        local function verifyLayout()
            local controls = { whole, raid, module, family, all }
            for index, control in ipairs(controls) do
                test.eq(control.point[2], parent, "same settings panel")
                if index > 1 then
                    local gap = controls[index - 1].point[4] - control.point[4]
                    test.eq(gap >= (index <= 4 and 40 or 30), true,
                        "controls have separate label/click rows")
                end
            end
            test.eq(parent.height >= -all.point[4] + 25, true, "panel contains last button")
        end
        verifyLayout() -- initial empty character list
        local initialY, initialHeight = raid.point[4], parent.height
        for _, name in ipairs({ "Alpha One", "Beta Two", "Gamma Three" }) do
            model.upsert(root, "forever", { realmId = 1, player = name })
        end
        parent.hooks.OnShow()
        verifyLayout()
        local visible = find("在总览中显示")
        test.eq(visible:GetChecked(), true, "new character defaults to checked")
        visible:SetChecked(false); visible.scripts.OnClick(visible)
        test.eq(model.isCharacterHidden(root, "forever", 1, "Alpha One"), true, "uncheck stores exact hidden identity")
        test.eq(#settings.characterOrderRows(root, "forever", model), 3, "unchecked character stays in settings")
        test.eq(find("已隐藏 1 个角色").text, "已隐藏 1 个角色", "hidden count is available")
        visible:SetChecked(true); visible.scripts.OnClick(visible)
        test.eq(model.hiddenCharacterCount(root, "forever"), 0, "rechecking restores character")
        visible:SetChecked(false); visible.scripts.OnClick(visible)
        find("显示全部已隐藏角色").scripts.OnClick()
        test.eq(model.hiddenCharacterCount(root, "forever"), 0, "show-all clears hidden list")
        test.eq(raid.point[4] < initialY, true, "raid toggle follows growing list")
        test.eq(parent.height > initialHeight, true, "panel grows with character list")
        find("删除").scripts.OnClick()
        verifyLayout()
        test.eq(raid.point[4], initialY - 52, "raid toggle follows deletion rebuild")
        model.delete(root, "forever", 1, "Beta Two")
        model.delete(root, "forever", 1, "Gamma Three")
        parent.hooks.OnShow()
        verifyLayout()
        test.eq(raid.point[4], initialY, "empty list restores all lower controls")
        test.eq(parent.height, initialHeight, "panel shrinks with list")
        raid:SetChecked(true); raid.scripts.OnClick(raid)
        test.eq(settings.raidMaxLevelOnly(root), false, "raid toggle keeps its meaning")
        test.eq(enabled, true, "raid toggle does not disable overview")
        module:SetChecked(false); module.scripts.OnClick(module)
        test.eq(enabled, false, "module toggle keeps its meaning")
        test.eq(settings.raidMaxLevelOnly(root), false, "module toggle leaves raid choice alone")
    end)
    for key in pairs(_G) do if globals[key] == nil then _G[key] = nil end end
    for key, value in pairs(globals) do _G[key] = value end
    if not ok then error(err) end
end
