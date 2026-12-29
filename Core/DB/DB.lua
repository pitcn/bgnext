local AddonName, ns = ...

local L = ns.L
local RGB = ns.RGB


local LibBG = LibStub:GetLibrary("BiaoGe-LibUIDropDownMenu-4.0") -- 调用库菜单UI
ns.LibBG = LibBG
LibBG.UIDropDownMenu_HandleGlobalMouseEvent = function() end

local realmID             = GetRealmID()
local player              = BG.playerName
local realmName           = BG.realmName
local GetAddOnMetadata    = GetAddOnMetadata or C_AddOns.GetAddOnMetadata
local IsAddOnLoaded       = IsAddOnLoaded or C_AddOns.IsAddOnLoaded
local LoadAddOn           = LoadAddOn or C_AddOns.LoadAddOn

-- 全局变量
do
    BG.FBtable = {}
    BG.FBtable2 = {}
    BG.FBIDtable = {}
    BG.lootQuality = {}
    BG.difficultyTable = {}
    BG.diffIDTbl = {}
    BG.phaseFBtable = {}
    BG.bossPositionStartEnd = {}
    BG.FBfromBossPosition = {}
    BG.combinedRaids = {} -- BGNext: combined table -> the single-raid tables it combines
    BG.Movetable = {}
    BG.options = {}
    BG.itemCaches = {}
    BG.dropDown = LibBG:Create_UIDropDownMenu(nil, UIParent)
    BG.onEnterAlpha = 0.1
    BG.highLightAlpha = 0.2
    BG.otherEditAlpha = 0.3
    BG.scrollStep = 80
    BG.borderAlpha = .5
    BG.ver = "v" .. GetAddOnMetadata(AddonName, "Version")
    BG.BG = "|cff00BFFF<BGNext>|r "
    BG.rareIcon = "|A:nameplates-icon-elite-silver:0:0|a"
    BG.iconTexCoord = { .07, .93, .07, .93 }
    BG.zaxiang = {} -- 杂项如果太多，则需要换列
    BG.zhuangbeiWidth = 140
    BG.zhuangbeiWidth2 = 235
    BG.maijiaWidth = 90
    BG.jineWidth = 90
    BG.spFB = {}
    BG.fakuanIsFirst = {}
    BG.editTemplate = "BiaoGe_InputBoxTemplate" or "InputBoxTemplate"
    BG.editSearchTemplate = "BiaoGe_SearchBoxTemplate" or "SearchBoxTemplate"
    -- Lite: 恢复交易/邮件模块（TradeHistory/MailHistory/SendMail）所需的滚动模板。
    -- 原版 v2.3.5 此处为 "BiaoGe_ModernScrollFrameTemplate" or "UIPanelScrollFrameTemplate"（or 短路恒取前者），
    -- 但 BGLite 已删该自定义模板（Templates.xml），故直接写暴雪内置模板，功能等价、视觉为暴雪默认滚动条。
    BG.scrollTemplate = "UIPanelScrollFrameTemplate"
    BG.notLootBossIDs = {}
    BG.itemOnEnterDelay = 0.02
    BG.addonChannelCount = 10
    BG.LastBagItemFrame = {}
    -- Lite: 恢复交易/邮件模块所需的存档天数选项（TradeHistory/MailHistory 的保留时长下拉）
    BG.saveDays = {
        { day = 3, text = "3" .. L["天"] },
        { day = 7, text = "7" .. L["天"] },
        { day = 15, text = "15" .. L["天"] },
        { day = 30, text = "30" .. L["天"] },
        { day = 60, text = "60" .. L["天"] },
        { day = 90, text = "90" .. L["天"] },
        { day = 0, text = L["永久"] },
    }
    if BG.IsRetail then
        BG.CloseButtonOffset = 0
    else
        BG.CloseButtonOffset = 2
    end

    if C_GameRules and C_GameRules.IsHardcoreActive and C_GameRules.IsHardcoreActive() then
        BG.IsBlackListPlayer = true
        local frameName = 'BiaoGeYingHeError'
        if not StaticPopupDialogs[frameName] then
            StaticPopupDialogs[frameName] = {
                text = L["BGLite插件提醒：由于暴雪对插件UI数量的限制，本插件无法在硬核服务器使用，请你自行禁用。"],
                button1 = L["好的"],
                OnAccept = function()
                end,
                whileDead = true,
                showAlert = true,
            }
        end
        StaticPopup_Show(frameName)
    end

    -- 与原版 BiaoGe 的共存冲突检测。
    -- 两个插件共用同一个全局表 BG（双方都是 BG = {} 硬重置）与同一个存档表 BiaoGe，
    -- 同时启用会导致后加载者覆盖前者，表现为功能大面积失灵、账本数据交叉污染。
    -- 插件按目录名字母序加载（BGLite < BiaoGe），所以此处只做提示，不自动禁用对方
    -- （不得由插件单方面致哑其它插件）。
    -- 检测必须放在 BG.Init2（PLAYER_ENTERING_WORLD）里：本文件执行时 BiaoGe 尚未加载，
    -- 在这里直接调 IsAddOnLoaded("BiaoGe") 会恒为 false。
    BG.Init2(function()
        if not IsAddOnLoaded("BiaoGe") then return end
        local frameName = 'BiaoGeConflictError'
        if not StaticPopupDialogs[frameName] then
            StaticPopupDialogs[frameName] = {
                text = L["检测到 BiaoGe 插件同时启用。两个插件共用同一存档与同一全局变量，同时启用会导致功能失灵与账本数据混乱，请只保留一个后重新登录。"],
                button1 = L["好的"],
                OnAccept = function()
                end,
                whileDead = true,
                showAlert = true,
            }
        end
        StaticPopup_Show(frameName)
    end)
end

