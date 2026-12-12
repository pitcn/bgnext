return function(test)
    local function read(path)
        local file = assert(io.open(path, "rb"))
        local source = file:read("*a")
        file:close()
        return source
    end

    local db = read("Core/DB/DB.lua")
    local layout = assert(db:match("(BG%.Maxi%s*= 40.-)    %-%- 表格基础信息"))
    local accessor = assert(db:match("(local HopeMaxi%s+if BG%.IsWLK_80.-)    local function UnitRealm"))
    local function loadLayout(flags, saved)
        local callbacks = {}
        local bg = flags
        bg.Init = function(fn) callbacks[#callbacks + 1] = fn end
        bg.difficultyTable, bg.diffIDTbl, bg.zaxiang, bg.fakuanIsFirst = {}, {}, {}, {}
        local ns = { L = setmetatable({}, { __index = function(_, k) return k end }) }
        local env = setmetatable({ BG = bg, ns = ns, tinsert = table.insert, BiaoGe = saved },
            { __index = function(_, k) if k ~= "BiaoGe" then return _G[k] end end })
        local module = assert(loadfile("Core/BGNext/ForeverRaids.lua"))
        setfenv(module, env)("BGNext", ns)
        setfenv(assert(loadstring(layout .. accessor)), env)()
        for _, fn in ipairs(callbacks) do fn() end
        return bg, ns
    end

    -- These layouts share names or maps across clients, but each uses its own
    -- pre-change boss capacities. Exercise the public row limit on each family.
    for _, sample in ipairs({
        { "IsVanilla_Sod", "BD", { 5, 5, 5, 5, 5, 5, 5 } },
        { "IsVanilla_60", "MC", { 4, 4, 4, 4, 4, 4, 4, 4, 4, 6, 8 } },
        { "IsTBC", "BT", { 3, 3, 3, 4, 5, 3, 4, 4, 4, 4, 4, 5, 5, 9 } },
        { "IsTitan", "MCtitan", { 5, 5, 5, 5, 5, 6, 5, 5, 5, 6 } },
        { "IsMOP", "TOT", { 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6 } },
        { "IsRetail", "VS", { 9, 9, 9, 9, 9, 9, 9, 9, 6, 6 } },
    }) do
        local bg = loadLayout({ [sample[1]] = true }, { BDforever = { boss1 = { zhuangbei8 = "old" } } })
        test.eq(bg.ForeverRaids, nil, sample[1] .. " excludes the Forever catalog")
        for boss, expected in ipairs(sample[3]) do
            test.eq(bg.GetMaxi(sample[2], boss), expected, sample[2] .. " boss" .. boss)
        end
    end

    local bg = loadLayout({ IsForever = true })
    local firstRows = {}
    for _, raid in ipairs(bg.ForeverRaids) do
        firstRows[#firstRows + 1] = raid.id .. "=" .. bg.GetMaxi(raid.id, 1)
    end
    test.eq(table.concat(firstRows, ", "), "UBRSforever=2, BDforever=2, HSforever=4, ONYforever=8",
        "fresh Forever ledger")
    local sizes = { UBRSforever = 2, BDforever = 2, HSforever = 4, ONYforever = 8 }
    for _, raid in ipairs(bg.ForeverRaids) do
        local n = #raid.bosses
        for boss = 1, n do
            test.eq(bg.GetMaxi(raid.id, boss), sizes[raid.id], raid.id .. " boss" .. boss)
        end
        for index, expected in ipairs({ 10, 8, 8, 5 }) do
            test.eq(bg.GetMaxi(raid.id, n + index, true), expected, raid.id .. " footer " .. index)
        end
    end

    local saved = {
        UBRSforever = { boss1 = { zhuangbei3 = "old" }, boss2 = { zhuangbei7 = "older" } },
        BDforever = { boss1 = { zhuangbei6 = "item:123", maijia6 = "Fixture", jine6 = "35" },
            boss2 = { jine7 = "", guanzhu8 = false }, boss8 = { qiankuan5 = 0 } },
        HSforever = { boss1 = { zhuangbei8 = "old" }, boss13 = { loot6 = { {} } },
            tradeTbl = { { { FB = "HSforever", b = 2, i = 7, itemID = 123 } } } },
    }
    bg = loadLayout({ IsForever = true }, saved)
    test.eq(bg.GetMaxi("UBRSforever", 1), 4, "keep original capacity when row three is occupied")
    test.eq(bg.GetMaxi("UBRSforever", 2), 7, "even older seventh UBRS row is accessible")
    test.eq(bg.FBHeight.UBRSforever, 960, "retain the tall window for expanded UBRS")
    test.eq(bg.GetMaxi("BDforever", 1), 8, "previous eight-slot ledger still fits")
    test.eq(bg.GetMaxi("BDforever", 2), 2, "empty placeholders do not reserve rows")
    test.eq(bg.GetMaxi("BDforever", 8), 8, "zero is a recorded amount")
    test.eq(bg.GetMaxi("HSforever", 1), 8, "last old slot of a 20-player boss")
    test.eq(bg.GetMaxi("HSforever", 2), 8, "a bundled item can still reference an otherwise empty row")
    test.eq(bg.GetMaxi("HSforever", 13), 8, "loot-only row of the final boss")
    test.eq(bg.GetMaxi("HSforever", 12), 4, "other bosses compact independently")

    -- The bill projection and the manual history summary use the same public
    -- bounds as the ledger widgets, auction accounting and announcements.
    bg.BGNext = {}
    local env = setmetatable({ BG = bg }, { __index = _G })
    local function loadTool(name)
        local fn = assert(loadfile("Core/BGNext/" .. name .. ".lua"))
        return setfenv(fn, env)()
    end
    loadTool("LeaderToolsStore")
    loadTool("LeaderToolsView")
    local runtime = loadTool("LeaderToolsRuntime")
    local context = { fb = "BDforever", bosses = bg.Maxb.BDforever, table = saved.BDforever,
        slotsOf = bg.GetMaxi, itemIdOf = function(item) if item == "item:123" then return 123 end end,
        root = {}, enabled = true, now = 1000 }
    local bill = runtime.collectBill(context)
    test.eq(bill.rows[6].item, "item:123", "exportable bill includes the sale in its original row")
    test.eq(bill.rows[6].amount, "35", "sale amount survives")
    test.eq(runtime.captureHistory(context), 1, "manual summary includes that sale exactly once")
    test.eq(saved.BDforever.boss1.maijia6, "Fixture", "original buyer remains in place")
end
