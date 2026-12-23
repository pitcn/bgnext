return function(test)
    local saved = {}
    local function global(k, v) saved[k] = { _G[k] }; _G[k] = v end
    local function widget()
        local w = { scripts = {}, shown = false }
        for _, k in ipairs({"SetPoint", "ClearAllPoints", "SetSize", "SetFrameStrata", "SetBackdrop", "SetBackdropColor",
            "SetBackdropBorderColor", "EnableMouse", "SetFont", "SetWidth", "SetJustifyH", "SetWordWrap"}) do w[k] = function() end end
        function w:SetText(t) self.text = t end
        function w:SetScript(k, f) self.scripts[k] = f end
        function w:Show() self.shown = true end
        function w:Hide() self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
        function w:GetStringWidth() return #(self.text or "") * 7 end
        function w:GetStringHeight() return 180 end
        function w:GetFontString() return self end
        function w:CreateFontString() return widget() end
        function w:Click() if self.scripts.OnClick then self.scripts.OnClick(self) end end
        return w
    end
    global("CreateFrame", widget); global("UIParent", {}); global("BIAOGE_TEXT_FONT", "font")
    global("GetServerTime", function() return 1000 end)
    global("GetMoney", function() return 876543 end)
    global("InCombatLockdown", function() return false end)
    global("UnitIsDeadOrGhost", function() return false end)
    global("date", os.date)
    local old = BG
    BG = { BGNext = { DB = {} }, playerName = "Owner", realmName = "Realm", FB1 = "MC",
        FBMainFrame = widget(), ButtonQingKong = widget(), CreateButton = widget,
        GetFBinfo = function(fb) return fb end }
    BG.BGNext.ClientCompat = { registerEscClose = function() end }
    local M = dofile("Core/BGNext/StartingBalance.lua")
    local U = assert(loadfile("Core/BGNext/StartingBalanceUI.lua"))("BGNext", { L = setmetatable({}, {__index = function(_, k) return k end}) })
    U.install({ context = function() return {fb = "MC", id = 409, diff = 14} end, invalidate = function() U.cancelConfirmation() end })
    local c = {fb = "MC", id = 409, diff = 14, player = "Owner", realm = "Realm"}
    M.offer(BG.BGNext.DB, c, 123456, 1000, "entry")
    U.entry:Click()
    test.eq(U.frame.message.text:find("尚未确认", 1, true) ~= nil, true, "pending is visible without clear prompt")
    U.frame.confirm:Click()
    test.eq(BG.BGNext.DB.startingBalance.confirmed, nil, "separate review before confirmation")
    U.frame:Hide()
    U.frame.accept:Click()
    test.eq(BG.BGNext.DB.startingBalance.confirmed, nil, "Esc/hide never accepts")
    U.entry:Click(); U.frame.confirm:Click(); U.frame.accept:Click()
    test.eq(BG.BGNext.DB.startingBalance.confirmed.money, 123456, "explicit amount confirmation")
    U.frame.manual:Click(); U.frame.cancel:Click()
    test.eq(BG.BGNext.DB.startingBalance.confirmed.money, 123456, "manual cancel preserves previous amount")
    U.frame.manual:Click(); U.frame.accept:Click()
    test.eq(BG.BGNext.DB.startingBalance.confirmed.money, 876543, "manual takes actual current copper amount")
    U.frame.manual:Click()
    BG.FB1 = "Other"
    U.frame.accept:Click()
    test.eq(BG.BGNext.DB.startingBalance.confirmed.money, 876543, "table change invalidates confirmation")
    BG.FB1 = "MC"
    U.frame.manual:Click()
    M.offer(BG.BGNext.DB, c, 999, 1000, "entry")
    U.frame.accept:Click()
    test.eq(BG.BGNext.DB.startingBalance.pending.money, 999, "new candidate invalidates old manual confirmation")
    U.frame.clear:Click(); U.frame.accept:Click()
    test.eq(BG.BGNext.DB.startingBalance, nil, "explicit clear removes all C3 amounts")
    U.frame.auto:Click()
    test.eq(BG.BGNext.DB.settings.autoStartingBalance, false, "independent auto switch")
    U.frame.manual:Click(); U.frame.accept:Click()
    test.eq(BG.BGNext.DB.startingBalance.confirmed.money, 876543, "manual entry remains available when automatic sampling disabled")
    BG = old
    for k, v in pairs(saved) do _G[k] = v[1] end
end