-- 初始化
do
    BG.Maxi                                    = 40
    BG.FBWidth                                 = {}
    BG.FBHeight                                = {}
    BG.BossNumtbl                              = {}
    local mainFrameWidth                       = 1275
    local mainFrameWidth2                      = 1685
    local Maxt, Maxb, Maxi, HopeMaxb, HopeMaxn = {}, {}, {}, {}, {}
    -- 表格大小、排列方式、BOSS格子数
    do
        local function AddDB(FB, width, height, maxt, maxb,
                             bossNumTbl, diffTbl, diffIDTbl, maxiTbl, zaxiangI,
                             payMaxi)
            BG.FBWidth[FB] = width
            BG.FBHeight[FB] = height
            Maxt[FB] = maxt
            Maxb[FB] = maxb
            BG.BossNumtbl[FB] = bossNumTbl
            HopeMaxb[FB] = maxb - 1
            BG.difficultyTable[FB] = diffTbl or { "N" }
            HopeMaxn[FB] = #BG.difficultyTable[FB]
            BG.diffIDTbl[FB] = diffIDTbl or {
                [3] = "N",
                [175] = "N",
                [4] = "N",
                [176] = "N",
                [5] = "H",
                [193] = "H",
                [6] = "H",
                [194] = "H",
                [14] = "N",
                [15] = "H",
                [16] = "M",
            }
            Maxi[FB] = maxiTbl
            -- 设置支出格子为x个
            tinsert(Maxi[FB], payMaxi or 8)
            -- 设置总览工资格子为x个
            tinsert(Maxi[FB], 5)
            if zaxiangI then
                BG.zaxiang[FB] = { i = zaxiangI }
            elseif maxb - bossNumTbl[#bossNumTbl] == 1 then
                BG.fakuanIsFirst[FB] = true
            end
        end

        if BG.IsVanilla_Sod then
            AddDB("BD", mainFrameWidth, 810, 3, 9, { 0, 5, 9 }, nil, nil,
                { 5, 5, 5, 5, 5, 5, 5, 5, 10, })
            AddDB("Gno", mainFrameWidth, 810, 3, 8, { 0, 5, 8 }, nil, nil,
                { 5, 5, 5, 5, 5, 10, 8, 8, })
            AddDB("Temple", mainFrameWidth, 885, 3, 10, { 0, 6, 9, }, nil, nil,
                { 5, 5, 5, 4, 4, 4, 4, 6, 25, 9, }, 20)
            AddDB("MCsod", mainFrameWidth, 940, 3, 13, { 0, 6, 11 }, nil, nil,
                { 5, 5, 5, 5, 5, 5, 5, 5, 6, 8, 6, 11, 6, })
            AddDB("ZUGsod", mainFrameWidth, 810, 3, 12, { 0, 6, 11 }, nil, nil,
                { 4, 4, 4, 4, 4, 4, 4, 4, 4, 9, 10, 6, }, 5)
            AddDB("BWLsod", mainFrameWidth, 810, 3, 9, { 0, 5, 7 }, nil, nil,
                { 4, 4, 4, 4, 8, 5, 21, 7, 5, })
            AddDB("Worldsod", mainFrameWidth, 810, 3, 10, { 0, 4, 9 }, nil, nil,
                { 10, 5, 5, 5, 5, 5, 5, 5, 4, 5 })
        end
        if BG.IsForever then
            BG.ApplyForeverBillLayout = function(raid, layout)
                local count = layout.bosses
                local slots = {}
                for b = 1, count do slots[b] = raid.rows and raid.rows[b] or 8 end
                slots[count + 1], slots[count + 2] = raid.id == "BDforever" and 15 or 10, 8
                local split = math.ceil((count + 1) / 2)
                local wide = count > 10
                AddDB(raid.id, wide and mainFrameWidth2 or mainFrameWidth, raid.rows and 810 or 960,
                    wide and 4 or 3, count + 2,
                    wide and { 0, 5, 10, count + 1 } or { 0, split, count + 1 },
                    nil, nil, slots, nil, 8)
            end
            for _, raid in ipairs(BG.ForeverRaids) do
                BG.ApplyForeverBillLayout(raid, BG.ResolveBillLayout(raid.id,
                    type(BiaoGe) == "table" and BiaoGe[raid.id] or nil))
            end
        end
        if BG.IsVanilla_60 then
            AddDB("MC", mainFrameWidth, 810, 3, 13, { 0, 7, 12 }, nil, nil,
                { 4, 4, 4, 4, 4, 4, 4, 4, 4, 6, 8, 15, 10, }, 8, 6)
            AddDB("BWL", mainFrameWidth, 810, 3, 10, { 0, 5, 9 }, nil, nil,
                { 6, 6, 6, 5, 6, 6, 6, 6, 12, 17, })
            AddDB("ZUG", mainFrameWidth, 810, 3, 12, { 0, 6, 11 }, nil, nil,
                { 4, 4, 5, 5, 5, 5, 5, 5, 5, 5, 9, 17, })
            AddDB("AQL", mainFrameWidth, 810, 3, 8, { 0, 5, 7 }, nil, nil,
                { 6, 6, 5, 6, 6, 6, 28, 13, }, 26)
            AddDB("TAQ", mainFrameWidth, 810, 3, 11, { 0, 6, 10 }, nil, nil,
                { 5, 4, 4, 5, 5, 5, 5, 5, 6, 19, 10, }, 14)
            AddDB("NAXX", mainFrameWidth, 900, 3, 17, { 0, 8, 15 }, nil, nil,
                { 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 8, 12, 9, })
        end
        if BG.IsTBC then
            AddDB("KZ", mainFrameWidth, 830, 3, 13, { 0, 6, 12 }, nil, nil,
                { 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 12, 10, }, 6)
            AddDB("GL", mainFrameWidth, 830, 2, 5, { 0, 4, }, nil, nil,
                { 8, 8, 8, 7, 18 })
            AddDB("SSC", mainFrameWidth, 870, 3, 12, { 0, 7, 11 }, nil, nil,
                { 4, 4, 4, 4, 4, 7, 4, 4, 4, 6, 33, 5, }, 20)
            AddDB("BT", mainFrameWidth, 870, 3, 16, { 0, 8, 14 }, nil, nil,
                { 3, 3, 3, 4, 5, 3, 4, 4, 4, 4, 4, 5, 5, 9, 14, 5, })
            -- AddDB("HS", mainFrameWidth, 835, 2, 7, { 0, 5, }, nil, nil,
            --     { 5, 5, 5, 5, 5, 7, 5 })
        end
        if BG.IsWLK_80 then
            local difTbl1 = {
                [3] = "N10",
                [175] = "N10",
                [4] = "N25",
                [176] = "N25",
                [5] = "N10",
                [193] = "N10",
                [6] = "N25",
                [194] = "N25",
            }
            local difTbl2 = {
                [3] = "N10",
                [175] = "N10",
                [4] = "N25",
                [176] = "N25",
                [5] = "H10",
                [193] = "H10",
                [6] = "H25",
                [194] = "H25",
            }
            local difTbl3 = {
                [3] = "N",
                [175] = "N",
                [4] = "N",
                [176] = "N",
                [5] = "N",
                [193] = "N",
                [6] = "N",
                [194] = "N",
            }
            AddDB("ICC", mainFrameWidth, 875, 3, 15, { 0, 7, 13 }, { "N10", "N25", "H10", "H25", }, difTbl2,
                { 3, 3, 3, 5, 3, 3, 5, 3, 5, 3, 5, 8, 3, 12, 6, }, nil, 5)
            AddDB("TOC", mainFrameWidth, 835, 3, 9, { 0, 5, 8 }, { "N10", "N25", "H10", "H25", }, difTbl2,
                { 5, 5, 5, 5, 5, 3, 8, 22, 5, }, 16)
            AddDB("ULD", mainFrameWidth, 875, 3, 16, { 0, 7, 13 }, { "N10", "N25" }, difTbl1,
                { 4, 3, 3, 4, 5, 3, 3, 4, 4, 4, 4, 4, 6, 4, 8, 5, }, nil, 5)
            AddDB("NAXX", mainFrameWidth2, 945, 4, 19, { 0, 6, 12, 16 }, { "N10", "N25" }, difTbl1,
                { 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 6, 6, 14, 6, 6, 5, })
            -- TBC
            AddDB("SW", mainFrameWidth, 835, 3, 8, { 0, 5, 8 }, nil, difTbl3,
                { 5, 5, 5, 6, 5, 6, 10, 11, })
            AddDB("BT", mainFrameWidth, 835, 3, 11, { 0, 5, 9 }, nil, difTbl3,
                { 5, 5, 5, 5, 5, 5, 5, 5, 10, 8, 5, })
            AddDB("HS", mainFrameWidth, 835, 2, 7, { 0, 5, }, nil, difTbl3,
                { 5, 5, 5, 5, 5, 7, 5 })
            AddDB("SSC", mainFrameWidth, 835, 3, 12, { 0, 6, 10 }, nil, difTbl3,
                { 4, 4, 4, 4, 4, 5, 5, 5, 5, 10, 8, 5, })
            AddDB("TAQ", mainFrameWidth, 810, 3, 11, { 0, 6, 10 }, nil, difTbl3,
                { 4, 4, 4, 4, 4, 4, 4, 4, 6, 19, 5, }, 13)
            AddDB("BWL", mainFrameWidth, 810, 3, 10, { 0, 5, 9 }, nil, difTbl3,
                { 5, 5, 5, 5, 5, 5, 5, 6, 9, 12, })
        end
        if BG.IsTitan then
            AddDB("Worldtitan", mainFrameWidth, 930, 3, 10, { 0, 4, 8 }, nil, nil,
                { 9, 9, 9, 9, 9, 9, 9, 9, 3, 4 }, nil, 5)
            AddDB("MCtitan", mainFrameWidth, 870, 3, 12, { 0, 6, 11 }, nil, nil,
                { 5, 5, 5, 5, 5, 6, 5, 5, 5, 6, 11, 20, })
            AddDB("SSCtitan", mainFrameWidth, 870, 3, 12, { 0, 6, 11 }, nil, nil,
                { 5, 5, 5, 5, 5, 6, 5, 5, 5, 7, 18, 11, }, 11)
            AddDB("NAXXtitan", mainFrameWidth2, 870, 4, 19, { 0, 6, 12, 16 }, nil, nil,
                { 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 6, 8, 12, 6, 7, 5, })
            AddDB("TOCtitan", mainFrameWidth, 980, 3, 17, { 0, 9, 16 }, nil, nil,
                { 4, 4, 4, 4, 5, 2, 4, 4, 4, 4, 5, 5, 5, 5, 6, 31, 4, }, 8, 5)
            AddDB("SWtitan", mainFrameWidth, 870, 3, 15, { 0, 7, 14 }, nil, nil,
                { 3, 3, 3, 4, 5, 5, 7, 4, 4, 4, 4, 4, 5, 18, 5, }, 6)
            AddDB("ULDtitan", mainFrameWidth2, 920, 4, 16, { 0, 7, 13, 15 }, nil, nil,
                { 5, 4, 5, 5, 6, 4, 5, 5, 6, 5, 6, 6, 6, 6, 56, 4, }, 35, 5)
            -- P7: same table shapes as the anniversary TBC Karazhan / Gruul tables.
            -- BGNext: Karazhan misc holds 20 (Servants' Quarters rare drops); 980 keeps
            -- the folded misc, fines, expenses and summary inside the window.
            AddDB("KZtitan", mainFrameWidth, 980, 3, 13, { 0, 6, 12 }, nil, nil,
                { 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 20, 10, }, 6)
            AddDB("GLtitan", mainFrameWidth, 830, 2, 5, { 0, 4, }, nil, nil,
                { 8, 8, 8, 7, 18 })
            -- BGNext P7三本: Karazhan + Gruul's Lair + Magtheridon's Lair in one
            -- ledger (a new saved key; the two tables above keep their rows).
            -- Bosses keep their old row counts; misc holds both old misc rows
            -- (20 + 7, shared items counted once) and folds its second half
            -- into the fines column like the Karazhan table does. 940 leaves the
            -- same bottom margin as the 980-high Karazhan table (emulated).
            AddDB("P7titan", mainFrameWidth2, 940, 4, 16, { 0, 6, 11, 15 }, nil, nil,
                { 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 8, 8, 8, 24, 10, }, 12)
        end
        if BG.IsCTM then
            AddDB("BOT", mainFrameWidth2, 830, 4, 15, { 0, 5, 10, 14 }, { "N", "H" }, nil,
                { 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 8, 24, 4, }, 12)
            AddDB("FL", mainFrameWidth, 830, 3, 9, { 0, 5, 8 }, { "N", "H" }, nil,
                { 6, 6, 6, 6, 6, 8, 8, 15, 18, })
            AddDB("DS", mainFrameWidth, 830, 3, 10, { 0, 5, 9 }, { "N", "H" }, nil,
                { 6, 6, 6, 6, 6, 6, 6, 6, 13, 18, })
        end
        if BG.IsMOP then
            AddDB("MSV", mainFrameWidth2, 960, 4, 18, { 0, 6, 12, 17 }, { "N", "H" }, nil,
                { 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 27, 10, }, 14)
            AddDB("TOT", mainFrameWidth, 960, 3, 15, { 0, 6, 12, }, { "N", "H" }, nil,
                { 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 11, 6 })
            AddDB("SOO", mainFrameWidth, 960, 3, 16, { 0, 6, 12, }, { "N", "H" }, nil,
                { 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 9, 4, 6 }, nil, 5)
        end
        if BG.IsRetail then
            local n = 9
            AddDB("VS", mainFrameWidth, 920, 3, 12, { 0, 4, 8 }, { "N", "H", "M" }, nil,
                { n, n, n, n, n, n, n, n, 6, 6, 7, 5, }, nil, 5)

            local n = 7
            AddDB("VA", mainFrameWidth, 920, 3, 10, { 0, 5, 10 }, { "N", "H", "M" }, nil,
                { n, n, n, n, n, n, n, n, n, 7, }, nil, nil)
        end
    end

    -- 表格基础信息
    do
        local function AddDB(FB, instanceID, phase, maxplayers, lootQuality,
                             phaseTable, bossPositionTbl, shortName)
            local localName = GetRealZoneText(instanceID)
            if localName == "" then
                localName = shortName or UNKNOWN
            end
            if instanceID == 548 then
                localName = L["毒蛇神殿"]
            end
            tinsert(BG.FBtable, FB)
            tinsert(BG.FBtable2,
                {
                    FB = FB,
                    ID = instanceID,
                    localName = localName,
                    phase = phase,
                    maxplayers = maxplayers,
                    shortName = shortName,
                })
            BG.FBIDtable[instanceID] = FB
            BG.lootQuality[FB] = lootQuality or 4
            BG.phaseFBtable[FB] = phaseTable or { FB }
            BG.bossPositionStartEnd[instanceID] = bossPositionTbl or { 1, Maxb[FB] - 2 }
            BG.FBfromBossPosition[FB] = {}
            for i = 1, Maxb[FB] do
                BG.FBfromBossPosition[FB][i] = { name = FB, localName = localName }
            end
        end
        local function AddOneBoss(FB, instanceID, bossNum, name)
            BG.FBIDtable[instanceID] = FB
            BG.bossPositionStartEnd[instanceID] = { bossNum, bossNum }
            BG.FBfromBossPosition[FB][bossNum] = { name = name, localName = GetRealZoneText(instanceID) }
        end

        if BG.IsVanilla_Sod then
            BG.FB1 = "MCsod"
            BG.fullLevel = 60
            BG.fullLevel_RoleOverview = 25
            AddDB("BD", 48, "P1", 10, 3)
            AddDB("Gno", 90, "P2", 10, 3)
            AddDB("Temple", 109, "P3", 20, 3)
            AddDB("MCsod", 409, "P4", 20)
            AddDB("ZUGsod", 309, "P5", 10, 3)
            AddDB("BWLsod", 469, "P5", 20)
            AddDB("Worldsod", 249, "", 20, nil, nil, { 1, 1 })
            BG.FBtable2[#BG.FBtable2].localName = L["世界Boss"]

            -- 风暴悬崖
            AddOneBoss("Worldsod", 2791, 2, "SC")
            -- 腐烂之痕
            AddOneBoss("Worldsod", 2789, 3, "TTS")
            -- 水晶谷
            AddOneBoss("Worldsod", 2804, 4, "TCV")
        end
        if BG.IsForever then
            BG.FB1 = "UBRSforever"
            BG.fullLevel = 60
            BG.fullLevel_RoleOverview = 35
            for _, raid in ipairs(BG.ForeverRaids) do
                AddDB(raid.id, raid.mapID, raid.phase, raid.players, 3,
                    nil, { 1, #raid.bosses }, raid.name)
                BG.FBtable2[#BG.FBtable2].localName = raid.name
                for _, position in pairs(BG.FBfromBossPosition[raid.id]) do
                    position.localName = raid.name
                end
            end
        end
        if BG.IsVanilla_60 then
            BG.FB1 = "MC"
            BG.fullLevel = 60
            BG.fullLevel_RoleOverview = 35
            AddDB("MC", 409, "P1-P2", 40, nil, nil, { 1, 10 })
            AddDB("BWL", 469, "P3", 40)
            AddDB("ZUG", 309, "P4", 20, 3)
            AddDB("AQL", 509, "P5", 20, 3)
            AddDB("TAQ", 531, "P5", 40)
            AddDB("NAXX", 533, "P6", 40)

            BG.FBIDtable[249] = "MC" -- 奥妮克希亚的巢穴
            BG.bossPositionStartEnd[249] = { 11, 11 }
            BG.FBfromBossPosition["MC"][11] = { name = "OL", localName = GetRealZoneText(249) }

            BG.spFB.NAXX = { 22726 }
        end
        if BG.IsTBC then
            BG.FB1 = "KZ"
            BG.fullLevel = 70
            BG.fullLevel_RoleOverview = 35
            AddDB("KZ", 532, "P1", 10, nil, { "KZ", "GL" })

            AddDB("GL", 565, "P1", 25, nil, { "KZ", "GL" })
            BG.FBIDtable[544] = "GL" -- 玛瑟里顿
            BG.bossPositionStartEnd[544] = { 3, 3 }
            BG.FBfromBossPosition["GL"][3] = { name = "ML", localName = GetRealZoneText(544) }

            local FB = "SSC"
            local TKmapID = 550
            AddDB(FB, 548, "P2", 25, nil, nil, { 1, 6 }, L["毒蛇风暴"])
            BG.FBIDtable[TKmapID] = FB -- 风暴要塞
            BG.bossPositionStartEnd[TKmapID] = { 7, 10 }
            for i = 7, 10 do
                BG.FBfromBossPosition[FB][i] = { name = "TK", localName = GetRealZoneText(TKmapID) }
            end

            local FB = "BT"
            local BTmapID = 564
            AddDB(FB, 534, "P3", 25, nil, nil, { 1, 5 }, L["海山黑庙"])
            BG.FBIDtable[BTmapID] = FB -- 黑暗神殿
            BG.bossPositionStartEnd[BTmapID] = { 6, 14 }
            for i = 6, 14 do
                BG.FBfromBossPosition[FB][i] = { name = "BT", localName = GetRealZoneText(BTmapID) }
            end
        end
        if BG.IsWLK_80 then
            BG.FB1 = "NAXX"
            BG.fullLevel = 80
            BG.fullLevel_RoleOverview = 60

            AddDB("NAXX", 533, "P1", nil, nil, nil, { 1, 15 })
            AddDB("ULD", 603, "P2")
            AddDB("TOC", 649, "P3", nil, nil, nil, { 1, 6 })
            AddDB("ICC", 631, "P4", nil, nil, nil, { 1, 12 })

            BG.FBIDtable[615] = "NAXX" -- 黑曜石圣殿
            BG.bossPositionStartEnd[615] = { 16, 16 }
            BG.FBfromBossPosition["NAXX"][16] = { name = "OS", localName = GetRealZoneText(615) }

            BG.FBIDtable[616] = "NAXX" -- 永恒之眼
            BG.bossPositionStartEnd[616] = { 17, 17 }
            BG.FBfromBossPosition["NAXX"][17] = { name = "EOE", localName = GetRealZoneText(616) }

            BG.FBIDtable[249] = "TOC" -- 奥妮克希亚的巢穴
            BG.bossPositionStartEnd[249] = { 7, 7 }
            BG.FBfromBossPosition["TOC"][7] = { name = "OL", localName = GetRealZoneText(249) }

            BG.FBIDtable[724] = "ICC" -- 红玉圣殿
            BG.bossPositionStartEnd[724] = { 13, 13 }
            BG.FBfromBossPosition["ICC"][13] = { name = "RS", localName = GetRealZoneText(724) }

            BG.spFB.ICC = { 50274 }
            BG.spFB.ULD = { 45038 }

            -- TBC
            do
                AddDB("BWL", 469, "", nil, nil, nil, nil, L["黑翼"])
                AddDB("TAQ", 531, "", nil, nil, nil, nil, L["安其拉"])
                AddDB("SSC", 548, "", nil, nil, nil, nil, L["毒蛇风暴"])
                AddDB("HS", 534, "", nil, nil, nil, nil, L["海加尔山"])
                AddDB("BT", 564, "", nil, nil, nil, nil, L["黑暗神殿"])
                AddDB("SW", 580, "", nil, nil, nil, nil, L["太阳井"])

                BG.FBIDtable[550] = "SSC" -- 风暴要塞
                BG.bossPositionStartEnd[550] = { 7, 10 }
                for i = 7, 10 do
                    BG.FBfromBossPosition["SSC"][i] = { name = "TK", localName = GetRealZoneText(550) }
                end
            end
        end
        if BG.IsTitan then
            BG.FB1 = "MCtitan"
            BG.fullLevel = 80
            BG.fullLevel_RoleOverview = 60

            AddDB("Worldtitan", -100, "", 40, nil, nil, nil, L["世界Boss"])
            BG.worldBossNpcID = {
                6109,  -- 蓝龙
                12397, -- 卡扎克
                17711, -- 末日行者
                18728, -- 末日领主卡扎克
            }

            AddDB("MCtitan", 409, "P1", 25)

            local FB = "SSCtitan"
            local TKmapID = 550
            AddDB(FB, 548, "P2", 25, nil, nil, { 1, 6 }, L["毒蛇风暴"])
            BG.FBIDtable[TKmapID] = FB -- 风暴要塞
            BG.bossPositionStartEnd[TKmapID] = { 7, 10 }
            for i = 7, 10 do
                BG.FBfromBossPosition[FB][i] = { name = "TK", localName = GetRealZoneText(TKmapID) }
            end

            local FB = "NAXXtitan"
            local OSmapID = 615
            local EOEmapID = 616
            AddDB(FB, 533, "P3", nil, nil, nil, { 1, 15 })
            BG.FBIDtable[OSmapID] = FB -- 黑曜石圣殿
            BG.bossPositionStartEnd[OSmapID] = { 16, 16 }
            BG.FBfromBossPosition[FB][16] = { name = "OS", localName = GetRealZoneText(OSmapID) }
            BG.FBIDtable[EOEmapID] = FB -- 永恒之眼
            BG.bossPositionStartEnd[EOEmapID] = { 17, 17 }
            BG.FBfromBossPosition[FB][17] = { name = "EOE", localName = GetRealZoneText(EOEmapID) }

            BG.spFB.NAXXtitan = { 22726 }

            local FB = "TOCtitan"
            local TOCmapID = 649
            AddDB(FB, 309, "P4", 25, nil, nil, { 1, 10 }, L["P4双本"])
            BG.FBIDtable[TOCmapID] = FB -- 十字军
            BG.bossPositionStartEnd[TOCmapID] = { 11, 15 }
            for i = 11, 16 do
                BG.FBfromBossPosition[FB][i] = { name = "TOC", localName = GetRealZoneText(TOCmapID) }
            end

            local FB = "SWtitan"
            local mapID = 580
            AddDB(FB, 568, "P5", 25, nil, nil, { 1, 7 }, L["P5双本"])
            BG.FBIDtable[mapID] = FB -- 太阳井
            BG.bossPositionStartEnd[mapID] = { 8, 13 }
            for i = 8, 13 do
                BG.FBfromBossPosition[FB][i] = { name = "SW", localName = GetRealZoneText(mapID) }
            end

            AddDB("ULDtitan", 603, "P6", 25)

            -- P7: Pit confirmed 2026-12-04 that Karazhan is a 25-player raid
            -- (the Map row still says 10). Magtheridon's Lair shares the Gruul
            -- table as its third slot; the Gruul map itself only owns slots 1-2.
            local P7 = { "KZtitan", "GLtitan", "P7titan" }
            AddDB("KZtitan", 532, "P7", 25, nil, P7)
            AddDB("GLtitan", 565, "P7", 25, nil, P7, { 1, 2 })
            BG.FBIDtable[544] = "GLtitan" -- 玛瑟里顿的巢穴
            BG.bossPositionStartEnd[544] = { 3, 3 }
            BG.FBfromBossPosition["GLtitan"][3] = { name = "ML", localName = GetRealZoneText(544) }

            -- BGNext P7三本 (requested by players): one ledger for one team
            -- running all three P7 raids, so the bill is totalled and paid
            -- once. Registered last, so entering any of the three instances
            -- now selects it. KZtitan/GLtitan stay in the tab bar and keep
            -- their saved bills untouched (no migration, no rewrite).
            local FB = "P7titan"
            AddDB(FB, 532, "P7", 25, nil, P7, { 1, 11 }, L["P7三本"])
            BG.FBIDtable[565] = FB -- 格鲁尔的巢穴
            BG.bossPositionStartEnd[565] = { 12, 13 }
            for i = 12, 13 do
                BG.FBfromBossPosition[FB][i] = { name = "GL", localName = GetRealZoneText(565) }
            end
            BG.FBIDtable[544] = FB -- 玛瑟里顿的巢穴
            BG.bossPositionStartEnd[544] = { 14, 14 }
            BG.FBfromBossPosition[FB][14] = { name = "ML", localName = GetRealZoneText(544) }
            -- Same items as KZtitan + GLtitan: lets the start-price lookup treat
            -- them as one raid's content instead of an ambiguous duplicate.
            BG.combinedRaids = BG.combinedRaids or {}
            BG.combinedRaids[FB] = { "KZtitan", "GLtitan" }
        end
        if BG.IsCTM then
            BG.FB1 = "DS"
            BG.fullLevel = 85
            BG.fullLevel_RoleOverview = 70
            AddDB("BOT", 671, "P1", nil, nil, nil, { 1, 5 }) -- 暮光堡垒
            BG.FBIDtable[669] = "BOT"                        -- 黑翼血环
            BG.bossPositionStartEnd[669] = { 6, 11 }
            for i = 6, 11 do
                BG.FBfromBossPosition["BOT"][i] = { name = "BWD", localName = GetRealZoneText(669) }
            end
            BG.FBIDtable[754] = "BOT" -- 风神王座
            BG.bossPositionStartEnd[754] = { 12, 13 }
            for i = 12, 13 do
                BG.FBfromBossPosition["BOT"][i] = { name = "TOF", localName = GetRealZoneText(754) }
            end

            AddDB("FL", 720, "P3") -- 火焰之地
            AddDB("DS", 967, "P4") -- 巨龙之魂

            BG.spFB.DS = {
                -- 10939 -- 测试
                77952
            }
        end
        if BG.IsMOP then
            BG.FB1 = "MSV"
            BG.fullLevel = 90
            BG.fullLevel_RoleOverview = 80
            BG.worldBossID = { 32098, 32099, 32518, 32519, 33117, 33118, } -- 炮舰 怒之煞 暴风领主纳拉克 乌达斯塔 四天神 野牛人
            AddDB("MSV", 1008, "P1", nil, nil, nil, { 1, 6 }, L["P1三本"]) -- 魔古山
            -- 恐惧之心
            BG.FBIDtable[1009] = "MSV"
            BG.bossPositionStartEnd[1009] = { 7, 12 }
            for i = 7, 12 do
                BG.FBfromBossPosition["MSV"][i] = { name = "HOF", localName = GetRealZoneText(1009) }
            end
            -- 永春台
            BG.FBIDtable[996] = "MSV"
            BG.bossPositionStartEnd[996] = { 13, 16 }
            for i = 13, 16 do
                BG.FBfromBossPosition["MSV"][i] = { name = "TES", localName = GetRealZoneText(996) }
            end

            AddDB("TOT", 1098, "P3") -- 雷电王座
            AddDB("SOO", 1136, "P5") -- 奥格
        end
        if BG.IsRetail then
            BG.FB1 = "VS"
            BG.fullLevel = 90
            BG.fullLevel_RoleOverview = 80

            local FB = "VS"
            AddDB(FB, 2912, "P1", 20, nil, nil, { 1, 6 }, L["P1三本"])
            local mapID = 2939 -- 梦境裂隙
            BG.FBIDtable[mapID] = FB
            BG.bossPositionStartEnd[mapID] = { 7, 7 }
            BG.FBfromBossPosition[FB][7] = { name = "DR", localName = GetRealZoneText(mapID) }
            local mapID = 2913 -- 进军奎尔丹纳斯
            BG.FBIDtable[mapID] = FB
            BG.bossPositionStartEnd[mapID] = { 8, 9 }
            for i = 8, 9 do
                BG.FBfromBossPosition[FB][i] = { name = "MQD", localName = GetRealZoneText(mapID) }
            end
            local mapID = 1592 -- 孢陨幽境
            BG.FBIDtable[mapID] = FB
            BG.bossPositionStartEnd[mapID] = { 10, 10 }
            BG.FBfromBossPosition[FB][10] = { name = "Micosis", localName = GetRealZoneText(mapID) }

            local FB = "VA"
            AddDB(FB, 3004, "P2", 20, nil, nil, { 1, 6 })
            -- local mapID = 2987 -- 潮缚石窟
            -- BG.FBIDtable[mapID] = FB
            -- BG.bossPositionStartEnd[mapID] = { 9, 9 }
            -- BG.FBfromBossPosition[FB][9] = { name = "TG", localName = GetRealZoneText(mapID) }
        end
    end

    -- 装备库获取来源过滤
    do
        if BG.IsVanilla_Sod then
            BG.itemLibGetFiter = {
                { name = L["团本"], name2 = "raid", },
                { name = L["牌子/货币"], name2 = "currency", },
                { name = L["5人本"], name2 = "fb5", },
                { name = L["声望"], name2 = "faction", },
                { name = L["专业"], name2 = "profession", },
                { name = L["世界掉落"], name2 = "world", },
                { name = L["PVP"], name2 = "pvp", },
            }
        elseif BG.IsForever then
            BG.itemLibGetFiter = {
                { name = L["团本"], name2 = "raid" },
            }
        elseif BG.IsVanilla_60 then
            BG.itemLibGetFiter = {
                { name = L["团本"], name2 = "raid", },
                { name = L["声望"], name2 = "faction", },
                { name = L["专业"], name2 = "profession", },
                { name = L["世界掉落"], name2 = "world", },
                { name = L["世界BOSS"], name2 = "worldboss", },
                { name = L["PVP"], name2 = "pvp", },
            }
        elseif BG.IsTBC then
            BG.itemLibGetFiter = {
                { name = L["团本"], name2 = "raid", },
                -- { name = L["声望"], name2 = "faction", },
                -- { name = L["专业"], name2 = "profession", },
                -- { name = L["世界掉落"], name2 = "world", },
                -- { name = L["世界BOSS"], name2 = "worldboss", },
            }
        elseif BG.IsWLK_80 then
            BG.itemLibGetFiter = {
                { name = L["团本：25人"], name2 = "raid25", },
                { name = L["团本：10人"], name2 = "raid10", },
                { name = L["团本：英雄难度"], name2 = "raidhero", },
                { name = L["团本：普通难度"], name2 = "raidnormal", },
                { name = L["5人本"], name2 = "fb5", },
                { name = L["牌子/货币"], name2 = "currency", },
                { name = L["声望"], name2 = "faction", },
                { name = L["专业"], name2 = "profession", },
                { name = L["PVP"], name2 = "pvp", },
            }
        elseif BG.IsTitan then
            BG.itemLibGetFiter = {
                { name = L["团本"], name2 = "raid", },
                { name = L["世界BOSS"], name2 = "worldboss", },
                { name = L["5人本"], name2 = "fb5", },
                { name = L["牌子/货币"], name2 = "currency", },
                { name = L["声望"], name2 = "faction", },
                { name = L["专业"], name2 = "profession", },
                -- { name = L["PVP"], name2 = "pvp", },
                { name = L["世界掉落"], name2 = "world", },
            }
        elseif BG.IsCTM then
            BG.itemLibGetFiter = {
                { name = L["团本：英雄难度"], name2 = "raidhero", },
                { name = L["团本：普通难度"], name2 = "raidnormal", },
                { name = L["5人本"], name2 = "fb5", },
                { name = L["牌子/货币"], name2 = "currency", },
                { name = L["声望"], name2 = "faction", },
                { name = L["专业"], name2 = "profession", },
                { name = L["世界掉落"], name2 = "world", },
                -- { name = L["世界BOSS"], name2 = "worldboss", },
                { name = L["PVP"], name2 = "pvp", },
            }
        elseif BG.IsMOP then
            BG.itemLibGetFiter = {
                { name = L["团本：英雄难度"], name2 = "raidhero", },
                { name = L["团本：普通难度"], name2 = "raidnormal", },
                -- { name = L["5人本"], name2 = "fb5", },
                { name = L["牌子/货币"], name2 = "currency", },
                -- { name = L["声望"], name2 = "faction", },
                { name = L["专业"], name2 = "profession", },
                { name = L["世界掉落"], name2 = "world", },
                { name = L["世界BOSS"], name2 = "worldboss", },
                -- { name = L["PVP"], name2 = "pvp", },
            }
        elseif BG.IsRetail then
            BG.itemLibGetFiter = {
                { name = L["团本：史诗难度"], name2 = "raidmyth", },
                { name = L["团本：英雄难度"], name2 = "raidhero", },
                { name = L["团本：普通难度"], name2 = "raidnormal", },
                { name = L["大秘境"], name2 = "fb5", },
                -- { name = L["牌子/货币"], name2 = "currency", },
                -- { name = L["声望"], name2 = "faction", },
                -- { name = L["专业"], name2 = "profession", },
                -- { name = L["世界掉落"], name2 = "world", },
            }
        end
    end

    local HopeMaxi
    if BG.IsWLK_80 then
        HopeMaxi = 3
    else
        HopeMaxi = 7
    end
    do
        ns.Maxt     = Maxt
        ns.Maxb     = Maxb
        ns.Maxi     = Maxi
        ns.HopeMaxi = HopeMaxi
        ns.HopeMaxb = HopeMaxb
        ns.HopeMaxn = HopeMaxn
        BG.Maxb     = Maxb

        function BG.GetMaxi(FB, b, isScrollFrame)
            if not b then return BG.Maxi end
            FB = FB or BG.FB1
            if not isScrollFrame then
                if b == Maxb[FB] then
                    return BG.Maxi
                elseif b == Maxb[FB] + 1 then
                    return 20
                elseif b == Maxb[FB] + 2 then
                    return 5
                end
            end
            return Maxi[FB][b] or 0
        end
    end

    local function UnitRealm(unit)
        if BG.IsForever then return realmName end
        local realm = select(2, UnitName(unit))
        if not realm or realm == "" then
            realm = realmName
        end
        return realm
    end
    local function UnitColor(unit)
        local _, class = UnitClass(unit)
        local r, g, b = 1, 1, 1
        if class then
            r, g, b = GetClassColor(class)
        end
        return { r, g, b }
    end
    -- 数据最小化：这张表会对「其他玩家」（团队成员 / 买家 / 罚款对象 / 交易对方）逐项取值，
    -- 并按 BiaoGe[副本]["boss"..b][<字段名>..i] 写入存档。
    -- 因此只保留记账与显示确实要用到的字段。
    -- 已删除 guild / raceID / guid / factionGroup —— 实测全库 0 个读取点，属纯过度采集；
    -- 其中 guid 是暴雪账号级唯一标识（改名、转服都不变），长期保存无任何功能回报。
    -- 存量存档里的历史字段由下方 BG.Init 里的一次性迁移清除。
    BG.playerClass = {
        class = { func = UnitClass, select = 2 },               -- 职业（职业图标与颜色推导）
        level = { func = UnitLevel, select = 1 },               -- 等级（显示）
        realm = { func = UnitRealm, select = 1 },               -- 服务器（跨服名字后缀）
        color = { func = UnitColor, select = 1 },               -- 颜色（买家名字着色）
    }
    -- 曾经采集、现已停止采集的字段名，供一次性迁移清理存量数据使用
    BG.removedIdentityFields = { "guild", "raceID", "guid", "factionGroup" }

    -- 表格
    do
        -- 表格UI
        BG.Frame = {}
        for index, value in ipairs(BG.FBtable) do
            BG.Frame[value] = {}
            for b = 1, 22 do
                BG.Frame[value]["boss" .. b] = {}
            end
        end

        -- 底色
        BG.FrameDs = {}
        for index, value in ipairs(BG.FBtable) do
            for i = 1, 3, 1 do
                BG.FrameDs[value .. i] = {}
                for b = 1, 22 do
                    BG.FrameDs[value .. i]["boss" .. b] = {}
                end
            end
        end

        -- 接收UI
        BG.ReceiveFrame = {}
        for index, value in ipairs(BG.FBtable) do
            BG.ReceiveFrame[value] = {}
            for b = 1, 22 do
                BG.ReceiveFrame[value]["boss" .. b] = {}
            end
        end

        -- 接收底色
        BG.ReceiveFrameDs = {}
        for index, value in ipairs(BG.FBtable) do
            for i = 1, 3, 1 do
                BG.ReceiveFrameDs[value .. i] = {}
                for b = 1, 22 do
                    BG.ReceiveFrameDs[value .. i]["boss" .. b] = {}
                end
            end
        end

        -- 对账UI
        BG.DuiZhangFrame = {}
        for index, value in ipairs(BG.FBtable) do
            BG.DuiZhangFrame[value] = {}
            for b = 1, 22 do
                BG.DuiZhangFrame[value]["boss" .. b] = {}
            end
        end

        -- 对账底色
        BG.DuiZhangFrameDs = {}
        for index, value in ipairs(BG.FBtable) do
            for i = 1, 3, 1 do
                BG.DuiZhangFrameDs[value .. i] = {}
                for b = 1, 22 do
                    BG.DuiZhangFrameDs[value .. i]["boss" .. b] = {}
                end
            end
        end
    end

    -- 掉落
    do
        BG.Loot = {}
        for _, FB in pairs(BG.FBtable) do
            BG.Loot[FB] = {
                N = { Quest = {}, },
                H = { Quest = {}, },
                M = { Quest = {}, },

                N10 = { Quest = {}, },
                N25 = { Quest = {}, },
                H10 = { Quest = {}, },
                H25 = { Quest = {}, },

                DEATHKNIGHT = {},
                PALADIN = {},
                WARRIOR = {},
                SHAMAN = {},
                HUNTER = {},
                DRUID = {},
                ROGUE = {},
                MAGE = {},
                WARLOCK = {},
                PRIEST = {},
                EVOKER = {},
                DEMONHUNTER = {},
                MONK = {},

                Team = {},         -- 5人本
                World = {},        -- 世界掉落
                WorldBoss = {},    -- 世界boss
                Currency = {},     -- 货币贷款（WLK）
                Faction = {},      -- 声望
                PVP = {},          -- PVP
                PVP_currency = {}, -- PVP货币
                Profession = {},   -- 专业制造
                Quest = {},        -- 任务
                Shop = {},         -- 商店直接售卖

                Holiday = {},      -- 节日

                Sod_PVP = {},      -- 赛季服PVP活动
                Sod_Currency = {},

                ExchangeItems = {},
            }
        end
    end

    -- 颜色
    do
        BG.b1 = "00BFFF"
        function BG.STC_b1(text)
            if text then
                local t
                t = "|cff" .. "00BFFF" .. text .. "|r"
                return t
            end
        end

        BG.r1 = "FF0000"
        function BG.STC_r1(text)
            if text then
                local t
                t = "|cff" .. "FF0000" .. text .. "|r"
                return t
            end
        end

        BG.r2 = "FF1493"
        function BG.STC_r2(text)
            if text then
                local t
                t = "|cff" .. "FF1493" .. text .. "|r"
                return t
            end
        end

        BG.r3 = "FF69B4"
        function BG.STC_r3(text)
            if text then
                local t
                t = "|cff" .. "FF69B4" .. text .. "|r"
                return t
            end
        end

        BG.g1 = "00FF00"
        function BG.STC_g1(text)
            if text then
                local t
                t = "|cff" .. "00FF00" .. text .. "|r"
                return t
            end
        end

        BG.g2 = "40c040"
        function BG.STC_g2(text)
            if text then
                local t
                t = "|cff" .. "40c040" .. text .. "|r"
                return t
            end
        end

        BG.y1 = "FFFF00"
        function BG.STC_y1(text) -- yellow
            if text then
                local t
                t = "|cff" .. "FFFF00" .. text .. "|r"
                return t
            end
        end

        BG.y2 = "FFD100"
        function BG.STC_y2(text) -- gold
            if text then
                local t
                t = "|cff" .. "FFD100" .. text .. "|r"
                return t
            end
        end

        BG.w1 = "FFFFFF"
        function BG.STC_w1(text) -- 白色
            if text then
                local t
                t = "|cff" .. "FFFFFF" .. text .. "|r"
                return t
            end
        end

        BG.dis = "808080"
        function BG.STC_dis(text) -- 灰色
            if text then
                local t
                t = "|cff" .. "808080" .. text .. "|r"
                return t
            end
        end
    end

    -- 声音
    do
        BG.sound1 = SOUNDKIT.GS_TITLE_OPTION_OK -- 按键音效
        BG.sound2 = 569593                      -- 升级音效
        BG.sound3 = SOUNDKIT.IG_MAINMENU_CLOSE  -- 菜单打开音效

    local Interface = "Interface\\AddOns\\BGNext\\Media\\sound\\"
        BG.soundAuthor = {
            { ID = "AI", addonName = AddonName, isBiaoGe = true },
        }
        BG.soundTbl = BG.soundAuthor
        BG.soundTbl2 = {
            { ID = "paimai", name = "拍卖啦" },
            { ID = "hope", name = "心愿达成" },
            { ID = "qingkong", name = "已清空表格" },
            { ID = "cehuiqingkong", name = "已撤回清空" },
            { ID = "alchemyReady", name = "炼金转化已就绪" },
            { ID = "tailorReady", name = "裁缝洗布已就绪" },
            { ID = "leatherworkingReady", name = "制皮筛盐已就绪" },
            { ID = "pingjia", name = "给个评价吧" },
            { ID = "biaogefull", name = "表格满了" },
            { ID = "guoqi", name = "装备快过期了" },
            { ID = "uploading", name = "账单正在上传" },
            { ID = "uploaded", name = "账单上传成功" },
            { ID = "countDownStop", name = "倒数暂停" },
            { ID = "HusbandComeOn", name = "老公加油" },
            { ID = "qiankuan", name = "你有未收欠款" },
            { ID = "autoAuctionAutoEndTips", name = "自动出价结束" },
            { ID = "tradeSuccess", name = "交易成功" },
            { ID = "tradeFalse", name = "交易失败" },
            { ID = "fakuanFull", name = "罚款格子满了" },
            { ID = "auctionError", name = "拍卖出错了" },
            { ID = "currencyfull", name = "牌子满了" },
            { ID = "auctionTopPrice", name = "小心偷家" },
            { ID = "tooLate", name = "请不要卡秒出价" },
        }
        --[[
/run BG.PlaySound("paimai")
/run BG.PlaySound("hope")
]]
        local function DefaultSound()
            for i = 1, C_AddOns.GetNumAddOns() do
                local addonName = C_AddOns.GetAddOnInfo(i)
                local enabled = C_AddOns.GetAddOnEnableState(i, player)
                if C_AddOns.GetAddOnMetadata(i, "X-BiaoGe-Voice") and enabled ~= 0 then
                    local author = C_AddOns.GetAddOnMetadata(i, "Author")
                    tinsert(BG.soundAuthor, { ID = author, addonName = addonName })
                end
            end
            for _, value in ipairs(BG.soundAuthor) do
                local author = value.ID
                local addonName = value.addonName
                local isBiaoGe = value.isBiaoGe
                for _, v in ipairs(BG.soundTbl2) do
                    local soundID = v.ID
                    local soundName = v.name
                    if isBiaoGe then
                        BG["sound_" .. soundID .. author] = Interface .. author .. "\\" .. soundID
                    else
                        BG["sound_" .. soundID .. author] = format("Interface\\AddOns\\%s\\sound\\%s", addonName, soundName)
                    end
                end
            end

            local yes
            for i, v in ipairs(BG.soundAuthor) do
                if BiaoGe.options.Sound == v.ID then
                    yes = true
                end
            end
            if not yes then
                BiaoGe.options.Sound = "AI"
            end
        end

        BG.Init2(function()
            DefaultSound()
        end)
    end

    BG.classColorNames = {}
    for i = 1, GetNumClasses() do
        local className, classFilename = GetClassInfo(i)
        if className then
            local color = select(4, GetClassColor(classFilename))
            BG.classColorNames[className] = format("|c%s%s|r", color, className)
        end
    end

    hooksecurefunc(LibBG, "ToggleDropDownMenu", function(_, _, _, dropDown)
        for i = 1, L_UIDROPDOWNMENU_MAXBUTTONS do
            local button = _G["L_DropDownList1Button" .. i]
            if button.line then button.line:Hide() end
            if button.value == "   " then
                if not button.line then
                    local line = button:CreateTexture(nil, 'BACKGROUND')
                    line:SetTexture([[Interface\Common\UI-TooltipDivider-Transparent]])
                    line:SetHeight(8)
                    line:SetPoint('LEFT')
                    line:SetPoint('RIGHT', -5, 0)
                    line:Hide()
                    button.line = line
                end
                button.line:Show()
            end
        end
    end)
end

-- 本地配置数据库
BG.Init(function()
    if BiaoGe then
        if type(BiaoGe) ~= "table" then
            BiaoGe = {}
        end
    else
        BiaoGe = {}
    end

    -- 清理已移除的角色查询、玩家黑名单功能遗留数据
    BiaoGe.battleNetRoles = nil
    BiaoGe.blacklist = nil
    BiaoGe.migrations = nil
    -- 历史表格（BiaoGe.History / HistoryList）数据保留不动（发布前审查 §7 方案A，2026-08-25 实施）：
    --  ① 原版与 BGLite_v3 加载时对 History 只「创建/迁移、永不删除」，无条件置 nil 是本改造引入的偏差；
    --  ② 该域在本插件内零读取点、零写入点，保留为惰性数据不影响任何功能；
    --  ③ 本插件与原版共享 ## SavedVariables: BiaoGe，自动删会连并存的原版 biaoge 正在读取的历史账本一起抹掉。
    -- 如需清除，应走用户主动的一次性提示（§7 方案C），禁止自动删除。
    -- Lite: 恢复交易/邮件模块所需的模块禁用表初始化（TradeHistory/MailHistory 入口守卫用，空表=全部启用）。
    -- 注：BGLite 未恢复 BG.CreateDisableButton 禁用按钮 UI，此表仅作守卫初始化，恒为启用。
    BiaoGe.disabledModules = BiaoGe.disabledModules or {}

    -- 一次性迁移：清除存量存档里已停止采集的身份字段（键形如 guid1 / raceID2 / factionGroup3）。
    -- 这些字段全库 0 个读取点，删除不影响任何功能；其中 guid 是暴雪账号级唯一标识，
    -- 改名转服都不变，不应连同金额长期留在账本里。
    -- 采用「键名模式匹配 + 递归」而不是按副本/BOSS/行号遍历，以免因结构假设错误而漏行。
    -- 只匹配「字母 + 数字后缀」形式，因此不会误删 BiaoGe.playerInfo 下的同名字段（那些无数字后缀，
    -- 且只记录本机自己的角色，是正当用途）。
    if not BiaoGe.migrated_dropIdentityFields then
        local drop = {}
        for _, key in ipairs(BG.removedIdentityFields or {}) do
            drop[key] = true
        end
        local function purge(t, depth)
            if depth > 10 or type(t) ~= "table" then return end
            for k, v in pairs(t) do
                local name = type(k) == "string" and k:match("^(%a+)%d+$")
                if name and drop[name] then
                    t[k] = nil
                elseif type(v) == "table" then
                    purge(v, depth + 1)
                end
            end
        end
        purge(BiaoGe, 1)
        BiaoGe.migrated_dropIdentityFields = true
    end

    -- 副本选择初始化
    -- FB1 是UI当前选择的副本
    -- FB2 是玩家当前所处的副本
    if BiaoGe.FB then
        local yes
        for k, FB in pairs(BG.FBtable) do
            if BiaoGe.FB == FB then
                BG.FB1 = BiaoGe.FB
                yes = true
                break
            end
        end
        if not yes then
            BiaoGe.FB = BG.FB1
        end
    else
        BiaoGe.FB = BG.FB1
    end

    if not BiaoGe.point then
        BiaoGe.point = {}
    end

    for _, FB in ipairs(BG.FBtable) do
        if not BiaoGe[FB] then
            BiaoGe[FB] = BG.IsForever and BG.NewForeverBill and BG.ResolveBillLayout(FB) and BG.NewForeverBill(FB) or {}
        end
        BiaoGe[FB].tradeTbl = BiaoGe[FB].tradeTbl or {}
        for b = 1, 22 do
            if not BiaoGe[FB]["boss" .. b] then
                BiaoGe[FB]["boss" .. b] = {}
            end
        end
    end

    if not BG.verLess2 then
        if not BiaoGe.BossFrame then
            BiaoGe.BossFrame = {}
        end
        for _, FB in ipairs(BG.FBtable) do
            if not BiaoGe.BossFrame[FB] then
                BiaoGe.BossFrame[FB] = {}
            end
        end
    end

    if not BiaoGe.options then
        BiaoGe.options = {}
    end
    if not BiaoGe.options.SearchHistory then
        BiaoGe.options.SearchHistory = {}
    end
    local name = "moLing"
    BG.options[name .. "reset"] = 1
    BiaoGe.options[name] = BiaoGe.options[name] or BG.options[name .. "reset"]

    -- 高亮天赋装备
    if not BiaoGe.filterClassNum then
        BiaoGe.filterClassNum = {}
    end
    if not BiaoGe.filterClassNum[realmID] then
        BiaoGe.filterClassNum[realmID] = {}
    end
    if player and not BiaoGe.filterClassNum[realmID][player] then
        BiaoGe.filterClassNum[realmID][player] = 0
    end
    if player and BiaoGeA and BiaoGeA.filterClassNum then
        BiaoGe.filterClassNum[realmID][player] = BiaoGeA.filterClassNum
        BiaoGeA.filterClassNum = nil
    end

    -- BGNext 心愿清单只使用 BiaoGe.BGNext.wishlist。
    -- 不初始化、读取或迁移历史 BiaoGe/BiaoGeA 心愿数据。

    -- 记录服务器名称
    do
        BiaoGe.realmName = BiaoGe.realmName or {}
        BiaoGe.realmName[realmID] = realmName
    end
    -- 记录每个角色的职业、等级、天赋
    do
        BiaoGe.playerInfo = BiaoGe.playerInfo or {}
        BiaoGe.playerInfo[realmID] = BiaoGe.playerInfo[realmID] or {}
        if player then
            BiaoGe.playerInfo[realmID][player] = BiaoGe.playerInfo[realmID][player] or {}
            BiaoGe.playerInfo[realmID][player].class = select(2, UnitClass("player"))
            BiaoGe.playerInfo[realmID][player].raceID = select(3, UnitRace("player"))
            BiaoGe.playerInfo[realmID][player].faction = UnitFactionGroup("player")
            BiaoGe.playerInfo[realmID][player].iLevel = select(2, GetAverageItemLevel()) or 0
        end

        local function UpdateLevel(level)
            if player then BiaoGe.playerInfo[realmID][player].level = level end
            BG.isFullLevel = level >= BG.fullLevel
        end
        UpdateLevel(UnitLevel("player"))
        BG.RegisterEvent("PLAYER_LEVEL_UP", function(self, event, level)
            UpdateLevel(level)
            if BG.UpdateMeetingHornLevelButton then
                BG.UpdateMeetingHornLevelButton()
            end
        end)

        -- 天赋
        do
            local function GetTalent(_, event)
                if not player then return end
                local specIndex = BG.BGNext.ClientCompat.talentIndex(BG, _G)
                BiaoGe.playerInfo[realmID][player].talent = specIndex
            end

            local f = CreateFrame("Frame")
            f:RegisterEvent("PLAYER_TALENT_UPDATE")
            f:RegisterEvent("PLAYER_ENTERING_WORLD")
            if BG.verOver4 or BG.IsForever then
                f:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
                f:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
            end
            f:SetScript("OnEvent", function(self, event, ...)
                if event == "PLAYER_ENTERING_WORLD" then
                    self:UnregisterEvent("PLAYER_ENTERING_WORLD")
                end
                self.t = 0
                self:SetScript("OnUpdate", function(_, t)
                    self.t = self.t + t
                    if self.t > 1 then
                        self:SetScript("OnUpdate", nil)
                        GetTalent()
                    end
                end)
            end)

            function BG.GetTalentIcon(class, talent, w)
                w = w or 0
                if talent then
                    local a, b, c, d = unpack(BG.iconTexCoord)
                    local coord = format("100:100:%s:%s:%s:%s", a * 100, b * 100, c * 100, d * 100)
                    local tex = BG.talentIcon[class][talent]
                    if tex then
                        return format("|T%s:%s:%s:0:0:%s|t", BG.talentIcon[class][talent], w, w, coord)
                    end
                end
                return format("|A:GarrMission_ClassIcon-%s:%s:%s|a", class, w, w)
            end

            BG.talentIcon = {
                DEATHKNIGHT = {
                    "Interface\\Icons\\Spell_Deathknight_BloodPresence", -- T
                    "Interface\\Icons\\Spell_Deathknight_FrostPresence",
                    "Interface\\Icons\\Spell_Deathknight_UnholyPresence",
                },
                PALADIN = {
                    "Interface\\Icons\\Spell_Holy_HolyBolt",     -- N
                    "Interface\\Icons\\Spell_Holy_DevotionAura", -- T
                    "Interface\\Icons\\Spell_Holy_AuraOfLight",
                },
                WARRIOR = {
                    "Interface\\Icons\\ability_warrior_savageblow",
                    "Interface\\Icons\\ability_warrior_innerrage",
                    "Interface\\Icons\\ability_warrior_defensivestance", -- T
                },
                EVOKER = {                                               -- 唤魔师
                    "Interface\\Icons\\ability_evoker_powerswell",
                    "Interface\\Icons\\ability_evoker_emeraldblossom",
                    "Interface\\Icons\\ability_evoker_reversion_green",
                },
                SHAMAN = {
                    "Interface\\Icons\\spell_nature_lightning",
                    "Interface\\Icons\\spell_nature_lightningshield",
                    "Interface\\Icons\\Spell_Nature_HealingWaveGreater", -- N
                },
                HUNTER = {
                    "Interface\\Icons\\Ability_Hunter_BeastTaming",
                    "Interface\\Icons\\Ability_Marksmanship",
                    "Interface\\Icons\\Ability_Hunter_SwiftStrike",
                },
                DEMONHUNTER = {
                    "Interface\\Icons\\ability_demonhunter_specdps",
                    "Interface\\Icons\\Ability_DemonHunter_SpecTank",
                    "Interface\\Icons\\classicon_demonhunter_void",
                },
                MONK = {
                    "Interface/Icons/spell_monk_brewmaster_spec", -- 酒仙
                    "Interface/Icons/spell_monk_mistweaver_spec", -- 织雾
                    "Interface/Icons/spell_monk_windwalker_spec", -- 踏风
                },
                ROGUE = {
                    "Interface\\Icons\\ability_rogue_eviscerate",
                    "Interface\\Icons\\ability_backstab",
                    "Interface\\Icons\\ability_stealth",
                },
                MAGE = {
                    "Interface\\Icons\\inv_misc_rune_03",
                    "Interface\\Icons\\spell_fire_firebolt02",
                    "Interface\\Icons\\spell_frost_frostbolt02",
                },
                WARLOCK = {
                    "Interface\\Icons\\spell_shadow_deathcoil",
                    "Interface\\Icons\\spell_shadow_metamorphosis",
                    "Interface\\Icons\\spell_shadow_rainoffire",
                },
                PRIEST = {
                    "Interface\\Icons\\spell_holy_wordfortitude",  -- N
                    "Interface\\Icons\\spell_holy_guardianspirit", -- N
                    "Interface\\Icons\\spell_shadow_shadowwordpain",
                },
            }
            if BG.verOver4 then
                BG.talentIcon.DRUID = {
                    "Interface\\Icons\\spell_nature_starfall",     -- 鸟
                    "Interface\\Icons\\ability_druid_catform",     -- 猫
                    "Interface\\Icons\\ability_racial_bearform",   -- 熊
                    "Interface\\Icons\\Spell_Nature_HealingTouch", -- N
                }
            else
                BG.talentIcon.DRUID = {
                    "Interface\\Icons\\spell_nature_starfall",
                    "Interface\\Icons\\ability_racial_bearform",
                    "Interface\\Icons\\Spell_Nature_HealingTouch", -- N
                }
            end
        end

        if BiaoGe.PlayerItemsLevel then
            for realmID in pairs(BiaoGe.PlayerItemsLevel) do
                if type(realmID) == "number" and BiaoGe.playerInfo[realmID] then
                    for player, iLevel in pairs(BiaoGe.PlayerItemsLevel[realmID]) do
                        if type(iLevel) == "number" and BiaoGe.playerInfo[realmID][player] then
                            BiaoGe.playerInfo[realmID][player].iLevel = iLevel
                        end
                    end
                end
            end
            BiaoGe.PlayerItemsLevel = nil
        end
    end

    -- 修正数据
    if BG.IsVanilla_Sod then
        local FB = "MCsod"
        if BiaoGe[FB].boss18.zhuangbei1 then
            BiaoGe[FB].boss12 = BG.Copy(BiaoGe[FB].boss15)
            BiaoGe[FB].boss13 = BG.Copy(BiaoGe[FB].boss16)
            BiaoGe[FB].boss14 = BG.Copy(BiaoGe[FB].boss17)
            BiaoGe[FB].boss15 = BG.Copy(BiaoGe[FB].boss18)
            BiaoGe[FB].boss16 = {}
            BiaoGe[FB].boss17 = {}
            BiaoGe[FB].boss18 = {}
        end

        local FB = "BWLsod"
        if BiaoGe[FB].boss12.zhuangbei1 then
            BiaoGe[FB].boss8 = BG.Copy(BiaoGe[FB].boss9)
            BiaoGe[FB].boss9 = BG.Copy(BiaoGe[FB].boss10)
            BiaoGe[FB].boss10 = BG.Copy(BiaoGe[FB].boss11)
            BiaoGe[FB].boss11 = BG.Copy(BiaoGe[FB].boss12)
            BiaoGe[FB].boss12 = {}
        end
    elseif BG.IsRetail then
        if not BiaoGe.options.SearchHistory['VS' .. 260619] then
            BiaoGe.options.SearchHistory['VS' .. 260619] = true
            local FB = "VS"
            for b = 14, 11, -1 do
                BiaoGe[FB]['boss' .. b] = BG.Copy(BiaoGe[FB]['boss' .. (b - 1)])
            end
            BiaoGe[FB]['boss' .. 10] = {}
        end
    end

    -- 删除旧表格数据
    do
        if BG.IsMOP or BG.IsTitan then
            for i, FB in ipairs({
                "NAXX", "ULD", "TOC", "ICC",
                "BOT", "FL", "DS",
            }) do
                BiaoGe[FB] = nil
            end
        end
    end

    -- 默认字体
    do
        local l = GetLocale()
        local default, list
        if (l == "koKR") then
            default = "2002.TTF"
        elseif (l == "zhCN") then
            default = "ARKai_T.ttf"
            list = {
                "ARKai_T.ttf",
                "ARKai_C.ttf",
                "ARHei.ttf",
                -- "ARIALN.ttf",
                -- "FRIZQT__.ttf",
            }
        elseif (l == "zhTW") then
            default = "blei00d.TTF"
            list = {
                "bLEI00D.ttf",
                "bHEI00M.ttf",
                "bHEI01B.ttf",
                "bKAI00M.ttf",
            }
        elseif (l == "ruRU") then
            default = "FRIZQT___CYR.TTF"
        else
            default = "FRIZQT__.TTF"
            list = {
                "FRIZQT__.TTF",
                "2002.TTF",
                "2002B.TTF",
                "ARHei.TTF",
                "ARKai_C.TTF",
                "ARKai_T.TTF",
                "ARIALN.TTF",
                "K_Pagetext.TTF",
                "MORPHEUS_CYR.TTF",
                "NIM_____.ttf",
                "SKURRI_CYR.TTF",
            }
        end
        BiaoGe.font = BiaoGe.font or default

        local t = UIParent:CreateFontString()
        t:SetFont(format("Fonts\\%s", BiaoGe.font), 15, "OUTLINE")
        t:Hide()
        if not t:GetFont() then
            BiaoGe.font = default
        end
        BIAOGE_TEXT_FONT = format("Fonts\\%s", BiaoGe.font)

        if list then
            for i = #list, 1, -1 do
                local t = UIParent:CreateFontString()
                t:SetFont(format("Fonts\\%s", list[i]), 15, "OUTLINE")
                t:Hide()
                if not t:GetFont() then
                    tremove(list, i)
                end
            end
        end
        BG.fontList = list

        local name = "editFontSize"
        BiaoGe.options[name] = BiaoGe.options[name] or 14
        function BiaoGe_InputBoxTemplate_OnLoad(self)
            self:SetFont(BIAOGE_TEXT_FONT, BiaoGe.options[name], "OUTLINE")
        end
    end

    -- 自定义字体
    do
        local function CreateMyFont(color, size, H)
            local cff
            if color == "Blue" then
                cff = "00BFFF"
            elseif color == "Green" then
                cff = "00FF00"
            elseif color == "Green2" then
                cff = "40c040"
            elseif color == "Red" then
                cff = "FF0000"
            elseif color == "Fen" then
                cff = "FF69B4"
            elseif color == "Gold" then
                cff = "FFD100"
            elseif color == "Yellow" then
                cff = "FFFF00"
            elseif color == "White" then
                cff = "FFFFFF"
            elseif color == "Dis" then
                cff = "808080"
            end
            BG["Font" .. color .. size] = CreateFont("BG.Font" .. color .. size)
            BG["Font" .. color .. size]:SetTextColor(RGB(cff))
            BG["Font" .. color .. size]:SetFont(BIAOGE_TEXT_FONT, size, "OUTLINE")
        end

        CreateMyFont("Blue", 13)
        CreateMyFont("Blue", 15)

        CreateMyFont("Green", 13)
        CreateMyFont("Green", 15)
        CreateMyFont("Green", 25)

        CreateMyFont("Green2", 15)

        CreateMyFont("Gold", 13)
        CreateMyFont("Gold", 15)

        CreateMyFont("Yellow", 13)
        CreateMyFont("Yellow", 15)

        CreateMyFont("Red", 13)
        CreateMyFont("Red", 15)

        CreateMyFont("Fen", 15)

        CreateMyFont("White", 13)
        CreateMyFont("White", 14)
        CreateMyFont("White", 15)
        CreateMyFont("White", 18)
        CreateMyFont("White", 25)

        CreateMyFont("Dis", 13)
        CreateMyFont("Dis", 15)
    end
end)
