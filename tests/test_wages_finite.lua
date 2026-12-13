return function(test)
    local file = assert(io.open("Core/FBUI/FBUIfunction.lua", "rb"))
    local source = file:read("*a")
    file:close()
    local bg = { Frame = {}, FB1 = "test" }
    local settings = { options = {} }
    local env = setmetatable({ BG = bg, BiaoGe = settings, Maxb = { test = 1, other = 1 },
        format = string.format, floor = math.floor }, { __index = _G })
    local first = assert(source:find("function BG.GetWages(FB)", 1, true))
    local last = assert(source:find("local function HighlightBiaoGeSameItems", first, true))
    local fn = assert(loadstring(source:sub(first, last - 1)))
    setfenv(fn, env)()
    local income, count
    local row = { jine3 = { GetText = function() return income end },
        jine4 = { GetText = function() return count end } }
    bg.Frame.test, bg.Frame.other = { boss3 = row }, { boss3 = row }
    local function check(expected, label)
        for _, fb in ipairs({ "test", "other" }) do
            local value = bg.GetWages(fb == "test" and nil or fb)
            local number = tonumber(value)
            test.eq(number ~= nil and number == number and math.abs(number) < math.huge, true,
                label .. " is finite")
            test.eq(value, expected, label .. " preserves display convention")
        end
    end
    for _, rounding in ipairs({ 1, 0 }) do
        settings.options.moLing = rounding
        income, count = "1001", "40"
        check(rounding == 1 and 25 or "25.02", "normal participants")
        income = "0"
        check(rounding == 1 and 0 or "0.00", "zero income")
        for _, invalid in ipairs({ { "0" }, { "-2" }, {}, { "abc" }, { "" },
            { math.huge }, { -math.huge }, { 0 / 0 } }) do
            income, count = "1001", invalid[1]
            check(rounding == 1 and 0 or "0.00", "invalid participants " .. tostring(count))
            income = "0"
            check(rounding == 1 and 0 or "0.00", "zero divided by invalid participants")
        end
        income, count = "-1001", "40"
        check(rounding == 1 and -25 or "-25.02", "negative net income")
        for _, value in ipairs({ math.huge, -math.huge, 0 / 0 }) do
            income, count = value, "40"
            check(rounding == 1 and 0 or "0.00", "non-finite income")
        end
        income, count = "1e308", "1e-308"
        check(rounding == 1 and 0 or "0.00", "overflowing quotient")
    end
end
