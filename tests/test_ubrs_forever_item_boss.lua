return function(test)
    local function read(path)
        local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close(); return s
    end

    -- Load the real DB files in DB.xml order (Forever first, BlackWhiteList later)
    -- so a later reset of BG.Loot.itemToBoss would be caught here.
    local function loadDB(isForever)
        local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
        local saved = { BG = BG, tinsert = tinsert, pt = pt }
        local bg = { IsForever = isForever or nil, IsVanilla = true, Init = function() end }
        bg.Loot = setmetatable({}, { __index = function(t, k)
            local v = { N = {} }; rawset(t, k, v); return v
        end })
        BG = bg
        tinsert = table.insert
        assert(loadfile("Core/BGNext/ForeverRaids.lua"))("BGNext", ns)
        assert(loadfile("Core/DB/DB_Loot_Forever.lua"))("BGNext", ns)
        assert(loadfile("Core/DB/DB_Loot_BlackWhiteList.lua"))("BGNext", ns)
        BG, tinsert, pt = saved.BG, saved.tinsert, saved.pt
        return bg
    end

    local map = loadDB(true).Loot.itemToBoss.UBRSforever
    test.eq(type(map), "table", "Forever UBRS item-to-boss table survives DB load order")

    -- Real CHAT_MSG_LOOT handler with fixture client APIs.
    local function fixture(raidId, itemToBoss, full, maxb)
        local e = setmetatable({}, { __index = _G })
        e._G = e
        local f = { events = {}, loads = {}, timers = {}, now = 100 }
        local function noop() end
        local function widget()
            return setmetatable({ text = "", SetText = function(s, t) s.text = t end,
                GetText = function(s) return s.text end, IsVisible = function() return false end,
                CreateFontString = function() return widget() end,
                GetName = function() return "fixture" end,
            }, { __index = function() return noop end })
        end
        e.tinsert, e.strmatch, e.format = table.insert, string.match, string.format
        e.GetTime = function() return f.now end
        e.GetServerTime = e.GetTime
        e.CreateFrame = function() return widget() end
        e.SetLootMethod, e.GetLootMethod = noop, noop
        e.IsInRaid = function() return true end
        e.IsInGroup = e.IsInRaid
        e.GetInstanceInfo = function() return "x", "raid", 1, nil, nil, nil, nil, 229 end
        e.GetRaidDifficultyID = function() return 1 end
        e.GetItemInfo = function(link)
            if type(link) == "number" then link = "item:" .. link end
            return "item", link, 4, 60, nil, nil, nil, 1, nil, 123, nil, f.typeID or 4, f.subclassID or 1, 1
        end
        local function itemID(link) return type(link) == "string" and tonumber(link:match("item:(%d+)")) end
        e.GetItemInfoInstant = itemID
        e.UnitClass = function() return "Warrior", "WARRIOR" end
        local init = {}
        e.BiaoGe = { options = { autoLoot = 1 }, point = {}, [raidId] = {} }
        local bg = { IsForever = true, playerName = "Fixture", options = {}, Movetable = {},
            Init = function(fn) init[#init + 1] = fn end, Init2 = noop,
            RegisterEvent = function(names, fn)
                if type(names) == "string" then names = { names } end
                for _, n in ipairs(names) do
                    f.events[n] = f.events[n] or {}
                    table.insert(f.events[n], fn)
                end
            end,
            IsSecret = function() return false end, FB1 = raidId, FB2 = raidId,
            Loot = { blacklist = {}, whitelist = {}, stackItems = {}, noStackItems = {},
                itemToBoss = full or { UBRSforever = itemToBoss }, zaXiangItems = {} },
            lootQuality = { [raidId] = 4 }, Frame = { [raidId] = {} }, DuiZhangFrame = { [raidId] = {} },
            GetMaxi = function() return 2 end, GetItemCount = function() return 0 end,
            LootFilterClassItem = function() return "" end, Tooltip_SetItemByID = noop,
            ItemLibMainFrame = widget(), IsHope = function() return false end,
            GetLeiTingItem = function(id) return id end,
            GetBossIndexByBossID = function(id) return id end,
            After = function(delay, fn) table.insert(f.timers, { at = f.now + delay, run = fn }) end,
            OnItemLoad = function() return { ContinueOnItemLoad = function(_, fn) table.insert(f.loads, fn) end } end,
        }
        e.BG = bg
        for b = 1, maxb or 10 do
            e.BiaoGe[raidId]["boss" .. b] = {}
            bg.Frame[raidId]["boss" .. b] = {}
            bg.DuiZhangFrame[raidId]["boss" .. b] = {}
            for i = 1, 2 do
                bg.Frame[raidId]["boss" .. b]["zhuangbei" .. i] = widget()
                bg.DuiZhangFrame[raidId]["boss" .. b]["zhuangbei" .. i] = widget()
            end
        end
        for _, key in ipairs({ "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF", "LOOT_ITEM", "LOOT_ITEM_PUSHED",
            "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_MULTIPLE",
            "LOOT_ITEM_PUSHED_MULTIPLE", "LOOT_ITEM_BONUS_ROLL_SELF", "LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE" }) do
            e[key] = key:find("MULTIPLE") and (key .. ":%sx%d") or (key .. ":%s")
        end
        local ns = { L = setmetatable({}, { __index = function(_, k) return k end }), RR = "",
            GetClassRGB = function() return 1, 1, 1 end, GetItemID = itemID,
            AddTexture = function() return "" end, Maxb = { [raidId] = maxb or 10 } }
        setfenv(assert(loadfile("Core/Module/Loot.lua")), e)("BGNext", ns)
        init[1]()
        function f.drop(id)
            f.events.CHAT_MSG_LOOT[1](nil, "CHAT_MSG_LOOT", "LOOT_ITEM_SELF:item:" .. id)
            f.now = f.now + 1
            local timers = f.timers; f.timers = {}
            for _, t in ipairs(timers) do if t.at <= f.now then t.run() else table.insert(f.timers, t) end end
        end
        -- Recipes fill a row from its last slot, so look at every slot.
        function f.at(b)
            local row = e.BiaoGe[raidId]["boss" .. b]
            return row.zhuangbei1 or row.zhuangbei2
        end
        return f
    end

    local function dropInto(raidId, itemToBoss, id, typeID, full, maxb)
        local f = fixture(raidId, itemToBoss, full, maxb)
        f.typeID = typeID
        -- No encounter event: exactly the Forever situation for these four bosses.
        f.drop(id)
        for b = 1, maxb or 10 do
            if f.at(b) then return b end
        end
    end

    -- (1) gear lands on its boss, not misc (Maxb - 1 = 9)
    test.eq(dropInto("UBRSforever", map, 12930, 4), 3, "杰德 gear goes to boss 3")
    test.eq(dropInto("UBRSforever", map, 16669, 4), 5, "盖斯 gear goes to boss 5")
    -- (2) recipes go to their boss
    test.eq(dropInto("UBRSforever", map, 12834, 9), 4, "古拉鲁克 plan goes to boss 4")
    test.eq(dropInto("UBRSforever", map, 18657, 9), 2, "索拉卡 plan goes to boss 2")
    test.eq(dropInto("UBRSforever", map, 13522, 9), 5, "盖斯 recipe goes to boss 5")
    -- (3) unmapped items stay in misc
    test.eq(dropInto("UBRSforever", map, 15730, 9), 9, "unmapped recipe stays in misc")
    test.eq(dropInto("UBRSforever", map, 99999, 9), 9, "unknown recipe stays in misc")
    -- (4) other instances are unaffected
    test.eq(dropInto("BDforever", map, 12834, 9), 9, "other raid recipe stays in misc")

    -- (6) P1 raids have no encounter rows either: every included item must reach its own
    -- boss through the real Loot.lua handler, and unmapped gear still goes to misc.
    do
        local X = dofile("tests/forever_p1_expected.lua")
        local full = loadDB(true).Loot.itemToBoss
        for _, raid in ipairs({ { "BDforever", 10 }, { "HSforever", 15 } }) do
            local raidId, maxb = raid[1], raid[2]
            for index, ids in pairs(X.included[raidId]) do
                for _, id in ipairs(ids) do
                    test.eq(dropInto(raidId, nil, id, 4, full, maxb), index,
                        raidId .. " item " .. id .. " goes to boss " .. index)
                end
            end
            test.eq(dropInto(raidId, nil, 99999, 4, full, maxb), maxb - 1,
                raidId .. " unmapped gear stays in misc")
        end
    end

    -- (5) data sanity from the file text
    local text = read("Core/DB/DB_Loot_Forever.lua")
    local block = assert(text:match("itemToBoss%.UBRSforever%s*=%s*(%b{})"), "table literal present")
    local seen, count = {}, 0
    for id, boss in block:gmatch("%[(%d+)%]%s*=%s*(%d+)") do
        id, boss = tonumber(id), tonumber(boss)
        test.eq(seen[id], nil, "no duplicate id " .. id)
        seen[id] = boss
        count = count + 1
        test.eq(boss >= 2 and boss <= 5, true, "boss in 2..5 for " .. id)
        test.eq(map[id], boss, "loaded table matches text for " .. id)
    end
    local n = 0
    for _ in pairs(map) do n = n + 1 end
    test.eq(count, 23, "23 mapped items")
    test.eq(n, 23, "loaded table has 23 items")
    for _, id in ipairs({ 12806, 12696, 262890 }) do
        test.eq(map[id], nil, "excluded item " .. id .. " absent")
    end
    -- Other clients never get the table.
    test.eq(loadDB(false).Loot.itemToBoss.UBRSforever, nil, "non-Forever clients unaffected")
end
