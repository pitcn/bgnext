return function(test)
    -- Regression for the in-game error (Forever, 2026-12-10 13:50 CT):
    --   BGNext/Core/function2.lua:669: bad argument #1 to 'SetText' (Usage: self:SetText(text))
    -- The equipment picker (table bill and wishlist slot) fills each button inside a
    -- ContinueOnItemLoad callback. That callback can run while GetItemInfo still
    -- returns nil for the item (e.g. 278500 Convergence Plate on Forever), and the
    -- button then called EditBox:SetText(nil).
    --
    -- Loads the REAL Core/function2.lua and drives the REAL BG.SetListzhuangbei.
    -- Only client APIs and frames are fixtures. The fake EditBox:SetText rejects nil
    -- exactly like the game client does.
    local watched = {
        "BG", "CreateFrame", "GetItemInfo", "GetItemInfoInstant", "Item", "C_Item", "GetRealmID",
        "BIAOGE_TEXT_FONT", "Maxb", "format", "tinsert", "GameTooltip", "IsAltKeyDown",
        "IsShiftKeyDown", "IsControlKeyDown", "SetCursor", "UnitClass", "GetRaidDifficultyID",
        "BiaoGe",
    }
    local statGlobals = {
        "ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_INTELLECT_SHORT",
        "ITEM_MOD_SPIRIT_SHORT", "ITEM_MOD_MANA_REGENERATION", "STAT_CATEGORY_DEFENSE",
        "STAT_PARRY", "STAT_DODGE", "ITEM_MOD_BLOCK_RATING_SHORT", "ITEM_MOD_BLOCK_VALUE_SHORT",
        "ITEM_MOD_ATTACK_POWER_SHORT", "HIT_LCD", "ITEM_MOD_HIT_RATING_SHORT",
        "STAT_CRITICAL_STRIKE", "ITEM_MOD_CRIT_RATING_SHORT", "STAT_HASTE",
        "ITEM_MOD_HASTE_RATING_SHORT", "STAT_EXPERTISE", "ITEM_MOD_ARMOR_PENETRATION_RATING",
        "ITEM_MOD_SPELL_POWER_SHORT", "ITEM_MOD_MASTERY_RATING_SHORT", "STAT_MASTERY",
        "ITEM_MOD_VERSATILITY", "RESILIENCE", "ITEM_SOCKET_BONUS", "ITEM_MOD_FERAL_ATTACK_POWER",
        "ITEM_LIMIT_CATEGORY_MULTIPLE",
    }
    for _, n in ipairs(statGlobals) do watched[#watched + 1] = n end
    local saved = {}
    for _, n in ipairs(watched) do saved[n] = rawget(_G, n) end
    local function setGlobal(n, v) rawset(_G, n, v) end

    local ok, err = pcall(function()
        local noop = function() end
        local function makeFrame()
            local frame = { scripts = {}, events = {}, text = "", shown = true, width = 0, height = 0 }
            local methods = {
                SetText = function(self, value)
                    if value == nil then
                        error("Usage: self:SetText(text)", 2)
                    end
                    self.text = tostring(value)
                end,
                GetText = function(self) return self.text end,
                SetScript = function(self, name, handler) self.scripts[name] = handler end,
                GetScript = function(self, name) return self.scripts[name] end,
                HookScript = function(self, name, handler)
                    local prev = self.scripts[name]
                    self.scripts[name] = function(...)
                        if prev then prev(...) end
                        handler(...)
                    end
                end,
                RegisterEvent = function(self, event) self.events[event] = true end,
                UnregisterEvent = function(self, event) self.events[event] = nil end,
                CreateTexture = function() return makeFrame() end,
                CreateFontString = function() return makeFrame() end,
                SetSize = function(self, w, h) self.width, self.height = w, h end,
                SetWidth = function(self, w) self.width = w end,
                SetHeight = function(self, h) self.height = h end,
                GetWidth = function(self) return self.width end,
                GetHeight = function(self) return self.height end,
                Show = function(self) self.shown = true end,
                Hide = function(self) self.shown = false end,
                IsShown = function(self) return self.shown end,
                IsVisible = function(self) return self.shown end,
            }
            -- Data fields the code checks for existence (icon, bindingTex, levelText,
            -- isHaveTex, ...) must read as nil until created, like a real frame.
            local dataFields = {
                icon = true, bindingTex = true, levelText = true, isHaveTex = true, link = true,
                itemID = true, owner = true, ds = true, waitingForItemInfo = true, hopenandu = true,
                FB = true, bossnum = true, i = true, text = true,
            }
            return setmetatable(frame, { __index = function(_, key)
                if methods[key] then return methods[key] end
                if dataFields[key] then return nil end
                return noop
            end })
        end

        for _, n in ipairs(statGlobals) do setGlobal(n, "%s") end
        setGlobal("CreateFrame", function() return makeFrame() end)
        setGlobal("BIAOGE_TEXT_FONT", "font")
        setGlobal("format", string.format)
        setGlobal("tinsert", table.insert)
        setGlobal("GetRealmID", function() return 1 end)
        setGlobal("GetRaidDifficultyID", function() return 3 end)
        setGlobal("UnitClass", function() return "Warrior", "WARRIOR" end)
        setGlobal("GameTooltip", makeFrame())
        setGlobal("IsAltKeyDown", function() return false end)
        setGlobal("IsShiftKeyDown", function() return false end)
        setGlobal("IsControlKeyDown", function() return false end)
        setGlobal("SetCursor", noop)
        setGlobal("GetItemInfoInstant", function() return nil end)
        setGlobal("BiaoGe", {})
        setGlobal("GetClassColor", function() return 1, 1, 1, 1 end)
        setGlobal("CreateColor", function(r, g, b, a) return { r = r, g = g, b = b, a = a } end)

        -- Item info the "server" knows. loaded[id] = link once it is cached.
        local loaded = {}
        setGlobal("GetItemInfo", function(id)
            local link = loaded[tonumber(id) or id]
            if not link then return nil end
            return "Convergence Plate", link, 4, 75, nil, "Armor", "Plate", nil, "INVTYPE_CHEST",
                "icon", nil, 4, 4, 1
        end)
        local pending = {}
        setGlobal("Item", { CreateFromItemID = function(_, id)
            return { ContinueOnItemLoad = function(_, cb) pending[#pending + 1] = cb end }
        end })
        local function fireItemLoad()
            local list = pending
            pending = {}
            for _, cb in ipairs(list) do cb() end
        end

        local fallbackL = setmetatable({}, { __index = function(_, key) return tostring(key) end })
        local ns = {
            L = fallbackL,
            RGB = function() return 1, 1, 1 end,
            GetClassRGB = function() return 1, 1, 1 end,
            GetText_T = function(s) return tostring(s) end,
            AddTexture = function() return "" end,
            GetItemID = function(link) return tonumber(tostring(link):match("item:(%d+)")) end,
            Maxb = { HSforever = 15 },
            BossNum = function() return 1 end,
        }
        setGlobal("BG", {
            playerName = "tester",
            FB1 = "HSforever",
            MainFrame = makeFrame(),
            diffIDTbl = { HSforever = { [3] = "N" } },
            difficultyTable = { HSforever = { [1] = "N" } },
            Loot = { HSforever = { N = { boss8 = { 278500, 278299 } } } },
            STC_w1 = function(s) return s end,
            BindOnEquip = noop,
            LevelText = noop,
            IsHave = noop,
            -- Forever is neither ULD nor ICC, so the real BG.AddHText returns nil.
            AddHText = function() return nil end,
            onEnterAlpha = 0.1,
            RegisterEvent = noop,
            GameTooltip_Hide = noop,
        })
        BG.BGNext = {}
        dofile("Core/BGNext/ItemPrimaryStats.lua")
        dofile("Core/BGNext/HighlightManager.lua")
        assert(loadfile("Core/function2.lua"))("BGNext", ns)

        local function openPicker()
            local slot = makeFrame()
            slot.FB, slot.bossnum, slot.hopenandu, slot.i = "HSforever", 8, 1, 1
            BG.SetListzhuangbei(slot)
            return BG.ZhuangbeiList["button1"], BG.ZhuangbeiList["button2"]
        end

        -- (1) The reported crash: callback runs, GetItemInfo still returns nil.
        loaded = {}
        local bt1, bt2 = openPicker()
        test.eq(bt1.itemID, 278500, "picker button carries the reported item id")
        local okCall, callErr = pcall(fireItemLoad)
        test.eq(okCall, true, "item-load callback does not error when the link is nil: " .. tostring(callErr))
        test.eq(bt1.text, "278500", "unresolved item shows its item id instead of nothing")
        test.eq(bt2.text, "278299", "every unresolved button shows its own item id")
        test.eq(bt1.link, nil, "no link is invented")

        -- (2) The name arrives later through GET_ITEM_INFO_RECEIVED.
        test.eq(bt1.events["GET_ITEM_INFO_RECEIVED"], true, "unresolved button waits for item info")
        loaded[278500] = "|cffa335ee|Hitem:278500|h[Convergence Plate]|h|r"
        local onEvent = bt1:GetScript("OnEvent")
        test.eq(type(onEvent), "function", "button has an item-info event handler")
        onEvent(bt1, "GET_ITEM_INFO_RECEIVED", 111111, true)
        test.eq(bt1.text, "278500", "another item's event does not change this button")
        onEvent(bt1, "GET_ITEM_INFO_RECEIVED", 278500, false)
        test.eq(bt1.text, "278500", "a failed item-info event keeps the item id")
        onEvent(bt1, "GET_ITEM_INFO_RECEIVED", 278500, true)
        test.eq(bt1.text, loaded[278500], "button shows the item link once it is loaded")
        test.eq(bt1.link, loaded[278500], "button link is stored for click and tooltip")
        test.eq(bt1.events["GET_ITEM_INFO_RECEIVED"], nil, "button stops listening after it is filled")

        -- (3) Normal case: link already available when the callback runs.
        loaded = { [278500] = "item:278500:loaded", [278299] = "item:278299:loaded" }
        local ok1, ok2 = openPicker()
        fireItemLoad()
        test.eq(ok1.text, "item:278500:loaded", "loaded item shows its link")
        test.eq(ok2.text, "item:278299:loaded", "second loaded item shows its link")
        test.eq(ok1.events["GET_ITEM_INFO_RECEIVED"], nil, "loaded button does not listen for item info")
    end)

    for _, n in ipairs(watched) do rawset(_G, n, saved[n]) end
    if not ok then error(err, 0) end
end
