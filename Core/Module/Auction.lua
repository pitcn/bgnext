if BG.IsBlackListPlayer then return end
local AddonName, ns = ...
local GetItemQualityColor = function(...) local api = _G.GetItemQualityColor or (C_Item and C_Item.GetItemQualityColor); if api then return api(...) end end
local GetItemInfo = function(...) local api = _G.GetItemInfo or (C_Item and C_Item.GetItemInfo); if api then return api(...) end end

local LibBG         = ns.LibBG
local L             = ns.L

local RGB           = ns.RGB
local GetClassRGB   = ns.GetClassRGB
local SetClassCFF   = ns.SetClassCFF
local AddTexture    = ns.AddTexture
local GetItemID     = ns.GetItemID

local Maxb          = ns.Maxb
local HopeMaxn      = ns.HopeMaxn
local HopeMaxb      = ns.HopeMaxb
local HopeMaxi      = ns.HopeMaxi

local RealmId       = GetRealmID()
local player        = BG.playerName
local realmName     = (GetNormalizedRealmName and GetNormalizedRealmName()) or GetRealmName()
local PlayerIdentity = BG.BGNext and BG.BGNext.PlayerIdentity
local Readiness = BG.BGNext and BG.BGNext.AuctionReadiness
local IsAddOnLoaded = IsAddOnLoaded or C_AddOns.IsAddOnLoaded
local LoadAddOn     = LoadAddOn or C_AddOns.LoadAddOn

local function SamePlayer(left, right)
    if PlayerIdentity and PlayerIdentity.same then
        return PlayerIdentity.same(left, right, realmName)
    end
    return left == right
end

