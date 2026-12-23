if BG.IsBlackListPlayer then return end
local AddonName, ns = ...

local L = ns.L

local SetClassCFF = ns.SetClassCFF
local AddTexture = ns.AddTexture

local Maxb = ns.Maxb
local HopeMaxn = ns.HopeMaxn
local HopeMaxi = ns.HopeMaxi

local realmID = GetRealmID()
local player = BG.playerName
local IsAddOnLoaded = IsAddOnLoaded or C_AddOns.IsAddOnLoaded
local GetLootMethod = GetLootMethod or C_PartyInfo.GetLootMethod

function BG.ClearBiaoGeUI()
    function BG.ClearBiaoGeByIndex(FB, b)
        if b <= Maxb[FB] and BG.InvalidatePendingLoot then
            BG.InvalidatePendingLoot(FB)
        end
        if b == Maxb[FB] + 1 then
            for i = 1, BG.Maxi + 10 do -- 清空支出
                if BG.Frame[FB]["boss" .. Maxb[FB] + 1]["zhuangbei" .. i] then
                    if BiaoGe.options["retainExpenses"] ~= 1 then
                        BG.Frame[FB]["boss" .. Maxb[FB] + 1]["zhuangbei" .. i]:SetText("")
                        BiaoGe[FB]["boss" .. Maxb[FB] + 1]["zhuangbei" .. i] = nil
                    end
                    if not (BiaoGe.options["retainExpenses"] == 1 and BiaoGe.options["retainExpensesMoney"] == 1) then
                        BG.Frame[FB]["boss" .. Maxb[FB] + 1]["jine" .. i]:SetText("")
                        BiaoGe[FB]["boss" .. Maxb[FB] + 1]["jine" .. i] = nil
                    end
                    BG.Frame[FB]["boss" .. Maxb[FB] + 1]["maijia" .. i]:SetText("")
                    BiaoGe[FB]["boss" .. Maxb[FB] + 1]["maijia" .. i] = nil
                end
            end
        elseif b <= Maxb[FB] then
            for i = 1, math.max(BG.Maxi + 10, BG.GetMaxi(FB, b)) do
                -- 表格
                if BG.Frame[FB]["boss" .. b]["zhuangbei" .. i] then
                    BG.Frame[FB]["boss" .. b]["zhuangbei" .. i]:SetText("")
                    BG.Frame[FB]["boss" .. b]["maijia" .. i]:SetText("")
                    BG.Frame[FB]["boss" .. b]["jine" .. i]:SetText("")
                    BG.Frame[FB]["boss" .. b]["qiankuan" .. i]:Hide()
                    BG.Frame[FB]["boss" .. b]["guanzhu" .. i]:Hide()
                end
                BiaoGe[FB]["boss" .. b]["zhuangbei" .. i] = nil
                BiaoGe[FB]["boss" .. b]["maijia" .. i] = nil
                BiaoGe[FB]["boss" .. b]["jine" .. i] = nil
                BiaoGe[FB]["boss" .. b]["qiankuan" .. i] = nil
                BiaoGe[FB]["boss" .. b]["guanzhu" .. i] = nil
                BiaoGe[FB]["boss" .. b]["loot" .. i] = nil
                BiaoGe[FB]["boss" .. b]["itemLevel" .. i] = nil
                BiaoGe[FB]["boss" .. b]["bindOnEquip" .. i] = nil
                for k, v in pairs(BG.playerClass) do
                    BiaoGe[FB]["boss" .. b][k .. i] = nil
                end
                -- 对账
                if BG.DuiZhangFrame[FB]["boss" .. b]["zhuangbei" .. i] then
                    BG.DuiZhangFrame[FB]["boss" .. b]["zhuangbei" .. i]:SetText("")
                    BG.DuiZhangFrame[FB]["boss" .. b]["myjine" .. i]:SetText("")
                end
            end
        end
    end

    -- Automatic new-lockout cleanup may target one instance inside a table
    -- shared by several raids. Keep this path separate from the explicit
    -- whole-table button so rows belonging to another instance survive.
    function BG.ClearBiaoGeRange(FB, startB, endB)
        if not FB or type(startB) ~= "number" or type(endB) ~= "number"
            or startB < 1 or endB < startB or endB > Maxb[FB]
        then
            return false
        end
        for b = startB, endB do
            BG.ClearBiaoGeByIndex(FB, b)
        end
        return true
    end

    local function RecordClearBiaoGeMoney(FB)
        local money = floor(GetMoney() / 1e4)
        BiaoGe.clearBiaoGeMoney = BiaoGe.clearBiaoGeMoney or {}
        BiaoGe.clearBiaoGeMoney[FB] = {
            FB = FB,
            realmID = realmID,
            name = player,
            money = money,
            time = GetServerTime()
        }
        BG.UpdateButtonClearBiaoGeMoney()
    end

    function BG.ClearBiaoGe(_type, FB)
        if not FB then return end
        if _type == "biaoge" then
            if BG.BGNext and BG.BGNext.BillResetPrompt and type(BG.BGNext.DB) == "table" then
                BG.BGNext.BillResetPrompt.newBill(BG.BGNext.DB)
            end
            local upgrade = BG.IsForever and FB == "BDforever" and
                BG.ResolveBillLayout(FB, BiaoGe[FB]).version == 1

            for b = 1, Maxb[FB] + 1 do
                BG.ClearBiaoGeByIndex(FB, b)
            end
            BiaoGe[FB].tradeTbl = {}
            BiaoGe[FB].raidRoster = nil
            if BG.BGNext and BG.BGNext.CurrentSettlementRuntime then
                BG.BGNext.CurrentSettlementRuntime.onTableCleared(BG.BGNext.DB, FB)
            end
            BiaoGe[FB].auctionLog = nil
            BiaoGe[FB].leaderInfo = nil
            if BG.IsForever and BG.BGNext and BG.BGNext.BillResetPrompt and type(BG.BGNext.DB) == "table" then
                BG.BGNext.BillResetPrompt.onTableCleared(BG.BGNext.DB, FB)
            end
            BG.UpdateAuctionLogFrame()
            BG.auctionLogFrame.changeFrame:Hide()

            local num -- 分钱人数
            if BG.IsVanilla then
                num = BG.GetFBinfo(FB, "maxplayers") or 40
            elseif BG.IsTBC then
                num = BG.GetFBinfo(FB, "maxplayers") or 25
            elseif BG.IsTitan then
                if BiaoGe.options["QingKongPeople"] == 1
                    and tonumber(BiaoGe.options["MaxPlayers_Titan"])
                    and FB ~= "Worldtitan"
                then
                    num = tonumber(BiaoGe.options["MaxPlayers_Titan"])
                else
                    num = BG.GetFBinfo(FB, "maxplayers") or 25
                end
            elseif BG.IsRetail then
                num = BG.GetFBinfo(FB, "maxplayers") or 20
            else
                num = 25
                local nanduID = GetRaidDifficultyID()
                if nanduID == 3 or nanduID == 175 then
                    num = (BiaoGe.options["QingKongPeople"] == 1 and BiaoGe.options["10MaxPlayers"]) or 10
                elseif nanduID == 4 or nanduID == 176 then
                    num = (BiaoGe.options["QingKongPeople"] == 1 and BiaoGe.options["25MaxPlayers"]) or 25
                elseif nanduID == 5 or nanduID == 193 then
                    num = (BiaoGe.options["QingKongPeople"] == 1 and BiaoGe.options["10MaxPlayers"]) or 10
                elseif nanduID == 6 or nanduID == 194 then
                    num = (BiaoGe.options["QingKongPeople"] == 1 and BiaoGe.options["25MaxPlayers"]) or 25
                end
            end
            if num then
                BG.Frame[FB]["boss" .. Maxb[FB] + 2]["jine4"]:SetText(num)
                BiaoGe[FB]["boss" .. Maxb[FB] + 2]["jine4"] = num
            end

            RecordClearBiaoGeMoney(FB)
            if upgrade then
                local fresh = BG.NewForeverBill(FB, BiaoGe[FB], BiaoGe.options)
                fresh["boss" .. BG.ResolveBillLayout(FB, fresh).overview] = { jine4 = num }
                BG.InvalidateForeverBillReferences(BiaoGe, FB)
                if BG.InvalidatePendingLoot then BG.InvalidatePendingLoot(FB) end
                if BG.trade then BG.trade.many, BG.trade.autoAuction = {}, {} end
                BiaoGe[FB] = fresh
                ReloadUI()
            end
            return num
        end
    end

    local function EnsureManualClear()
        if StaticPopupDialogs["QINGKONGBIAOGE"] then return end
        StaticPopupDialogs["QINGKONGBIAOGE"] = {
            text = L["确定清空表格？"],
            button1 = L["是"],
            button2 = L["否"],
            OnAccept = function()
                local num = BG.ClearBiaoGe("biaoge", BG.FB1)
                if num then
                    BG.SendSystemMessage(BG.STC_b1(format(
                        L["已清空表格< %s >，分钱人数已改为%s人。"], BG.GetFBinfo(BG.FB1, "shortName"), num)))
                else
                    BG.SendSystemMessage(BG.STC_b1(format(
                        L["已清空表格< %s >。"], BG.GetFBinfo(BG.FB1, "shortName"))))
                end
                BG.PlaySound(2)
            end,
            OnCancel = function()
            end,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
            showAlert = true,
        }
    end

    -- 清空按钮
    do
        local bt = BG.CreateButton(BG.FBMainFrame)
        bt:SetSize(120, 25)
        bt:SetPoint("BOTTOMLEFT", BG.MainFrame, "BOTTOMLEFT", 30, 38)
        bt:SetText(L["清空表格"])
        bt:RegisterForClicks("AnyUp")
        BG.ButtonQingKong = bt
        -- 按钮触发
        bt:SetScript("OnClick", function(self, button)
            BG.PlaySound(1)
            if button == "LeftButton" then
                EnsureManualClear()
                StaticPopupDialogs["QINGKONGBIAOGE"].text = BG.IsForever and BG.FB1 == "BDforever"
                    and BG.ResolveBillLayout(BG.FB1, BiaoGe[BG.FB1]).version == 1
                    and L["清空旧版深穴账单后将重载界面，创建九首领新账单。确定继续？"] or L["确定清空表格？"]
                StaticPopup_Show("QINGKONGBIAOGE")
            elseif button == "RightButton" then
                GameTooltip:Hide()
                BG.CreateFreeClearBiaoGeFrame()
            end
        end)
        bt:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["清空表格"], 1, 1, 1, true)
            GameTooltip:AddLine(L["一键清空全部装备、买家、金额，同时还清空关注和欠款。如果有自动拍卖记录，则也会被清空。"], 1, 0.82, 0, true)
            GameTooltip:AddLine(" ", 1, 0.82, 0, true)
            GameTooltip:AddLine(AddTexture("LEFT") .. L["清空全部"], 1, 0.82, 0, true)
            GameTooltip:AddLine(AddTexture("RIGHT") .. L["清空部分内容（自选）"], 1, 0.82, 0, true)
            GameTooltip:Show()
        end)
        BG.GameTooltip_Hide(bt)


    end

    -- Settlement keeps its existing independent team guard.
    do
        local teamText = ''
        local function IsNotSameTeam(FB)
            FB = FB or BG.FB1
            if not IsInRaid(1) then
                teamText = L['不在团队里。']
                return true
            end
            -- 没有历史成员名单
            if not BiaoGe[FB].raidRoster then
                teamText = L['表格没有历史成员名单。']
                return true
            end
            -- 超过x天了
            if GetServerTime() - BiaoGe[FB].raidRoster.time >= 86400 * 1 then
                teamText = L['表格的历史成员名单的创建时间已超过1天，判断为现在是新团队。']
                return true
            end
            -- 服务器不同
            if BG.realmName ~= BiaoGe[FB].raidRoster.realm then
                teamText = L['表格的历史成员名单服务器是[%s]，与当前服务器[%s]不同，判断为现在是新团队。']:format(BiaoGe[FB].raidRoster.realm or '', BG.realmName or '')
                return true
            end
            local maxCount = max(#BG.raidRosterInfo, #BiaoGe[FB].raidRoster.roster)
            local sameCount = 0
            for _, vv in ipairs(BG.raidRosterInfo) do
                for _, name in ipairs(BiaoGe[FB].raidRoster.roster) do
                    if vv.name == name then
                        sameCount = sameCount + 1
                    end
                end
            end
            if sameCount / maxCount < 0.6 then
                teamText = L['表格的历史成员人数为%s，当前团队人数为%s，相同成员的占比低于60%%，判断为现在是新团队。']:format(#BiaoGe[FB].raidRoster.roster, #BG.raidRosterInfo)
                return true
            end
            return false
        end
        BG.IsNotSameTeam = IsNotSameTeam
    end

    -- Shared entry qualification for both confirmation surfaces.
    do
        local N = BG.BGNext or {}
        local P, UI = N.BillResetPrompt, N.BillResetPromptUI
        local serial, left, pending = 0, false, nil
        local lastSeen, departed
        local lastGeneration, lastActivityAt
        local eligible = {} -- memory-only unanswered activity evidence
        local function context(forBalance)
            local option = BiaoGe.options.foreverBillResetPrompt
            local enabled = BG.IsForever and (option == 1 or (option == nil and BiaoGe.options.autoQingKong ~= 0))
                or (not BG.IsForever and BiaoGe.options.autoQingKong == 1)
            if not P or not UI or not N.AutoClearGuard or type(N.DB) ~= "table" or (not forBalance and not enabled) or not IsInRaid() or not IsInInstance()
                or InCombatLockdown() or type(UnitIsDeadOrGhost) ~= "function" or UnitIsDeadOrGhost("player") then return end
            local _, kind, diff, _, _, _, _, id = GetInstanceInfo()
            local fb, range = BG.FBIDtable[id], BG.bossPositionStartEnd[id]
            if (kind ~= "raid" and not (BG.IsForever and kind == "party")) or not fb or not range or not BiaoGe[fb] then return end
            if BG.IsTBCFB(fb) and not ns.canShowTBC then return end
            if BG.IsForever and BG.ForeverRaidActive and not BG.ForeverRaidActive(fb, true) then return end
            return { fb = fb, id = id, diff = diff, first = range[1], last = range[2] }
        end
        local function copy(t)
            if type(t) ~= "table" then return t end
            local out = {}
            for k, v in pairs(t) do if k ~= "raidRoster" then out[k] = copy(v) end end
            return out
        end
        local function equal(a, b)
            if type(a) ~= type(b) then return false end
            if type(a) ~= "table" then return a == b end
            for k, v in pairs(a) do if k ~= "raidRoster" and not equal(v, b[k]) then return false end end
            for k in pairs(b) do if k ~= "raidRoster" and a[k] == nil then return false end end
            return true
        end
        local function roster()
            local names = {}
            for _, row in ipairs(BG.raidRosterInfo or {}) do
                if type(row.name) ~= "string" then return end
                names[#names + 1] = row.name
            end
            if #names == 0 then return end
            table.sort(names)
            return names
        end
        local function different(fb, names)
            local old = BiaoGe[fb].raidRoster
            if not names or type(old) ~= "table" or type(old.roster) ~= "table" or #old.roster == 0
                or type(old.time) ~= "number" or GetServerTime() - old.time >= 86400
                or GetServerTime() < old.time or old.realm ~= BG.realmName then return end
            local same = 0
            for _, name in ipairs(names) do
                for _, previous in ipairs(old.roster) do if name == previous then same = same + 1; break end end
            end
            return same / math.max(#names, #old.roster) < 0.6
        end
        local function lockout(c)
            if type(GetNumSavedInstances) ~= "function" or type(GetSavedInstanceInfo) ~= "function" then return end
            for i = 1, GetNumSavedInstances() do
                local _, lock, _, diff, locked, _, _, _, _, _, _, _, _, id = GetSavedInstanceInfo(i)
                if locked and id == c.id and diff == c.diff and type(lock) == "number"
                    and lock > 0 and lock < math.huge and lock % 1 == 0 then return lock end
            end
        end
        local balance = N.StartingBalanceRuntime and N.StartingBalanceRuntime.install({
            context = function() return context(true) end, roster = roster,
            different = different, lockout = lockout, equal = equal,
        })
        local monitor = CreateFrame("Frame")
        local function cancel()
            local old = pending
            pending = nil
            monitor:SetScript("OnUpdate", nil)
            if old then
                old.preview, old.roster = nil, nil
                UI.cancel()
                if not BG.IsForever and type(StaticPopup_Hide) == "function" then StaticPopup_Hide("AUTO_QINGKONG_CONFIRM") end
            end
        end
        local function valid(req)
            local c = context()
            return req and c and c.fb == req.fb and c.id == req.id and c.diff == req.diff
                and req.generation == (N.DB.billResetGeneration or 0)
                and req.lock == lockout(c)
                and equal(req.preview, BiaoGe[req.fb]) and equal(req.roster, roster())
                and BG.BiaoGeHavedItem(req.fb, "onlyboss")
        end
        local function answer(req, clear, whole)
            if pending ~= req then return end
            if not valid(req) then cancel(); return end
            local scope = P.scope(N.DB, req.id, req.diff, GetServerTime())
            if not scope then cancel(); return end
            scope.answered = true
            eligible[req.scopeKey] = nil
            req.preview, req.roster = nil, nil
            pending = nil
            monitor:SetScript("OnUpdate", nil)
            if clear then
                if whole then BG.ClearBiaoGe("biaoge", req.fb)
                else BG.ClearBiaoGeRange(req.fb, req.first, req.last) end
            end
        end
        local function show(c, scope)
            if pending or not BG.BiaoGeHavedItem(c.fb, "onlyboss") then return end
            c.scope, c.generation = scope, N.DB.billResetGeneration or 0
            c.scopeKey = tostring(c.generation) .. ":" .. tostring(c.id) .. ":" .. tostring(c.diff)
            c.preview, c.roster, c.lock = copy(BiaoGe[c.fb]), roster(), lockout(c)
            pending = c
            local text = format(L["表格< %s >仍有旧账。只清当前副本（Boss %s-%s）会保留其他区间和共享结算；清空整表会清除共享结算，支出按设置保留。"], BG.GetFBinfo(c.fb, "shortName"), c.first, c.last)
            if BG.IsForever then
                UI.show({ message = text, clearLabel = L["只清当前副本"],
                    onClear = function() answer(c, true, false) end,
                    onWhole = function() answer(c, true, true) end,
                    onKeep = function() answer(c, false) end })
            else
                if not StaticPopupDialogs.AUTO_QINGKONG_CONFIRM then
                    StaticPopupDialogs.AUTO_QINGKONG_CONFIRM = {
                        text = "%s", button1 = L["只清当前副本"], button2 = L["保留"], button3 = L["清空表格"],
                        OnAccept = function(_, data) answer(data, true, false) end,
                        OnCancel = function(_, data) answer(data, false) end,
                        OnAlt = function(_, data) answer(data, true, true) end,
                        OnHide = function() if pending then answer(pending, false) end end,
                        timeout = 0, whileDead = false, hideOnEscape = true, enterClicksFirstButton = false, preferredIndex = 3,
                    }
                end
                StaticPopup_Show("AUTO_QINGKONG_CONFIRM", text, nil, c)
            end
            local elapsed = 0
            monitor:SetScript("OnUpdate", function(_, delta)
                elapsed = elapsed + delta
                if elapsed >= 0.25 then
                    elapsed = 0
                    if pending and not valid(pending) then cancel() end
                end
            end)
        end
        local function hint(c, scope)
            if not BG.ButtonStartNewBill then
                local bt = BG.CreateButton(BG.FBMainFrame)
                bt:SetPoint("LEFT", BG.ButtonQingKong, "RIGHT", 8, 0)
                bt:SetText(L["账单归属尚未确认：开始新账"])
                bt:SetSize(math.max(180, bt:GetFontString():GetStringWidth() + 24), 25)
                BG.ButtonStartNewBill = bt
            end
            BG.ButtonStartNewBill:SetScript("OnClick", function()
                local now = context()
                if now and now.id == c.id and now.diff == c.diff then show(now, scope) end
            end)
            BG.ButtonStartNewBill:Show()
        end
        local queued = false
        local function queue()
            if balance then balance.queue() end
            if N.DB and lastGeneration ~= N.DB.billResetGeneration then
                serial = serial + 1; queued = false
                eligible = {}; lastGeneration = N.DB.billResetGeneration
            end
            if queued then return end
            local ok, c = pcall(context)
            if not ok or not c then return end
            local mine, attempts = serial, 0
            queued = true
            local function sample()
                attempts = attempts + 1
                local names = roster()
                local good, lock = pcall(lockout, c)
                BG.After(3, function()
                    if mine ~= serial then return end
                    local success = pcall(function()
                        local now = context()
                        if not now or now.id ~= c.id or now.diff ~= c.diff then queued = false; return end
                        if not names or not good or not equal(names, roster()) or lock ~= lockout(c) then
                            if attempts < 4 then sample()
                            else
                                queued = false
                                if BG.BiaoGeHavedItem(c.fb, "onlyboss") then hint(c, nil) end
                            end
                            return
                        end
                        queued = false
                        local diff = different(c.fb, names)
                        local changed = false
                        if left and departed and #departed > 0 then
                            local same = 0
                            for _, name in ipairs(names) do
                                for _, old in ipairs(departed) do if name == old then same = same + 1; break end end
                            end
                            changed = same / math.max(#names, #departed) < 0.6
                        end
                        local newTeam = left and changed and diff == true
                        left, departed, lastSeen = false, nil, names
                        if newTeam then
                            -- Replace the one current activity; never append a team history.
                            N.DB.billResetActivity = nil
                            eligible = {}
                        end
                        local scope = P.scope(N.DB, c.id, c.diff, GetServerTime())
                        if not scope then return end
                        if lastActivityAt ~= N.DB.billResetActivity.at then
                            eligible = {}
                            lastActivityAt = N.DB.billResetActivity.at
                        end
                        local reset = lock and scope.lockout and lock ~= scope.lockout
                        if reset then scope.answered = nil end
                        if lock then scope.lockout = lock end
                        local key = tostring(N.DB.billResetGeneration or 0) .. ":" .. tostring(c.id) .. ":" .. tostring(c.diff)
                        if newTeam or reset then eligible[key] = true end
                        if scope.answered or not BG.BiaoGeHavedItem(c.fb, "onlyboss") then return end
                        if eligible[key] then show(c, scope)
                        elseif diff == nil or diff == true then hint(c, scope)
                        else left = false end
                    end)
                    if not success then queued = false; cancel() end
                end)
            end
            sample()
        end
        local function invalidate()
            if balance then balance.invalidate() end
            queued = false
            serial = serial + 1
            cancel()
            if BG.ButtonStartNewBill then BG.ButtonStartNewBill:Hide() end
        end
        BG.RegisterEvent("GROUP_LEFT", function() if balance then balance.leave() end; left = true; departed = lastSeen; invalidate() end)
        BG.RegisterEvent("GROUP_ROSTER_UPDATE", function() if pending and not valid(pending) then invalidate() end; queue() end)
        BG.RegisterEvent("PLAYER_ENTERING_WORLD", function() invalidate(); queue() end)
        BG.RegisterEvent("PLAYER_LEAVING_WORLD", invalidate)
        BG.RegisterEvent("PLAYER_DEAD", invalidate)
        BG.RegisterEvent("PLAYER_REGEN_DISABLED", invalidate)
        BG.RegisterEvent("PLAYER_REGEN_ENABLED", queue)
        BG.RegisterEvent("PLAYER_ALIVE", queue)
        BG.RegisterEvent("PLAYER_UNGHOST", queue)
        local needCheck
        BG.RegisterEvent("RAID_INSTANCE_WELCOME", function()
            needCheck = true
            if type(RequestRaidInfo) == "function" then pcall(RequestRaidInfo) end
        end)
        BG.RegisterEvent("UPDATE_INSTANCE_INFO", function() if needCheck then needCheck = nil; queue() end end)
    end

    -- 清空时记录身上金币
    do
        local poit

        local function OnEnter(self)
            local FB = BG.FB1
            local p = SetClassCFF(BiaoGe.clearBiaoGeMoney[FB].name)
            local f = BG.GetFBinfo(BiaoGe.clearBiaoGeMoney[FB].FB, "shortName")
            local t = date("%m-%d %H:%M", BiaoGe.clearBiaoGeMoney[FB].time)
            local m = GetMoneyString(BiaoGe.clearBiaoGeMoney[FB].money .. "0000", true)
            GameTooltip:SetOwner(poit, "ANCHOR_TOPLEFT", 0, 0)
            GameTooltip:ClearLines()
            GameTooltip:AddLine(L["清空表格时携带的金币"], 1, 1, 1, true)
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine(L["角色："], p, 1, 0.82, 0, 1, 0.82, 0)
            GameTooltip:AddDoubleLine(L["表格："], f, 1, 0.82, 0, 1, 0.82, 0)
            GameTooltip:AddDoubleLine(L["时间："], t, 1, 0.82, 0, 1, 0.82, 0)
            GameTooltip:AddDoubleLine(L["金币："], m, 1, 0.82, 0, 1, 0.82, 0)
            GameTooltip:Show()
        end

        function BG.UpdateButtonClearBiaoGeMoney()
            local FB = BG.FB1
            local f = BG.ButtonClearBiaoGeMoney
            if not (BiaoGe.clearBiaoGeMoney and BiaoGe.clearBiaoGeMoney[FB]) then
                f:Hide()
            else
                local jine = BG.Frame[FB]["boss" .. Maxb[FB] + 2].jine5
                f:Show()
                f:ClearAllPoints()
                f:SetPoint("TOPRIGHT", jine, "BOTTOMRIGHT", 1, -1)
                f.Text:SetText(BiaoGe.clearBiaoGeMoney[FB].money)
                if BiaoGe.clearBiaoGeMoney[FB].realmID == realmID and BiaoGe.clearBiaoGeMoney[FB].name == player then
                    f.Text:SetTextColor(1, .82, 0)
                    f.title.Text:SetTextColor(1, .82, 0)
                else
                    f.Text:SetTextColor(.5, .5, .5)
                    f.title.Text:SetTextColor(.5, .5, .5)
                end
            end
        end

        local jine = BG.Frame[BG.FB1]["boss" .. Maxb[BG.FB1] + 2].jine5
        local f = CreateFrame("Frame", nil, BG.FBMainFrame, "BackdropTemplate")
        f:SetSize(jine:GetWidth(), 20)
        BG.ButtonClearBiaoGeMoney = f
        local t = f:CreateFontString()
        t:SetFont(BIAOGE_TEXT_FONT, 14, "OUTLINE")
        t:SetAllPoints()
        t:SetJustifyH("LEFT")
        t:SetTextColor(1, .82, 0)
        f.Text = t
        f:SetScript("OnEnter", OnEnter)
        f:SetScript("OnLeave", GameTooltip_Hide)

        local f = CreateFrame("Frame", nil, BG.ButtonClearBiaoGeMoney, "BackdropTemplate")
        f:SetSize(0, 20)
        f:SetPoint("RIGHT", BG.ButtonClearBiaoGeMoney, "LEFT", 0, 0)
        poit = f
        BG.ButtonClearBiaoGeMoney.title = f
        local t = f:CreateFontString()
        t:SetFont(BIAOGE_TEXT_FONT, 14, "OUTLINE")
        t:SetPoint("RIGHT")
        t:SetTextColor(1, .82, 0)
        t:SetJustifyH("RIGHT")
        t:SetText(L["清空表格时的金币："])
        t:SetWordWrap(false)
        f:SetWidth(min(t:GetStringWidth() + 20, 160))
        f.Text = t
        f:SetScript("OnEnter", OnEnter)
        f:SetScript("OnLeave", GameTooltip_Hide)

        BG.UpdateButtonClearBiaoGeMoney()
    end

    -- 自定义清空
    function BG.CreateFreeClearBiaoGeFrame()
        if BG.freeClearBiaoGeFrame and BG.freeClearBiaoGeFrame:IsVisible() then
            BG.freeClearBiaoGeFrame:Hide()
            return
        end
        if BG.exportFrame then
            BG.exportFrame:Hide()
        end
        local FB = BG.FB1
        local parent = BG["Frame" .. FB]
        local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
        f:SetBackdrop({
            bgFile = "Interface/ChatFrame/ChatFrameBackground",
            edgeFile = "Interface/ChatFrame/ChatFrameBackground",
            edgeSize = 1,
        })
        f:SetBackdropColor(0, 0, 0, 0.9)
        f:SetBackdropBorderColor(1, 1, 1, BG.borderAlpha)
        f:SetPoint("BOTTOMLEFT", BG.ButtonQingKong, "TOPLEFT", 0, 5)
        f:SetSize(350, 450)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:SetFrameStrata("HIGH")
        f.buttons = {}
        f:SetScript("OnHide", function(self)
            self:Hide()
        end)
        f:SetScript("OnMouseUp", function(self)
            self:StopMovingOrSizing()
        end)
        f:SetScript("OnMouseDown", function(self)
            self:StartMoving()
        end)
        BG.freeClearBiaoGeFrame = f

        BG.CreateCloseButton(f)

        local l = f:CreateLine()
        l:SetColorTexture(1, 1, 1, BG.borderAlpha)
        l:SetStartPoint("TOPLEFT", 1, -21)
        l:SetEndPoint("TOPRIGHT", -1, -21)
        l:SetThickness(1)

        f.titleText = f:CreateFontString()
        f.titleText:SetPoint("CENTER", f, "TOP", 0, -11)
        f.titleText:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
        f.titleText:SetFormattedText(L["清空表格（%s）"], BG.GetFBinfo(FB, "shortName"))

        local function CreateCheckButton(b, text)
            local bt = CreateFrame("CheckButton", nil, f, "ChatConfigCheckButtonTemplate")
            bt:SetSize(30, 30)
            if next(f.buttons) then
                bt:SetPoint("TOPLEFT", f.buttons[#f.buttons], "BOTTOMLEFT", 0, 0)
            else
                bt:SetPoint("TOPLEFT", 10, -30)
            end
            bt.Text:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
            bt.Text:SetText(text)
            bt:SetHitRectInsets(0, -bt.Text:GetWidth(), 0, 0)
            bt.id = b
            tinsert(f.buttons, bt)
            bt:HookScript("OnClick", function()
                f.sureButton:Update()
            end)
        end

        for b = 1, Maxb[FB] + 1 do
            local bossName = BG.Boss[FB]["boss" .. b].name2
            local color = BG.Boss[FB]["boss" .. b].color
            local text = "|cff" .. color .. bossName
            CreateCheckButton(b, text)
        end
        CreateCheckButton("auctionLog", L["自动拍卖记录"])
        f:SetHeight(#f.buttons * 30 + 40)

        local function OnClick(self)
            BG.PlaySound(1)
            for i, bt in ipairs(f.buttons) do
                bt:SetChecked(self.choose)
            end
            f.sureButton:Update()
        end

        local bt = BG.CreateButton(f)
        bt:SetSize(110, 25)
        bt:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -30)
        bt:SetText(L["全选"])
        bt.choose = true
        f.chooseAllButton = bt
        bt:SetScript("OnClick", OnClick)

        local bt = BG.CreateButton(f)
        bt:SetSize(110, 25)
        bt:SetPoint("TOP", f.chooseAllButton, "BOTTOM", 0, -5)
        bt:SetText(L["取消全选"])
        f.cancelAllButton = bt
        bt:SetScript("OnClick", OnClick)

        local bt = BG.CreateButton(f)
        bt:SetSize(110, 25)
        bt:SetPoint("TOP", f.cancelAllButton, "BOTTOM", 0, -40)
        bt:SetText(L["确定清空表格"])
        f.sureButton = bt
        bt:SetScript("OnClick", function(self)
            for i, bt in ipairs(f.buttons) do
                if bt:GetChecked() then
                    local b = bt.id
                    if b == "auctionLog" then
                        BiaoGe[FB].auctionLog = nil
                        BG.UpdateAuctionLogFrame()
                        BG.auctionLogFrame.changeFrame:Hide()
                    elseif type(b) == "number" then
                        BG.ClearBiaoGeByIndex(FB, bt.id)
                    end
                end
            end
            BG.PlaySound(2)
            f:Hide()
        end)
        function f.sureButton:Update()
            self:Disable()
            for i, bt in ipairs(f.buttons) do
                if bt:GetChecked() then
                    self:Enable()
                end
            end
        end

        f.sureButton:Update()
    end

end
