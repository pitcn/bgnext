return function(test)
    for _, preview in ipairs({false, true}) do
        local env = setmetatable({ BG = { BGNext = {} }, BIAOGE_TEXT_FONT = "font" }, { __index = _G })
        local objects, panels = {}, 0
        local function widget()
            local w = { scripts = {}, shown = false }
            function w:SetScript(key, fn) self.scripts[key] = fn end
            function w:SetText(text) self.text = text end
            function w:GetStringWidth() return #(self.text or "") * 7 end
            function w:SetSize(width, height) self.width, self.height = width, height end
            function w:GetWidth() return 900 end
            function w:GetHeight() return 700 end
            function w:GetFrameLevel() return 1 end
            function w:Show() self.shown = true end
            function w:Hide() self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
            function w:IsShown() return self.shown end
            function w:CreateFontString() return widget() end
            function w:CreateTexture() return widget() end
            setmetatable(w, { __index = function(_, key)
                if key:sub(1, 2) == "__" then return nil end
                return function() end
            end })
            objects[#objects + 1] = w
            return w
        end
        env.UIParent = widget()
        env.CreateFrame = function() return widget() end
        env.BG.BGNext.ClientCompat = { registerEscClose = function() end }
        env.BG.BGNext.UIStyle = {
            isPreviewActive = function() return preview end,
            rgba = function() return 0.5, 0.5, 0.5, 1 end,
            overlay = function() return 0.05 end,
            applyPanel = function() panels = panels + 1 end,
        }
        local function load(path)
            local f = assert(loadfile(path)); setfenv(f, env); return f()
        end
        local Model = load("Core/BGNext/OwnCharacters.lua")
        local A = load("Core/BGNext/OwnCharactersAdapters.lua")
        local Catalog = load("Core/BGNext/OwnCharactersCatalog.lua")
        local View = load("Core/BGNext/OwnCharactersView.lua")
        local UI = load("Core/BGNext/OwnCharactersUI.lua")
        local Entry = load("Core/BGNext/RoleOverviewEntry.lua")
        env.BG.IsTitan = true
        env.BG.BGNext.DB = {}
        local snapshot = Model.upsert(env.BG.BGNext.DB, "titan", {
            realmId = 1, player = "Own", itemLevel = 99, level = 80,
            equipment = { [16] = { link = "item:16", itemId = 16 }, [17] = { empty = true } },
        })
        local detail = UI.equipmentDetails(snapshot)
        test.eq(#detail.slots, 19, "all local slots are represented")
        test.eq(detail.slots[16].item.link, "item:16", "detail retains local link for tooltip")
        test.eq(detail.slots[17].text, "空槽", "confirmed empty is shown explicitly")
        test.eq(detail.slots[1].text, "尚未读取", "unknown slot is not fabricated empty")
        test.eq(UI.equipmentDetails({player = "Cold"}).message, "尚无本地装备快照，请登录该角色后刷新。",
            "missing snapshot has a friendly explanation")
        local shown = 0
        local realShow = UI.ShowEquipment
        UI.ShowEquipment = function(data) shown = shown + 1; test.eq(data, snapshot); return realShow(data) end
        Entry.onRowLeftClick("raid", { realmId = 1, player = "Own" })
        test.eq(shown, 1, "left click resolves only existing local own-character snapshot")
        Entry.onRowLeftClick("raid", { realmId = 1, player = "Stranger" })
        test.eq(shown, 1, "unknown player cannot open a detail query")
        local window = UI.GetEquipmentFrame()
        test.eq(window.shown, true, "detail window is visible")
        test.eq(panels > 0, true, "detail window participates in shared theme styling")
        local target
        env.GameTooltip = {
            SetOwner = function() end, SetHyperlink = function(_, link) target = link end,
            Show = function() end, Hide = function() end,
        }
        window.slots[16].scripts.OnEnter(window.slots[16])
        test.eq(target, "item:16", "hover uses saved item link")
        window:Hide()
        test.eq(window.slots[16].__item, nil, "close drops temporary equipment references")
        -- Actual row/name/cell hit areas dispatch both gestures independently.
        UI.SetFrame(widget())
        UI.SetRowLeftHandler(Entry.onRowLeftClick)
        local deletes = 0
        UI.SetRowHandler(function() deletes = deletes + 1 end)
        local projection = View.project({ family = "titan", catalog = Catalog.forFamily("titan"),
            visibility = { resource = { equipmentDetails = true } },
            snapshots = { snapshot }, currentRealmId = 1, now = 100 })
        for _, cell in ipairs(projection.resource.rows[1].cells) do
            if cell.columnId == "equipmentDetails" then
                test.eq(#cell.items, 1, "empty slot markers do not create phantom equipment icons")
            end
        end
        UI.Draw(UI.layout(projection))
        local hits = 0
        for _, w in ipairs(objects) do
            if type(w.__row) == "table" and w.scripts.OnMouseDown then
                w.scripts.OnMouseDown(w, "LeftButton")
                w.scripts.OnMouseDown(w, "RightButton")
                hits = hits + 1
            end
        end
        test.eq(hits > 0, true, "real overview hit areas exercised")
        test.eq(shown, 1 + hits, "left clicks reach local details")
        test.eq(deletes, hits, "right clicks still reach deletion confirmation handler")
        Model.delete(env.BG.BGNext.DB, "titan", 1, "Own")
        UI.Refresh()
        test.eq(window.shown, false, "deleting a local snapshot closes its details on refresh")
        UI.ShowEquipment(snapshot)
        Entry.syncVisibility(nil, UI, false)
        test.eq(window.shown, false, "closing overview closes equipment details")
    end
end
