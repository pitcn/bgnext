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
        local info = h.dialogs[which]
        local cur = h.visible[which]
        if info and info.OnAccept and cur then
            info.OnAccept({ data = cur.data, data2 = cur.data2 }, cur.data, cur.data2)
            h.visible[which] = nil
        end
    end
    function h.cancel(which)
        local info = h.dialogs[which]
        local cur = h.visible[which]
        if info and info.OnCancel and cur then
            info.OnCancel({ data = cur.data, data2 = cur.data2 }, cur.data, cur.data2)
            h.visible[which] = nil
        end
    end
    function h.alt(which)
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

    BiaoGe = { options = { autoQingKong = 1 } }

    local currentInstanceID = 1234
    GetRealmID = function() return 1 end
    GetMoney = function() return 12340000 end
    GetServerTime = function() return 987654 end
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
    GetInstanceInfo = function() return nil, nil, 14, nil, 25, nil, nil, currentInstanceID end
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

    local function fireCycle()
        h.events["RAID_INSTANCE_WELCOME"]()
        h.events["UPDATE_INSTANCE_INFO"]()
    end

    -- 1. Single event: the dialog is shown with the pending bound as its data.
    contentPresent = true
    fireCycle()
    local cur = h.visible["AUTO_QINGKONG_CONFIRM"]
    test.eq(cur ~= nil, true, "auto-clear dialog is shown")
    test.eq(cur.data ~= nil, true, "pending is bound as dialog data")
    test.eq(cur.data.fb, "MC", "pending captures the target table")
    test.eq(cur.text_arg1:find("Boss 1%-2") ~= nil, true, "range confirmation names the exact boss interval")
    test.eq(cur.text_arg1:find("当前团结算记录会保留", 1, true) ~= nil, true,
        "range confirmation truthfully says settlement is preserved")
    h.accept("AUTO_QINGKONG_CONFIRM")
    test.eq(#h.clearCalls, 0, "instance auto-clear never clears the whole shared table")
    test.eq(#h.rangeClearCalls, 1, "accept clears the captured instance range exactly once")
    test.eq(h.rangeClearCalls[1][1], "MC", "range clear targets the captured table")
    test.eq(h.rangeClearCalls[1][2], 1, "range clear starts at the captured boss")
    test.eq(h.rangeClearCalls[1][3], 2, "range clear ends at the captured boss")
    test.eq(BiaoGe.clearBiaoGeMoney.MC.money, 1234,
        "partial clear records the current character gold baseline")

    -- The same prompt offers an explicit whole-phase action. This is the safe
    -- way to clear both instance ranges plus their shared misc/penalty/expense
    -- rows, instead of silently widening the partial-clear action.
    h.clearCalls = {}
    h.rangeClearCalls = {}
    contentPresent = true
    fireCycle()
    cur = h.visible["AUTO_QINGKONG_CONFIRM"]
    test.eq(cur.button3, "清理所有P5副本", "whole-phase action names the current phase")
    h.alt("AUTO_QINGKONG_CONFIRM")
    test.eq(#h.rangeClearCalls, 0, "whole-phase action does not run the partial range clear")
    test.eq(#h.clearCalls, 1, "whole-phase action clears the complete shared table once")
    test.eq(h.clearCalls[1], "MC", "whole-phase action targets the captured shared table")

    -- 2. Accept revalidates: a table emptied meanwhile is not cleared again.
    h.clearCalls = {}
    h.rangeClearCalls = {}
    contentPresent = true
    fireCycle()
    contentPresent = false
    h.accept("AUTO_QINGKONG_CONFIRM")
    test.eq(#h.rangeClearCalls, 0, "an emptied range is not cleared again on accept")

    -- 3. Cancel preserves the table and settlement.
    h.clearCalls = {}
    h.rangeClearCalls = {}
    contentPresent = true
    fireCycle()
    h.cancel("AUTO_QINGKONG_CONFIRM")
    test.eq(#h.rangeClearCalls, 0, "cancel leaves the range intact")

    -- 4. Esc preserves the table and settlement.
    h.clearCalls = {}
    h.rangeClearCalls = {}
    fireCycle()
    h.esc("AUTO_QINGKONG_CONFIRM")
    test.eq(#h.rangeClearCalls, 0, "Esc leaves the range intact")

    -- 5. Same-target duplicate: the reused dialog must not cancel the newer
    --    request; accepting still clears exactly once.
    h.clearCalls = {}
    h.rangeClearCalls = {}
    contentPresent = true
    fireCycle()
    fireCycle()
    test.eq(h.visible["AUTO_QINGKONG_CONFIRM"].data.fb, "MC", "duplicate still targets the table")
    h.accept("AUTO_QINGKONG_CONFIRM")
    test.eq(#h.rangeClearCalls, 1, "a duplicate event clears its range exactly once")

    -- 6. Cross-target replacement: the newer target wins and clears once.
    h.clearCalls = {}
    h.rangeClearCalls = {}
    contentPresent = true
    currentInstanceID = 1234
    fireCycle()
    currentInstanceID = 5678
    fireCycle()
    test.eq(h.visible["AUTO_QINGKONG_CONFIRM"].data.fb, "ZUG", "replacement binds the newer target")
    test.eq(h.visible["AUTO_QINGKONG_CONFIRM"].button3, "清空表格",
        "a single-raid table offers an explicitly labelled complete clear")
    test.eq(h.visible["AUTO_QINGKONG_CONFIRM"].text_arg1:find("清理所有", 1, true), nil,
        "a single-raid table does not describe an unavailable whole-phase action")
    h.accept("AUTO_QINGKONG_CONFIRM")
    test.eq(#h.rangeClearCalls, 1, "replacement clears once")
    test.eq(h.rangeClearCalls[1][1], "ZUG", "replacement clears the newer table range")

    -- Ulduar has only one instance range. Its shared misc/fine rows still
    -- need an explicit full-table action instead of a misleading phase label.
    BG.FBIDtable[603] = "ULDtitan"
    BG.bossPositionStartEnd[603] = { 1, 14 }
    currentInstanceID = 603
    h.clearCalls, h.rangeClearCalls = {}, {}
    fireCycle()
    test.eq(h.visible["AUTO_QINGKONG_CONFIRM"].button3, "清空表格", "Ulduar offers a full clear")
    h.alt("AUTO_QINGKONG_CONFIRM")
    test.eq(#h.clearCalls, 1, "Ulduar complete action invokes the full cleanup")
    test.eq(h.clearCalls[1], "ULDtitan", "Ulduar complete action captures its table")
    test.eq(#h.rangeClearCalls, 0, "Ulduar complete action does not stop at boss 14")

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
        BiaoGe.ULDtitan = { tradeTbl = { "old" }, auctionLog = { "old" }, raidRoster = {} }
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

    -- 7. Missing guard must fail closed: no clear, a warning is announced.
    h.clearCalls = {}
    h.rangeClearCalls = {}
    h.messages = {}
    BG.BGNext.AutoClearGuard = nil
    BG.BiaoGeHavedItem = function() return true end
    contentPresent = true
    fireCycle()
    test.eq(#h.clearCalls, 0, "missing guard never auto-clears")
    test.eq(#h.messages > 0, true, "missing guard announces a conservative warning")
end
