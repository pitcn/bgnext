-- Loads the real Core/Module/ClearBiaoGe.lua and the real prompt modules and
-- drives both clients' event paths end to end: RAID_INSTANCE_WELCOME ->
-- UPDATE_INSTANCE_INFO and GROUP_ROSTER_UPDATE. The old StaticPopup must stay
-- silent, and the addon-owned frame must provide all four choices.

local function readFile(path)
    local f = assert(io.open(path, "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

local function newWidget(kind, name, registry)
    local w = { kind = kind, name = name, scripts = {}, text = "", shown = false }
    local function chain(self) return self end
    for _, m in ipairs({ "SetSize", "SetPoint", "ClearAllPoints", "SetFrameStrata", "SetBackdrop",
        "SetBackdropColor", "SetBackdropBorderColor", "EnableMouse", "SetFont", "SetTextColor",
        "SetJustifyH", "SetWordWrap", "SetWidth", "SetAllPoints", "RegisterForClicks", "SetFormattedText" }) do
        w[m] = chain
    end
    function w:SetText(t) self.text = t end
    function w:GetText() return self.text end
    function w:SetScript(n, f) self.scripts[n] = f end
    function w:Show() self.shown = true end
    function w:Hide()
        if self.shown then
            self.shown = false
            if self.scripts.OnHide then self.scripts.OnHide(self) end
        end
    end
    function w:GetWidth() return 100 end
    function w:GetStringWidth() return 80 end
    function w:GetStringHeight() return 30 end
    function w:CreateFontString() return newWidget("FontString", nil, registry) end
    function w:GetFontString() self.fontString = self.fontString or newWidget("FontString", nil, registry); return self.fontString end
    function w:Click() if self.scripts.OnClick then self.scripts.OnClick(self, "LeftButton") end end
    if name and registry then registry[name] = w end
    return w
end

return function(test)
    local saved = {}
    local function setG(k, v) if saved[k] == nil then saved[k] = { _G[k] } end _G[k] = v end

    local env = { events = {}, clearCalls = {}, popups = {}, messages = {}, created = {}, frames = {}, widgets = {} }
    setG("UIParent", {})
    setG("UISpecialFrames", {})
    setG("StaticPopupDialogs", {})
    setG("StaticPopup_Show", function(which) env.popups[#env.popups + 1] = which end)
    setG("CreateFrame", function(kind, name, parent, template)
        env.created[#env.created + 1] = name or kind
        local w = newWidget(kind, name, env.frames)
        env.widgets[#env.widgets + 1] = w
        return w
    end)

    local oldBG = BG
    BG = { BGNext = {} }
    test.loadClientCompat()
    local L = setmetatable({}, { __index = function(_, k) return k end })

    dofile("Core/BGNext/AutoClearGuard.lua")
    dofile("Core/BGNext/BillResetPrompt.lua")
    dofile("Core/BGNext/StartingBalance.lua")
    dofile("Core/BGNext/StartingBalanceRuntime.lua")
    assert(loadfile("Core/BGNext/BillResetPromptUI.lua"))("BGLite", { L = L })

    BG.IsForever = true
    BG.IsVanilla, BG.IsRetail, BG.verOver4 = false, false, false
    BG.playerName = "Test Name"
    BG.realmName = "R"
    BG.FB1 = "MC"
    BG.FBtable = { "MC", "ZUG" }
    BG.FBMainFrame = newWidget("Frame")
    BG.MainFrame = newWidget("Frame")
    BG.CreateButton = function() return newWidget("Button", nil, nil) end
    BG.GameTooltip_Hide = function() end
    BG.IsTBCFB = function() return false end
    BG.RegisterEvent = function(event, handler) env.events[event] = handler end
    BG.After = function(delay, cb) cb() end
    BG.FBIDtable = { [1234] = "MC", [5678] = "ZUG" }
    BG.bossPositionStartEnd = { [1234] = { 1, 2 }, [5678] = { 1, 2 } }
    BG.ClickFBbutton = function() end
    BG.SendSystemMessage = function(msg) env.messages[#env.messages + 1] = msg end
    BG.PlaySound = function() end
    BG.GetFBinfo = function(fb, key)
        if key == "maxplayers" then return 25 end
        if key == "shortName" then return "Name-" .. fb end
        return fb
    end
    BG.STC_b1 = function(s) return s end
    local Maxb = { MC = 5, ZUG = 5, TINY = 0 }
    BG.Frame = {
        MC = { boss7 = { jine5 = newWidget("Frame") } },
        ZUG = { boss7 = { jine5 = newWidget("Frame") } },
    }
    local hasContent = { MC = true, ZUG = false }
    BG.BiaoGeHavedItem = function(fb) return hasContent[fb] end
    BG.raidRosterInfo = { { name = "A" }, { name = "B" }, { name = "C" } }

    BiaoGe = { options = {}, MC = { raidRoster = { time = 500, realm = "R", roster = { "X", "Y", "Z" } } }, ZUG = {} }
    BG.BGNext.DB = {}

    local inCombat, inRaid, inInstance, members = false, true, true, 25
    local currentInstanceID = 1234
    setG("UnitIsDeadOrGhost", function() return false end)
    setG("GetRealmID", function() return 1 end)
    setG("GetMoney", function() return 10000 end)
    local serverTime = 1000
    setG("GetServerTime", function() return serverTime end)
    setG("IsAddOnLoaded", function() end)
    setG("GetLootMethod", function() end)
    setG("BIAOGE_TEXT_FONT", "Font")
    setG("min", math.min); setG("max", math.max); setG("format", string.format)
    setG("floor", math.floor); setG("date", os.date); setG("tinsert", table.insert)
    setG("GameTooltip_Hide", function() end)
    setG("GetInstanceInfo", function() return nil, "raid", 14, nil, 25, nil, nil, currentInstanceID end)
    setG("GetNumSavedInstances", function() return 0 end)
    setG("RequestRaidInfo", function() end)
    setG("IsInInstance", function() return inInstance end)
    setG("InCombatLockdown", function() return inCombat end)
    setG("IsInRaid", function() return inRaid end)
    setG("GetNumGroupMembers", function() return members end)

    local chunk = assert(loadfile("Core/Module/ClearBiaoGe.lua"))
    chunk("BGLite", { L = L, SetClassCFF = function() end, AddTexture = function() end, Maxb = Maxb,
        HopeMaxn = {}, HopeMaxi = {}, canShowTBC = true })
    BG.ClearBiaoGeUI()
    test.eq(type(BG.IsNotSameTeam), "function", "settlement team guard remains available")

    -- Forever must not register a Blizzard dialog, including during startup.
    test.eq(StaticPopupDialogs.AUTO_QINGKONG_CONFIRM, nil, "no startup legacy auto-clear registration")
    setmetatable(StaticPopupDialogs, { __newindex = function(_, k) error("StaticPopupDialogs write: " .. tostring(k)) end })

    local realClear = BG.ClearBiaoGe
    BG.ClearBiaoGe = function(_, fb) env.clearCalls[#env.clearCalls + 1] = fb; return 25 end

    local function fireCycle()
        env.events["RAID_INSTANCE_WELCOME"]()
        env.events["UPDATE_INSTANCE_INFO"]()
    end
    local function frame() return env.frames["BGNextBillResetPromptFrame"] end
    local function esc()
        for _, name in ipairs(UISpecialFrames) do
            local f = env.frames[name]
            if f and f.shown then f:Hide() end
        end
    end
    local function closeAndForget()
        BG.BGNext.BillResetPromptUI.hide()
        BG.BGNext.DB.billResetPrompt = nil
        env.clearCalls, env.popups, env.messages = {}, {}, {}
    end

    local dead = false
    setG("UnitIsDeadOrGhost", function() return dead end)
    local lock = nil
    setG("GetNumSavedInstances", function() return lock and 1 or 0 end)
    setG("GetSavedInstanceInfo", function()
        return "Synthetic", lock, 0, 14, true, false, false, false, 25, nil, nil, nil, nil, currentInstanceID
    end)
    local popup
    setmetatable(StaticPopupDialogs, nil)
    setG("StaticPopup_Show", function(key, text, _, data) popup = data end)
    setG("StaticPopup_Hide", function() popup = nil end)
    local ranges = 0
    BG.ClearBiaoGeRange = function() ranges = ranges + 1; return true end
    local function shown() return popup ~= nil or BG.BGNext.BillResetPromptUI.isShown() end
    local function choose(clear)
        local f = frame()
        if clear then f.clearButton:Click() else f.keepButton:Click() end
    end
    local function fresh()
        serverTime = 1000
        env.events.PLAYER_LEAVING_WORLD()
        BG.BGNext.BillResetPrompt.newBill(BG.BGNext.DB)
        dead, inCombat, inRaid, inInstance, lock = false, false, true, true, nil
        currentInstanceID = 1234
        BiaoGe.MC = { boss1 = { zhuangbei1 = "synthetic" }, raidRoster = { time = 990, realm = "R", roster = { "X", "Y", "Z" } } }
        hasContent.MC = true
        BG.raidRosterInfo = { { name = "A" }, { name = "B" }, { name = "C" } }
        -- consume any earlier leave observation with a known same roster
        local previous = BiaoGe.MC.raidRoster.roster
        BiaoGe.MC.raidRoster.roster = { "A", "B", "C" }
        fireCycle()
        BiaoGe.MC.raidRoster.roster = previous
    end
    local function joinDifferent()
        env.events.GROUP_LEFT()
        BG.raidRosterInfo = { { name = "D" }, { name = "E" }, { name = "F" } }
    end
    for _, forever in ipairs({true, false}) do
        BG.IsForever = forever
        BiaoGe.options.autoQingKong = 1
        fresh()
        BiaoGe.MC.raidRoster = nil
        fireCycle()
        test.eq(shown(), true, 'untimed legacy bill opens prompt through real entry path')
        choose(false)
        fireCycle()
        test.eq(shown(), false, 'untimed bill asks once after keep')
        test.eq(BiaoGe.MC.resetPromptKeptAt, serverTime, 'keep stores current time')
        fresh()
        BiaoGe.MC.raidRoster = nil
        BG.raidRosterInfo = {}
        fireCycle()
        test.eq(shown(), false, 'missing current roster still cannot open automatic prompt')
        test.eq(BG.ButtonStartNewBill ~= nil, true, 'missing current roster offers existing manual entry')
        BG.ButtonStartNewBill:Click()
        test.eq(shown(), false, 'manual retry cannot offer mute or clear with no current roster')
        BG.raidRosterInfo = {{name='A'},{name='B'},{name='C'}}
        env.events.GROUP_ROSTER_UPDATE()
        test.eq(shown(), true, 'stable roster recovery prompts for the untimed bill')
        test.eq(BG.ButtonStartNewBill.shown, false, 'resolved roster retires retry button')
        choose(false)
        fresh(); fireCycle()
        BiaoGe.MC.boss1.zhuangbei2 = 'changed while shown'
        frame().muteButton:Click()
        test.eq(BiaoGe.MC.resetPromptMuted, nil, 'stale popup cannot mute changed bill')
        fresh(); fireCycle()
        local previous = BiaoGe.MC
        BiaoGe.MC = { boss1 = previous.boss1, raidRoster = previous.raidRoster }
        frame().muteButton:Click()
        test.eq(BiaoGe.MC.resetPromptMuted, nil, 'mute cannot follow an identical replacement bill')
        fresh(); fireCycle()
        test.eq(type(frame().muteButton), 'table', 'team mute button is visible on both clients')
        frame().muteButton:Click()
        test.eq(BiaoGe.MC.resetPromptMuted, true, 'mute choice is stored on current table')
        serverTime = serverTime + 21601
        env.events.PLAYER_ENTERING_WORLD(); fireCycle()
        test.eq(shown(), false, 'same muted team stays quiet beyond six hours and world entry')
        BG.raidRosterInfo = {{name='D'},{name='E'},{name='F'}}
        fireCycle()
        test.eq(shown(), true, 'changed team restores muted entry prompt')
        test.eq(BiaoGe.MC.resetPromptMuted, nil, 'changed team forgets old mute')
        choose(false)
        fresh()
        fireCycle()
        test.eq(shown(), true, 'different current bill roster asks without GROUP_LEFT or lockout')
        choose(false)
        env.events.PLAYER_ENTERING_WORLD(); fireCycle()
        test.eq(shown(), false, 'keep survives reload-like world entry')
        for _, event in ipairs({'PLAYER_DEAD','PLAYER_REGEN_DISABLED'}) do
            if event == 'PLAYER_DEAD' then dead = true else inCombat = true end
            env.events[event](); fireCycle()
            test.eq(shown(), false, 'dead or combat never prompts')
            dead, inCombat = false, false
            env.events.PLAYER_ALIVE(); fireCycle()
            test.eq(shown(), false, 'same kept team never repeats after recovery')
        end
        serverTime = serverTime + 21601
        fireCycle()
        test.eq(shown(), true, 'six idle hours after keep renews question')
        choose(false)
        BG.raidRosterInfo = {{name='D'},{name='E'},{name='F'}}
        fireCycle()
        test.eq(shown(), true, 'later team change renews question')
        BiaoGe.MC.boss1.zhuangbei2 = 'changed'
        choose(true)
        test.eq(ranges, 0, 'modified bill cannot be cleared by stale callback')
        fresh(); dead = true; fireCycle()
        test.eq(shown(), false, 'corpse entry suppressed')
        dead = false; inCombat = true; fireCycle()
        test.eq(shown(), false, 'combat suppressed')
        inCombat = false; env.events.PLAYER_REGEN_ENABLED()
        test.eq(shown(), true, 'alive out of combat reevaluates')
        choose(false)
        inInstance = false; serverTime = serverTime + 21601; fireCycle()
        test.eq(shown(), false, 'outside instance suppressed')
        inInstance = true; fireCycle()
        test.eq(shown(), true, 'alive instance entry asks for old bill')
        esc()
        fireCycle()
        test.eq(shown(), false, 'ESC keeps current team')
        BiaoGe.options.autoQingKong, BiaoGe.options.foreverBillResetPrompt = 0, 0
        serverTime = serverTime + 21601; fireCycle()
        test.eq(shown(), false, 'disabled remains disabled')
        BiaoGe.options.autoQingKong, BiaoGe.options.foreverBillResetPrompt = 1, 1
    end
    -- C3 uses the same qualification functions, with an independent sampler.
    BG.IsForever = true
    fresh()
    local S = BG.BGNext.StartingBalance
    S.clear(BG.BGNext.DB)
    BG.BGNext.DB.startingBalanceObservation = nil
    hasContent.MC = false
    BiaoGe.options.autoQingKong, BiaoGe.options.foreverBillResetPrompt = 0, 0
    fireCycle() -- establish current roster even when clear prompt is disabled
    joinDifferent(); fireCycle()
    local p = BG.BGNext.DB.startingBalance and BG.BGNext.DB.startingBalance.pending
    test.eq(p and p.money, 10000, "C3 empty bill with disabled clear prompt still samples")
    test.eq(shown(), false, "C3 never opens clear prompt")
    test.eq(BG.BGNext.DB.startingBalance.confirmed, nil, "clear answers cannot confirm C3")
    local id = p.id
    S.confirm(BG.BGNext.DB, id, serverTime)
    for _, event in ipairs({"PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED"}) do
        env.events[event](); fireCycle()
        test.eq(BG.BGNext.DB.startingBalance.pending, nil, "corpse/reentry/reconnect cannot resample")
        test.eq(BG.BGNext.DB.startingBalance.confirmed.id, id, "confirmed value never overwritten by recovery")
    end
    lock = 600; fireCycle()
    test.eq(BG.BGNext.DB.startingBalance.pending, nil, "first lock is only baseline")
    lock = 601; fireCycle()
    p = BG.BGNext.DB.startingBalance.pending
    test.eq(p.id > id, true, "known new progress offers independent candidate")
    test.eq(BG.BGNext.DB.startingBalance.confirmed.id, id, "D1 old confirmed retained until separate acceptance")
    local candidate = p.id
    lock = 602; fireCycle()
    test.eq(BG.BGNext.DB.startingBalance.pending.id, candidate, "new events cannot replace pending sample")
    S.confirm(BG.BGNext.DB, candidate, serverTime)
    test.eq(BG.BGNext.DB.startingBalance.confirmed.id, candidate, "D1 deletes previous amount")
    S.clear(BG.BGNext.DB)
    setG("GetMoney", function() error("unavailable") end)
    lock = 603; fireCycle()
    test.eq(BG.BGNext.DB.startingBalance, nil, "read failure does not write zero")
    setG("GetMoney", function() return 777 end)
    fireCycle()
    test.eq(BG.BGNext.DB.startingBalance, nil, "recovery cannot backfill failed sample")
    dead = true; lock = 604; env.events.PLAYER_DEAD(); fireCycle()
    test.eq(BG.BGNext.DB.startingBalance, nil, "dead player never sampled")
    dead = false; lock = 603; fireCycle()
    test.eq(BG.BGNext.DB.startingBalance, nil, "resurrection alone is not proof")
    BiaoGe.MC.raidRoster = nil
    joinDifferent(); fireCycle()
    test.eq(BG.BGNext.DB.startingBalance, nil, "unknown roster never guesses new group")
    BG.BGNext.DB.settings = { autoStartingBalance = false }
    lock = 605; fireCycle()
    test.eq(BG.BGNext.DB.startingBalance, nil, "independent automatic switch stops sampling")
    BG.BGNext.DB.settings.autoStartingBalance = true
    lock = 606; fireCycle()
    test.eq(BG.BGNext.DB.startingBalance.pending.money, 777, "re-enabled sampling waits for actual new evidence")
    local pendingID = BG.BGNext.DB.startingBalance.pending.id
    hasContent.MC = true
    BiaoGe.options.autoQingKong, BiaoGe.options.foreverBillResetPrompt = 1, 1
    BiaoGe.MC.lastAccountingAt = serverTime
    serverTime = serverTime + 21601
    BiaoGe.MC.resetPromptKeptAt = nil
    lock = 607; fireCycle()
    lock = 608; fireCycle()
    test.eq(shown(), true, "clear reminder still asks independently")
    choose(false)
    test.eq(BG.BGNext.DB.startingBalance.confirmed, nil, "keep answer never confirms balance")
    serverTime = serverTime + 21601
    lock = 609; fireCycle()
    test.eq(shown(), true, "partial clear control is exercised")
    frame().clearButton:Click()
    test.eq(BG.BGNext.DB.startingBalance.pending.id, pendingID, "partial clear never confirms or changes balance")
    serverTime = serverTime + 21601
    lock = 610; fireCycle()
    test.eq(shown(), true, "whole clear control is exercised")
    frame().wholeButton:Click()
    test.eq(BG.BGNext.DB.startingBalance.pending.id, pendingID, "whole clear never confirms or changes balance")
    test.eq(BG.BGNext.DB.startingBalance.confirmed, nil, "all clear choices stay independent")
    BG = oldBG
    for k, v in pairs(saved) do _G[k] = v[1] end
end
