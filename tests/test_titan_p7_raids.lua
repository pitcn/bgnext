-- Titan P7 (Karazhan / Gruul's Lair / Magtheridon's Lair) ledger tables and
-- own-character lockout columns.
--
-- Facts used here come from the Titan client's own DB2 rows (map IDs 532, 565,
-- 544; DungeonEncounter IDs 652-662, 649-650, 651). Pit confirmed on
-- 2026-12-04 that Karazhan is a 25-player raid, so the ledger uses 25. The
-- own-character columns still carry NO maxPlayers filter: the lockout size
-- the server actually reports is unconfirmed (the Map row still says 10), and
-- a wrong filter would leave the column empty forever. That last point is
-- still pending in-game acceptance.
--
-- Basic drops follow the anniversary TBC boss assignment, keeping only IDs
-- that exist in the Titan client (Pit: basic drops will not change).
-- Legendary upgrade items are not assigned to any boss. The anniversary TBC
-- loot file must never be loaded on Titan.
return function(test)
    local function read(path)
        local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close(); return s
    end
    local db = read("Core/DB/DB.lua")

    local function region(startMarker, endMarker)
        local a = assert(db:find(startMarker, 1, true), startMarker)
        local z = assert(db:find(endMarker, a, true), endMarker)
        return db:sub(a, z - 1)
    end
    local layoutSource = region("        local function AddDB(FB, width, height, maxt, maxb,",
        "    -- 表格基础信息")
    local registrationSource = region("        local function AddDB(FB, instanceID, phase, maxplayers, lootQuality,",
        "    -- 装备库获取来源过滤")

    local function newEnv(flags)
        local bg = { FBtable = {}, FBtable2 = {}, FBIDtable = {}, lootQuality = {},
            phaseFBtable = {}, bossPositionStartEnd = {}, FBfromBossPosition = {},
            FBWidth = {}, FBHeight = {}, BossNumtbl = {}, difficultyTable = {},
            diffIDTbl = {}, zaxiang = {}, fakuanIsFirst = {}, spFB = {},
            ForeverRaids = {} }
        for k, v in pairs(flags) do bg[k] = v end
        local env = setmetatable({
            BG = bg, tinsert = table.insert, UNKNOWN = "UNKNOWN",
            L = setmetatable({}, { __index = function(_, k) return k end }),
            Maxt = {}, Maxb = {}, Maxi = {}, HopeMaxb = {}, HopeMaxn = {},
            mainFrameWidth = 1275, mainFrameWidth2 = 1685,
            GetRealZoneText = function(id) return "zone" .. tostring(id) end,
        }, { __index = _G })
        return env, bg
    end

    -- Runs the real layout and registration declarations for one client family.
    local function load(flags)
        local env, bg = newEnv(flags)
        setfenv(assert(loadstring("do\n" .. layoutSource)), env)()
        setfenv(assert(loadstring("do\n" .. registrationSource)), env)()
        return env, bg
    end

    ----------------------------------------------------------------------
    -- Titan registration
    ----------------------------------------------------------------------
    local env, bg = load({ IsWLK = true, IsTitan = true })
    test.eq(bg.FB1, "MCtitan", "default raid is unchanged")
    local order = {}
    for i, fb in ipairs(bg.FBtable) do order[fb] = i end
    test.eq(order.KZtitan ~= nil and order.GLtitan ~= nil, true, "both P7 tables are registered")
    test.eq(order.KZtitan > order.ULDtitan, true, "P7 follows P6")
    test.eq(order.GLtitan, order.KZtitan + 1, "Gruul/Magtheridon table follows Karazhan")
    -- KZtitan/GLtitan plus the combined P7三本 table (test_titan_p7_merge.lua).
    test.eq(#bg.FBtable, 10, "three P7 tables are registered on Titan")

    local info = {}
    for _, v in ipairs(bg.FBtable2) do info[v.FB] = v end
    test.eq(info.KZtitan.ID, 532, "Karazhan map")
    test.eq(info.KZtitan.phase, "P7", "Karazhan phase label")
    test.eq(info.KZtitan.maxplayers, 25, "Karazhan is a 25-player raid on Titan")
    test.eq(info.GLtitan.ID, 565, "Gruul's Lair map")
    test.eq(info.GLtitan.phase, "P7", "Gruul phase label")
    test.eq(info.GLtitan.maxplayers, 25, "Gruul is a 25-player raid")

    -- Since the combined P7三本 table, all three instances select it (its
    -- ranges are asserted in test_titan_p7_merge.lua); the old tables are
    -- still selectable by hand with their own row layout.
    test.eq(bg.FBIDtable[532], "P7titan", "entering Karazhan selects the combined table")
    test.eq(bg.FBIDtable[565], "P7titan", "entering Gruul's Lair selects the combined table")
    test.eq(bg.FBIDtable[544], "P7titan", "entering Magtheridon's Lair selects the combined table")
    test.eq(bg.bossPositionStartEnd[532][1], 1, "Karazhan starts at boss 1")
    test.eq(bg.bossPositionStartEnd[532][2], 11, "Karazhan has eleven encounters")
    test.eq(bg.FBfromBossPosition.GLtitan[3].name, "ML", "third slot is Magtheridon")
    test.eq(bg.FBfromBossPosition.GLtitan[3].localName, "zone544", "third slot carries Magtheridon zone")
    test.eq(bg.FBfromBossPosition.GLtitan[1].name, "GLtitan", "first slot belongs to the Gruul table")
    test.eq(bg.FBfromBossPosition.KZtitan[11].name, "KZtitan", "last Karazhan slot")
    test.eq(bg.phaseFBtable.KZtitan[1], "KZtitan", "phase group lists Karazhan")
    test.eq(bg.phaseFBtable.KZtitan[2], "GLtitan", "phase group lists Gruul")
    test.eq(bg.phaseFBtable.KZtitan[3], "P7titan", "phase group lists the combined table")
    test.eq(bg.BossNumtbl.KZtitan[2], 6, "Karazhan columns are the TBC shape")

    -- Layout shape is the TBC KZ/GL shape.
    test.eq(env.Maxb.KZtitan, 13, "eleven bosses plus misc and fines")
    test.eq(env.Maxb.GLtitan, 5, "three bosses plus misc and fines")
    test.eq(bg.FBWidth.KZtitan, 1275, "Karazhan width")
    -- 20 misc rows fold 15 rows above fines/expenses/summary in column 3; 980
    -- (the shipped ToC height) keeps that column above the bottom controls.
    test.eq(bg.FBHeight.KZtitan, 980, "Karazhan height fits the larger misc")
    test.eq(bg.FBHeight.GLtitan, 830, "Gruul height unchanged")
    test.eq(bg.FBHeight.TOCtitan, 980, "ToC height is the existing reference")
    test.eq(env.Maxt.KZtitan, 3, "Karazhan has three columns")
    test.eq(env.Maxt.GLtitan, 2, "Gruul table has two columns")
    test.eq(env.Maxi.KZtitan[12], 20, "Karazhan misc grows for the Servants' Quarters rares")
    test.eq(env.Maxi.KZtitan[13], 10, "Karazhan fines capacity")
    test.eq(env.Maxi.GLtitan[4], 7, "Gruul misc capacity")
    test.eq(env.Maxi.GLtitan[5], 18, "Gruul fines capacity")
    test.eq(bg.zaxiang.KZtitan.i, 6, "Karazhan misc fold matches the TBC table")

    -- Existing Titan tables are not touched.
    test.eq(bg.FBIDtable[603], "ULDtitan", "P6 map unchanged")
    test.eq(env.Maxb.ULDtitan, 16, "P6 layout unchanged")
    test.eq(bg.FBIDtable[580], "SWtitan", "P5 second map unchanged")

    -- Titan never registers the anniversary keys.
    for _, fb in ipairs(bg.FBtable) do
        test.eq(fb == "KZ" or fb == "GL", false, "Titan has no anniversary KZ/GL table")
    end

    ----------------------------------------------------------------------
    -- Other families are unchanged
    ----------------------------------------------------------------------
    local tenv, tbc = load({ IsTBC = true })
    test.eq(table.concat(tbc.FBtable, ","), "KZ,GL,SSC,BT", "TBC tables are unchanged")
    test.eq(tbc.FB1, "KZ", "TBC default raid is unchanged")
    test.eq(tbc.FBIDtable[532], "KZ", "TBC Karazhan map")
    test.eq(tbc.FBIDtable[565], "GL", "TBC Gruul map")
    test.eq(tbc.FBIDtable[544], "GL", "TBC Magtheridon map")
    test.eq(tbc.bossPositionStartEnd[565][2], 3, "TBC Gruul range is unchanged")
    test.eq(tbc.bossPositionStartEnd[544][1], 3, "TBC Magtheridon slot is unchanged")
    test.eq(tbc.FBfromBossPosition.GL[3].name, "ML", "TBC Magtheridon slot name")
    test.eq(tenv.Maxb.KZ, 13, "TBC Karazhan layout is unchanged")
    test.eq(tenv.Maxb.GL, 5, "TBC Gruul layout is unchanged")
    test.eq(tbc.FBtable2[1].maxplayers, 10, "TBC Karazhan stays 10-player")
    test.eq(tbc.FBtable2[2].maxplayers, 25, "TBC Gruul stays 25-player")
    test.eq(tbc.phaseFBtable.KZ[2], "GL", "TBC phase group is unchanged")
    test.eq(tenv.Maxb.KZtitan, nil, "no Titan layout leaks into TBC")
    test.eq(tbc.FBIDtable[603], nil, "no Titan map leaks into TBC")

    for name, flags in pairs({
        vanilla = { IsVanilla = true, IsVanilla_60 = true },
        forever = { IsVanilla = true, IsForever = true },
        wlk = { IsWLK = true, IsWLK_80 = true },
        ctm = { IsCTM = true },
    }) do
        local e, other = load(flags)
        test.eq(e.Maxb.KZtitan, nil, name .. " has no Titan Karazhan layout")
        test.eq(e.Maxb.GLtitan, nil, name .. " has no Titan Gruul layout")
        test.eq(other.FBIDtable[532], nil, name .. " does not map Karazhan")
        test.eq(other.FBIDtable[565], nil, name .. " does not map Gruul")
        test.eq(other.FBIDtable[544], nil, name .. " does not map Magtheridon")
    end

    ----------------------------------------------------------------------
    -- Boss names: eleven + three, reusing the existing display names
    ----------------------------------------------------------------------
    local function loadNames(flags, maxbSeed)
        local nsEnv, nsBG = newEnv(flags)
        nsBG.Boss = nil
        local ns = { L = nsEnv.L, Maxb = nsEnv.Maxb, enUS = true }
        local fn = assert(loadfile("Core/DB/DB_BossName.lua"))
        setfenv(fn, setmetatable({ BG = nsBG, tinsert = table.insert, string = string,
            ipairs = ipairs, pairs = pairs, print = print, BG_ = nsBG }, { __index = _G }))
        fn("BGNext", ns)
        return nsBG.Boss
    end
    local titanBoss = loadNames({ IsWLK = true, IsTitan = true })
    local tbcBoss = loadNames({ IsTBC = true })
    local kzNames = { "猎手阿图门", "莫罗斯", "贞节圣女", "歌剧院", "馆长", "邪蹄", "埃兰之影",
        "虚空幽龙", "国际象棋", "玛克扎尔王子", "夜之魇" }
    for i, name in ipairs(kzNames) do
        test.eq(titanBoss.KZtitan["boss" .. i].name2, name, "Karazhan boss " .. i)
        test.eq(titanBoss.KZtitan["boss" .. i].color, tbcBoss.KZ["boss" .. i].color, "Karazhan color " .. i)
    end
    test.eq(titanBoss.KZtitan.boss12.name2, "杂项", "misc row follows the bosses")
    test.eq(titanBoss.KZtitan.boss15 ~= nil, true, "footer rows exist")
    local glNames = { "莫加尔大王", "屠龙者格鲁尔", "玛瑟里顿" }
    for i, name in ipairs(glNames) do
        test.eq(titanBoss.GLtitan["boss" .. i].name2, name, "Gruul table boss " .. i)
    end
    test.eq(titanBoss.GLtitan.boss4.name2, "杂项", "Gruul misc row")
    test.eq(tbcBoss.KZtitan, nil, "Titan names do not leak into TBC")
    test.eq(tbcBoss.KZ.boss6.name2, "邪蹄", "TBC names are untouched")

    ----------------------------------------------------------------------
    -- Encounter IDs
    ----------------------------------------------------------------------
    local function loadEncounters(flags)
        local e, b = newEnv(flags)
        b.Loot = {}
        b.notLootBossIDs = {}
        local fn = assert(loadfile("Core/DB/DB_EncounterID.lua"))
        setfenv(fn, setmetatable({ BG = b }, { __index = _G }))
        fn("BGNext", { L = e.L, LibBG = {} })
        return b.Loot.encounterID
    end
    local ids = loadEncounters({ IsWLK = true, IsTitan = true })
    local expectedKZ = { 652, 653, 654, 655, 656, 657, 658, 659, 660, 661, 662 }
    test.eq(#ids.KZtitan, 11, "eleven Karazhan encounters")
    for i, id in ipairs(expectedKZ) do
        test.eq(ids.KZtitan[i][1], id, "Karazhan encounter " .. i)
        test.eq(#ids.KZtitan[i], 1, "one event per Karazhan boss")
    end
    test.eq(#ids.GLtitan, 3, "three Gruul-table encounters")
    test.eq(ids.GLtitan[1][1], 649, "High King Maulgar")
    test.eq(ids.GLtitan[2][1], 650, "Gruul the Dragonkiller")
    test.eq(ids.GLtitan[3][1], 651, "Magtheridon")
    test.eq(ids.MCtitan[1][1], 663, "older Titan mapping is unchanged")
    test.eq(ids.ULDtitan[1][1], 744, "P6 mapping is unchanged")

    local tbcIds = loadEncounters({ IsTBC = true })
    test.eq(tbcIds.KZtitan, nil, "Titan encounters do not leak into TBC")
    test.eq(tbcIds.GLtitan, nil, "Titan encounters do not leak into TBC")
    test.eq(tbcIds.KZ[1][1], 652, "TBC mapping is unchanged")
    test.eq(tbcIds.GL[3][1], 651, "TBC mapping is unchanged")

    ----------------------------------------------------------------------
    -- Loot: Titan basic drops follow TBC assignment; TBC file never loads
    ----------------------------------------------------------------------
    local function freshLoot(fbs)
        local loot = { zaXiangItems = {}, itemToBoss = { TOCtitan = { [19961] = 5 } } }
        for _, fb in ipairs(fbs) do loot[fb] = { N = { Quest = {} }, ExchangeItems = {} } end
        return loot
    end
    local function attachLootHelpers(b)
        -- Same helpers as Core/DB/Init.lua, so set/exchange lists are real.
        function b.InsertExLoot(FB, tbl)
            for exItem, loot in pairs(tbl) do
                b.Loot[FB].ExchangeItems[exItem] = b.Loot[FB].ExchangeItems[exItem] or {}
                for _, itemID in pairs(loot.items) do
                    table.insert(b.Loot[FB].ExchangeItems[exItem], itemID)
                    for _, bossInfo in pairs(loot.boss) do
                        local boss, hard = bossInfo:match("([^-]+)-(.+)")
                        b.Loot[FB][hard]["boss" .. boss .. "other"] =
                            b.Loot[FB][hard]["boss" .. boss .. "other"] or {}
                        table.insert(b.Loot[FB][hard]["boss" .. boss .. "other"], itemID)
                    end
                end
            end
        end
        function b.InsertSetLoot(FB, tbl)
            for boss, loot in pairs(tbl) do
                for hard, _loot in pairs(loot) do
                    b.Loot[FB][hard]["boss" .. boss .. "other"] =
                        b.Loot[FB][hard]["boss" .. boss .. "other"] or {}
                    for exItemID, items in pairs(_loot) do
                        b.Loot[FB].ExchangeItems[exItemID] = items
                        for _, itemID in pairs(items) do
                            table.insert(b.Loot[FB][hard]["boss" .. boss .. "other"], itemID)
                        end
                    end
                end
            end
        end
        b.STC_y1 = function(text) return text end
    end
    local function loadLoot(path, flags, fbs)
        local e, b = newEnv(flags)
        b.Loot = freshLoot(fbs)
        b.Loot.encounterID = {}
        attachLootHelpers(b)
        local fn = assert(loadfile(path))
        setfenv(fn, setmetatable({ BG = b, QUESTS_LABEL = "Quests", tinsert = table.insert }, { __index = _G }))
        fn("BGNext", { L = e.L, LibBG = {} })
        return b.Loot
    end
    local function has(list, id)
        if type(list) ~= "table" then return false end
        for _, v in ipairs(list) do if v == id then return true end end
        return false
    end
    local titanLoot = loadLoot("Core/DB/DB_Loot_TBC.lua", { IsWLK = true, IsTitan = true },
        { "KZtitan", "GLtitan" })
    for b = 1, 12 do test.eq(titanLoot.KZtitan.N["boss" .. b], nil, "TBC drops are not loaded on Titan") end
    local tbcLoot = loadLoot("Core/DB/DB_Loot_TBC.lua", { IsTBC = true }, { "KZ", "GL", "SSC", "BT" })
    test.eq(#tbcLoot.KZ.N.boss1 > 0, true, "TBC keeps its Karazhan drops")
    test.eq(#tbcLoot.GL.N.boss1 > 0, true, "TBC keeps its Gruul drops")
    local p7 = loadLoot("Core/DB/DB_Loot_Titan_P7.lua", { IsWLK = true, IsTitan = true },
        { "KZtitan", "GLtitan", "P7titan" })
    local legendary = { 270908, 270907, 270906, 270902, 270904, 270903, 270905 }
    local function sameBasic(a, b, skip)
        skip = skip or {}
        local na, nb = 0, 0
        for _, id in ipairs(a or {}) do if not skip[id] then na = na + 1 end end
        for _, id in ipairs(b or {}) do if not skip[id] then nb = nb + 1 end end
        if na ~= nb then return false end
        local seen = {}
        for _, id in ipairs(a or {}) do
            if not skip[id] then seen[id] = (seen[id] or 0) + 1 end
        end
        for _, id in ipairs(b or {}) do
            if not skip[id] then
                if not seen[id] or seen[id] < 1 then return false end
                seen[id] = seen[id] - 1
            end
        end
        return true
    end
    local function titanTokens(list, replacements)
        local expected = {}
        for i, id in ipairs(list) do expected[i] = replacements[id] or id end
        return expected
    end
    local skipLeg = {}
    for _, id in ipairs(legendary) do skipLeg[id] = true end
    for b = 1, 11 do
        local expected = { unpack(tbcLoot.KZ.N["boss" .. b]) }
        if b == 5 then
            expected = titanTokens(expected, { [29756] = 29765, [29757] = 29766, [29758] = 29767 })
        end
        if b == 10 then
            test.eq(has(expected, 292883), false, "base ring is Titan-only")
            expected[#expected + 1] = 292883
        end
        test.eq(sameBasic(p7.KZtitan.N["boss" .. b], expected), true,
            "Karazhan boss " .. b .. " matches anniversary with Titan legs and Prince ring")
    end
    local skipMisc = { 30675, 30676, 30677, 30678, 30680, 30681, 30682, 30683, 30684, 30685, 30686, 30687 }
    for _, id in ipairs(skipMisc) do skipMisc[id] = true end
    for id in pairs(skipLeg) do skipMisc[id] = true end
    test.eq(sameBasic(p7.KZtitan.N.boss12, tbcLoot.KZ.N.boss12, skipMisc), true,
        "Karazhan misc keeps anniversary items")
    for b = 1, 3 do
        local expected = tbcLoot.GL.N["boss" .. b]
        if b == 2 then
            expected = titanTokens(expected, { [29765] = 29756, [29766] = 29757, [29767] = 29758 })
        end
        test.eq(sameBasic(p7.GLtitan.N["boss" .. b], expected), true,
            "Gruul-table boss " .. b .. " matches anniversary with Titan gloves")
    end
    test.eq(sameBasic(p7.GLtitan.N.boss4, tbcLoot.GL.N.boss4, skipLeg), true,
        "Gruul misc keeps anniversary items")
    -- Renamed Titan items stay in their anniversary slots (client supplies the new name).
    test.eq(has(p7.KZtitan.N.boss3, 28515), true, "renamed Maiden bracer stays on boss 3")
    test.eq(has(p7.KZtitan.N.boss10, 28765), true, "renamed Prince cloak stays on boss 10")
    test.eq(has(p7.KZtitan.N.boss12, 21903), true, "renamed pattern stays in Karazhan misc")
    test.eq(has(p7.KZtitan.N.boss12, 21904), true, "renamed pattern 2 stays in Karazhan misc")
    test.eq(has(p7.GLtitan.N.boss3, 32385), true, "Magtheridon token stays on boss 3")
    for _, id in ipairs(legendary) do
        test.eq(p7.zaXiangItems[id], true, "upgrade " .. id .. " is flagged as misc-on-loot")
        test.eq(has(p7.KZtitan.N.boss12, id), true, "upgrade " .. id .. " is on Karazhan misc")
        test.eq(has(p7.GLtitan.N.boss4, id), true, "upgrade " .. id .. " is on Gruul misc")
        for b = 1, 11 do
            test.eq(has(p7.KZtitan.N["boss" .. b], id), false, "upgrade " .. id .. " is not on Karazhan boss " .. b)
        end
        for b = 1, 3 do
            test.eq(has(p7.GLtitan.N["boss" .. b], id), false, "upgrade " .. id .. " is not on Gruul-table boss " .. b)
        end
    end
    -- Servants' Quarters rares (Hyakiss / Shadikith / Rokad) have no encounter
    -- event; their drops are fixed to the Karazhan misc row (boss 12).
    local rares = { 30675, 30676, 30677, 30678, 30680, 30681, 30682, 30683, 30684, 30685, 30686, 30687 }
    local mapped = 0
    for _ in pairs(p7.itemToBoss.KZtitan) do mapped = mapped + 1 end
    test.eq(mapped, #rares, "only the twelve rare drops are fixed on Karazhan")
    for _, id in ipairs(rares) do
        test.eq(p7.itemToBoss.KZtitan[id], 12, "rare drop " .. id .. " is fixed to Karazhan misc")
        test.eq(has(p7.KZtitan.N.boss12, id), true, "rare drop " .. id .. " is listed on Karazhan misc")
        for b = 1, 11 do
            test.eq(has(p7.KZtitan.N["boss" .. b], id), false, "rare drop " .. id .. " is not on boss " .. b)
        end
        test.eq(p7.zaXiangItems[id], nil, "rare drop " .. id .. " does not touch other raids")
    end
    test.eq(p7.itemToBoss.GLtitan, nil, "Gruul table has no fixed item rows")
    test.eq(p7.itemToBoss.TOCtitan[19961], 5, "existing Titan fixed rows are kept")
    test.eq(has(p7.GLtitan.ExchangeItems[32385] or {}, 28792), true, "Magtheridon token still exchanges")
    test.eq(has(p7.KZtitan.N.boss5other, 29042), true, "Curator set pieces land in other")
    test.eq(has(p7.GLtitan.N.boss1other, 29037), true, "Maulgar set pieces land in other")
    local other = loadLoot("Core/DB/DB_Loot_Titan_P7.lua", { IsTBC = true }, { "KZtitan" })
    test.eq(other.KZtitan.N.boss1, nil, "other families do not load the Titan P7 file")

    local xml = read("Core/DB/DB.xml")
    local p6 = assert(xml:find("DB_Loot_Titan_P6.lua", 1, true))
    local p7at = assert(xml:find("DB_Loot_Titan_P7.lua", 1, true), "P7 file is loaded")
    test.eq(p7at > p6, true, "P7 loads after the earlier Titan data")

    -- Filled catalogs are accepted by the real wishlist/price modules.
    local Wishlist = dofile("Core/BGNext/Wishlist.lua")
    local Price = dofile("Core/BGNext/AuctionPriceCatalog.lua")
    local bosses = {}
    for b = 1, 11 do bosses[b] = { id = "boss" .. b, name = "b" .. b } end
    local prices = Price.build({ raidId = "KZtitan", difficulties = { "N" },
        bosses = bosses, loot = p7.KZtitan })
    test.eq(prices.byItem[28477] ~= nil, true, "price catalog includes an Attumen item")
    test.eq(prices.byItem[270905] ~= nil, true, "upgrade materials appear in the catalog only via the misc row")
    test.eq(Wishlist.resolveDrop(28477, { "N" }, p7.KZtitan, 12,
        function(a, c) return a == c end, 1, 1) ~= nil, true, "wishlist resolves an Attumen drop")
    test.eq(Wishlist.resolveDrop(12345, { "N" }, p7.KZtitan, 12,
        function(a, c) return a == c end, 1, 1), nil, "wishlist still returns nothing for an unknown id")

    ----------------------------------------------------------------------
    -- Bill clearing: Titan P7 uses the 25-player split
    ----------------------------------------------------------------------
    local clear = read("Core/Module/ClearBiaoGe.lua")
    local a = assert(clear:find("            local num -- 分钱人数", 1, true))
    local z = assert(clear:find("            if num then", a, true))
    local snippet = clear:sub(a, z - 1)
    local function run(FB, opts)
        local ce = newEnv({ IsWLK = true, IsTitan = true })
        local cb = ce.BG
        cb.FBtable2 = bg.FBtable2
        function cb.GetFBinfo(id, key)
            for _, v in ipairs(cb.FBtable2) do if v.FB == id then return v[key] end end
        end
        ce.BiaoGe = { options = opts or {} }
        ce.FB = FB
        local fn = assert(loadstring(snippet .. "\nreturn num"))
        setfenv(fn, ce)
        return fn()
    end
    test.eq(run("KZtitan"), 25, "Karazhan clears to a 25-player split")
    test.eq(run("GLtitan"), 25, "Gruul clears to a 25-player split")
    test.eq(run("KZtitan", { QingKongPeople = 1, MaxPlayers_Titan = 20 }), 20,
        "the configured Titan split still applies")

    ----------------------------------------------------------------------
    -- Own-character overview
    ----------------------------------------------------------------------
    BG = { BGNext = {} }
    local Catalog = dofile("Core/BGNext/OwnCharactersCatalog.lua")
    local Adapters = dofile("Core/BGNext/OwnCharactersAdapters.lua")
    local View = dofile("Core/BGNext/OwnCharactersView.lua")
    local titanColumns = Catalog.forFamily("titan").raidColumns
    local want = {
        { id = "KZtitan", zone = 532, title = "卡拉赞", full = "卡拉赞" },
        { id = "GLtitan", zone = 565, title = "格鲁尔", full = "格鲁尔的巢穴" },
        { id = "MLtitan", zone = 544, title = "玛胖", full = "玛瑟里顿的巢穴" },
    }
    for i, w in ipairs(want) do
        test.eq(titanColumns[i].id, w.id, "P7 column " .. i .. " leads the Titan list")
        local column = Catalog.column("titan", "raid", w.id)
        test.eq(column ~= nil, true, w.id .. " exists")
        test.eq(column.zoneId, w.zone, w.id .. " zone")
        test.eq(column.title, w.title, w.id .. " short title")
        test.eq(column.fullTitle, w.full, w.id .. " full title")
        test.eq(#column.source.instanceIds, 1, w.id .. " maps a single instance")
        test.eq(column.source.instanceIds[1], w.zone, w.id .. " instance")
        test.eq(column.source.maxPlayers, nil, w.id .. " has no unconfirmed size filter")
        test.eq(Catalog.defaultVisible("titan", "raid", w.id), true, w.id .. " is visible by default")
        test.eq(Catalog.column("tbc", "raid", w.id), nil, w.id .. " does not leak into TBC")
        test.eq(Catalog.column("vanilla", "raid", w.id), nil, w.id .. " does not leak into vanilla")
        test.eq(Catalog.column("forever", "raid", w.id), nil, w.id .. " does not leak into forever")
    end
    test.eq(titanColumns[4].id, "ULDtitan", "P6 follows the new columns")

    -- Anniversary TBC columns are untouched.
    local tbcIds2 = {}
    for _, column in ipairs(Catalog.forFamily("tbc").raidColumns) do tbcIds2[column.id] = column end
    test.eq(tbcIds2.KZ.zoneId, 532, "TBC Karazhan column")
    test.eq(tbcIds2.GL.zoneId, 565, "TBC Gruul column")
    test.eq(tbcIds2.ML.zoneId, 544, "TBC Magtheridon column")
    test.eq(tbcIds2.KZ.title, "卡拉赞", "TBC Karazhan title")
    test.eq(tbcIds2.ML.title, "玛胖", "TBC Magtheridon title")
    for _, family in ipairs({ "vanilla", "forever" }) do
        for _, column in ipairs(Catalog.forFamily(family).raidColumns) do
            test.eq(column.id:find("titan") == nil, true, family .. " carries no Titan column")
        end
    end

    -- Hidden by the player stays hidden; the default only shows when unset.
    local view = View.project({
        family = "titan", catalog = Catalog.forFamily("titan"), snapshots = {},
        currentRealmId = 1, showAllRealms = false, now = 10000,
        visibility = { raid = { KZtitan = false } },
    })
    local shown = {}
    for _, column in ipairs(view.raid.columns) do shown[column.id] = true end
    test.eq(shown.KZtitan, nil, "a saved hidden choice overrides the new default")
    test.eq(shown.GLtitan, true, "other new columns stay visible")

    -- Lockout reading: only a raid lock whose instance matches produces a record.
    local function lock(instanceId, size, total, progress, isRaid, locked)
        return "Zone", 100 + instanceId, 3600, 4, locked ~= false, false, 0, isRaid ~= false,
            size, tostring(size), total, progress, false, instanceId
    end
    local function read(entries)
        local api = {
            time = function() return 10000 end,
            GetNumSavedInstances = function() return #entries end,
            GetSavedInstanceInfo = function(index) return unpack(entries[index]) end,
        }
        return Adapters.readRaidStates(api, titanColumns, "titan")
    end
    local states = read({ { lock(532, 25, 11, 4) } })
    test.eq(states.KZtitan.progress, 4, "Karazhan lockout is recorded")
    test.eq(states.KZtitan.total, 11, "Karazhan total comes from the client")
    test.eq(states.GLtitan, nil, "Karazhan does not touch Gruul")
    test.eq(states.MLtitan, nil, "Karazhan does not touch Magtheridon")
    states = read({ { lock(532, 10, 11, 11) } })
    test.eq(states.KZtitan.completed, true, "a reported size other than 25 is still the Karazhan column")
    states = read({ { lock(565, 25, 2, 1) }, { lock(544, 25, 1, 1) } })
    test.eq(states.GLtitan.progress, 1, "Gruul lockout is recorded")
    test.eq(states.GLtitan.total, 2, "Gruul has two encounters")
    test.eq(states.MLtitan.completed, true, "Magtheridon lockout is independent")
    test.eq(states.KZtitan, nil, "Gruul and Magtheridon leave Karazhan empty")
    states = read({ { lock(532, 25, 11, 11) }, { lock(565, 25, 2, 0) } })
    test.eq(states.KZtitan.completed, true, "completed Karazhan")
    test.eq(states.GLtitan.completed, nil, "Gruul unaffected by a Karazhan clear")
    test.eq(states.MLtitan, nil, "Magtheridon unaffected by a Karazhan clear")
    states = read({ { lock(532, 25, 11, 4, false) } })
    test.eq(states and states.KZtitan, nil, "a non-raid record is ignored")
    states = read({ { lock(603, 25, 14, 7) } })
    test.eq(states.ULDtitan.progress, 7, "P6 reading is unchanged")
    test.eq(states.KZtitan, nil, "other raids do not fill the new columns")

    -- The existing snapshot model keeps the new keys with the existing fields only.
    local Model = dofile("Core/BGNext/OwnCharacters.lua")
    local root = {}
    Model.upsert(root, "titan", {
        player = "Fixture", realmId = 1, level = 80,
        raidStates = {
            KZtitan = { total = 11, progress = 4, resetsAt = 20000, extra = "dropped" },
            MLtitan = { completed = true, resetsAt = 20000 },
        },
    })
    local saved = Model.get(root, "titan", 1, "Fixture")
    test.eq(saved.raidStates.KZtitan.progress, 4, "Karazhan progress is stored")
    test.eq(saved.raidStates.KZtitan.extra, nil, "only the existing raid-state fields are stored")
    test.eq(saved.raidStates.MLtitan.completed, true, "Magtheridon completion is stored")
    Model.expireRaidStates(root, 20000)
    saved = Model.get(root, "titan", 1, "Fixture")
    test.eq(saved.raidStates.KZtitan, nil, "an expired lockout is dropped as before")
end
