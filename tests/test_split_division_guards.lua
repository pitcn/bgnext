return function(test)
    local env = setmetatable({ BG = { BGNext = {} }, floor = math.floor,
        GameTooltip = { Hide = function() end } }, { __index = _G })
    local function loadModule(path)
        local fn = assert(loadfile(path))
        return setfenv(fn, env)()
    end
    local view = loadModule("Core/BGNext/LeaderToolsView.lua")
    local checklist = loadModule("Core/BGNext/CurrentSettlementChecklist.lua")
    local bill = { rows = { { itemId = 1, item = "item:1", buyer = "Fixture", amount = "1001" } },
        expenses = {}, splitCount = "4" }
    local settlement = { trades = { { player = "Fixture", completed = true, status = "complete",
        myGold = 0, theirGold = 1001, myItems = { { itemId = 1, quantity = 1 } }, theirItems = {} } } }
    test.eq(view.settlementSummary(bill, settlement).wage, 250.25, "valid preview wage unchanged")
    for _, invalid in ipairs({ { "0" }, { "-2" }, {}, { "abc" }, { math.huge }, { 0 / 0 } }) do
        bill.splitCount = invalid[1]
        test.eq(view.settlementSummary(bill, settlement).wage, nil, "invalid preview stays unknown")
        local report = checklist.evaluate({ bill = { hasContent = true, rows = {},
            summary = { splitCount = invalid[1], netIncome = "1001", wage = "0.00" } } })
        local invalidCount = false
        for _, entry in ipairs(report.entries) do
            if entry.category == "summary" and entry.severity == "issue" then invalidCount = true end
            for _, arg in ipairs(entry.args) do
                test.eq(tostring(arg):find("inf", 1, true), nil, "checklist does not calculate infinity")
                test.eq(tostring(arg):find("nan", 1, true), nil, "checklist does not calculate NaN")
            end
        end
        test.eq(invalidCount, true, "checklist rejects invalid split before division")
    end

    local file = assert(io.open("Core/FBUI/FBUIfunction.lua", "rb"))
    local source = file:read("*a")
    file:close()
    local first = assert(source:find("function BG.UpdateZhiChuMan", 1, true))
    local last = assert(source:find("local function OnEnterZhiChuPercent", first, true))
    setfenv(assert(loadstring(source:sub(first, last - 1))), env)()
    local text = "4人"
    local label = { GetText = function() return text end }
    local money = { GetText = function() return "1001" end }
    env.BG.UpdateZhiChuMan(label, money)
    test.eq(money.hasMan.avg, 250, "per-person expense keeps integer rounding")
    for _, invalid in ipairs({ "0人", "", "abc" }) do
        text = invalid
        env.BG.UpdateZhiChuMan(label, money)
        test.eq(money.hasMan, nil, "invalid expense count clears previous average")
        test.eq(label.hasMan, nil, "invalid expense count clears previous tooltip")
    end
end
