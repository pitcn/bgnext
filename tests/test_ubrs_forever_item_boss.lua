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
    local function fixture(raidId, itemToBoss, full, maxb, slots)
        local e = setmetatable({}, { __index = _G })
        e._G = e
        local f = { events = {}, loads = {}, timers = {}, now = 100, messages = {}, sounds = {} }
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
        e.GetInstanceInfo = function() return "x", "raid", 1, nil, nil, nil, nil, raidId == "ONYforever" and 249 or 229 end
        e.GetRaidDifficultyID = function() return 1 end
        e.GetItemInfo = function(link)
            if type(link) == "number" then link = "item:" .. link end
            return "item", link, f.quality or 4, 60, nil, nil, nil, f.stackCount or 1, nil, 123, nil, f.typeID or 4, f.subclassID or 1, f.bindType or 1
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
            GetMaxi = function() return slots or 2 end, GetItemCount = function() return 0 end,
            LootFilterClassItem = function() return "" end, Tooltip_SetItemByID = noop,
            ItemLibMainFrame = widget(), IsHope = function() return false end,
            GetLeiTingItem = function(id) return id end,
            GetBossIndexByBossID = function(id) return raidId == "ONYforever" and id == 1084 and 1 or id end,
            After = function(delay, fn) table.insert(f.timers, { at = f.now + delay, run = fn }) end,
            OnItemLoad = function() return { ContinueOnItemLoad = function(_, fn) table.insert(f.loads, fn) end } end,
        }
        bg.PlaySound = function(sound) table.insert(f.sounds, sound) end
        bg.Boss = { [raidId] = {} }
        for b = 1, maxb or 10 do bg.Boss[raidId]["boss" .. b] = { color = "FFFFFF", name2 = "boss" .. b } end
        e.BG = bg
        for b = 1, maxb or 10 do
            e.BiaoGe[raidId]["boss" .. b] = {}
            bg.Frame[raidId]["boss" .. b] = {}
            bg.DuiZhangFrame[raidId]["boss" .. b] = {}
            for i = 1, slots or 2 do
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
        bg.FrameLootMsg.AddMessage = function(_, msg) table.insert(f.messages, msg) end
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
        f.bg, f.saved = bg, e.BiaoGe[raidId]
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
    test.eq(dropInto("UBRSforever", map, 12709, 4), 7, "The Beast item has fixed attribution without encounter")
    local beastPool = loadDB(true).Loot.UBRSforever.N.boss7
    local found = 0
    for _, id in ipairs(beastPool) do if id == 12709 then found = found + 1 end end
    test.eq(found, 1, "12709 occurs once in The Beast reference pool")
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
                    test.eq(dropInto(raidId, nil, id, 4, full, maxb), (X.shared[raidId] and X.shared[raidId][id]) or index,
                        raidId .. " item " .. id .. " goes to boss " .. index)
                end
            end
            test.eq(dropInto(raidId, nil, 99999, 4, full, maxb), maxb - 1,
                raidId .. " unmapped gear stays in misc")
        end
    end

    -- Real Forever layout capacity feeds the real loot handler. Client item
    -- metadata stays simulated; the existing filtering rules are unchanged.
    do
        local callbacks = {}
        local layoutBG = { IsForever = true, Init = function(fn) callbacks[#callbacks + 1] = fn end,
            difficultyTable = {}, diffIDTbl = {}, zaxiang = {}, fakuanIsFirst = {} }
        local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
        local env = setmetatable({ BG = layoutBG, ns = ns, tinsert = table.insert, BiaoGe = {} }, { __index = _G })
        setfenv(assert(loadfile("Core/BGNext/ForeverRaids.lua")), env)("BGNext", ns)
        local db = read("Core/DB/DB.lua")
        local layout = assert(db:match("(BG%.Maxi%s*= 40.-)    %-%- 表格基础信息"))
        local accessor = assert(db:match("(local HopeMaxi%s+if BG%.IsWLK_80.-)    local function UnitRealm"))
        setfenv(assert(loadstring(layout .. accessor)), env)()
        for _, callback in ipairs(callbacks) do callback() end
        local function onyxia()
            local f = fixture("ONYforever", nil, loadDB(true).Loot.itemToBoss,
                layoutBG.Maxb.ONYforever, layoutBG.GetMaxi("ONYforever", 1))
            f.bg.GetMaxi = layoutBG.GetMaxi
            f.events.ENCOUNTER_START[1](nil, "ENCOUNTER_START", 1084)
            return f
        end
        local f = onyxia()
        for id = 90001, 90008 do f.drop(id) end
        test.eq(f.saved.boss1.zhuangbei8, "item:90008", "Onyxia accepts eight distinct nonstacking drops")
        f.drop(18423)
        test.eq(f.saved.boss1.zhuangbei9, "item:18423", "ninth eligible drop records in boss row nine")
        f.drop(90010)
        test.eq(f.saved.boss1.zhuangbei10, "item:90010", "tenth eligible drop records in boss row ten")
        test.eq(#f.messages, 0, "no full warning through the tenth drop")
        test.eq(#f.sounds, 0, "no full sound through the tenth drop")
        f.drop(90011)
        f.drop(90012)
        test.eq(f.saved.boss1.zhuangbei12, "item:90012", "final boss gains two rows")
        f.drop(90013)
        test.eq(f.saved.boss2.zhuangbei1, "item:90013", "thirteenth drop automatically uses misc")
        test.eq(f.saved.boss2.zhuangbei2, nil, "overflow is written once")
        test.eq(#f.messages, 1, "one fallback notice")
        test.eq(f.messages[1]:find("BiaoGeInSertItem", 1, true), nil, "no redundant manual insertion")
        test.eq(#f.sounds, 0, "successful fallback needs no failure sound")

        for _, id in ipairs({ 18423, 18422, 18705, 21106 }) do
            f = onyxia()
            f.drop(id)
            test.eq(f.saved.boss1.zhuangbei1, "item:" .. id, "eligible Onyxia item records through encounter: " .. id)
            f = onyxia()
            f.bindType = 4
            f.drop(id)
            test.eq(f.at(1), nil, "quest-bound item is rejected before capacity check: " .. id)
            test.eq(f.at(2), nil, "quest-bound item does not enter misc: " .. id)
            test.eq(#f.messages, 0, "quest filter emits no full warning")
            f = onyxia()
            f.quality = 3
            f.drop(id)
            test.eq(f.at(1), nil, "item below configured quality is filtered: " .. id)
            test.eq(loadDB(true).Loot.whitelist[id], nil, "no whitelist override: " .. id)
            f = onyxia()
            f.stackCount = 20
            f.drop(id)
            test.eq(f.saved.boss2.zhuangbei1, "item:" .. id, "stackable item follows existing misc path: " .. id)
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
        test.eq((boss >= 2 and boss <= 5) or boss == 7, true, "boss in 2..5 or 7 for " .. id)
        test.eq(map[id], boss, "loaded table matches text for " .. id)
    end
    local n = 0
    for _ in pairs(map) do n = n + 1 end
    test.eq(count, 24, "24 mapped items")
    test.eq(n, 24, "loaded table has 24 items")
    for _, id in ipairs({ 12806, 12696, 262890 }) do
        test.eq(map[id], nil, "excluded item " .. id .. " absent")
    end
    -- Other clients never get the table.
    test.eq(loadDB(false).Loot.itemToBoss.UBRSforever, nil, "non-Forever clients unaffected")
end
