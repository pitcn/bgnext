-- Titan P7 combined ledger: Karazhan + Gruul's Lair + Magtheridon's Lair in
-- one table ("P7三本", key P7titan). Requested by players so one raid team
-- can record, total and pay out the three raids once.
--
-- The new table is a NEW saved key. The existing KZtitan / GLtitan ledgers
-- keep their keys, layouts and row meaning so old bills stay readable from
-- the table tabs; nothing migrates or rewrites them. Entering any of the three
-- instances now selects the combined table.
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
    local function load(flags)
        local env, bg = newEnv(flags)
        setfenv(assert(loadstring("do\n" .. layoutSource)), env)()
        setfenv(assert(loadstring("do\n" .. registrationSource)), env)()
        return env, bg
    end

    ----------------------------------------------------------------------
    -- Registration: a new table, the old two stay
    ----------------------------------------------------------------------
    local env, bg = load({ IsWLK = true, IsTitan = true })
    local order = {}
    for i, fb in ipairs(bg.FBtable) do order[fb] = i end
    test.eq(order.P7titan ~= nil, true, "the combined P7 table is registered")
    test.eq(order.KZtitan ~= nil and order.GLtitan ~= nil, true, "old Karazhan/Gruul tables stay selectable")
    test.eq(order.P7titan, order.GLtitan + 1, "combined table follows the old P7 tables")
    test.eq(#bg.FBtable, 10, "exactly one table is added")

    local info = {}
    for _, v in ipairs(bg.FBtable2) do info[v.FB] = v end
    test.eq(info.P7titan.shortName, "P7三本", "tab label is P7三本")
    test.eq(info.P7titan.phase, "P7", "phase label")
    test.eq(info.P7titan.maxplayers, 25, "25-player split")
    test.eq(info.P7titan.ID, 532, "anchored on Karazhan")

    -- Entering any of the three instances selects the combined table.
    test.eq(bg.FBIDtable[532], "P7titan", "Karazhan records into the combined table")
    test.eq(bg.FBIDtable[565], "P7titan", "Gruul's Lair records into the combined table")
    test.eq(bg.FBIDtable[544], "P7titan", "Magtheridon's Lair records into the combined table")
    -- Each instance owns its own boss range, so auto-clear and boss position
    -- can tell the three raids apart inside the one table.
    local function range(id) local r = bg.bossPositionStartEnd[id]; return r[1] .. "-" .. r[2] end
    test.eq(range(532), "1-11", "Karazhan owns rows 1-11")
    test.eq(range(565), "12-13", "Gruul's Lair owns rows 12-13")
    test.eq(range(544), "14-14", "Magtheridon's Lair owns row 14")
    test.eq(bg.FBfromBossPosition.P7titan[1].name, "P7titan", "Karazhan slots")
    test.eq(bg.FBfromBossPosition.P7titan[11].localName, "zone532", "Karazhan zone name")
    test.eq(bg.FBfromBossPosition.P7titan[12].name, "GL", "Maulgar slot is Gruul's Lair")
    test.eq(bg.FBfromBossPosition.P7titan[13].localName, "zone565", "Gruul zone name")
    test.eq(bg.FBfromBossPosition.P7titan[14].name, "ML", "Magtheridon slot")
    test.eq(bg.FBfromBossPosition.P7titan[14].localName, "zone544", "Magtheridon zone name")
    local phase = table.concat(bg.phaseFBtable.P7titan, ",")
    test.eq(phase, "KZtitan,GLtitan,P7titan", "P7 phase group lists all three tables")

    -- Old tables keep their exact shape (old bills keep their row meaning).
    test.eq(env.Maxb.KZtitan, 13, "old Karazhan layout unchanged")
    test.eq(env.Maxb.GLtitan, 5, "old Gruul layout unchanged")
    test.eq(env.Maxi.KZtitan[12], 20, "old Karazhan misc unchanged")
    test.eq(env.Maxi.GLtitan[5], 18, "old Gruul fines unchanged")
    test.eq(bg.FBHeight.KZtitan, 980, "old Karazhan window unchanged")
    test.eq(bg.FBfromBossPosition.KZtitan[11].name, "KZtitan", "old Karazhan slots unchanged")
    test.eq(bg.FBfromBossPosition.GLtitan[3].name, "ML", "old Gruul table keeps Magtheridon slot")

    ----------------------------------------------------------------------
    -- Layout: 14 bosses + misc + fines, four columns, shipped height cap
    ----------------------------------------------------------------------
    test.eq(env.Maxb.P7titan, 16, "fourteen bosses plus misc and fines")
    test.eq(env.Maxt.P7titan, 4, "four columns")
    test.eq(bg.FBWidth.P7titan, 1685, "wide window")
    test.eq(bg.FBHeight.P7titan, 940, "940 keeps Karazhan's bottom margin (emulated) below the shipped 980 cap")
    test.eq(table.concat(bg.BossNumtbl.P7titan, ","), "0,6,11,15",
        "columns: Karazhan 1-6, Karazhan 7-11, Gruul/Mag + misc, fines")
    for b = 1, 11 do test.eq(env.Maxi.P7titan[b], 5, "Karazhan boss " .. b .. " rows as before") end
    for b = 12, 14 do test.eq(env.Maxi.P7titan[b], 8, "Gruul-table boss " .. b .. " rows as before") end
    test.eq(env.Maxi.P7titan[15] >= 24, true, "misc holds Karazhan (20) and Gruul (7) trash")
    test.eq(env.Maxi.P7titan[16] >= 10, true, "fines capacity")
    test.eq(bg.zaxiang.P7titan ~= nil, true, "misc folds into the fines column")
    test.eq(bg.fakuanIsFirst.P7titan, nil, "fines column is not a fines-first column")

    -- Other families never see the combined table.
    for name, flags in pairs({
        tbc = { IsTBC = true },
        vanilla = { IsVanilla = true, IsVanilla_60 = true },
        forever = { IsVanilla = true, IsForever = true },
        wlk = { IsWLK = true, IsWLK_80 = true },
    }) do
        local e, other = load(flags)
        test.eq(e.Maxb.P7titan, nil, name .. " has no combined P7 layout")
        for _, fb in ipairs(other.FBtable) do
            test.eq(fb == "P7titan", false, name .. " does not register P7titan")
        end
    end
    local _, tbc = load({ IsTBC = true })
    test.eq(tbc.FBIDtable[565], "GL", "anniversary TBC Gruul mapping is unchanged")

    ----------------------------------------------------------------------
    -- Boss names and encounter IDs
    ----------------------------------------------------------------------
    local nsEnv, nsBG = newEnv({ IsWLK = true, IsTitan = true })
    local fn = assert(loadfile("Core/DB/DB_BossName.lua"))
    setfenv(fn, setmetatable({ BG = nsBG, tinsert = table.insert }, { __index = _G }))
    fn("BGNext", { L = nsEnv.L, Maxb = nsEnv.Maxb, enUS = true })
    local boss = nsBG.Boss
    local names = { "猎手阿图门", "莫罗斯", "贞节圣女", "歌剧院", "馆长", "邪蹄", "埃兰之影",
        "虚空幽龙", "国际象棋", "玛克扎尔王子", "夜之魇", "莫加尔大王", "屠龙者格鲁尔", "玛瑟里顿" }
    for i, name in ipairs(names) do
        test.eq(boss.P7titan["boss" .. i].name2, name, "combined boss " .. i)
    end
    for i = 1, 11 do
        test.eq(boss.P7titan["boss" .. i].color, boss.KZtitan["boss" .. i].color, "Karazhan color " .. i)
    end
    for i = 1, 3 do
        test.eq(boss.P7titan["boss" .. (11 + i)].color, boss.GLtitan["boss" .. i].color, "Gruul-table color " .. i)
    end
    test.eq(boss.P7titan.boss15.name2, "杂项", "misc follows the bosses")
    test.eq(boss.P7titan.boss16 ~= nil, true, "fines row exists")
    test.eq(boss.KZtitan.boss12.name2, "杂项", "old Karazhan names unchanged")
    test.eq(boss.GLtitan.boss3.name2, "玛瑟里顿", "old Gruul names unchanged")

    local ee, eb = newEnv({ IsWLK = true, IsTitan = true })
    eb.Loot, eb.notLootBossIDs = {}, {}
    local efn = assert(loadfile("Core/DB/DB_EncounterID.lua"))
    setfenv(efn, setmetatable({ BG = eb }, { __index = _G }))
    efn("BGNext", { L = ee.L, LibBG = {} })
    local ids = eb.Loot.encounterID
    local expected = { 652, 653, 654, 655, 656, 657, 658, 659, 660, 661, 662, 649, 650, 651 }
    test.eq(#ids.P7titan, 14, "fourteen encounters")
    for i, id in ipairs(expected) do test.eq(ids.P7titan[i][1], id, "combined encounter " .. i) end
    test.eq(#ids.KZtitan, 11, "old Karazhan encounters unchanged")
    test.eq(ids.GLtitan[3][1], 651, "old Gruul encounters unchanged")

    ----------------------------------------------------------------------
    -- Loot catalog: same items, renumbered rows
    ----------------------------------------------------------------------
    local loot = { zaXiangItems = {}, itemToBoss = {} }
    for _, fb in ipairs({ "KZtitan", "GLtitan", "P7titan" }) do
        loot[fb] = { N = { Quest = {} }, ExchangeItems = {} }
    end
    local lb = { IsTitan = true, Loot = loot }
    function lb.InsertExLoot(FB, tbl)
        for exItem, l in pairs(tbl) do
            loot[FB].ExchangeItems[exItem] = loot[FB].ExchangeItems[exItem] or {}
            for _, itemID in pairs(l.items) do
                table.insert(loot[FB].ExchangeItems[exItem], itemID)
                for _, bossInfo in pairs(l.boss) do
                    local b, hard = bossInfo:match("([^-]+)-(.+)")
                    loot[FB][hard]["boss" .. b .. "other"] = loot[FB][hard]["boss" .. b .. "other"] or {}
                    table.insert(loot[FB][hard]["boss" .. b .. "other"], itemID)
                end
            end
        end
    end
    function lb.InsertSetLoot(FB, tbl)
        for b, l in pairs(tbl) do
            for hard, _l in pairs(l) do
                loot[FB][hard]["boss" .. b .. "other"] = loot[FB][hard]["boss" .. b .. "other"] or {}
                for exItemID, items in pairs(_l) do
                    loot[FB].ExchangeItems[exItemID] = items
                    for _, itemID in pairs(items) do table.insert(loot[FB][hard]["boss" .. b .. "other"], itemID) end
                end
            end
        end
    end
    local lfn = assert(loadfile("Core/DB/DB_Loot_Titan_P7.lua"))
    setfenv(lfn, setmetatable({ BG = lb, tinsert = table.insert }, { __index = _G }))
    lfn("BGNext", {})
    local function same(a, b)
        if #(a or {}) ~= #(b or {}) then return false end
        for i = 1, #a do if a[i] ~= b[i] then return false end end
        return true
    end
    local function set(list)
        local s = {}
        for _, id in ipairs(list or {}) do s[id] = true end
        return s
    end
    local P, KZ, GL = loot.P7titan.N, loot.KZtitan.N, loot.GLtitan.N
    for _, rows in ipairs({ KZ, P, GL }) do
        local rings = 0
        for key, items in pairs(rows) do
            if key:match("^boss%d+$") then
                for _, id in ipairs(items) do
                    if id == 292883 then
                        test.eq(key, "boss10", "base ring belongs only to Prince Malchezaar")
                        rings = rings + 1
                    end
                    test.eq(id >= 292897 and id <= 292900, false, "upgraded rings are not direct drops")
                end
            end
        end
        test.eq(rings, rows == GL and 0 or 1, "one base ring in Karazhan and merged P7 only")
    end
    for b = 1, 11 do test.eq(same(P["boss" .. b], KZ["boss" .. b]), true, "Karazhan boss " .. b .. " drops") end
    for b = 1, 3 do
        test.eq(same(P["boss" .. (11 + b)], GL["boss" .. b]), true, "Gruul-table boss " .. b .. " drops")
    end
    -- Misc is the union of both misc rows, each item once.
    local misc, union = set(P.boss15), {}
    for id in pairs(set(KZ.boss12)) do union[id] = true end
    for id in pairs(set(GL.boss4)) do union[id] = true end
    local missing, extra, count = 0, 0, 0
    for id in pairs(union) do if not misc[id] then missing = missing + 1 end end
    for id in pairs(misc) do if not union[id] then extra = extra + 1 end; count = count + 1 end
    test.eq(missing, 0, "every Karazhan/Gruul misc item is on the combined misc")
    test.eq(extra, 0, "no new items on the combined misc")
    test.eq(count, #P.boss15, "no duplicate misc entries")
    -- Servants' Quarters rares stay fixed to misc (row 15 here).
    for _, id in ipairs({ 30675, 30676, 30677, 30678, 30680, 30681, 30682, 30683, 30684, 30685, 30686, 30687 }) do
        test.eq(loot.itemToBoss.P7titan[id], 15, "rare " .. id .. " fixed to combined misc")
        test.eq(loot.itemToBoss.KZtitan[id], 12, "rare " .. id .. " still fixed on old Karazhan misc")
    end
    -- Tokens and set pieces follow the renumbered boss.
    local function checkTier(fb, bossIndex, tokens, absent)
        local rows = loot[fb].N
        local drops, other = set(rows["boss" .. bossIndex]), set(rows["boss" .. bossIndex .. "other"])
        local rewards = 0
        for token, sample in pairs(tokens) do
            test.eq(drops[token], true, fb .. " row " .. bossIndex .. " token " .. token)
            local products = loot[fb].ExchangeItems[token]
            test.eq(set(products)[sample], true, fb .. " correct set slot for " .. token)
            for _, id in ipairs(products) do
                test.eq(other[id], true, fb .. " exchange item " .. id .. " follows " .. token)
                rewards = rewards + 1
            end
        end
        test.eq(rewards, 17, fb .. " full tier slot")
        test.eq(#rows["boss" .. bossIndex .. "other"], rewards, fb .. " no stale products")
        for token in pairs(absent) do
            test.eq(drops[token], nil, fb .. " old token removed " .. token)
            if fb ~= "P7titan" then test.eq(loot[fb].ExchangeItems[token], nil, fb .. " old exchange removed") end
        end
    end
    local legs = { [29765] = 29078, [29766] = 29042, [29767] = 29088 }
    local gloves = { [29756] = 28968, [29757] = 29065, [29758] = 29090 }
    checkTier("KZtitan", 5, legs, gloves)
    checkTier("GLtitan", 2, gloves, legs)
    checkTier("P7titan", 5, legs, gloves)
    checkTier("P7titan", 13, gloves, legs)
    for rows, index in pairs({ [KZ] = 12, [GL] = 4, [P] = 15 }) do
        for b = 1, index do
            test.eq(set(rows["boss" .. b])[270905] == true, b == index, "portal fragment stays in misc only")
        end
    end
    test.eq(set(P.boss10other)[29028], true, "Prince set pieces stay on Prince")
    test.eq(set(P.boss12other)[29037], true, "Maulgar set pieces on combined row 12")
    test.eq(set(P.boss14other)[29029], true, "Magtheridon set pieces on combined row 14")
    test.eq(set(P.boss14other)[28792], true, "Magtheridon head exchange on combined row 14")
    test.eq(set(loot.P7titan.ExchangeItems[32385])[28790], true, "Magtheridon exchange list")
    test.eq(P.boss3other, nil, "nothing lands on Maiden by accident")
    -- Old catalogs are unchanged.
    test.eq(set(GL.boss3other)[28792], true, "old Gruul table keeps its exchange row")

    ----------------------------------------------------------------------
    -- Auction start price (bag auctions): the combined table and its source
    -- tables are the same raid content, so a P7 item is not "unknown raid"
    -- in either. Two genuinely different raids still stay ambiguous.
    ----------------------------------------------------------------------
    test.eq(table.concat(bg.combinedRaids.P7titan, ","), "KZtitan,GLtitan", "combined table declares its sources")
    local Catalog = dofile("Core/BGNext/AuctionPriceCatalog.lua")
    BG = BG or {}
    local Runtime = dofile("Core/BGNext/AuctionPriceRuntime.lua")
    local function model(raidId, l)
        local bosses = {}
        for b = 1, 16 do bosses[b] = { id = "boss" .. b, name = "b" .. b } end
        return Catalog.build({ raidId = raidId, difficulties = { "N" }, bosses = bosses, loot = l })
    end
    local models = { KZtitan = model("KZtitan", loot.KZtitan), GLtitan = model("GLtitan", loot.GLtitan),
        P7titan = model("P7titan", loot.P7titan) }
    local function resolve(itemId, current)
        return Catalog.resolveRaidForItem(models, itemId, current,
            Runtime.sameContentRaids(bg.combinedRaids, current))
    end
    test.eq(Catalog.resolveRaidForItem(models, 28477), nil, "without context a shared item stays ambiguous")
    test.eq(resolve(28477, "P7titan"), "P7titan", "combined table owns its Attumen drop")
    test.eq(resolve(28804, "P7titan"), "P7titan", "combined table owns its Gruul drop")
    test.eq(resolve(22450, "P7titan"), "P7titan", "combined table owns a misc item of both raids")
    test.eq(resolve(28477, "KZtitan"), "KZtitan", "old Karazhan table still owns its drop")
    test.eq(resolve(28804, "GLtitan"), "GLtitan", "old Gruul table still owns its drop")
    test.eq(resolve(22450, "KZtitan"), nil, "an item of both old raids stays ambiguous in one of them, as before")
    test.eq(resolve(28477, "MCtitan"), nil, "an unrelated table does not claim a P7 item")
    test.eq(resolve(28477, "GLtitan"), nil, "a Karazhan item is not claimed by the Gruul table")
    local sets = Runtime.sameContentRaids(bg.combinedRaids, "KZtitan")
    test.eq(sets.P7titan == true and sets.GLtitan == nil, true, "a source table relates only to the combined table")
    test.eq(Runtime.sameContentRaids(bg.combinedRaids, "MCtitan"), nil, "unrelated tables have no relation")
    -- Adding the combined table must not turn genuine cross-raid ownership
    -- into a local price, or change unique ownership in unrelated raids.
    models.MCtitan = model("MCtitan", { N = { boss1 = { 22450, 91999 } } })
    test.eq(resolve(22450, "P7titan"), nil, "a misc item also owned by another raid stays ambiguous in the combined table")
    test.eq(resolve(22450, "MCtitan"), nil, "the same item stays ambiguous in the unrelated raid")
    test.eq(resolve(91999, "MCtitan"), "MCtitan", "an unrelated raid keeps its unique item")
    test.eq(resolve(91999, "P7titan"), "MCtitan", "combined context cannot claim an item absent from its catalog")
end
