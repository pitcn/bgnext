return function(test)
    -- Global consistency pass (round 3): source wiring that the preview look relies on.
    local function read(path)
        local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close(); return s
    end
    local settlement = read("Core/BGNext/CurrentSettlementUI.lua")
    local about = read("Core/BGNext/About.lua")
    local guide = read("Core/BGNext/GuideUI.lua")
    local minimap = read("Core/Module/minimap.lua")

    -- Settlement: result cells, category headers and the status line join the ladder.
    test.eq(settlement:find('Style.applyInk(row.text, { role = "heading"', 1, true) ~= nil, true, "settlement header rows use the heading step")
    test.eq(settlement:find('Style.applyInk(win.statusText, { role = "sectionTitle", color = false', 1, true) ~= nil, true, "settlement status line uses the section title step and keeps its status colour")
    test.eq(settlement:find('Style.applyInk(cells.amount.text, { role = "body", color = "accent"', 1, true) ~= nil, true, "settlement amounts are body-size gold numbers")
    test.eq(settlement:find('Style.applyInk(cells.time.text, { role = "body", color = "textMuted"', 1, true) ~= nil, true, "settlement time cells are muted")

    -- About and guide: the long-form reading style.
    test.eq(about:find('Style.applyInk(body, { role = "heading", color = "textDim", plain = true })', 1, true) ~= nil, true, "about long-form body uses the 14 heading step")
    test.eq(about:find("body:SetSpacing", 1, true) ~= nil, true, "about body keeps its line spacing")
    test.eq(guide:find("line:SetSpacing(3); line.bgnextSpaced = true", 1, true) ~= nil and guide:find("line:SetSpacing(0); line.bgnextSpaced = nil", 1, true) ~= nil, true, "guide lines get airy spacing in preview and are restored in classic")

    -- Minimap menu rows: hover band and a 2px marker are created once, lazily.
    test.eq(minimap:find("hoverMark", 1, true) ~= nil, true, "minimap rows have a hover marker")
    test.eq(minimap:find('"onAccent" or "text"', 1, true) == nil, true, "minimap no longer paints a full gold hover row")
end
