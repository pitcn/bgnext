-- Round 5: the capsule toggle keeps the exact classic click area while its look is
-- the 36x18 capsule (the 清空表格 checks and the settings toggles).
return function(test)
    local mock = dofile("tests/options_skin_mock.lua")()
    BG = { BGNext = { DB = { settings = { uiTheme = "classic" } } }, options = {} }
    BiaoGe = { options = { alpha = 0.8 }, BGNext = BG.BGNext.DB }
    dofile("Core/BGNext/UITheme.lua")
    local Style = dofile("Core/BGNext/UIStyle.lua")

    -- Click rectangle in anchor space: left, right, top, bottom.
    local function rect(f)
        local point, _, _, x, y = f:GetPoint(1)
        x, y = x or 0, y or 0
        local w, h = f:GetWidth(), f:GetHeight()
        local left = point:find("LEFT") and x or (point:find("RIGHT") and x - w or x - w / 2)
        local top = point:find("TOP") and y or (point:find("BOTTOM") and y + h or y + h / 2)
        local l, r, t, b = f:GetHitRectInsets()
        return { left + l, left + w - r, top - t, top - h + b }
    end
    local function same(a, b)
        for i = 1, 4 do if math.abs(a[i] - b[i]) > 1e-6 then return false end end
        return true
    end

    local parent = mock.frame()
    local cases = {
        { "TOPLEFT", 20, -40, { 0, 0, 0, 0 } }, { "TOPLEFT", 10, -30, { 0, -80, -5, -5 } },
        { "BOTTOMLEFT", 5, 0, { 0, -80, -5, -5 } }, { "TOPRIGHT", -20, -40, { 0, 0, 0, 0 } },
        { "BOTTOMRIGHT", -8, 12, { -30, 0, 0, 0 } }, { "CENTER", 0, 0, { 0, -60, 0, 0 } },
        { "LEFT", 14, 0, { 0, 0, -3, -3 } },
    }
    local checks = {}
    for index, case in ipairs(cases) do
        local c = mock.frame({ button = true, check = true, width = 30, height = 30 })
        c.parent = parent
        c:SetPoint(case[1], parent, case[1], case[2], case[3])
        c:SetHitRectInsets(unpack(case[4]))
        Style.applyToggle(c, { keepCenter = true })
        checks[index] = { frame = c, classic = rect(c), label = case[1] .. " " .. table.concat(case[4], ",") }
    end

    Style.refreshAll("preview", 0.8)
    for _, entry in ipairs(checks) do
        test.eq(entry.frame:GetHeight(), 18, entry.label .. ": the capsule look is kept (18px high)")
        test.eq(entry.frame:GetWidth(), 36, entry.label .. ": the capsule look is kept (36px wide)")
        test.eq(same(rect(entry.frame), entry.classic), true, entry.label .. ": the click area equals classic")
    end
    for _ = 1, 20 do Style.refreshAll("classic", 0.8); Style.refreshAll("preview", 0.8) end
    for _, entry in ipairs(checks) do
        test.eq(same(rect(entry.frame), entry.classic), true, entry.label .. ": still equal after 20 toggles")
    end
    Style.refreshAll("classic", 0.8)
    for _, entry in ipairs(checks) do
        test.eq(same(rect(entry.frame), entry.classic), true, entry.label .. ": classic restores the click area")
        test.eq(entry.frame:GetWidth() == 30 and entry.frame:GetHeight() == 30, true, entry.label .. ": classic restores the size")
    end
end