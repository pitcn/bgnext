return function(test)
    local previousCombat = InCombatLockdown
    InCombatLockdown = function() return false end
    BG = { BGNext = {} }
    test.loadClientCompat()
    BG.BGNext.LeaderToolsStore = dofile("Core/BGNext/LeaderToolsStore.lua")
    BG.BGNext.LeaderToolsRuntime = {
        currentSettlementSummary = function() return {} end,
    }
    BG.BGNext.LeaderToolsLayout = dofile("Core/BGNext/LeaderToolsLayout.lua")
    local ui = dofile("Core/BGNext/LeaderToolsUI.lua")
    test.eq(ui.buildWindow(), nil, "UI is harmless outside the game")
    test.eq(ui.installEntry(nil), nil, "entry install needs a real main frame")
    test.eq(ui.toggle(), false, "all opt-in tools disabled means no window")
    for _, method in ipairs({ "setTab", "refreshFeatureState" }) do
        test.eq(type(ui[method]), "function", method .. " is public for feature refresh")
    end
    local frame = { SetScale = function(self, value) self.scale = value end }
    local parent = { GetWidth = function() return 680 end, GetHeight = function() return 470 end }
    local scale = ui.fitToScreen(frame, parent)
    test.eq(scale < 1, true, "window shrinks to fit a narrow UI parent")
    test.eq(frame.scale, scale, "computed scale is applied to the real frame boundary")

    -- Empty states say what to do next; a filtered-out list keeps its own message.
    test.eq(ui.historyEmptyText(0, ""), "尚无本地成交摘要。拍卖成交后点“保存当前成交摘要”即可记录。", "empty history explains how to record")
    test.eq(ui.historyEmptyText(5, "x"), "没有符合条件的摘要。", "a filter with no match keeps the filter message")
    test.eq(ui.historyEmptyText(0, "x"), "尚无本地成交摘要。拍卖成交后点“保存当前成交摘要”即可记录。", "no records at all wins over the filter message")
    test.eq(ui.templatesEmptyText(), "尚无支出模板。在右侧填写名称和“项目=金额”后点“保存”。", "empty template list explains how to start")

    -- Esc closes the window like the other BGNext windows, once, never twice.
    local previousSpecial = UISpecialFrames
    UISpecialFrames = { "SomethingElse" }
    test.eq(ui.registerEscClose("BGNextLeaderToolsFrame"), true, "Esc registration succeeds")
    test.eq(ui.registerEscClose("BGNextLeaderToolsFrame"), true, "Esc registration is idempotent")
    local seen = 0
    for _, name in ipairs(UISpecialFrames) do if name == "BGNextLeaderToolsFrame" then seen = seen + 1 end end
    test.eq(seen, 1, "the frame is listed in UISpecialFrames exactly once")
    test.eq(UISpecialFrames[1], "SomethingElse", "existing entries are untouched")
    UISpecialFrames = nil
    test.eq(ui.registerEscClose("BGNextLeaderToolsFrame"), false, "no UISpecialFrames table means a harmless no-op")
    UISpecialFrames = previousSpecial

    local file = assert(io.open("Core/BGNext/LeaderToolsUI.lua", "rb"))
    local source = file:read("*a")
    file:close()
    test.eq(source:find('frame:SetSize(Layout.WIDTH, Layout.HEIGHT)', 1, true) ~= nil, true,
        "real window consumes the shared logical canvas")
    test.eq(source:find('"UIPanelScrollFrameTemplate"', 1, true) ~= nil, true,
        "auction rows use a native scroll frame")
    test.eq(source:find('panel.body:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -16, geometry.bodyBottom)', 1, true) ~= nil, true,
        "template editor reserves its footer actions")
    test.eq(source:find('panel.text:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -28, geometry.textBottom)', 1, true) ~= nil, true,
        "settlement text reserves its confirmation footer")
    test.eq(source:find('M.registerEscClose("BGNextLeaderToolsFrame")', 1, true) ~= nil, true,
        "the real window registers for Esc")
    test.eq(source:find('frame:SetScript("OnHide", function(self)', 1, true) ~= nil, true,
        "closing leader tools has an explicit focus-release lifecycle")
    test.eq(source:find('panels.templates.name', 1, true) ~= nil, true,
        "closing leader tools releases the expense-template name editor")
    test.eq(source:find('panels.history.search', 1, true) ~= nil, true,
        "closing leader tools releases the history filter editor")
    InCombatLockdown = previousCombat
end
