-- Loads the real Core/Module/ClearBiaoGe.lua and the real prompt modules and
-- drives the Forever event path end to end: RAID_INSTANCE_WELCOME ->
-- UPDATE_INSTANCE_INFO and GROUP_ROSTER_UPDATE. The old StaticPopup must stay
-- silent on Forever, the addon-owned frame must be the only prompt, and other
-- clients must keep the original popup path.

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
        if BG.IsForever then
            local f = frame()
            if clear then f.clearButton:Click() else f.keepButton:Click() end
        else
            local data = popup
            local dialog = StaticPopupDialogs.AUTO_QINGKONG_CONFIRM
            if clear then dialog.OnAccept(nil, data) else dialog.OnCancel(nil, data) end
            popup = nil
        end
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
        fireCycle()
        test.eq(shown(), false, "reload cannot establish a new team")
        test.eq(BG.ButtonStartNewBill ~= nil, true, "unknown continuity offers manual entry")
        env.events.GROUP_LEFT()
        env.events.GROUP_ROSTER_UPDATE()
        test.eq(shown(), false, "same observed team rejoining is not a new activity even with unrelated old bill")
        joinDifferent()
        env.events.GROUP_ROSTER_UPDATE()
        test.eq(shown(), true, "observed leave and stable different team asks")
        local earlierPopup = popup
        -- Other feature entry points may sanitize the shared DB while visible.
        local DL = dofile("Core/BGNext/DataLifecycle.lua")
        DL.ensureRoot({ BGNext = BG.BGNext.DB })
        choose(false)
        for i = 1, 3 do
            BiaoGe.MC.raidRoster.time = 990 + i
            lock = 900 + i
            fireCycle()
            test.eq(shown(), i > 1, "keep accepts first late baseline but asks for a different known lockout")
            if shown() then choose(false) end
        end
        env.events.GROUP_LEFT()
        BG.raidRosterInfo = { { name = "G" }, { name = "H" }, { name = "I" } }
        env.events.GROUP_ROSTER_UPDATE()
        test.eq(shown(), true, "a later demonstrably different activity starts its own answer period")
        choose(false)
        for _, outside in ipairs({true, false}) do
            dead = true; inInstance = not outside
            env.events.PLAYER_DEAD(); env.events.PLAYER_ENTERING_WORLD(); fireCycle()
            test.eq(shown(), false, "repeated corpse runs stay silent")
            inInstance = true; fireCycle()
            dead = false; fireCycle()
            test.eq(shown(), false, "resurrection does not replay corpse candidate")
        end
        fresh()
        inInstance = false
        joinDifferent(); env.events.GROUP_ROSTER_UPDATE(); fireCycle()
        test.eq(shown(), false, "city settlement never asks")
        inInstance = true; fireCycle()
        test.eq(shown(), true, "alive entry after actual team change asks")
        if not forever then
            StaticPopupDialogs.AUTO_QINGKONG_CONFIRM.OnAccept(nil, earlierPopup)
            test.eq(shown(), true, "stale dialog callback cannot cancel a newer request")
        end
        dead = true; env.events.PLAYER_DEAD()
        test.eq(shown(), false, "death actively cancels")
        dead = false; (env.events.PLAYER_ALIVE or function() end)()
        test.eq(shown(), true, "resurrection reevaluates environmentally cancelled prompt")
        choose(false)
        fresh()
        joinDifferent(); fireCycle()
        inInstance = false; env.events.PLAYER_ENTERING_WORLD()
        test.eq(shown(), false, "exit actively cancels")
        inInstance = true; fireCycle()
        test.eq(shown(), true, "returning restores unanswered environmentally cancelled activity")
        choose(false)
        fresh()
        joinDifferent(); fireCycle()
        BiaoGe.MC.boss1.zhuangbei2 = "new entry"
        choose(true)
        test.eq(ranges, 0, "changed bill invalidates clear on click")
        fresh()
        lock = 50; fireCycle()
        lock = 51; fireCycle()
        test.eq(shown(), true, "lockout prompt before combat")
        inCombat = true; env.events.PLAYER_REGEN_DISABLED()
        test.eq(shown(), false, "combat withdraws prompt")
        inCombat = false; env.events.PLAYER_REGEN_ENABLED()
        test.eq(shown(), true, "combat recovery retries unanswered lockout")
        choose(false)
        fresh()
        BiaoGe.MC.raidRoster = nil
        joinDifferent(); fireCycle()
        test.eq(shown(), false, "missing roster is unknown")
        BiaoGe.MC.raidRoster = { time = -90000, realm = "R", roster = { "X" } }
        fireCycle()
        test.eq(shown(), false, "expired roster is unknown")
        fresh()
        BiaoGe.MC.raidRoster.roster = { "A", "B", "C" }
        local sameRoster = {}
        for i = 1, 25 do sameRoster[i] = "Synthetic" .. i end
        BiaoGe.MC.raidRoster.roster = sameRoster
        for _, count in ipairs({1, 5, 0}) do
            BG.raidRosterInfo = {}
            for i = 1, 25 do
                BG.raidRosterInfo[i] = { name = i <= count and "Replacement" .. i or sameRoster[i] }
            end
            members = 25
            env.events.GROUP_ROSTER_UPDATE(); fireCycle()
            test.eq(shown(), false, "same team membership and leader churn never asks")
        end
        env.events.GROUP_LEFT(); fireCycle()
        test.eq(shown(), false, "same team regroup never asks")
        lock = 800; fireCycle()
        test.eq(shown(), false, "first reliable lock is only a baseline")
        lock = nil; fireCycle()
        test.eq(shown(), false, "missing lock does not fabricate a reset")
        lock = 800; fireCycle()
        test.eq(shown(), false, "late unchanged lock does not ask")
        for _, invalid in ipairs({ -1, math.huge, 0.5 }) do
            lock = invalid; fireCycle()
            test.eq(shown(), false, "invalid numeric lockout cannot prove a reset")
        end
        lock = 801; fireCycle()
        test.eq(shown(), true, "known lockout changed at same difficulty asks")
        choose(false)
        lock = 802; fireCycle()
        test.eq(shown(), true, "keep does not suppress another numeric lockout")
        choose(false)
        fireCycle()
        test.eq(shown(), false, "answered lockout does not repeat")
        BiaoGe.MC.raidRoster.time = -90000
        lock = 803; fireCycle()
        test.eq(shown(), true, "expired roster cannot veto known lockout change")
        choose(false)
        fresh()
        lock = 70; fireCycle()
        lock = 71; fireCycle()
        inCombat = true; env.events.PLAYER_REGEN_DISABLED()
        serverTime = serverTime + 7 * 86400 + 1
        inCombat = false; env.events.PLAYER_REGEN_ENABLED()
        test.eq(shown(), false, "expired activity cannot recover a stale memory-only prompt reason")
        -- Delay harness proves both roster and progress must remain stable.
        fresh()
        local delayed = {}
        BG.After = function(_, cb) delayed[#delayed + 1] = cb end
        joinDifferent(); fireCycle()
        BG.raidRosterInfo[1].name = "replacement"
        local initial = #delayed
        for i = 1, initial do delayed[i]() end
        test.eq(shown(), false, "unstable roster aborts the delayed request")
        BG.After = function(_, cb) cb() end
        fresh()
        -- Virtual timer exercises the real event/cache ordering, not an immediate mock.
        local clock, timers = 0, {}
        BG.After = function(delay, cb) timers[#timers + 1] = { at = clock + delay, cb = cb } end
        local function advance(seconds)
            local target = clock + seconds
            while true do
                local index, at
                for i, timer in ipairs(timers) do
                    if timer.at <= target and (not at or timer.at < at) then index, at = i, timer.at end
                end
                if not index then break end
                local timer = table.remove(timers, index)
                clock = timer.at; timer.cb()
            end
            clock = target
        end
        joinDifferent()
        BG.raidRosterInfo = {}
        fireCycle()
        BG.After(0.5, function() BG.raidRosterInfo = { { name = "D" }, { name = "E" }, { name = "F" } } end)
        advance(7)
        test.eq(shown(), true, "empty roster followed by delayed cache update retries")
        choose(false)
        env.events.GROUP_LEFT()
        BG.raidRosterInfo = { { name = "G" }, { name = "H" }, { name = "I" } }
        env.events.GROUP_ROSTER_UPDATE()
        BG.After(0.5, function() BG.raidRosterInfo[1].name = "J" end)
        advance(7)
        test.eq(shown(), true, "roster cache mismatch retries without another event")
        choose(false)
        -- Repeated identical events cannot postpone a stable lockout indefinitely.
        lock = 80; fireCycle(); advance(3)
        lock = 81; fireCycle()
        for i = 1, 5 do advance(0.5); env.events.GROUP_ROSTER_UPDATE() end
        advance(0.5)
        test.eq(shown(), true, "event storm cannot restart stable sampling window")
        choose(false)
        lock = 82; fireCycle()
        for i = 1, 23 do
            advance(0.5)
            BG.raidRosterInfo[1].name = "churn" .. i
            env.events.GROUP_ROSTER_UPDATE()
        end
        advance(1)
        test.eq(shown(), false, "continuous membership churn never prompts from unstable evidence")
        test.eq(#timers, 0, "membership retries stop within bounded twelve-second window")
        test.eq(BG.ButtonStartNewBill.shown, true, "bounded retry exhaustion leaves manual entry")
        BG.After = function(_, cb) cb() end
        fresh()
        joinDifferent(); fireCycle()
        BiaoGe.MC.boss1.zhuangbei2 = "new entry"
        -- The visible-only monitor also withdraws without a click.
        for _, w in ipairs(env.widgets) do
            if w.scripts.OnUpdate then w.scripts.OnUpdate(w, 0.3) end
        end
        test.eq(shown(), false, "visible bill modification actively withdraws prompt")
        fresh()
        BiaoGe.options.autoQingKong = 0
        BiaoGe.options.foreverBillResetPrompt = 0
        joinDifferent(); fireCycle()
        test.eq(shown(), false, "disabled remains disabled")
        BiaoGe.options.autoQingKong, BiaoGe.options.foreverBillResetPrompt = 1, 1
        inCombat = true; fireCycle()
        test.eq(shown(), false, "combat never asks")
        inCombat = false; env.events.PLAYER_REGEN_ENABLED()
        test.eq(shown(), true, "fresh evidence rechecked after combat")
        choose(false)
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
    lock = 607; fireCycle()
    lock = 608; fireCycle()
    test.eq(shown(), true, "clear reminder still asks independently")
    choose(false)
    test.eq(BG.BGNext.DB.startingBalance.confirmed, nil, "keep answer never confirms balance")
    lock = 609; fireCycle()
    test.eq(shown(), true, "partial clear control is exercised")
    frame().clearButton:Click()
    test.eq(BG.BGNext.DB.startingBalance.pending.id, pendingID, "partial clear never confirms or changes balance")
    lock = 610; fireCycle()
    test.eq(shown(), true, "whole clear control is exercised")
    frame().wholeButton:Click()
    test.eq(BG.BGNext.DB.startingBalance.pending.id, pendingID, "whole clear never confirms or changes balance")
    test.eq(BG.BGNext.DB.startingBalance.confirmed, nil, "all clear choices stay independent")
    BG = oldBG
    for k, v in pairs(saved) do _G[k] = v[1] end
end
