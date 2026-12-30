-- Exercises the real Core/Module/ClearBiaoGe.lua popup wiring end to end,
-- including Blizzard's StaticPopup reuse semantics. The baseline file is
-- loaded through its TOC varargs and its real event path is driven
-- (RAID_INSTANCE_WELCOME -> UPDATE_INSTANCE_INFO -> CheckCD), so the pending
-- request must be bound to the dialog data and never cancelled by a stale
-- global slot.

local function fakeWidget()
    local w = {}
    function w:SetSize() return self end
    function w:SetPoint() return self end
    function w:SetText() return self end
    function w:GetText() return self.text or "" end
    function w:SetFormattedText() return self end
    function w:RegisterForClicks() return self end
    function w:SetScript(event, fn) self[event] = fn; return self end
    function w:GetWidth() return 100 end
    function w:GetFontString() return self end
    function w:GetStringWidth() return 80 end
    function w:SetWidth() return self end
    function w:SetFont() return self end
    function w:SetAllPoints() return self end
    function w:SetJustifyH() return self end
    function w:SetTextColor() return self end
    function w:SetWordWrap() return self end
    function w:ClearAllPoints() return self end
    function w:Show() return self end
    function w:Hide() return self end
    function w:CreateFontString() return fakeWidget() end
    return w
end

local function makePopup()
    local h = { dialogs = {}, visible = {}, events = {}, clearCalls = {}, rangeClearCalls = {}, messages = {}, sounds = {} }
    function h.show(which, text_arg1, text_arg2, data, data2)
        local info = h.dialogs[which]
        if h.visible[which] then
            -- Blizzard reuses the already-shown dialog for the same key: it
            -- tears the old one down first, firing OnCancel with the OLD data,
            -- then binds the new request.
            local old = h.visible[which]
            if info and info.OnCancel then
                info.OnCancel({ data = old.data, data2 = old.data2 }, old.data, old.data2)
            end
        end
        h.visible[which] = {
            data = data,
            data2 = data2,
            text_arg1 = text_arg1,
            button3 = info and info.button3,
        }
        return which
    end
    function h.accept(which)
        local request = h.visible[which]
        if request and request.options then
            request.options.onClear(); h.visible[which] = nil; return
        end
        local info = h.dialogs[which]
        local cur = h.visible[which]
        if info and info.OnAccept and cur then
            info.OnAccept({ data = cur.data, data2 = cur.data2 }, cur.data, cur.data2)
            h.visible[which] = nil
        end
    end
    function h.cancel(which)
        local request = h.visible[which]
        if request and request.options then
            request.options.onKeep(); h.visible[which] = nil; return
        end
        local info = h.dialogs[which]
        local cur = h.visible[which]
        if info and info.OnCancel and cur then
            info.OnCancel({ data = cur.data, data2 = cur.data2 }, cur.data, cur.data2)
            h.visible[which] = nil
        end
    end
    function h.alt(which)
        local request = h.visible[which]
        if request and request.options then
            request.options.onWhole(); h.visible[which] = nil; return
        end
        local info = h.dialogs[which]
        local cur = h.visible[which]
        if info and info.OnAlt and cur then
            info.OnAlt({ data = cur.data, data2 = cur.data2 }, cur.data, "clicked")
            h.visible[which] = nil
        end
    end
    function h.esc(which)
        -- hideOnEscape hides without firing OnCancel; the dialog data (and any
        -- pending it owns) is dropped with the hidden dialog.
        h.visible[which] = nil
    end
    return h
end

