-- The "auction result display time" control on 设置 → 自动拍卖 must sit
-- fully below the 自动拍卖UI缩放 slider. O.CreateSlider puts Low/High
-- labels and a 20px value edit under the bar, so a small h step lets the
-- new title overlap 0.5 / 0.9 / 1.5 (reproduced on Forever, 2026-12-05).
-- The same block is used on every flavor; long enUS text must wrap instead
-- of running over neighbouring controls.

local function read(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

local function localeValue(source, key)
    local pat = 'L%["' .. key:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1") .. '"%]%s*=%s*(%b"")'
    local quoted = source:match(pat)
    if quoted then
        return quoted:sub(2, -2)
    end
    local identity = source:match('L%["' .. key:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1") .. '"%]%s*=%s*true')
    if identity then
        return key
    end
    return nil
end

return function(test)
    local options = read("Core/Options.lua")
    local startPos = assert(options:find("-- 拍卖结束后结果卡片的停留时间", 1, true),
        "stay-time block comment not found")
    local linePos = assert(options:find("O.CreateLine(autoAuction, height - h)", startPos, true),
        "divider after the stay-time control not found")
    local block = options:sub(startPos, linePos - 1)

    test.eq(block:find("IsRetail", 1, true) or block:find("IsTitan", 1, true)
        or block:find("IsForever", 1, true) or block:find("IsMOP", 1, true)
        or block:find("IsTBC", 1, true) or block:find("IsVanilla", 1, true)
        or block:find("IsWLK", 1, true), nil,
        "stay-time layout has no per-flavor branch; all clients share this block")

    local firstStep = tonumber(block:match("h = h %+ (%d+)"))
    test.eq(firstStep ~= nil and firstStep >= 80, true,
        "first h step after the slider row is at least 80 (got " .. tostring(firstStep) .. ")")

    -- Slider bar (~17px) + value edit (20px) sit below the slider top.
    -- The title occupies ~18px. Keep at least a 20px gap, because some slider templates are taller than 17px.
    local sliderTopH = 30
    local sliderLabelsBottom = sliderTopH + 17 + 20
    local titleTop = sliderTopH + firstStep
    test.eq(titleTop >= sliderLabelsBottom + 20, true,
        "stay-time title starts below the slider value labels")

    test.eq(block:find("SetWordWrap(true)", 1, true) ~= nil, true,
        "stay-time title wraps long text")
    local titleWidth = tonumber(block:match("SetWidth%((%d+)%)"))
    test.eq(titleWidth ~= nil and titleWidth >= 400 and titleWidth <= 600, true,
        "stay-time title has a max width for enUS wrapping (got " .. tostring(titleWidth) .. ")")

    test.eq(block:find('SetPoint("TOPLEFT", title, "BOTTOMLEFT"', 1, true) ~= nil, true,
        "dropdown is anchored under the wrapping title, not on the slider row")

    local afterEnd = options:sub(linePos - 80, linePos)
    -- The increment immediately after the stay-time `do ... end` and before the divider.
    local secondStep = tonumber(options:sub(startPos, linePos - 1):match("end%s+h = h %+ (%d+)"))
        or tonumber(block:match("h = h %+ %d+.-h = h %+ (%d+)"))
    test.eq(secondStep ~= nil and secondStep >= 80, true,
        "second h step covers a wrapped title plus the dropdown (got " .. tostring(secondStep) .. ")")

    local key = "拍卖结果停留时间（点击结果卡片可立即关闭）"
    local zhCN = localeValue(read("Locales/zhCN.lua"), key)
    local zhTW = localeValue(read("Locales/zhTW.lua"), key)
    local enUS = localeValue(read("Locales/enUS.lua"), key)
    test.eq(zhCN ~= nil, true, "zhCN stay-time label exists")
    test.eq(zhTW ~= nil, true, "zhTW stay-time label exists")
    test.eq(enUS ~= nil, true, "enUS stay-time label exists")
    test.eq(#enUS > #zhCN, true, "enUS label is longer than zhCN and must be able to wrap")
    test.eq(#zhTW >= 10, true, "zhTW label is present and non-empty")
end