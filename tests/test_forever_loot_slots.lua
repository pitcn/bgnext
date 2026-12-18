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
    test.eq(bg.FBHeight.ONYforever, 960, "Onyxia keeps its existing window height")
    local firstRows = {}
    for _, raid in ipairs(bg.ForeverRaids) do
        firstRows[#firstRows + 1] = raid.id .. "=" .. bg.GetMaxi(raid.id, 1)
    end
    test.eq(table.concat(firstRows, ", "), "UBRSforever=4, BDforever=2, HSforever=4, ONYforever=12",
        "fresh Forever ledger")
    -- UBRS keeps the per-boss rows shipped in 0.8.17-0.8.33 inside the 810-high
    -- window; other 10-player raids such as Barrow Deeps stay compact.
    local ubrsRows = { 4, 3, 3, 3, 3, 4, 3, 4, 3 }
    local sizes = { BDforever = 2, HSforever = 4, ONYforever = 10 }
    test.eq(bg.FBHeight.UBRSforever, 810, "fresh UBRS keeps the shipped 810-high window")
    for _, raid in ipairs(bg.ForeverRaids) do
        local n = #raid.bosses
        for boss = 1, n do
            local expected = raid.id == "UBRSforever" and ubrsRows[boss] or sizes[raid.id]
            if boss == (raid.id == "BDforever" and 8 or n) then expected = expected + 2 end
            test.eq(bg.GetMaxi(raid.id, boss), expected, raid.id .. " boss" .. boss)
        end
        for index, expected in ipairs({ raid.id == "BDforever" and 15 or 10, 8, 8, 5 }) do
            test.eq(bg.GetMaxi(raid.id, n + index, true), expected, raid.id .. " footer " .. index)
        end
    end

    local saved = {
        UBRSforever = { boss1 = { zhuangbei3 = "old" }, boss2 = { zhuangbei7 = "older" } },
        BDforever = { boss1 = { zhuangbei6 = "item:123", maijia6 = "Fixture", jine6 = "35" },
            boss2 = { jine7 = "", guanzhu8 = false }, boss8 = { qiankuan5 = 0 } },
        HSforever = { boss1 = { zhuangbei8 = "old" }, boss13 = { loot6 = { {} } },
            tradeTbl = { { { FB = "HSforever", b = 2, i = 7, itemID = 123 } } } },
        ONYforever = { boss1 = {}, boss2 = { zhuangbei1 = "misc" },
            boss3 = { zhuangbei1 = "fine" }, boss4 = { zhuangbei1 = "expense" },
            boss5 = { jine4 = "summary" },
            tradeTbl = { { { FB = "ONYforever", b = 1, i = 8, itemID = 90008 } } } },
    }
    -- Simulate a previously saved eight-row bill entirely in memory. Retain
    -- every field and nested identity as well as misc/fine/expense coordinates.
    local oldRows = {}
    for i = 1, 8 do
        for field in pairs({ zhuangbei = true, maijia = true, jine = true, qiankuan = true,
            loot = true, itemLevel = true, bindOnEquip = true, guanzhu = true }) do
            local value = field == "loot" and { { fixture = i } } or field .. "-" .. i
            saved.ONYforever.boss1[field .. i] = value
            oldRows[field .. i] = value
        end
    end
    local oldLedger, oldBoss = saved.ONYforever, saved.ONYforever.boss1
    bg = loadLayout({ IsForever = true }, saved)
    test.eq(bg.GetMaxi("ONYforever", 1), 12, "old eight-row Onyxia bill gains two rows")
    test.eq(saved.ONYforever, oldLedger, "upgrade retains the ledger identity")
    test.eq(saved.ONYforever.boss1, oldBoss, "upgrade retains the boss identity")
    local count = 0
    for key, value in pairs(oldBoss) do
        count = count + 1
        test.eq(value, oldRows[key], "old Onyxia field stays at " .. key)
    end
    test.eq(count, 64, "upgrade neither drops nor adds stored boss fields")
    test.eq(oldBoss.zhuangbei9, nil, "new ninth slot starts empty")
    test.eq(oldBoss.zhuangbei10, nil, "new tenth slot starts empty")
    test.eq(oldLedger.tradeTbl[1][1].b, 1, "bundled boss coordinate stays put")
    test.eq(oldLedger.tradeTbl[1][1].i, 8, "bundled slot coordinate stays put")
    test.eq(bg.GetMaxi("UBRSforever", 1), 4, "keep original capacity when row three is occupied")
    test.eq(bg.GetMaxi("UBRSforever", 2), 7, "even older seventh UBRS row is accessible")
    test.eq(bg.FBHeight.UBRSforever, 960, "retain the tall window for expanded UBRS")
    test.eq(bg.GetMaxi("UBRSforever", 7), 3, "untouched UBRS boss keeps its declared rows")
    -- A 0.8.33 ledger (three rows on The Beast) or a 0.8.34 ledger (two rows)
    -- fits the declared capacity without enlarging the window.
    local declared = loadLayout({ IsForever = true }, { UBRSforever = {
        boss7 = { zhuangbei1 = "a", zhuangbei2 = "b", zhuangbei3 = "c", maijia3 = "Fixture" },
        boss6 = { zhuangbei1 = "a", zhuangbei2 = "b" },
        tradeTbl = { { { FB = "UBRSforever", b = 8, i = 4, itemID = 123 } } } } })
    test.eq(declared.GetMaxi("UBRSforever", 7), 3, "three Beast drops fit without overflow")
    test.eq(declared.GetMaxi("UBRSforever", 6), 4, "a two-row ledger regains the declared four rows")
    test.eq(declared.GetMaxi("UBRSforever", 8), 4, "bundled fourth Drakkisath row stays reachable")
    test.eq(declared.FBHeight.UBRSforever, 810, "declared-capacity ledgers keep the 810 window")
    test.eq(declared.GetMaxi("BDforever", 1), 2, "Barrow Deeps stays compact beside UBRS")
    test.eq(bg.GetMaxi("BDforever", 1), 8, "previous eight-slot ledger still fits")
    test.eq(bg.GetMaxi("BDforever", 2), 2, "empty placeholders do not reserve rows")
    test.eq(bg.GetMaxi("BDforever", 8), 8, "zero is a recorded amount")
    test.eq(bg.GetMaxi("HSforever", 1), 8, "last old slot of a 20-player boss")
    test.eq(bg.GetMaxi("HSforever", 2), 8, "a bundled item can still reference an otherwise empty row")
    test.eq(bg.GetMaxi("HSforever", 13), 8, "loot-only row of the final boss")
    test.eq(bg.GetMaxi("HSforever", 12), 4, "other bosses compact independently")

    -- Conservatively reserve top controls, section gaps and bottom actions for
    -- both main/reconciliation tables, including occupied legacy boss rows.
    for _, version in ipairs({1, 2}) do
        local ledger = { billLayoutVersion = version }
        for b = 1, version == 1 and 8 or 9 do
            ledger["boss" .. b] = { zhuangbei40 = "fixture" }
        end
        local tall = loadLayout({ IsForever = true }, { BDforever = ledger })
        local bounds = tall.BossNumtbl.BDforever
        for col = 1, #bounds do
            local bottom = 180
            local last = bounds[col + 1] or tall.Maxb.BDforever + 2
            for b = bounds[col] + 1, last do
                bottom = bottom + tall.GetMaxi("BDforever", b, true) * 23 + 20
            end
            test.eq(bottom <= tall.FBHeight.BDforever, true, "deep ledger column stays above bottom controls")
        end
        local resolved = tall.ResolveBillLayout("BDforever", ledger)
        test.eq(tall.GetMaxi("BDforever", resolved.misc, true), 15, "both deep versions gain fifteen rows")
        test.eq(resolved.misc, version == 1 and 9 or 10, "misc coordinate remains stable")
    end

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

    bill = runtime.collectBill({ fb = "ONYforever", bosses = bg.Maxb.ONYforever,
        table = oldLedger, slotsOf = bg.GetMaxi })
    for i = 1, 8 do
        test.eq(bill.rows[i].item, oldRows["zhuangbei" .. i], "loaded Onyxia item at row " .. i)
        test.eq(bill.rows[i].buyer, oldRows["maijia" .. i], "loaded Onyxia buyer at row " .. i)
        test.eq(bill.rows[i].amount, oldRows["jine" .. i], "loaded Onyxia amount at row " .. i)
        test.eq(bill.rows[i].debt, oldRows["qiankuan" .. i], "loaded Onyxia debt at row " .. i)
    end
    test.eq(bill.rows[9].item, "", "loaded ninth slot is available")
    test.eq(bill.rows[10].item, "", "loaded tenth slot is available")
    test.eq(bill.rows[13].item, "misc", "misc remains boss two after expansion")
    test.eq(bill.rows[23].item, "fine", "fine remains boss three after expansion")
    test.eq(bill.expenses[1].name, "expense", "expense remains boss four")
    test.eq(bill.splitCount, "summary", "summary remains boss five")
    bg = loadLayout({ IsForever = true }, saved)
    test.eq(bg.GetMaxi("ONYforever", 1), 12, "reloading the same bill retains ten rows")
    for key, value in pairs(oldRows) do test.eq(oldBoss[key], value, "reload preserves " .. key) end
end