return function(test)
    local h = makePopup()
    StaticPopupDialogs = h.dialogs
    StaticPopup_Show = h.show

    BG = { BGNext = {} }
    local L = setmetatable({}, { __index = function(_, k) return k end })

    -- Runtime namespace: register the guard exactly as a TOC load would.
    dofile("Core/BGNext/AutoClearGuard.lua")
    dofile("Core/BGNext/BillResetPrompt.lua")
    BG.BGNext.BillResetPromptUI = {
        cancel = function() h.visible.AUTO_QINGKONG_CONFIRM = nil end,
        show = function(opts) h.visible.AUTO_QINGKONG_CONFIRM = { options = opts }; return true end,
    }
    BG.BGNext.DB = {}
    IsInRaid = function() return true end
    InCombatLockdown = function() return false end
    UnitIsDeadOrGhost = function() return false end
    BG.raidRosterInfo = { { name = "Synthetic" } }

    BG.IsVanilla = false
    BG.IsRetail = false
    BG.verOver4 = true
    BG.playerName = "Test"
    BG.FB1 = "MC"
    BG.FBMainFrame = fakeWidget()
    BG.MainFrame = fakeWidget()
    BG.CreateButton = function() return fakeWidget() end
    CreateFrame = function() return fakeWidget() end
    BG.GameTooltip_Hide = function() end
    BG.IsTBCFB = function() return false end
    BG.RegisterEvent = function(event, handler) h.events[event] = handler end
    BG.After = function(delay, cb) cb() end
    BG.FBIDtable = { [1234] = "MC", [4321] = "MC", [5678] = "ZUG" }
    BG.bossPositionStartEnd = {
        [1234] = { 1, 2 },
        [4321] = { 3, 4 },
        [5678] = { 1, 2 },
    }
    BG.ClickFBbutton = function() end
    BG.SendSystemMessage = function(msg) h.messages[#h.messages + 1] = msg end
    BG.PlaySound = function(snd) h.sounds[#h.sounds + 1] = snd end
    BG.GetFBinfo = function(fb, key)
        if key == "maxplayers" then return 25 end
        if key == "phase" then return "P5" end
        if key == "shortName" then return "P5双本" end
        return fb
    end
    BG.STC_b1 = function(s) return s end

    local Maxb = { ["MC"] = 5, ["ZUG"] = 5 }
    BG.Frame = {
        ["MC"] = { ["boss7"] = { jine5 = fakeWidget() } },
        ["ZUG"] = { ["boss7"] = { jine5 = fakeWidget() } },
    }

    local contentPresent = true
    BG.BiaoGeHavedItem = function() return contentPresent end

    BiaoGe = { options = { autoQingKong = 1 }, MC = {}, ZUG = {}, ULDtitan = {} }

    local currentInstanceID = 1234
    GetRealmID = function() return 1 end
    GetMoney = function() return 12340000 end
    local serverTime = 987654
    GetServerTime = function() return serverTime end
    IsAddOnLoaded = function() end
    GetLootMethod = function() end
    BIAOGE_TEXT_FONT = "Font"
    min = math.min
    max = math.max
    format = string.format
    floor = math.floor
    date = os.date
    tinsert = table.insert
    GameTooltip_Hide = function() end
    GetInstanceInfo = function() return nil, "raid", 14, nil, 25, nil, nil, currentInstanceID end
    GetNumSavedInstances = function() return 0 end
    RequestRaidInfo = function() end
    IsInInstance = function() return true end

    local ns = {
        L = L,
        SetClassCFF = function() end,
        AddTexture = function() end,
        Maxb = Maxb,
        HopeMaxn = {},
        HopeMaxi = {},
        canShowTBC = true,
    }

    local chunk = assert(loadfile("Core/Module/ClearBiaoGe.lua"))
    chunk("BGLite", ns)

    BG.ClearBiaoGeUI()
    test.eq(StaticPopupDialogs.QINGKONGBIAOGE, nil, "manual popup absent after UI startup")
    test.eq(StaticPopupDialogs.AUTO_QINGKONG_CONFIRM, nil, "auto popup absent after UI startup")
    BG.ButtonQingKong:OnClick("LeftButton")
    local manual = StaticPopupDialogs.QINGKONGBIAOGE
    test.eq(type(manual.OnAccept), "function", "manual click registers the real confirmation")
    BG.ButtonQingKong:OnClick("LeftButton")
    test.eq(StaticPopupDialogs.QINGKONGBIAOGE, manual, "manual confirmation is reused")

    -- Spy on the actual clear path so the popup wiring can be asserted without
    -- mutating any real table or settlement.
    local realClear, realRange = BG.ClearBiaoGe, BG.ClearBiaoGeRange
    BG.ClearBiaoGe = function(_type, FB)
        h.clearCalls[#h.clearCalls + 1] = FB
        return 25
    end
    BG.ClearBiaoGeRange = function(FB, startB, endB)
        h.rangeClearCalls[#h.rangeClearCalls + 1] = { FB, startB, endB }
        return true
    end

    BG.ButtonQingKong:OnClick("LeftButton")
    BG.FB1 = "ZUG"
    h.accept("QINGKONGBIAOGE")
    test.eq(#h.clearCalls, 0, "changing raid tab invalidates manual clear confirmation")
    BG.FB1 = "MC"
    BG.ButtonQingKong:OnClick("LeftButton")
    h.accept("QINGKONGBIAOGE")
    test.eq(#h.clearCalls, 1, "fresh manual confirmation clears the selected bill")
    test.eq(h.clearCalls[1], "MC", "manual confirmation owns its original raid")
    h.clearCalls = {}
    for _, change in ipairs({ "replacement", "combat", "cancel", "hide" }) do
        BG.ButtonQingKong:OnClick("LeftButton")
        local request = h.visible.QINGKONGBIAOGE.data
        local originalBill = BiaoGe.MC
        if change == "replacement" then BiaoGe.MC = {}
        elseif change == "combat" then InCombatLockdown = function() return true end
        elseif change == "cancel" then h.cancel("QINGKONGBIAOGE")
        else manual.OnHide({ data = request }) end
        manual.OnAccept(nil, request)
        test.eq(#h.clearCalls, 0, change .. " invalidates manual clear confirmation")
        BiaoGe.MC = originalBill
        InCombatLockdown = function() return false end
    end
    BG.ButtonQingKong:OnClick("LeftButton")
    local request = h.visible.QINGKONGBIAOGE.data
    h.accept("QINGKONGBIAOGE")
    manual.OnAccept(nil, request)
    test.eq(#h.clearCalls, 1, "manual clear confirmation is single use")
    h.clearCalls = {}

    -- Explicit manual entry is available for unknown ownership. Every call in
    -- this cleanup suite is a fresh player gesture, not an automatic retry.
    local function fireCycle()
        h.events["PLAYER_ENTERING_WORLD"]()
        h.events["RAID_INSTANCE_WELCOME"]()
        h.events["UPDATE_INSTANCE_INFO"]()
        if contentPresent and BG.ButtonStartNewBill then BG.ButtonStartNewBill:OnClick() end
    end
    StaticPopup_Hide = function(key) h.visible[key] = nil end
    BG.FBIDtable[603] = "ULDtitan"
    BG.bossPositionStartEnd[603] = { 1, 14 }
    currentInstanceID = 603
    -- Exercise the real full cleanup after accepting the new button, including
    -- saved rows and visible controls at the ends of both misc columns.
    BG.ClearBiaoGe, BG.ClearBiaoGeRange = realClear, realRange
    Maxb.ULDtitan = 16
    BG.Maxi, BG.playerClass = 40, {}
    BG.GetMaxi = function(_, b) return b == 15 and 56 or (b == 17 and 20 or (b == 18 and 5 or 40)) end
    BG.Frame.ULDtitan, BG.DuiZhangFrame = {}, { ULDtitan = {} }
    BG.UpdateAuctionLogFrame = function() end
    BG.auctionLogFrame = { changeFrame = fakeWidget() }
    BG.IsTitan = true
    BG.BGNext.DB = { settings = { roleOverviewScale = 1.25, roleOverviewEnabled = false },
        ownCharacters = { marker = "personal snapshot" } }
    local settlementCleared = 0
    BG.BGNext.CurrentSettlementRuntime = { onTableCleared = function(_, fb)
        test.eq(fb, "ULDtitan", "settlement cleanup is scoped to Ulduar")
        settlementCleared = settlementCleared + 1
    end }
    local function seed()
        BiaoGe.ULDtitan = { lastAccountingAt = 900000, tradeTbl = { "old" }, auctionLog = { "old" }, raidRoster = {} }
        for b = 1, 18 do
            local saved, visible = {}, {}
            BiaoGe.ULDtitan["boss" .. b] = saved
            BG.Frame.ULDtitan["boss" .. b] = visible
            BG.DuiZhangFrame.ULDtitan["boss" .. b] = {}
            for i = 1, BG.GetMaxi("ULDtitan", b) do
                for _, field in ipairs({ "zhuangbei", "maijia", "jine", "qiankuan", "guanzhu" }) do
                    saved[field .. i] = "old"
                    local w = fakeWidget()
                    w.text = "old"
                    function w:SetText(value) self.text = value end
                    visible[field .. i] = w
                end
            end
        end
    end
    seed()
    local f = assert(io.open("Core/function1.lua", "rb"))
    local source = f:read("*a"); f:close()
    local first = assert(source:find("function BG.BiaoGeHavedItem", 1, true))
    local last = assert(source:find("\n------------------", first, true))
    setfenv(assert(loadstring(source:sub(first, last - 1))),
        setmetatable({ BG = BG, BiaoGe = BiaoGe, Maxb = Maxb }, { __index = _G }))()
    BiaoGe.MC = { marker = "another raid" }
    fireCycle()
    h.cancel("AUTO_QINGKONG_CONFIRM")
    test.eq(BiaoGe.ULDtitan.boss15.zhuangbei56, "old", "cancel retains last misc row")
    test.eq(settlementCleared, 0, "cancel retains settlement")
    fireCycle()
    test.eq(h.visible.AUTO_QINGKONG_CONFIRM, nil, "keep suppresses repeated entry")
    serverTime = serverTime + 21601
    fireCycle()
    currentInstanceID = 1234
    h.alt("AUTO_QINGKONG_CONFIRM")
    test.eq(BiaoGe.ULDtitan.boss15.zhuangbei56, "old", "leaving the instance rejects a stale complete clear")
    currentInstanceID = 603
    fireCycle()
    h.alt("AUTO_QINGKONG_CONFIRM")
    for _, b in ipairs({ 1, 14, 15, 16, 17 }) do
        local last = b == 15 and 56 or (b == 17 and 20 or 40)
        test.eq(BiaoGe.ULDtitan["boss" .. b]["jine" .. last], nil, "full action clears saved amounts")
        test.eq(BG.Frame.ULDtitan["boss" .. b]["jine" .. last].text, "", "full action clears visible amounts")
    end
    test.eq(BiaoGe.ULDtitan.boss15.zhuangbei56, nil, "last misc equipment clears")
    test.eq(BiaoGe.ULDtitan.raidRoster, nil, "full action clears previous roster")
    test.eq(BiaoGe.ULDtitan.auctionLog, nil, "full action clears previous auction log")
    test.eq(#BiaoGe.ULDtitan.tradeTbl, 0, "full action clears previous trades")
    test.eq(settlementCleared, 1, "full action clears matching settlement once")
    test.eq(BiaoGe.ULDtitan.boss18.jine4, 25, "full action resets salary headcount")
    test.eq(BiaoGe.MC.marker, "another raid", "complete clear leaves other tables intact")
    test.eq(BG.BGNext.DB.settings.roleOverviewScale, 1.25, "complete clear preserves overview scaling")
    test.eq(BG.BGNext.DB.settings.roleOverviewEnabled, false, "complete clear never enables overview collection")
    test.eq(BG.BGNext.DB.ownCharacters.marker, "personal snapshot", "complete clear preserves personal snapshots")
    fireCycle()
    test.eq(h.visible["AUTO_QINGKONG_CONFIRM"], nil, "cleared boss rows do not prompt again")
    for _, keepMoney in ipairs({ 0, 1 }) do
        seed()
        BiaoGe.options.retainExpenses, BiaoGe.options.retainExpensesMoney = 1, keepMoney
        fireCycle()
        h.alt("AUTO_QINGKONG_CONFIRM")
        test.eq(BiaoGe.ULDtitan.boss17.zhuangbei20, "old", "expense labels follow retention setting")
        test.eq(BiaoGe.ULDtitan.boss17.jine20, keepMoney == 1 and "old" or nil,
            "expense amounts follow retention setting")
        test.eq(BiaoGe.ULDtitan.boss15.jine56, nil, "expense retention never retains misc amounts")
    end

    seed()
    fireCycle()
    h.accept("AUTO_QINGKONG_CONFIRM")
    test.eq(BiaoGe.ULDtitan.boss14.jine40, nil, "current-raid action still clears boss rows")
    test.eq(BiaoGe.ULDtitan.boss15.jine56, "old", "current-raid action still preserves misc")
    test.eq(settlementCleared, 3, "partial action does not clear current settlement")

    seed()
    local P = BG.BGNext.BillResetPrompt
    P.mute(BiaoGe.ULDtitan, {'Synthetic'}, BG.realmName, serverTime)
    BG.ClearBiaoGe('biaoge', 'ULDtitan')
    test.eq(BiaoGe.ULDtitan.resetPromptMuted, nil, 'real full clear removes team mute')
    test.eq(BiaoGe.ULDtitan.resetPromptKeptAt, nil, 'real full clear removes answer time')
    test.eq(BiaoGe.ULDtitan.lastAccountingAt, nil, 'real full clear removes accounting time')
    BiaoGe.ULDtitan.boss1.zhuangbei1 = 'new synthetic bill'
    BG.Frame.ULDtitan.boss1.zhuangbei1:SetText('new synthetic bill')
    fireCycle()
    test.eq(h.visible.AUTO_QINGKONG_CONFIRM ~= nil, true, 'new untimed bill after clear can prompt again')
    h.cancel('AUTO_QINGKONG_CONFIRM')
    P.mute(BiaoGe.ULDtitan, {'Synthetic'}, BG.realmName, serverTime)
    BG.ClearBiaoGeByIndex('ULDtitan', 1)
    test.eq(BiaoGe.ULDtitan.resetPromptMuted, nil, 'manual partial clear also restores reminders')

    BG.BGNext.BillResetPrompt = nil
    -- Runtime dependencies are captured at startup: exercise missing dependency
    -- in the event suite; this suite retains all actual full/range clear checks.
end
