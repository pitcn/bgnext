return function(test)
    local globals = {}
    for key, value in pairs(_G) do globals[key] = value end
    local ok, err = pcall(function()
    local now, timers, events, messages, popup = 0, {}, {}, {}, nil
    local function frame()
        local f = { scripts = {} }
        function f:SetScript(k, fn) self.scripts[k] = fn end
        function f:SetText(s) self.text = s end
        function f:GetText() return self.text or "" end
        function f:GetStringWidth() return #(self.text or "") * 6 end
        function f:CreateFontString() return frame() end
        return setmetatable(f, { __index = function() return function() end end })
    end
    BG = { BGNext = {}, FB1 = "X", MainFrame = frame(), DuiZhangMainFrame = frame(),
        CreateButton = frame, dropDownToggle = function() end, STC_g1 = function(s) return s end,
        PlaySound = function() end,
        SendSystemMessage = function(s) messages[#messages + 1] = s end,
        After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end,
        RegisterEvent = function(event, fn)
            if type(event) == "table" then for _, e in ipairs(event) do events[e] = fn end
            else events[event] = fn end
        end }
    GetTime = function() return now end
    GetServerTime = function() return now end
    GetRealmName = function() return "Realm" end
    GetNumGroupMembers = function() return 1 end
    GetRaidRosterInfo = function() return "Partner" end
    UnitClass = function() return "Mage", "MAGE" end
    date = function() return "date" end
    wipe = function(t) for k in pairs(t) do t[k] = nil end end
    hooksecurefunc = function() end
    StaticPopupDialogs = {}
    StaticPopup_Show = function(name) popup = StaticPopupDialogs[name]; return frame() end
    ACCEPT, CANCEL = "Accept", "Cancel"
    local L = setmetatable({}, { __index = function(_, k) return k end })
    local lib = setmetatable({ Create_UIDropDownMenu = frame }, { __index = function() return function() end end })
    BG.BGNext.PlayerIdentity = dofile("Core/BGNext/PlayerIdentity.lua")
    BG.BGNext.LedgerCapture = dofile("Core/BGNext/LedgerCapture.lua")
    local sizes = { X = 1 }
    assert(loadfile("Core/Module/DuiZhang.lua"))("test", { L = L, LibBG = lib, Maxb = sizes })
    BG.DuiZhangUI()
    BG.DuiZhang0, BG.DuiZhangList = function() end, function() end
    local copied = 0
    BG.DuiZhangSet = function() copied = copied + 1 end
    local function click() BG.DuiZhangMainFrame.CaptureButton.scripts.OnClick() end
    local function advance(t)
        now = t
        local pending = timers; timers = {}
        for _, timer in ipairs(pending) do
            if timer.at <= now then timer.fn() else timers[#timers + 1] = timer end
        end
    end
    click()
    test.eq(BG.DuiZhangMainFrame.CaptureButton.text, "停止对账", "start reflects active reception")
    advance(51)
    test.eq(BG.DuiZhangMainFrame.CaptureButton.text, "开始对账", "no-header timeout restores start")
    test.eq(messages[#messages]:find("没有收到账单", 1, true) ~= nil, true, "no-header timeout explains what happened")
    click(); advance(52); click(); click() -- stop and restart must invalidate old timer
    advance(101)
    test.eq(BG.DuiZhangMainFrame.CaptureButton.text, "停止对账", "old timer cannot stop a newer request")
    advance(103)
    test.eq(BG.DuiZhangMainFrame.CaptureButton.text, "开始对账", "new request has its own deadline")
    BG.IsSecret = function() return false end
    BG.GSN = function(s) return s end
    BG.FindTableString = function(s, patterns)
        for _, pattern in ipairs(patterns) do if s:find(pattern) then return true end end
    end
    BG.MatchTableString = function() end
    strfind, strmatch, tinsert = string.find, string.match, table.insert
    local function chat(s) events.CHAT_MSG_RAID(nil, "CHAT_MSG_RAID", s, "Partner") end
    click(); chat("RaidLedger:.... 收入 ....")
    test.eq(BG.IsSavingLedger, true, "real header starts partial capture")
    advance(154)
    test.eq(BG.IsSavingLedger, nil, "partial capture is cleared at deadline")
    test.eq(BG.DuiZhangMainFrame.CaptureButton.text, "开始对账", "partial timeout also restores start")
    click(); chat("RaidLedger:.... 收入 ...."); chat("平均每人收入:")
    test.eq(#BG.sessionDuizhang, 1, "completed result remains available")
    IsInRaid = function() return false end
    events.GROUP_ROSTER_UPDATE(); events.GROUP_LEFT(nil, nil, 1)
    advance(205)
    test.eq(#BG.sessionDuizhang, 1, "completed result survives leave and old timeout")
    BiaoGe = { X = { tradeTbl = { "keep" } } }
    BG.sessionDuizhang = { { addons = "raidledger" } }; BG.lastduizhangNum = 1
    local copy = BG.DuiZhangMainFrame.ButtonCopy
    copy:Copy()
    test.eq(copied, 0, "copy entry waits for confirmation")
    test.eq(BiaoGe.X.tradeTbl[1], "keep", "opening confirmation writes nothing")
    test.eq(type(popup), "table", "copy offers confirmation")
    popup.OnAccept()
    test.eq(copied, 1, "accept executes existing copy")
    copy:Copy(); local old = popup
    BG.sessionDuizhang = {}; BG.lastduizhangNum = nil
    old.OnAccept()
    test.eq(copied, 1, "stale confirmation cannot copy another selection")
    BG.sessionDuizhang = { { addons = "raidledger" } }; BG.lastduizhangNum = 1
    sizes.X = 2
    BG.GetMaxi = function() return 1 end
    local item, price, buyer, other, mine = frame(), frame(), frame(), frame(), frame()
    item:SetText("Item A"); price:SetText("999"); buyer:SetText("Buyer")
    other:SetText("100"); mine:SetText("999")
    other.tradeTbl = {}
    BG.Frame = { X = { boss1 = { zhuangbei1 = item, jine1 = price, maijia1 = buyer } } }
    BG.DuiZhangFrame = { X = { boss1 = { otherjine1 = other, myjine1 = mine } } }
    BiaoGe.X.boss1 = { zhuangbei1 = "Item A", jine1 = "999", maijia1 = "Buyer" }
    copy:Copy()
    item:SetText("Item B"); BiaoGe.X.boss1.zhuangbei1 = "Item B"
    popup.OnAccept()
    test.eq(price.text, "999", "editing destination item invalidates pending copy")
    test.eq(copied, 1, "edited ledger cannot execute stale confirmation")
    end)
    for key in pairs(_G) do if globals[key] == nil then _G[key] = nil end end
    for key, value in pairs(globals) do _G[key] = value end
    if not ok then error(err) end
end