BG.Init(function()
    BiaoGe.Auction = BiaoGe.Auction or {}
    -- 默认起拍价
    if BG.verLess2 then
        if BG.IsForever then
            -- 无限服：没有有效起拍价时默认 100G，已保存的起拍价不变
            if not tonumber(BiaoGe.Auction.money) then
                BiaoGe.Auction.money = 100
            end
        else
            BiaoGe.Auction.money = BiaoGe.Auction.money or 100
        end
        BiaoGe.Auction.fastMoney = BiaoGe.Auction.fastMoney or { 100, 300, 500, 1000, 2000 }
    elseif BG.IsTitan then
        BG.Once("fastMoney", 251201, function()
            BiaoGe.Auction.money = nil
            BiaoGe.Auction.fastMoney = nil
        end)
        BiaoGe.Auction.money = BiaoGe.Auction.money or 100
        BiaoGe.Auction.fastMoney = BiaoGe.Auction.fastMoney or { 300, 500, 1000, 2000, 3000 }
        BG.Once('fastMoney', 250528, function()
            BiaoGe.Auction.fastMoney = { 100, 300, 500, 1000, 2000 }
        end)
    elseif BG.IsWLK then
        BiaoGe.Auction.money = BiaoGe.Auction.money or 1000
        BiaoGe.Auction.fastMoney = BiaoGe.Auction.fastMoney or { 1000, 2000, 3000, 5000, 10000 }
    elseif BG.IsMOP then
        BG.Once("fastMoney", 260110, function()
            BiaoGe.Auction.money = nil
            BiaoGe.Auction.fastMoney = nil
        end)
        BiaoGe.Auction.money = BiaoGe.Auction.money or 10000
        BiaoGe.Auction.fastMoney = BiaoGe.Auction.fastMoney or { 10000, 20000, 30000, 50000, 100000 }
    else
        BiaoGe.Auction.money = BiaoGe.Auction.money or 100000
        BiaoGe.Auction.fastMoney = BiaoGe.Auction.fastMoney or { 10000, 50000, 100000, 200000, 500000 }
    end
    -- 默认起拍价结束

    local sending = {}
    local sendDone = {}
    local sendingCount = {}
    local notShowSendingText = {}

    local function UpdateReadinessFrame(frame)
        local view = Readiness.footerView(IsInRaid(1), BG.raidRosterInfo, BG.raidBiaoGeVersion,
            BG.raidAuctionVersion)
        if view.mode == "solo" then
            wipe(BG.raidBiaoGeVersion)
            wipe(BG.raidBiaoGeNewVersion)
            wipe(BG.raidAuctionVersion)
            frame.text:SetText(L["团队拍卖：未组团"])
        else
            frame.text:SetFormattedText(L["团队拍卖：已就绪 %s"], view.ready .. "/" .. view.total)
        end
        frame:SetWidth(frame.text:GetWidth() + 10)
        frame:Show()
    end
    local function Readiness_OnEnter(self)
        self.isOnEnter = true
        GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
        GameTooltip:ClearLines()
        GameTooltip:AddLine(L["团队拍卖就绪检查"], 0, 1, 0)
        if not IsInRaid(1) then
            GameTooltip:AddLine(L["进入团队后可检查团员的拍卖兼容状态。"], .6, .6, .6, true)
            GameTooltip:Show()
            return
        end
        GameTooltip:AddLine(L["左键：重新检测（仅团长或拾取负责人）"], 1, 1, 1, true)
        GameTooltip:AddLine(L["未响应不代表未安装，可让团员重载界面后重新检测。"], .6, .6, .6, true)
        GameTooltip:AddLine(" ")
        for i, v in ipairs(BG.SortRaidRosterInfo()) do
            local name = v.name
            local status = Readiness.status(v, BG.raidBiaoGeVersion, BG.raidAuctionVersion)
            local statusText = L["未响应"]
            local r, g, b = 1, .82, 0
            if status == Readiness.READY then
                statusText = L["已就绪"]
                r, g, b = 0, 1, 0
            elseif status == Readiness.ADDON_ONLY then
                statusText = L["插件已响应，拍卖端未响应"]
                r, g, b = 1, .5, 0
            elseif status == Readiness.OFFLINE then
                statusText = L["离线"]
                r, g, b = .5, .5, .5
            end
            local role = ""
            local y
            if v.rank == 2 then
                role = role .. AddTexture("interface/groupframe/ui-group-leadericon", y)
            elseif v.rank == 1 then
                role = role .. AddTexture("interface/groupframe/ui-group-assistanticon", y)
            end
            if v.isML then
                role = role .. AddTexture("interface/groupframe/ui-group-masterlooter", y)
            end
            local c1, c2, c3 = GetClassRGB(name)
            GameTooltip:AddDoubleLine(name .. role, statusText, c1, c2, c3, r, g, b)
        end
        GameTooltip:Show()
    end

    local function UpdateOnEnter(self)
        if self and self.isOnEnter then
            self:GetScript("OnEnter")(self)
        end
    end

    local cd
    local function CanSend()
        if IsAddOnLoaded("WeakAuras") then
            if not IsAddOnLoaded("WeakAurasOptions") then
                if not LoadAddOn("WeakAurasOptions") then
                    BG.SendSystemMessage(L["你没有启用WeakAurasOptions插件。"])
                    return
                end
            end
            return true
        else
            BG.SendSystemMessage(L["你没有安装WeakAuras插件。"])
        end
    end
    local function StartSend()
        if cd then return end
        for i = 1, 10 do
            local header = _G["WeakAurasLoadedHeaderButton" .. i]
            if header then
                local titleString = _G[header:GetName() .. "Text"]:GetText()
                if titleString:match("/") then
                    -- if titleString:match("Loaded/Standby") or titleString:match("已载入") then
                    local tbl = { header:GetParent():GetChildren() }
                    for i, bt in ipairs(tbl) do
                        if bt.id and WeakAuras.IsAuraLoaded(bt.id) then
                            local ver = bt.id:match("<BiaoGe>拍卖%s-v(%d+%.%d+)")
                            if ver then
                                if IsShiftKeyDown() then
                                    cd = true
                                    BG.After(2, function() cd = nil end)
                                    BG.PlaySound(2)
                                    local edit = ChatEdit_ChooseBoxForSend()
                                    edit:SetText("")
                                    ChatEdit_ActivateChat(edit)
                                    bt:Click()
                                    BG.ButtonRaidAuction.WACode = edit:GetText()
                                    edit:SetText("")
                                    edit:Hide()
                                    GameTooltip:Hide()
                                    if BG.ButtonRaidAuction.isOnEnter then
                                        BG.ButtonRaidAuction:GetScript("OnEnter")(BG.ButtonRaidAuction)
                                    end
                                    if BG.ButtonRaidAuction.WACode ~= "" then
                                        for _, v in ipairs(BG.raidRosterInfo) do
                                            if not BG.raidAuctionVersion[v.name] and v.online then
                                                SendChatMessage(BG.ButtonRaidAuction.WACode, "WHISPER", nil, v.name)
                                            end
                                        end
                                    end
                                else
                                    BG.SendSystemMessage(L["需要按下SHIFT才能发送WA。"])
                                end
                                return
                            end
                        end
                    end
                    break
                end
            end
        end
        BG.SendSystemMessage(L["在你的WA面板里未找到拍卖WA字符串，你需要先从表格左上角的\"拍卖WA\"按钮导入该字符串。"])
    end
    local function SendWACode()
        if not CanSend() then return end
        if not IsShiftKeyDown() then return end
        if not WeakAurasOptions then
            WeakAuras.OpenOptions()
            WeakAurasOptions:Hide()
            BG.ButtonRaidAuction.total = 0
            for _, _ in pairs(WeakAurasSaved.displays) do
                BG.ButtonRaidAuction.total = BG.ButtonRaidAuction.total + 1
            end
            BG.OnUpdateTime(function(self)
                BG.ButtonRaidAuction.loadProgressNum = WeakAurasOptions.loadProgressNum
                if BG.ButtonRaidAuction.isOnEnter then
                    BG.ButtonRaidAuction:GetScript("OnEnter")(BG.ButtonRaidAuction)
                end
                if not WeakAurasOptions.loadProgress:IsShown() then
                    self:SetScript("OnUpdate", nil)
                    self:Hide()
                    BG.ButtonRaidAuction.total = nil
                    BG.ButtonRaidAuction.loadProgressNum = nil
                    if BG.ButtonRaidAuction.isOnEnter then
                        BG.ButtonRaidAuction:GetScript("OnEnter")(BG.ButtonRaidAuction)
                    end
                    BG.After(0, function()
                        StartSend()
                    end)
                end
            end)
        else
            StartSend()
        end
    end

    -- 团长开始拍卖UI
    do
        BiaoGe.Auction.duration = BiaoGe.Auction.duration or 40
        BiaoGe.Auction.aotoSendLate = BiaoGe.Auction.aotoSendLate or 3
        local mainFrameWidth = 250
        local mainFrameHeight = 177
        local maxCount = 10
        local errorMsg = L['错误：同时拍卖的数量不能超过%s个']:format(maxCount)

        function BG.SendStartAuctionMsg(itemID, money, duration, link)
            local auctionID = GetTime()
            local text = format("StartAuction,%s,%s,%s,%s,,%s,%s",
                auctionID, itemID, money, duration, "normal", link)
            C_ChatInfo.SendAddonMessage("BiaoGeAuction", text, "RAID")
            return auctionID
        end

        local function OverAuctionMaxCount(i)
            local j = 0
            for _, f in pairs(BGA.Frames) do
                j = j + 1
            end
            if i + j > maxCount then
                UIErrorsFrame:AddMessage(errorMsg, 1, 0, 0)
                return true
            end
        end

        local function item_OnEnter(self)
            if BG.ButtonIsInRight(self) then
                GameTooltip:SetOwner(self, "ANCHOR_LEFT", 0, 0)
            else
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT", 0, 0)
            end
            GameTooltip:ClearLines()
            GameTooltip:SetHyperlink(self.link)
            self.isOnEnter = true
            if self.isIcon then
                self.owner.lastIcon = self
                if not self.isChooseTex then
                    self.isChooseTex = self:CreateTexture()
                    self.isChooseTex:SetAllPoints()
                    self.isChooseTex:SetColorTexture(1, 1, 1, .2)
                    self.isChooseTex:Hide()
                end
                self.isChooseTex:Show()
            end
        end
        local function item_OnLeave(self)
            GameTooltip_Hide()
            self.isOnEnter = nil
            if self.isIcon then
                self.owner.lastIcon = nil
                self.isChooseTex:Hide()
            end
        end
        local function Start_OnClick(self)
            if self.onPreSend and not self.onPreSend(self) then
                return
            end
            if not self.noSound then
                BG.PlaySound(1)
            end
            local money = self.money or tonumber(BiaoGe.Auction.money)
            local _duration = tonumber(BiaoGe.Auction.duration)
            local duration = _duration and _duration > 0 and _duration
            if not (money and duration) then return end
            local delay = 0
            if #self.items > 1 then
                for _, v in ipairs(self.items) do
                    local itemID = v.id
                    local link = v.link
                    BG.After(delay, function()
                        local auctionID = BG.SendStartAuctionMsg(itemID, money, duration, link)
                        if self.onAuctionSent then
                            self.onAuctionSent(auctionID, itemID, money, link)
                        end
                    end)
                    delay = delay + 1
                end
            else
                local count = tonumber(self:GetParent().Edit3:GetText()) or 1
                for _ = 1, count do
                    local itemID = self.items[1].id
                    local link = self.items[1].link
                    BG.After(delay, function()
                        local auctionID = BG.SendStartAuctionMsg(itemID, money, duration, link)
                        if self.onAuctionSent then
                            self.onAuctionSent(auctionID, itemID, money, link)
                        end
                    end)
                    delay = delay + 1
                end
            end
            if self.callback then
                self.callback()
            end
            self:GetParent():Hide()
        end
        local function OnTextChanged(self)
            BiaoGe.Auction[self._type] = self:GetText()
        end
        local function OnEnterPressed(self)
            if self.num == 1 then
                self:GetParent().Edit2:SetFocus()
            elseif self.num == 2 then
                Start_OnClick(self:GetParent().bt)
            else
                self:ClearFocus()
            end
        end
        local matchStr = ITEM_CLASSES_ALLOWED:gsub("%%s", "")
        function BG.GetTooltipClassText(itemID)
            BG.Tooltip_SetItemByID(itemID)
            for i = 1, BiaoGeTooltip:NumLines() do
                local str = _G["BiaoGeTooltipTextLeft" .. i]:GetText()
                if str then
                    local classStr = str:match(matchStr .. "(.+)")
                    if classStr then
                        local colorCls = ""
                        for _, className in ipairs({ strsplit(",", classStr) }) do
                            className = className:gsub("^%s+", "")
                            colorCls = colorCls .. (BG.classColorNames[className] or className) .. "  "
                        end
                        return colorCls
                    end
                end
            end
            return ""
        end

        local function RejectAuctionStart(message)
            if message and type(BG.SendSystemMessage) == "function" then
                BG.SendSystemMessage(message)
            end
        end

        -- Leader or master looter, re-checked live so a stale roster cache
        -- never refuses the real leader. Assistants and members never qualify.
        local function CanStartAuction()
            if type(BG.IsAuctionController) == "function" then
                return BG.IsAuctionController() and true or false
            end
            return BG.IsML and true or false
        end
        BG.CanStartAuction = CanStartAuction

        function BG.StartAuction(link, bt, isNotAuctioned, notAlt, isRightButton, noSound, callback)
            if BiaoGe.options["autoAuctionStart"] ~= 1 and not notAlt then
                return RejectAuctionStart(L["组合键拍卖已在设置中关闭"])
            end
            if not link then return RejectAuctionStart(L["物品无效"]) end
            if not CanStartAuction() then return RejectAuctionStart(L["只有团长或物品分配者可以发起拍卖"]) end
            local link = BG.Copy(link)
            local items = {}
            if type(link) == "table" then
                items = link
            else
                items[1] = { id = GetItemID(link), link = link }
            end
            if OverAuctionMaxCount(#items) then return end
            if BG.StartAucitonFrame then BG.StartAucitonFrame:Hide() end
            GameTooltip:Hide()
            local name, link, quality, level, _, itemType, itemSubType, _, itemEquipLoc, Texture,
            _, classID, subclassID, bindType = GetItemInfo(items[1].link)

            local mainFrame
            local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
            do
                local function clearEditorFocus()
                    for _, key in ipairs({ "Edit1", "Edit2", "Edit3" }) do
                        local edit = f[key]
                        if edit and type(edit.ClearFocus) == "function" then
                            edit:ClearFocus()
                        end
                    end
                end
                f:SetBackdrop({
                    bgFile = "Interface/ChatFrame/ChatFrameBackground",
                    edgeFile = "Interface/ChatFrame/ChatFrameBackground",
                    edgeSize = 2,
                })
                f:SetBackdropColor(0.3, 0.3, 0.3, 0.8)
                f:SetBackdropBorderColor(0, 0, 0, 1)
                f:SetSize(mainFrameWidth, mainFrameHeight)
                if bt then
                    if isNotAuctioned then
                        f:SetPoint("TOP", bt, "BOTTOM", 10, 0)
                    else
                        f:SetPoint("BOTTOM", bt, "TOP", 0, 0)
                    end
                else
                    local x, y = GetCursorPosition()
                    x, y = x / UIParent:GetEffectiveScale(), y / UIParent:GetEffectiveScale()
                    f:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", x + 10, y + 10)
                end
                f:SetFrameStrata("DIALOG")
                f:SetFrameLevel(300)
                f:SetClampedToScreen(true)
                f:SetToplevel(true)
                f:EnableMouse(true)
                f:SetMovable(true)
                f:SetScript("OnMouseUp", function(self)
                    f:StopMovingOrSizing()
                    f:SetScript("OnUpdate", nil)
                end)
                f:SetScript("OnMouseDown", function(self)
                    f:StartMoving()
                    -- Clear only the three edit boxes created by this dialog.
                    -- ClearAllFocus is not a Blizzard API on Classic/Titan and
                    -- calling that absent global aborts the drag handler.
                    clearEditorFocus()

                    f.time = 0
                    f:SetScript("OnUpdate", function(self, time)
                        f.time = f.time + time
                        if f.time >= 0.2 then
                            f.time = 0
                            if f.itemFrame.isOnEnter then
                                GameTooltip:Hide()
                                f.itemFrame:GetScript("OnEnter")(f.itemFrame)
                            elseif f.lastIcon then
                                GameTooltip:Hide()
                                f.lastIcon:GetScript("OnEnter")(f.lastIcon)
                            end
                        end
                    end)
                end)
                f:SetScript("OnHide", clearEditorFocus)
                mainFrame = f
                BG.StartAucitonFrame = mainFrame

                BG.CreateCloseButton(f, 0, 0)
                f.CloseButton:SetSize(35, 35)
                f.CloseButton:SetFrameLevel(f.CloseButton:GetParent():GetFrameLevel() + 50)
            end

            -- 装备显示
            do
                local f = CreateFrame("Frame", nil, mainFrame, "BackdropTemplate")
                f:SetPoint("TOPLEFT", f:GetParent(), "TOPLEFT", 2, -2)
                f:SetPoint("BOTTOMRIGHT", f:GetParent(), "TOPRIGHT", -2, -35)
                f:SetFrameLevel(f:GetParent():GetFrameLevel() + 10)
                f.itemID = items[1].id
                f.link = items[1].link
                f:SetScript("OnMouseUp", function(self)
                    mainFrame:GetScript("OnMouseUp")(mainFrame)
                end)
                f:SetScript("OnMouseDown", function(self)
                    mainFrame:GetScript("OnMouseDown")(mainFrame)
                end)
                mainFrame.itemFrame = f
                -- 黑色背景
                local s = CreateFrame("StatusBar", nil, f)
                s:SetAllPoints()
                s:SetFrameLevel(s:GetParent():GetFrameLevel() - 5)
                s:SetStatusBarTexture("Interface/ChatFrame/ChatFrameBackground")
                s:SetStatusBarColor(0, 0, 0, 0.8)

                local icons = {}
                for i, v in ipairs(items) do
                    local itemID = v.id
                    local link = v.link
                    local name, link, quality, level, _, itemType, itemSubType, _, itemEquipLoc, Texture,
                    _, classID, subclassID, bindType = GetItemInfo(link)

                    -- 图标
                    local r, g, b = GetItemQualityColor(quality)
                    local ftex = CreateFrame("Frame", nil, f, "BackdropTemplate")
                    ftex:SetBackdrop({
                        edgeFile = "Interface/ChatFrame/ChatFrameBackground",
                        edgeSize = 1.5,
                    })
                    ftex:SetBackdropBorderColor(r, g, b, 1)
                    if i == 1 then
                        ftex:SetPoint("TOPLEFT", 0, 0)
                    else
                        ftex:SetPoint("TOPLEFT", icons[i - 1], "TOPRIGHT", 3, 0)
                    end
                    ftex:SetSize(f:GetHeight() - 2, f:GetHeight() - 2)
                    ftex.itemID = itemID
                    ftex.link = link
                    tinsert(icons, ftex)

                    ftex.isIcon = true
                    ftex.owner = mainFrame
                    ftex:SetScript("OnEnter", item_OnEnter)
                    ftex:SetScript("OnLeave", item_OnLeave)
                    ftex:SetScript("OnMouseUp", function(self)
                        mainFrame:GetScript("OnMouseUp")(mainFrame)
                    end)
                    ftex:SetScript("OnMouseDown", function(self)
                        mainFrame:GetScript("OnMouseDown")(mainFrame)
                    end)

                    ftex.tex = ftex:CreateTexture(nil, "BACKGROUND")
                    ftex.tex:SetAllPoints()
                    ftex.tex:SetTexture(Texture)
                    ftex.tex:SetTexCoord(0.1, 0.9, 0.1, 0.9)
                    -- 装备等级
                    local t = ftex:CreateFontString()
                    t:SetFont(BIAOGE_TEXT_FONT, 12, "OUTLINE")
                    t:SetPoint("BOTTOM", ftex, "BOTTOM", 0, 1)
                    t:SetText(level)
                    t:SetTextColor(r, g, b)
                    -- 装绑
                    if bindType == 2 then
                        local t = ftex:CreateFontString()
                        t:SetFont(BIAOGE_TEXT_FONT, 11, "OUTLINE")
                        t:SetPoint("TOP", ftex, 0, -2)
                        t:SetText(L["装绑"])
                        t:SetTextColor(0, 1, 0)
                    end
                end

                if #items == 1 then
                    -- 装备名称
                    local t = f:CreateFontString()
                    t:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
                    t:SetPoint("TOPLEFT", icons[1], "TOPRIGHT", 2, -2)
                    t:SetWidth(f:GetWidth() - f:GetHeight() - 10)
                    t:SetText(link:gsub("%[", ""):gsub("%]", ""))
                    t:SetJustifyH("LEFT")
                    t:SetWordWrap(false)
                    local itemNameText = t
                    -- 装备类型
                    local t = f:CreateFontString()
                    t:SetFont(BIAOGE_TEXT_FONT, 12, "OUTLINE")
                    t:SetPoint("BOTTOMLEFT", icons[1], "BOTTOMRIGHT", 2, 1)
                    t:SetHeight(12)
                    t:SetWidth(itemNameText:GetWidth())
                    local classText = BG.GetTooltipClassText(items[1].id) or ""
                    if _G[itemEquipLoc] then
                        if classID == 2 then
                            t:SetText(itemSubType .. "  " .. classText)
                        else
                            t:SetText(_G[itemEquipLoc] .. " " .. itemSubType .. "  " .. classText)
                        end
                    else
                        t:SetText(classText)
                    end
                    t:SetJustifyH("LEFT")
                end
            end

            local width = 90
            local textWidth = width + 12

            -- 拍卖时长、起拍价
            do
                local t = mainFrame:CreateFontString()
                t:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
                t:SetSize(textWidth, 20)
                t:SetPoint("TOPLEFT", mainFrame.itemFrame, "BOTTOMLEFT", 10, -2)
                t:SetJustifyH("LEFT")
                t:SetWordWrap(false)
                t:SetText(L["|cffFFD100拍卖时长(秒)"])
                mainFrame.Text3 = t

                local edit = CreateFrame("EditBox", nil, mainFrame, BG.editTemplate)
                edit:SetSize(textWidth, 20)
                edit:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 3, 0)
                edit._type = "duration"
                edit.num = 1
                edit:SetText(BiaoGe.Auction[edit._type])
                edit:SetAutoFocus(false)
                edit:SetNumeric(true)
                edit:SetMaxLetters(3)
                edit:SetScript("OnTextChanged", OnTextChanged)
                edit:SetScript("OnEnterPressed", OnEnterPressed)
                mainFrame.Edit1 = edit

                local t = f:CreateFontString()
                t:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
                t:SetSize(textWidth, 20)
                t:SetPoint("TOPLEFT", mainFrame.Text3, "BOTTOMLEFT", 0, -20)
                t:SetJustifyH("LEFT")
                t:SetWordWrap(false)
                t:SetText(L["|cffFFD100起拍价|r"])
                mainFrame.Text4 = t

                local edit = CreateFrame("EditBox", nil, mainFrame, BG.editTemplate)
                edit:SetSize(textWidth, 20)
                edit:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 3, 0)
                edit._type = "money"
                edit.num = 2
                edit:SetText(BiaoGe.Auction[edit._type])
                edit:SetAutoFocus(false)
                edit:SetNumeric(true)
                edit:SetMaxLetters(8)
                edit:SetScript("OnTextChanged", OnTextChanged)
                edit:SetScript("OnEnterPressed", OnEnterPressed)
                mainFrame.Edit2 = edit
            end

            -- 拍卖数量
            do
                local t = f:CreateFontString()
                t:SetFont(BIAOGE_TEXT_FONT, 15, "OUTLINE")
                t:SetSize(textWidth, 20)
                t:SetPoint("LEFT", mainFrame.Text3, "RIGHT", 18, 0)
                t:SetJustifyH("LEFT")
                t:SetWordWrap(false)
                t:SetText(L["|cffFFD100拍卖数量|r"])
                mainFrame.Text6 = t
                local edit = CreateFrame("EditBox", nil, mainFrame, BG.editTemplate)
                edit:SetSize(textWidth, 20)
                edit:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 3, 0)
                edit._type = "count"
                edit.num = 3
                edit:SetText(1)
                edit:SetAutoFocus(false)
                edit:SetNumeric(true)
                edit:SetMaxLetters(1)
                edit:SetScript("OnEnterPressed", OnEnterPressed)
                edit:SetScript("OnMouseWheel", function(self, delta)
                    local val = tonumber(self:GetText()) or 1
                    val = val + delta
                    if val < 1 then val = 1 end
                    if val > 9 then val = 9 end
                    self:SetText(val)
                end)
                mainFrame.Edit3 = edit
                -- 右侧 +/- 按钮（左右分布）
                local a = .13
                local coord = { a, 1 - a, a, 1 - a }
                local w, h = 18, 18
                local btnDown = CreateFrame("Button", nil, mainFrame)
                btnDown:SetSize(w, h)
                btnDown:SetPoint("RIGHT", edit, "RIGHT", 0, 0)
                btnDown:SetFrameLevel(edit:GetFrameLevel() + 2)
                btnDown:SetNormalTexture("Interface/ChatFrame/UI-ChatIcon-ScrollDown-Up")
                btnDown:GetNormalTexture():SetTexCoord(unpack(coord))
                btnDown:SetPushedTexture("Interface/ChatFrame/UI-ChatIcon-ScrollDown-Down")
                btnDown:GetPushedTexture():SetTexCoord(unpack(coord))
                btnDown:SetDisabledTexture("Interface/ChatFrame/UI-ChatIcon-ScrollDown-Disabled")
                btnDown:GetDisabledTexture():SetTexCoord(unpack(coord))
                btnDown:SetHighlightTexture("Interface/Buttons/UI-Common-MouseHilight")
                btnDown:SetScript("OnClick", function()
                    local val = tonumber(edit:GetText()) or 1
                    if val > 1 then edit:SetText(val - 1) end
                    BG.PlaySound(1)
                end)
                local btnUp = CreateFrame("Button", nil, mainFrame)
                btnUp:SetSize(w, h)
                btnUp:SetPoint("RIGHT", btnDown, "LEFT", 0, 0)
                btnUp:SetFrameLevel(edit:GetFrameLevel() + 2)
                btnUp:SetNormalTexture("Interface/ChatFrame/UI-ChatIcon-ScrollUp-Up")
                btnUp:GetNormalTexture():SetTexCoord(unpack(coord))
                btnUp:SetPushedTexture("Interface/ChatFrame/UI-ChatIcon-ScrollUp-Down")
                btnUp:GetPushedTexture():SetTexCoord(unpack(coord))
                btnUp:SetDisabledTexture("Interface/ChatFrame/UI-ChatIcon-ScrollUp-Disabled")
                btnUp:GetDisabledTexture():SetTexCoord(unpack(coord))
                btnUp:SetHighlightTexture("Interface/Buttons/UI-Common-MouseHilight")
                btnUp:SetScript("OnClick", function()
                    local val = tonumber(edit:GetText()) or 1
                    if val < 9 then edit:SetText(val + 1) end
                    BG.PlaySound(1)
                end)
                if #items > 1 then
                    mainFrame.Edit3:SetEnabled(false)
                    mainFrame.Edit3:SetTextColor(0.5, 0.5, 0.5)
                    mainFrame.Text6:SetTextColor(0.5, 0.5, 0.5)
                    btnUp:Hide()
                    btnDown:Hide()
                end
            end

            -- 开始拍卖
            do
                local bt = BG.CreateButton(mainFrame)
                bt:SetSize(width + 19, 25)
                bt:SetPoint("TOPLEFT", mainFrame, "BOTTOMLEFT", 10, BiaoGe.options["fastMoney"] == 1 and 50 or 30)
                bt:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -10, BiaoGe.options["fastMoney"] == 1 and 25 or 5)
                bt:SetText(L["开始拍卖"])
                bt.items = items
                bt.noSound = noSound
                bt.callback = callback
                mainFrame.bt = bt
                bt:SetScript("OnClick", Start_OnClick)
            end

            -- 底部文字
            if BiaoGe.options["fastMoney"] == 1 then
                mainFrame.fastMoneyFrame = CreateFrame("Frame", nil, mainFrame)
                local tex = mainFrame.fastMoneyFrame:CreateTexture()
                tex:SetPoint("TOPLEFT", mainFrame, "BOTTOMLEFT", 2, 18)
                tex:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -2, 2)
                tex:SetColorTexture(0.2, 0.2, 0.2, 1)

                local buttons = {}
                local function CreateButton()
                    local money = BiaoGe.Auction.fastMoney[#buttons + 1]
                    local bt = CreateFrame("Button", nil, mainFrame.fastMoneyFrame)
                    bt:SetSize(50, 18)
                    if #buttons == 0 then
                        bt:SetPoint("BOTTOMLEFT", mainFrame, 0, 1)
                    else
                        bt:SetPoint("BOTTOMLEFT", buttons[#buttons], "BOTTOMRIGHT", 0, 0)
                    end
                    if BiaoGe.Auction.fastMoney[#buttons + 1] == "" then
                        bt:Hide()
                    end
                    bt.money = money
                    local t = bt:CreateFontString()
                    t:SetFont(BIAOGE_TEXT_FONT, 10, "OUTLINE")
                    t:SetWidth(bt:GetWidth())
                    t:SetPoint("CENTER")
                    t:SetText(BG.FormatNumber(money, 2))
                    t:SetTextColor(1, 0.82, 0)
                    t:SetWordWrap(false)
                    bt:SetFontString(t)
                    tinsert(buttons, bt)
                    bt:SetScript("OnClick", function(self)
                        mainFrame.Edit2:SetText(self.money)
                        BiaoGe.Auction.money = self.money
                        Start_OnClick(mainFrame.bt)
                    end)
                    bt:SetScript("OnEnter", function(self)
                        t:SetTextColor(1, 1, 1)
                        if t:GetStringWidth() > bt:GetWidth() then
                            GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT", 0, 0)
                            GameTooltip:ClearLines()
                            GameTooltip:AddLine(t:GetText(), 1, 0.82, 0, true)
                            GameTooltip:Show()
                        end
                    end)
                    bt:SetScript("OnLeave", function(self)
                        t:SetTextColor(1, .82, 0)
                        GameTooltip:Hide()
                    end)
                end
                for i = 1, #BiaoGe.Auction.fastMoney do
                    CreateButton()
                end
            else
                mainFrame:SetHeight(mainFrameHeight - 20)
            end

        end

        -- ALT点击背包生效
        -- Without permission: silent outside a raid; inside a raid the reason
        -- is shown at most once per login (Alt+click in bags is common).
        local bagRefusalShown
        local function func(self, button)
            if not IsAltKeyDown() then return end
            local link = BG.BGNext.ClientCompat.bagLink(self, _G)
            if not link then return end
            if not CanStartAuction() then
                local authority = BG.BGNext.RaidAuthority
                if not bagRefusalShown and authority and authority.inRaid(_G) then
                    bagRefusalShown = true
                    RejectAuctionStart(L["只有团长或物品分配者可以发起拍卖"])
                end
                return
            end
            BG.StartAuction(link, self, nil, nil, button == "RightButton", nil, nil, { source = "backpack" })
        end
        BG.BGNext.ClientCompat.hookBagEvent("click", func, _G, BG.IsRetail)
    end

    -- 插件版本
    do
        BG.raidBiaoGeVersion = {}
        BG.raidBiaoGeNewVersion = {}
        BG.raidAuctionVersion = {}
        local Sender = BG.BGNext and BG.BGNext.AuctionSender
        local versionResponseState = {}
        local readinessRequestState = {}
        local rosterGeneration = 0
        local lastRosterKey = ""
        local raidMemberNames = {}
        local pendingRequestGeneration = 0

        local function GetRaidMemberNames()
            local members = {}
            for i = 1, GetNumGroupMembers() do
                local name = GetRaidRosterInfo(i)
                if name and name ~= "" then
                    members[#members + 1] = name
                end
            end
            return members
        end

        local function RosterKey(members)
            local names = {}
            for i, name in ipairs(members) do
                names[i] = (Sender and Sender.canonical(name, realmName)) or name
            end
            table.sort(names)
            return table.concat(names, "\031")
        end

        local function IsRaidController(manual)
            if manual then
                return BG.ImMLorLeader and BG.ImMLorLeader() and true or false
            end
            return BG.ImML and BG.ImML() and true or false
        end

        local function RequestReadiness(manual, scheduleIfLimited)
            if not IsInRaid(1) then return false end
            local now = GetTime()
            local isController = IsRaidController(manual)
            local delay = Readiness.requestDelay(readinessRequestState, now, isController)
            if delay == nil then return false end
            if delay > 0 then
                if scheduleIfLimited then
                    pendingRequestGeneration = pendingRequestGeneration + 1
                    local generation = pendingRequestGeneration
                    BG.After(delay, function()
                        if generation ~= pendingRequestGeneration then return end
                        RequestReadiness(false, false)
                    end)
                end
                return false
            end
            if not Readiness.takeRequest(readinessRequestState, now, isController) then return false end
            pendingRequestGeneration = pendingRequestGeneration + 1
            C_ChatInfo.SendAddonMessage("BiaoGe", "VersionCheck", "RAID")
            C_ChatInfo.SendAddonMessage("BiaoGeAuction", "VersionCheck", "RAID")
            return true
        end

        -- 当前团队拍卖端是否已响应。状态只存在内存中，不做轮询。
        local readiness = CreateFrame("Frame", nil, BG.MainFrame)
        do
            readiness:SetSize(1, 20)
            readiness:SetPoint("BOTTOMLEFT", 10, 2)
            readiness:EnableMouse(true)
            readiness:Hide()
            readiness.isAuciton = true
            readiness:SetScript("OnEnter", Readiness_OnEnter)
            readiness:SetScript("OnLeave", function(self)
                GameTooltip:Hide()
                self.isOnEnter = false
            end)
            readiness:SetScript("OnMouseUp", function(self, button)
                if button ~= "LeftButton" then return end
                RequestReadiness(true, false)
                Readiness_OnEnter(self)
            end)
            readiness.text = readiness:CreateFontString()
            readiness.text:SetFont(BIAOGE_TEXT_FONT, 13, "OUTLINE")
            readiness.text:SetPoint("LEFT")
            readiness.text:SetTextColor(RGB(BG.g1))
            BG.ButtonGuildVer = nil
            BG.ButtonRaidVer = readiness
            BG.ButtonRaidAuction = readiness
            UpdateReadinessFrame(readiness)
        end

        BG.RegisterEvent("GROUP_ROSTER_UPDATE", function(self, event, ...)
            rosterGeneration = rosterGeneration + 1
            local generation = rosterGeneration
            BG.After(1, function()
                if generation ~= rosterGeneration then return end
                if not IsInRaid(1) then
                    lastRosterKey = ""
                    raidMemberNames = {}
                    readinessRequestState.lastRequestAt = nil
                    pendingRequestGeneration = pendingRequestGeneration + 1
                    UpdateReadinessFrame(readiness)
                    return
                end
                raidMemberNames = GetRaidMemberNames()
                local rosterKey = RosterKey(raidMemberNames)
                local rosterChanged = rosterKey ~= lastRosterKey
                lastRosterKey = rosterKey
                Readiness.prune(BG.raidBiaoGeVersion, BG.raidAuctionVersion, BG.raidRosterInfo,
                    BG.raidBiaoGeNewVersion)
                if rosterChanged then
                    C_ChatInfo.SendAddonMessage("BiaoGe", "MyVer-" .. BG.ver, "RAID")
                    RequestReadiness(false, true)
                end
                UpdateReadinessFrame(readiness)
            end)
        end)
        BG.RegisterEvent("CHAT_MSG_ADDON", function(self, event, ...)
            local prefix, msg, distType, rawSender = ...
            local sender = BG.GSN(rawSender)
            if prefix == "BiaoGe" and distType == "RAID" then -- 插件版本
                local realm = (GetRealmName() or ""):gsub(" ", ""):gsub("%-", "")
                local members = raidMemberNames
                if msg == "VersionCheck" then
                    if Sender and Sender.shouldRespondVersion(versionResponseState, rawSender, realm, members, GetTime()) then
                        C_ChatInfo.SendAddonMessage("BiaoGe", "MyVer-" .. BG.ver, "RAID")
                    end
                elseif strfind(msg, "MyVer") and Sender and Sender.isRaidSender(rawSender, realm, members) then
                    local _, version = strsplit("-", msg)
                    BG.raidBiaoGeVersion[sender] = version
                    if BG.GetVerNum(version) >= 20000 then
                        BG.raidBiaoGeNewVersion[sender] = true
                    end
                    UpdateReadinessFrame(readiness)
                end
            elseif prefix == "BiaoGeAuction" and distType == "RAID" then -- 拍卖版本
                local arg1, version = strsplit(",", msg)
                local realm = (GetRealmName() or ""):gsub(" ", ""):gsub("%-", "")
                local members = raidMemberNames
                if arg1 == "MyVer" and Sender and Sender.isRaidSender(rawSender, realm, members) then
                    BG.raidAuctionVersion[sender] = version
                    UpdateReadinessFrame(readiness)
                    if sendDone[sender] then
                        sendDone[sender] = nil
                        if not notShowSendingText[sender] and sendingCount[sender] <= 2 then
                            BG.SendSystemMessage(format(BG.STC_g1(L["%s已成功导入拍卖WA。"]), SetClassCFF(sender)))
                        end
                        UpdateOnEnter(BG.ButtonRaidAuction)
                        UpdateOnEnter(BG.StartAucitonFrame)
                    end
                end
            end
        end)
        BG.Init2(function()
            C_Timer.After(3, function()
                if #raidMemberNames == 0 and IsInRaid(1) then
                    raidMemberNames = GetRaidMemberNames()
                end
                UpdateReadinessFrame(readiness)
                RequestReadiness(false, false)
            end)
        end)
    end

    -- 移除屏蔽
    local CheckIgnore
    do
        local link = "|cffFFFF00|Hgarrmission:" .. "BiaoGeIgnore:" .. "|h[" .. L["禁用此功能"] .. "]|h|r"
        local function Send(ignoreName)
            BG.SendSystemMessage((format(L["已把%s从屏蔽名单中移除，防止你看不到对方的拍卖聊天信息。"],
                SetClassCFF(ignoreName)) .. link))
        end
        function CheckIgnore()
            if BiaoGe.options.ignore ~= 1 then return end
            for i = 1, C_FriendList.GetNumIgnores() do
                local ignoreName = C_FriendList.GetIgnoreName(i)
                if UnitInRaid(ignoreName) then
                    C_FriendList.DelIgnore(ignoreName)
                    Send(ignoreName)
                end
            end
        end

        local str = ERR_IGNORE_ADDED_S:gsub("%%s", "(.+)")
        BG.RegisterEvent("CHAT_MSG_SYSTEM", function(self, event, msg)
            if BiaoGe.options.ignore ~= 1 then return end
            if BG.IsSecret(msg) then return end
            local ignoreName = msg:match(str)
            if ignoreName and UnitInRaid(ignoreName) then
                C_FriendList.DelIgnore(ignoreName)
                BG.After(0, function()
                    Send(ignoreName)
                end)
            end
        end)

        hooksecurefunc("SetItemRef", function(link, _, button)
            local arg1, arg2, arg3, arg4 = strsplit(":", link)
            if arg2 == "BiaoGeIgnore" then
                local name = "ignore"
                BiaoGe.options[name] = 0
                BG.options["button" .. name]:SetChecked(false)
                BG.SendSystemMessage(L["已禁用自动移除屏蔽对象功能。"])
            end
        end)
    end

    -- 删除aaa插件
    if IsAddOnLoaded("aaa") then
        BG.After(10, function()
            BG.SendSystemMessage(L["请你删除aaa插件，该插件会破坏系统的通讯功能，导致其他插件功能失效。"])
        end)
    end

    -- 给拍卖WA设置关注和心愿
    local LibCustomGlow = LibStub("LibCustomGlow-1.0")
    local function ShowTooltipGlow(frame)
        local startColor = nil
        LibCustomGlow.PixelGlow_Start(
            frame,      -- 目标帧（必填）
            startColor, -- 颜色 {r,g,b,a}，默认 {0.95,0.95,0.32,1}
            10,         -- 线条数量 N，默认 8
            0.2,        -- 旋转频率（负数反转方向），默认 0.25
            nil,        -- 线条长度（默认随帧大小/线条数自适应）
            2,          -- 线条厚度，默认 2
            0,          -- X 轴偏移（相对边框）
            0,          -- Y 轴偏移（相对边框）
            true,      -- 是否显示线条下方的边框，默认 false
            nil         -- 发光标识（同一帧可加多个发光，用 key 区分）
        )
        BG.After(.5, function()
            frame:HookScript("OnEnter", function(self)
                LibCustomGlow.PixelGlow_Stop(frame)
            end)
            frame.autoFrame:HookScript("OnEnter", function(self)
                LibCustomGlow.PixelGlow_Stop(frame)
            end)
        end)
    end
    -- 已移除 SetBestPriceAuto：它读取第三方付费模块 BGV 的「最佳价格」并自动填入出价框、
    -- 自动点击出价按钮。该能力依赖付费模块，本插件不做付费模块挂载点，整函数删除。
    function BG.HookCreateAuction(f)
        local leiting
        for _, FB in ipairs(BG.GetAllFB()) do
            if BG.GetLeiTingItem(f.itemID, FB) ~= f.itemID then
                leiting = BG.GetLeiTingItem(f.itemID, FB)
                break
            end
        end
        local itemID = leiting or f.itemID
        -- 关注
        local hasGZ, hasHope
        for _, FB in ipairs(BG.GetAllFB()) do
            for b = 1, Maxb[FB] do
                for i = 1, BG.GetMaxi(FB, b) do
                    local zb = BG.Frame[FB]["boss" .. b]["zhuangbei" .. i]
                    if zb and itemID == GetItemID(zb:GetText()) and BiaoGe[FB]["boss" .. b]["guanzhu" .. i] then
                        local itemType = f.itemFrame.itemTypeText
                        itemType:SetText((itemType:GetText() or "") .. BG.STC_b1(L["<关注>"]))
                        hasGZ = true
                        break
                    end
                end
                if hasGZ then break end
            end
            if hasGZ then break end
        end
        -- BGNext 心愿仅检查当前角色、当前选择副本的本地清单。
        -- 不再扫描已移除的旧心愿界面，也不读取其他角色或历史数据。
        if BG.IsHope and BG.IsHope(itemID, BG.FB1) then
            local itemType = f.itemFrame.itemTypeText
            itemType:SetText((itemType:GetText() or "") .. (hasGZ and " " or "") .. BG.STC_g1(L["<心愿>"]))
            hasHope = true
            local _, itemLink = GetItemInfo(itemID)
            BG.BGNext.WishlistReminder.notify("auction", itemID, BG.FB1, tostring(f), itemLink)
        end
        local isFold
        if hasGZ or hasHope then
            BG.After(0.5, function()
                f.autoFrame:Show()
            end)
            ShowTooltipGlow(f)
        end
        -- 过滤
        BG.UpdateAuctionFilter(f, function(filtered, bindType)
            if filtered and not hasGZ and not hasHope and not isFold
                and bindType ~= 2 and BiaoGe.options.autoAuctionFold == 1 then
                f.notClick = true
                f.hide:Click()
                f.notClick = false
            end
        end)

        tinsert(BG.auctionLogFrame.auctioning, f.itemID)
        BG.UpdateAuctioning()
        CheckIgnore()
    end

    -- 被顶价语音提醒
    local tipTime = 10
    function BG.PlayTopPriceSound(f, player)
        if BiaoGe.options.autoAuctionAutoEndTips == 1 and f.remaining and f.player then
            if f.remaining <= tipTime and f.player == BG.playerName
                and player ~= BG.playerName then
                BG.PlaySound("auctionTopPrice")
            end
        end
    end

    -- 拍卖欢呼语
    do
        if BG.IsVanilla then
            BG.autoAuctionHappySay_minMoney = 20000
        elseif BG.IsTBC then
            BG.autoAuctionHappySay_minMoney = 50000
        elseif BG.IsWLK_80 then
            BG.autoAuctionHappySay_minMoney = 100000
        elseif BG.IsTitan then
            BG.autoAuctionHappySay_minMoney = 20000
        elseif BG.IsMOP then
            BG.autoAuctionHappySay_minMoney = 1000000
        elseif BG.IsRetail then
            BG.autoAuctionHappySay_minMoney = 5000000
        else
            BG.autoAuctionHappySay_minMoney = 100000
        end
        if not BG.IsTitan then
            local Sender = BG.BGNext and BG.BGNext.AuctionSender
            local happyRateState = {}
            local function GetHappyRaidMemberNames()
                local members = {}
                for i = 1, GetNumGroupMembers() do
                    local name = GetRaidRosterInfo(i)
                    if name and name ~= "" then
                        members[#members + 1] = name
                    end
                end
                return members
            end
            local tbl = {
                [[<%s>这波操作，直接把竞拍场变成了 "金币战场"，敌方全员溃败！]],
                [[天呐！<%s>的金币像 "冰霜新星"一样冻住了所有竞争者！太强了！]],
                [[<%s>出价如 "炎爆术"般炸裂，直接秒杀全场竞拍者！]],
                [[救命！<%s>的金币大军开着 "奥术飞弹"来了，谁顶得住啊！]],
                [[这波出价，堪比 "星辰坠落"！<%s>这是要把装备砸穿地心啊！]],
                [[<%s>一喊价，就像按下了 "群体驱散"，其他出价瞬间消失！]],
                [[别人竞拍靠 "普通攻击"，<%s>竞拍直接 "开大"！这谁受得了！]],
                [[<%s>的金币如 "复活币"般珍贵，这波操作直接让装备 "起死回生"！]],
                [[哇塞！<%s>这波 "闪现"出价，直接把其他玩家甩到外太空！]],
                [[<%s>的金币像 "治疗链"一样疯狂跳，直接把竞拍值抬到天花板！]],
                [[这出价，是要发动 "末日决战"吗？<%s>太强了！]],
                [[<%s>一出手，就像 "圣骑士开无敌"，其他竞拍者完全无法抵抗！]],
                [[救命！<%s>的金币如 "恶魔之怒"般汹涌，直接把竞拍场炸翻！]],
                [[<%s>这波 "影遁"出价，其他玩家根本找不到机会反击！]],
                [[别人出价是 "普通任务"，<%s>出价是 "史诗级成就"！瑞斯拜！]],
                [[<%s>的金币像 "狂暴战"一样疯狂输出，直接把竞拍值打崩！]],
                [[这波操作，堪比 "法师偷取增益"，<%s>直接把装备buff拉满！]],
                [[<%s>一喊价，就像 "猎人开威慑"，其他出价全成了挠痒痒！]],
                [[<%s>的金币如 "盗贼伏击"般突然，直接把竞拍节奏带飞！]],
                [[哇哦！<%s>这波 "牧师渐隐术"出价，其他玩家完全跟不上节奏！]],
                [[这出价，是要发动 "萨满嗜血"吗？<%s>直接让竞拍速度翻倍！]],
                [[<%s>一出手，就像 "术士召唤末日守卫"，其他竞拍者直接吓退！]],
                [[救命！<%s>的金币如 "猎人瞄准射击"般精准，直接命中装备！]],
                [[<%s>这波 "战士冲锋"出价，直接把其他玩家撞出竞拍圈！]],
                [[别人出价是 "小怪巡逻"，<%s>出价是 "BOSS碾压"！太强了！]],
                [[<%s>的金币像 "德鲁伊变熊"一样坚挺，直接把竞拍价稳住！]],
                [[这波操作，堪比 "潜行者偷袭"，<%s>直接把装备偷走啦！]],
                [[<%s>一喊价，就像 "死亡骑士开大军"，其他出价全成了炮灰！]],
                [[<%s>的金币如 "法师暴风雪"般覆盖全场，其他玩家根本无处可逃！]],
                [[哇塞！<%s>这波 "圣骑士制裁"出价，其他竞拍者直接被沉默！]],
                [[这出价，是要发动 "猎人误导"吗？<%s>直接把装备骗到手！]],
                [[<%s>一出手，就像 "萨满开英勇"，其他玩家只能看着干瞪眼！]],
                [[救命！<%s>的金币如 "术士生命虹吸"般疯狂，直接吸干所有竞争者！]],
                [[<%s>这波 "盗贼消失"出价，其他玩家根本反应不过来！]],
                [[别人出价是 "普通攻击"，<%s>出价是 "暴击秒杀"！太狠了！]],
                [[<%s>的金币像 "牧师治疗祷言"一样慷慨，直接把装备价格抬到天际！]],
                [[这波操作，堪比 "法师奥术飞弹连发"，<%s>直接把竞拍值打穿！]],
                [[<%s>一喊价，就像 "战士破甲"，其他玩家的抵抗瞬间瓦解！]],
                [[<%s>的金币如 "德鲁伊回春术"般持续，直接把竞拍热度拉满！]],
                [[哇哦！<%s>这波 "圣骑士奉献"出价，其他竞拍者全被烧死啦！]],
                [[这出价，是要发动 "猎人假死"吗？<%s>直接让其他玩家放弃抵抗！]],
                [[<%s>一出手，就像 "萨满地震术"，其他玩家的出价全被震碎！]],
                [[救命！<%s>的金币如 "术士恐惧术"般可怕，其他玩家直接吓跑！]],
                [[<%s>这波 "盗贼闷棍"出价，其他玩家根本无法反击！]],
                [[别人出价是 "新手村练习"，<%s>出价是 "团本开荒"！太强了！]],
                [[<%s>的金币像 "法师炎爆术"一样高伤害，直接秒杀所有竞争者！]],
                [[这波操作，堪比 "潜行者毁伤"，<%s>直接把装备拆分成碎片！]],
                [[<%s>一喊价，就像 "死亡骑士冰链术"，其他玩家的出价全被冻结！]],
                [[<%s>的金币如 "猎人爆炸射击"般炸裂，直接把竞拍场炸上天！]],
                [[哇塞！<%s>这波 "圣骑士神恩术"出价，其他玩家只能望尘莫及！]],

                [[救命！<%s>这手速和魄力，是吃了“竞拍开挂套餐”吧！太强了！]],
                [[<%s>出价，寸草不生！这波直接把竞拍门槛抬到外太空！]],
                [[家人们快看！大佬<%s>的金币正在组团冲锋，势不可挡！]],
                [[这出价，是要把装备焊在身上的节奏啊！<%s>太狠了！]],
                [[<%s>这波操作，直接让竞拍变成了个人秀场，瑞斯拜！]],
                [[别人出价靠犹豫，<%s>出价靠霸气！膝盖已献上！]],
                [[哇哦！<%s>这一嗓子，整个服务器都在颤抖！]],
                [[竞拍界的“钞能力”天花板出现了！<%s>yyds！]],
                [[<%s>的金币如瀑布般倾泻，这谁顶得住啊！]],
                [[这波出价，直接给竞拍结果盖棺定论！<%s>太会了！]],
                [[救命！<%s>的金币大军已抵达战场，宣告胜利！]],
                [[<%s>一出手，就知有没有！这格局，爱了爱了！]],
                [[别人出价是试水，<%s>出价是海啸！太强了！]],
                [[<%s>这波操作，直接把竞拍玩成了“金币交响乐”！]],
                [[天呐！<%s>的金币正在疯狂上分，无人能敌！]],
                [[<%s>出价，直接“杀疯了”！这装备妥妥是你的！]],
                [[这出价，是要把其他竞拍者“卷”到地心吗？<%s>牛！]],
                [[别人竞拍靠运气，<%s>竞拍靠实力！瑞斯拜！]],
                [[<%s>的金币正在上演“速度与激情”，太刺激了！]],
                [[哇塞！<%s>这气势，直接把竞拍现场变成了“土豪专属区”！]],
                [[救命！<%s>这波操作，直接让竞拍进入“碾压局”！]],
                [[<%s>一喊价，空气都凝固了！这威慑力绝了！]],
                [[别人出价是小打小闹，<%s>出价是惊天动地！]],
                [[<%s>的金币如火箭般发射，这谁能拦得住！]],
                [[这波出价，直接给装备贴上了“<%s>专属”标签！]],
                [[天呐！<%s>的金币正在疯狂刷屏，太壕了！]],
                [[<%s>出价，直接“封神”！这操作太秀了！]],
                [[别人竞拍是过家家，<%s>竞拍是打BOSS！太强了！]],
                [[<%s>的金币正在谱写“竞拍传奇”，太牛了！]],
                [[哇哦！<%s>这一出手，直接把竞拍变成了“降维打击”！]],
                [[救命！<%s>的金币大军已势不可挡，宣告胜利！]],
                [[<%s>一喊价，全场都沸腾了！这魅力谁能抗拒！]],
                [[别人出价是毛毛雨，<%s>出价是倾盆大雨！]],
                [[<%s>的金币正在上演“王者归来”，太霸气了！]],
                [[这波出价，直接把装备“拿捏”得死死的！<%s>牛！]],
                [[天呐！<%s>的金币正在疯狂输出，太猛了！]],
                [[<%s>出价，直接“炸场”！这操作太顶了！]],
                [[别人竞拍是青铜，<%s>竞拍是王者！瑞斯拜！]],
                [[<%s>的金币正在书写“竞拍神话”，太厉害了！]],
                [[哇塞！<%s>这气势，直接把竞拍现场变成了“个人演唱会”！]],
                [[救命！<%s>这波操作，直接让竞拍进入“无敌模式”！]],
                [[<%s>一喊价，世界都安静了！这实力太震撼了！]],
                [[别人出价是小浪花，<%s>出价是惊涛骇浪！]],
                [[<%s>的金币正在发起“总攻”，胜利在望！]],
                [[这波出价，直接给装备插上了“<%s>的翅膀”！]],
                [[天呐！<%s>的金币正在疯狂收割，太绝了！]],
                [[<%s>出价，直接“起飞”！这操作太帅了！]],
                [[别人竞拍是新手村，<%s>竞拍是终极大本营！太强了！]],
                [[<%s>的金币正在创造“竞拍奇迹”，太牛啦！]],
                [[哇哦！<%s>这一出手，直接把竞拍变成了“老板的Show Time”！]],
            }

            BG.RegisterEvent("CHAT_MSG_ADDON", function(self, event, ...)
                if not (BG.IsLeader and BiaoGe.options.autoAuctionHappySay == 1) then return end
                local prefix, msg, distType, sender = ...
                local arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10
                if prefix == "BiaoGeAuction" then
                    arg1, arg2, arg3, arg4, arg5, arg6, arg7 = strsplit(",", msg)
                elseif prefix:match("BiaoGeAuction(%d+)") then
                    arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9, arg10 = strsplit("^", msg)
                end
                if not arg1 then return end
                sender = BG.GSN(sender)
                if arg1 == "SendMyMoney" and distType == "RAID" then
                    if not Sender then return end
                    local auctionID, money = Sender.parseBid(arg2, arg3)
                    if not auctionID then return end
                    if money and money >= BG.autoAuctionHappySay_minMoney then
                        for _, f in pairs(_G.BGA.Frames) do
                            if not f.IsEnd and not f.isPaused and f.auctionID == auctionID then
                                local realm = (GetRealmName() or ""):gsub(" ", ""):gsub("%-", "")
                                local members = GetHappyRaidMemberNames()
                                if not Sender.shouldAcceptAuctionMessage(happyRateState, sender, realm, members, auctionID, GetTime(), 5) then
                                    return
                                end
                                if random(10) > 5 then
                                    local text = tbl[random(#tbl)]
                                    if text and sender then
                                        SendChatMessage(format(text, sender), "RAID")
                                    end
                                end
                                return
                            end
                        end
                    end
                end
            end)
        end
    end

    -- 团长拍的装备询问记账
    BG.Init2(function()
        local function HasEmptyGeZi(link, FB)
            for b = 1, BG.Maxb[FB] do
                for i = 1, BG.GetMaxi and BG.GetMaxi(FB, b) or BG.Maxi do
                    local zhuangbei = BG.Frame[FB]["boss" .. b]["zhuangbei" .. i]
                    local maijia = BG.Frame[FB]["boss" .. b]["maijia" .. i]
                    local jine = BG.Frame[FB]["boss" .. b]["jine" .. i]

                    if zhuangbei and GetItemID(zhuangbei:GetText()) == GetItemID(link) and
                        maijia:GetText() == "" and jine:GetText() == "" and
                        not BiaoGe[FB]["boss" .. b]["qiankuan" .. i] then
                        return b, i, zhuangbei, maijia, jine, FB
                    end
                end
            end
        end
        local function OnClick(zhuangbei, maijia, jine, saveQianKuan, FB)
            local b, i, _, _maijia, _jine = HasEmptyGeZi(zhuangbei, FB)
            if b then
                BG.BGNext.BillBuyer.set(_maijia, maijia, GetClassRGB(nil, "player"))
                _jine:SetText(jine)
                BiaoGe[FB]["boss" .. b]["jine" .. i] = jine
                for k, v in pairs(BG.playerClass) do
                    BiaoGe[FB]["boss" .. b][k .. i] = select(v.select, v.func("player"))
                end
                if saveQianKuan then
                    BiaoGe[FB]["boss" .. b]["qiankuan" .. i] = tonumber(jine)
                    BG.Frame[FB]["boss" .. b]["qiankuan" .. i]:Show()
                end
                BG.SendSystemMessage(zhuangbei .. BG.STC_g1(L["记账成功！"]))
            else
                BG.SendSystemMessage(zhuangbei .. BG.STC_r1(L["记账失败！表格里没有匹配到合适的装备！"]))
            end
        end
        local function MoneyIsError(money)
            return money:match("[!@#$%^&*]")
        end

        local frameName = 'BiaoGe_SaveRaidLeaderBuyItem'
        local function EnsureSaveRLAuction(i)
            if StaticPopupDialogs[frameName .. i] then return end
            StaticPopupDialogs[frameName .. i] = {
                text = L["你以|cffffff00%s金|r成功竞拍%s，需要记账进表格吗？"],
                button1 = YES,
                button2 = L["记为欠款"],
                button3 = NO,
                OnButton3 = function()
                    StaticPopup_Hide(frameName .. i)
                end,
                selectCallbackByIndex = true,
                timeout = 0,
                whileDead = true,
                hideOnEscape = true,
            }
        end

        function BG.SaveRLAuction(zhuangbei, maijia, jine, FB)
            if BG.ImMLorLeader() and zhuangbei and maijia and jine and SamePlayer(maijia, player) then
                for i = 1, 4 do
                    local _, dialog = StaticPopup_Visible(frameName .. i)
                    if not dialog then
                        EnsureSaveRLAuction(i)
                        StaticPopupDialogs[frameName .. i].OnButton1 = function()
                            OnClick(zhuangbei, maijia, jine, nil, FB)
                        end
                        StaticPopupDialogs[frameName .. i].OnButton2 = function()
                            OnClick(zhuangbei, maijia, jine, true, FB)
                        end
                        StaticPopup_Show(frameName .. i, jine, zhuangbei)
                        return
                    end
                end
            end
        end

        -- 已移除对第三方付费模块 BGV 状态字段的清理（该挂载点已整体移除）
    end)

    -- 已移除内嵌的竞拍 WeakAuras 导出字符串（原 22593 字节，单行）及其消费者代码块。
    -- 该字符串是第三方 WeakAuras 作者的导出产物，著作权不属于本插件作者，
    -- 随插件分发缺乏授权依据；且一段不可读的长 blob 出现在公开源码里，观感等同混淆。
    -- 三个消费者（WeakAuras.Import / edit:SetText）原本全部位于长注释块内，
    -- 即「活字面量 + 死消费者」，删除不改变任何运行行为。
end)
