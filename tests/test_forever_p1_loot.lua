return function(test)
    local X = dofile("tests/forever_p1_expected.lua")

    -- Load the real DB files in DB.xml order: Forever DB first, BlackWhiteList later.
    local function loadDB(flags)
        local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
        local saved = { BG = BG, tinsert = tinsert, pt = pt }
        local bg = { IsVanilla = true, Init = function() end }
        for k, v in pairs(flags or {}) do bg[k] = v end
        bg.Loot = setmetatable({}, { __index = function(t, k)
            local v = { N = {} }; rawset(t, k, v); return v
        end })
        if bg.IsTitan then rawset(bg.Loot, "ICC", { N = {}, Faction = {} }) end
        BG = bg
        tinsert = table.insert
        assert(loadfile("Core/BGNext/ForeverRaids.lua"))("BGNext", ns)
        assert(loadfile("Core/DB/DB_Loot_Forever.lua"))("BGNext", ns)
        assert(loadfile("Core/DB/DB_Loot_BlackWhiteList.lua"))("BGNext", ns)
        BG, tinsert, pt = saved.BG, saved.tinsert, saved.pt
        return bg
    end

    local bg = loadDB({ IsForever = true })
    local included, total = {}, 0

    -- (1) every included item sits in its boss pool and maps to that boss index
    for raid, bosses in pairs(X.included) do
        included[raid] = {}
        local map = bg.Loot.itemToBoss[raid]
        for index, ids in pairs(bosses) do
            local pool = bg.Loot[raid].N["boss" .. index]
            test.eq(#pool, #ids, raid .. " boss" .. index .. " pool size")
            local inPool = {}
            for _, id in ipairs(pool) do
                test.eq(inPool[id], nil, raid .. " boss" .. index .. " duplicate " .. id)
                inPool[id] = true
            end
            for _, id in ipairs(ids) do
                total = total + 1
                test.eq(inPool[id], true, raid .. " boss" .. index .. " has " .. id)
                test.eq(included[raid][id], nil, raid .. " item " .. id .. " is under one boss only")
                included[raid][id] = index
                if raid ~= "ONYforever" then
                    test.eq(map[id], index, raid .. " item " .. id .. " maps to boss " .. index)
                end
            end
        end
    end
    test.eq(total, (10 + 10 + 10 + 7 + 8) + (19 + 19 + 18 + 15 + 18 + 19 + 7 + 17 + 12 + 6 + 3 + 8 + 2) + 17, "included item total")

    -- (1b) 喵影 boss assignments added on 2026-12-10, including the former Kathris/Nythus conflict
    local fromMiaoying = {
        BDforever = { [278607] = 1, [278659] = 3, [278661] = 4, [278933] = 4, [278919] = 5 },
        HSforever = { [278539] = 3, [278545] = 6, [278445] = 7, [278474] = 7, [278311] = 8,
            [278538] = 8, [278389] = 10, [278410] = 10 },
    }
    for raid, items in pairs(fromMiaoying) do
        for id, index in pairs(items) do
            test.eq(included[raid][id], index, raid .. " 喵影 item " .. id .. " sits under boss " .. index)
            test.eq(bg.Loot.itemToBoss[raid][id], index, raid .. " 喵影 item " .. id .. " maps to boss " .. index)
        end
    end

    -- (1c) 喵影 2.2.50 sync on 2026-12-11: the seven items 喵影 moved back from trash to bosses, the first data for
    -- Council of Thorns / Nythus / the Wild King, and the three double-listed items kept only where Wowhead saw them drop
    local from2250 = {
        HSforever = { [278218] = 3, [278255] = 3, [278257] = 3, [278263] = 3, [279489] = 3,
            [278443] = 11, [278455] = 11, [278456] = 11, [278394] = 12, [278475] = 12, [278477] = 13, [280213] = 13,
            [278259] = 3, [278269] = 3, [278474] = 7 },
        BDforever = { [278929] = 4, [278930] = 4, [279497] = 2, [278615] = 1 },
    }
    for raid, items in pairs(from2250) do
        for id, index in pairs(items) do
            test.eq(included[raid][id], index, raid .. " 2.2.50 item " .. id .. " sits under boss " .. index)
            test.eq(bg.Loot.itemToBoss[raid][id], index, raid .. " 2.2.50 item " .. id .. " maps to boss " .. index)
        end
    end
    local function inPool(raid, index, id)
        for _, v in ipairs(bg.Loot[raid].N["boss" .. index]) do if v == id then return true end end
        return false
    end
    test.eq(inPool("HSforever", 11, 278259), false, "278259 is not duplicated under Council of Thorns")
    test.eq(inPool("HSforever", 11, 278269), false, "278269 is not duplicated under Council of Thorns")
    test.eq(inPool("HSforever", 12, 278474), false, "278474 is not duplicated under Nythus")

    -- (2) item-to-boss tables hold exactly the included items (Onyxia uses its encounter row instead)
    for _, raid in ipairs({ "BDforever", "HSforever" }) do
        local n = 0
        for id, index in pairs(bg.Loot.itemToBoss[raid]) do
            n = n + 1
            test.eq(included[raid][id], index, raid .. " map entry " .. id .. " is expected")
        end
        local want = 0
        for _ in pairs(included[raid]) do want = want + 1 end
        test.eq(n, want, raid .. " map size")
    end
    test.eq(bg.Loot.itemToBoss.ONYforever, nil, "Onyxia relies on encounter 1084")
    test.eq(bg.Loot.encounterID.ONYforever[1][1], 1084, "Onyxia boss1 keeps encounter 1084")

    -- (3) excluded items are in no pool and no map
    local function present(raid, id)
        for key, pool in pairs(bg.Loot[raid].N) do
            if type(pool) == "table" then
                for _, v in ipairs(pool) do if v == id then return key end end
            end
        end
        local map = bg.Loot.itemToBoss[raid]
        if map and map[id] then return "itemToBoss" end
    end
    for reason, ids in pairs(X.excluded) do
        for _, id in ipairs(ids) do
            for _, raid in ipairs({ "BDforever", "HSforever", "ONYforever" }) do
                test.eq(present(raid, id), nil, reason .. ": " .. id .. " absent from " .. raid)
            end
        end
    end

    -- (4) bosses without data stay empty (Umbrinoth is not added; misc rows stay empty too)
    for raid, indexes in pairs(X.empty) do
        for _, index in ipairs(indexes) do
            local pool = bg.Loot[raid].N["boss" .. index]
            test.eq(type(pool), "table", raid .. " boss" .. index .. " exists")
            test.eq(#pool, 0, raid .. " boss" .. index .. " stays empty")
        end
    end
    test.eq(bg.Loot.BDforever.N.boss10, nil, "no ninth Barrow Deeps boss row")
    test.eq(#bg.ForeverRaids[2].bosses, 8, "Barrow Deeps keeps its 8 client bosses")

    -- (5) rare ilvl 75 pieces are kept
    for _, id in ipairs(X.ilvl75) do
        local found
        for _, raid in ipairs({ "BDforever", "HSforever", "ONYforever" }) do
            found = found or present(raid, id)
        end
        test.eq(found ~= nil, true, "ilvl 75 item " .. id .. " kept")
    end

    -- (6) the global blacklist never hides an included item
    local blocked = {}
    for k, v in pairs(bg.Loot.blacklist) do
        if type(v) == "number" then blocked[v] = true end
        if type(k) == "number" then blocked[k] = true end
    end
    for raid, ids in pairs(included) do
        for id in pairs(ids) do test.eq(blocked[id], nil, raid .. " item " .. id .. " is not blacklisted") end
    end

    -- (7) UBRS data survives the load order
    test.eq(bg.Loot.itemToBoss.UBRSforever[12589], 2, "UBRS mapping intact")
    test.eq(#bg.Loot.UBRSforever.N.boss9 > 0, true, "UBRS pool intact")

    -- (8) other clients never get the tables, and the Titan branch of the black/white list
    -- (which replaces itemToBoss) neither inherits nor interferes
    local vanilla = loadDB({ IsForever = nil })
    test.eq(rawget(vanilla.Loot.itemToBoss, "BDforever"), nil, "non-Forever client has no BD map")
    test.eq(rawget(vanilla.Loot.itemToBoss, "HSforever"), nil, "non-Forever client has no HS map")
    local titan = loadDB({ IsVanilla = false, IsTitan = true })
    test.eq(titan.Loot.itemToBoss.BDforever, nil, "Titan has no BD map")
    test.eq(titan.Loot.itemToBoss.HSforever, nil, "Titan has no HS map")
    test.eq(type(titan.Loot.itemToBoss.TOCtitan), "table", "Titan keeps its own item-to-boss table")
    test.eq(rawget(titan.Loot, "BDforever"), nil, "Titan has no BD loot")
end
