return function(test)
    local file = assert(io.open("Core/Module/AuctionLog.lua", "rb"))
    local source = file:read("*a")
    file:close()

    local tradeBody = assert(source:match("function BG%.IsAutoCreateBill%(%)(.-)\n%s*end"),
        "BG.IsAutoCreateBill implementation not found")
    local auctionBody = assert(source:match("function BG%.ShouldCreateBillFromAuction%(%)(.-)\n%s*end"),
        "BG.ShouldCreateBillFromAuction implementation not found")
    test.eq(source:find("if BG.ShouldCreateBillFromAuction() then", 1, true) ~= nil, true,
        "auction completion uses the dedicated bill-fill policy")
    test.eq(source:find("local waitForLeaderPurchaseChoice = BG.ImMLorLeader() and SamePlayer(maijia, player)", 1, true) ~= nil, true,
        "leader self-purchases keep the existing paid-or-debt choice")
    test.eq(source:find("if not waitForLeaderPurchaseChoice then", 1, true) ~= nil, true,
        "other successful auctions fill immediately without racing the leader self-purchase dialog")
    test.eq(source:find("BG.FillBillFromAuctionResult(FB, a)", 1, true) ~= nil, true,
        "leader and master-looter auction completion fills only the completed result")
    test.eq(source:find("function BG.FillBillFromAuctionResult", 1, true) ~= nil, true,
        "targeted auction-result bill filler is present")
    local tradeFile = assert(io.open("Core/Module/Trade.lua", "rb"))
    local tradeSource = tradeFile:read("*a")
    tradeFile:close()
    test.eq(tradeSource:find("BG.ShouldCreateBillFromAuction", 1, true), nil,
        "trade accounting remains isolated from auction-result filling")
    local compile = loadstring or load
    local isAutoCreateBill = assert(compile("return function()" .. tradeBody .. "\nend"))()
    local shouldCreateBillFromAuction = assert(compile("return function()" .. auctionBody .. "\nend"))()
    local saveStart = assert(tradeSource:find("            -- 使用自动拍卖的记账", 1, true))
    local saveEnd = assert(tradeSource:find("            -- 非自动拍卖的记账", saveStart, true))
    local autoAuctionSave = assert(compile([[
        return function(env, saved)
            local BG, BiaoGe, L = env.BG, env.BiaoGe, env.L
            local GetItemID, GetItemInfoInstant = env.GetItemID, env.GetItemInfoInstant
            local AddTexture, GetClassRGB = env.AddTexture, env.GetClassRGB
            local FB = BG.FB1
    ]] .. tradeSource:sub(saveStart, saveEnd - 1) .. [[
            return nil
        end
    ]]))()
    local matchStart = assert(tradeSource:find("            -- 确认表格里是否能全部匹配到合适的格子", 1, true))
    local matchEnd = assert(tradeSource:find("\n        end\n\n        local function UpdateTargetQianKuan", matchStart, true))
    local autoAuctionMatch = assert(compile([[
        return function(env)
            local BG, BiaoGe = env.BG, env.BiaoGe
            local FB, Maxb = BG.FB1, env.Maxb
            local AuctionTradeAccounting = env.AuctionTradeAccounting
            local wipe = env.wipe
    ]] .. tradeSource:sub(matchStart, matchEnd - 1) .. [[
            return true
        end
    ]]))()

    local oldBiaoGe, oldBG = BiaoGe, BG
    local ok, err = pcall(function()
        BiaoGe = { options = { autoCreateBill = 1 } }
        BG = { IsML = true }
        test.eq(shouldCreateBillFromAuction(), false,
            "raid leaders and master looters keep the upstream trade-confirmed bill boundary")
        test.eq(isAutoCreateBill(), false,
            "leader trade accounting remains active")

        BG.IsML = nil
        test.eq(shouldCreateBillFromAuction(), true,
            "ordinary raid members retain local auction-result filling")
        test.eq(isAutoCreateBill(), true,
            "ordinary member trade accounting remains suppressed to prevent duplicate entries")

        BiaoGe.options.autoCreateBill = 0
        BG.IsML = true
        test.eq(shouldCreateBillFromAuction(), false,
            "unchecked auction result filling remains disabled")
        test.eq(isAutoCreateBill(), false,
            "unchecked ordinary auto-create policy remains disabled")
    end)
    BiaoGe, BG = oldBiaoGe, oldBG
    if not ok then error(err, 0) end

    local helperStart = assert(source:find("            function BG.FillBillFromAuctionResult", 1, true))
    local helperEnd = assert(source:find("\n            function BG.IsAutoCreateBill", helperStart, true))
    local helperSource = source:sub(helperStart, helperEnd - 1)
    local helperFactory = assert(compile([[
        return function(env)
            local Maxb, GetItemID, BillBuyer, GetClassColor =
                env.Maxb, env.GetItemID, env.BillBuyer, env.GetClassColor
            local AuctionTradeAccounting = env.AuctionTradeAccounting
    ]] .. helperSource .. [[
            return BG.FillBillFromAuctionResult
        end
    ]]))()

    local function editBox(text)
        return {
            text = text or "",
            GetText = function(self) return self.text end,
            SetText = function(self, value) self.text = value end,
            SetTextColor = function() end,
        }
    end
    local manualBuyer, manualAmount = editBox("手填玩家"), editBox("999")
    local emptyBuyer, emptyAmount = editBox(""), editBox("")
    local nextBuyer, nextAmount = editBox(""), editBox("")
    local firstItem, secondItem, thirdItem = editBox("item:123"), editBox("item:123"), editBox("item:123")
    oldBiaoGe, oldBG = BiaoGe, BG
    ok, err = pcall(function()
        BG = { BGNext = {} }
        local accounting = dofile("Core/BGNext/AuctionTradeAccounting.lua")
        BiaoGe = { TEST = { boss1 = {} } }
        BG = {
            playerClass = { class = true },
            Frame = { TEST = { boss1 = {
                zhuangbei1 = firstItem, maijia1 = manualBuyer, jine1 = manualAmount,
                zhuangbei2 = secondItem, maijia2 = emptyBuyer, jine2 = emptyAmount,
                zhuangbei3 = thirdItem, maijia3 = nextBuyer, jine3 = nextAmount,
            } } },
            GetMaxi = function() return 3 end,
        }
        local fill = helperFactory({
            Maxb = { TEST = 2 },
            GetItemID = function(value) return tonumber(tostring(value):match("item:(%d+)")) end,
            GetClassColor = function() return 1, 1, 1 end,
            BillBuyer = {
                color = function() return 1, 1, 1 end,
                set = function(box, buyer) box:SetText(buyer) end,
            },
            AuctionTradeAccounting = accounting,
        })
        test.eq(fill("TEST", { type = 1, zhuangbei = "item:123", maijia = "成交玩家", jine = 500, class = "MAGE" }), true,
            "targeted auction fill finds the next empty matching row")
        test.eq(manualBuyer:GetText(), "手填玩家", "targeted auction fill preserves an existing buyer")
        test.eq(manualAmount:GetText(), "999", "targeted auction fill preserves an existing amount")
        test.eq(emptyBuyer:GetText(), "成交玩家", "targeted auction fill writes the completed buyer")
        test.eq(emptyAmount:GetText(), 500, "targeted auction fill writes the completed amount")
        test.eq(BiaoGe.TEST.boss1.class2, "MAGE", "targeted auction fill stores player metadata")
        local secondResult = { type = 1, zhuangbei = "item:123", maijia = "第二位买家", jine = 600 }
        test.eq(fill("TEST", secondResult), true,
            "a second sale of the same item finds the next empty row")
        test.eq(nextBuyer:GetText(), "第二位买家", "duplicate items retain independent buyers")
        test.eq(nextAmount:GetText(), 600, "duplicate items retain independent amounts")
        local linkedBoss, linkedSlot = accounting.billRow(secondResult)
        test.eq(linkedBoss, 1, "auction fill retains the exact boss row for later debt accounting")
        test.eq(linkedSlot, 3, "auction fill retains the exact item slot for later debt accounting")
        test.eq(accounting.rowKind(secondResult, {
            item = thirdItem:GetText(), buyer = nextBuyer:GetText(), amount = nextAmount:GetText(),
        }, function(left, right) return left == right end, function(left, right) return left == right end),
            "prefilled", "the real trade matcher accepts the row filled by auction completion")

        -- Full compatibility chain: the actual auction filler prefilled slot 3;
        -- the trade matcher claims that exact row, debt allocation keeps gold
        -- units, and the actual auto-auction save branch writes the debt back.
        local debtShown = false
        BG.Frame.TEST.boss1.qiankuan3 = { Show = function() debtShown = true end }
        BG.BGNext = {
            BillBuyer = {
                set = function(box, buyer) box:SetText(buyer) end,
            },
        }
        BG.FB1 = "TEST"
        BG.playerName = "团长"
        BG.playerClass = {}
        BG.CancelGuanZhuAndHopeInTrade = function() end
        BG.tradeSeeFrame = { frame = { SetGreenColor = function() end } }
        local tradeRecord = {
            link = secondResult.zhuangbei,
            player = secondResult.maijia,
            money = secondResult.jine,
            billBoss = linkedBoss,
            billSlot = linkedSlot,
        }
        BG.IsSameItem = function(left, right) return left == right end
        BG.realmName = "Realm"
        BG.BGNext.PlayerIdentity = {
            same = function(left, right) return left == right end,
        }
        BG.trade = { autoAuction = { tradeRecord } }
        test.eq(autoAuctionMatch({
            BG = BG,
            BiaoGe = BiaoGe,
            Maxb = { TEST = 1 },
            AuctionTradeAccounting = accounting,
            wipe = function(tbl) for key in pairs(tbl) do tbl[key] = nil end end,
        }), true, "the production trade claim loop completes")
        test.eq(tradeRecord.b, linkedBoss, "the production matcher claims the auction-filled boss row")
        test.eq(tradeRecord.i, linkedSlot, "the production matcher claims the auction-filled item slot")
        accounting.allocateDebt({ tradeRecord }, 400)
        BG.trade = {
            autoAuction = { tradeRecord }, many = {}, playerinfo = {}, targetinfo = {},
        }
        autoAuctionSave({
            BG = BG,
            BiaoGe = BiaoGe,
            L = setmetatable({}, { __index = function(_, key) return key end }),
            GetItemID = function(value) return tonumber(tostring(value):match("item:(%d+)")) end,
            GetItemInfoInstant = function() return nil, nil, nil, nil, 134400 end,
            AddTexture = function() return "" end,
            GetClassRGB = function() return 1, 1, 1 end,
        }, true)
        test.eq(BiaoGe.TEST.boss1.jine3, 600,
            "trade save preserves the auction amount in whole gold")
        test.eq(BiaoGe.TEST.boss1.qiankuan3, 400,
            "trade save writes the allocated debt to the auction-prefilled row")
        test.eq(debtShown, true, "trade save exposes the debt marker on the claimed row")
        test.eq(#BG.trade.many, 1, "the completed auction trade is queued exactly once for final bookkeeping")
    end)
    BiaoGe, BG = oldBiaoGe, oldBG
    if not ok then error(err, 0) end

    -- Exercise the public auction-completion entry point with the item-cache
    -- boundary completing synchronously. Leaders keep the upstream
    -- trade-confirmed bill boundary, while ordinary members retain the local
    -- auction-result view without depending on a delayed timer.
    local completionStart = assert(source:find("        function BG.AuctionWAEnd", 1, true))
    local completionEnd = assert(source:find("\n        end\n    end\n\n    -- 拍卖成功的聊天信息", completionStart, true))
    local completionSource = source:sub(completionStart, completionEnd + #"\n        end" - 1)
    local completionFactory = assert(compile([[
        return function(env)
            local BG, BiaoGe, Item = env.BG, env.BiaoGe, env.Item
            local GetItemID, GetItemInfo = env.GetItemID, env.GetItemInfo
            local tinsert, tremove, time = table.insert, table.remove, env.time
            local player, realmName, PlayerIdentity = env.player, env.realmName, nil
            local function SamePlayer(left, right) return left == right end
            local function DeleteAuctioning() end
            local function MoneyIsError() return false end
            local function GetFB() return "TEST" end
    ]] .. completionSource .. [[
            return BG.AuctionWAEnd
        end
    ]]))()

    local billBuyer, billAmount = "", ""
    local savedAfterFill = false
    local saveCalls = 0
    local delayed = {}
    local itemLoadCallbacks = {}
    local flowBiaoGe = { TEST = {} }
    local rendererCalls = 0
    local throwOnRefresh = false
    local flowBG = {
        auctionLogFrame = { auctioning = {} },
        Copy = function(value) return value end,
        playerClass = {},
        ImML = function() return true end,
        UpdateAuctionLogFrame = function()
            local records = flowBiaoGe.TEST.auctionLog
            local record = records and records[#records]
            if record then
                assert(type(record.quality) == "number", "renderer needs a synchronous quality")
                assert(type(record.itemlevel) == "number", "renderer needs a synchronous item level")
                assert(type(record.bindType) == "number", "renderer needs a synchronous bind type")
                rendererCalls = rendererCalls + 1
            end
            if throwOnRefresh then error("simulated presentation failure") end
        end,
        GN = function() return nil end,
        tradelastAuctionFrame = { frame = { IsVisible = function() return false end } },
        ImMLorLeader = function() return true end,
        SaveRLAuction = function()
            saveCalls = saveCalls + 1
            savedAfterFill = billBuyer == "成交玩家" and billAmount == "500"
        end,
        IsML = true,
        FillBillFromAuctionResult = function(_, result)
            billBuyer, billAmount = result.maijia, result.jine
            return true
        end,
        CreateBillByAuctionLog = function() error("full bill rebuild is not required") end,
        After = function(_, callback) delayed[#delayed + 1] = callback end,
    }
    flowBG.ShouldCreateBillFromAuction = function()
        return shouldCreateBillFromAuction()
    end
    local completeAuction = completionFactory({
        BG = flowBG,
        BiaoGe = flowBiaoGe,
        Item = { CreateFromItemID = function()
            return { ContinueOnItemLoad = function(_, callback) itemLoadCallbacks[#itemLoadCallbacks + 1] = callback end }
        end },
        GetItemID = function() return 123 end,
        GetItemInfo = function() return "item", "item:123", 4, 245, nil, nil, nil, nil, nil, nil, nil, nil, nil, 1 end,
        time = function() return 1 end,
        player = "团长",
        realmName = "测试服",
    })
    local completionOldBiaoGe, completionOldBG = BiaoGe, BG
    BiaoGe, BG = { options = { autoCreateBill = 1 } }, flowBG
    completeAuction(1, "item:123", "成交玩家", 500, nil)
    test.eq(billBuyer, "", "leader auction completion does not book an unconfirmed buyer")
    test.eq(billAmount, "", "leader auction completion does not book unreceived gold")
    test.eq(savedAfterFill, false, "leader accounting does not depend on an auction-result prefill")
    test.eq(saveCalls, 1, "auction completion still invokes leader accounting")
    test.eq(#delayed, 0, "leader auction completion schedules no competing bill write")
    test.eq(#flowBiaoGe.TEST.auctionLog, 1, "a pending item cache callback cannot delay the auction record")
    test.eq(rendererCalls, 1, "the immediate auction-log refresh receives renderer-safe metadata")
    itemLoadCallbacks[1]()
    test.eq(#flowBiaoGe.TEST.auctionLog, 1, "a later item cache callback enriches instead of duplicating the auction record")

    flowBG.IsML = nil
    billBuyer, billAmount, savedAfterFill = "", "", false
    local savesBeforePresentationFailure = saveCalls
    throwOnRefresh = true
    local presentationOk = pcall(function()
        completeAuction(1, "item:123", "刷新失败买家", 550, {})
    end)
    throwOnRefresh = false
    test.eq(presentationOk, false, "the injected presentation failure reaches the caller")
    test.eq(billBuyer, "刷新失败买家", "ordinary-member auction filling survives a presentation failure")
    test.eq(billAmount, "550", "ordinary-member auction amount survives a presentation failure")
    test.eq(saveCalls, savesBeforePresentationFailure + 1,
        "presentation failure cannot prevent exactly one leader-accounting save")

    billBuyer, billAmount, savedAfterFill = "", "", false
    flowBG.IsML = true
    completeAuction(1, "item:123", "团长", 600, {})
    test.eq(billBuyer, "", "leader self-purchase waits for the paid-or-debt choice")
    test.eq(billAmount, "", "leader self-purchase does not prefill an amount before the choice")
    test.eq(saveCalls, savesBeforePresentationFailure + 2,
        "leader self-purchase invokes the paid-or-debt accounting path")
    test.eq(#delayed, 0, "leader self-purchase does not schedule a competing bill write")

    billBuyer, billAmount = "", ""
    flowBG.ImMLorLeader = function() return false end
    flowBG.IsML = nil
    completeAuction(1, "item:123", "团长", 700, {})
    test.eq(billBuyer, "团长", "stale cached leader state cannot suppress a self-buyer result")
    test.eq(billAmount, "700", "stale cached leader state cannot leave the amount empty")

    billBuyer, billAmount = "", ""
    flowBG.IsML = nil
    completeAuction(1, "item:123", "普通团员", 800, {})
    test.eq(billBuyer, "普通团员", "ordinary members use the targeted result writer")
    test.eq(billAmount, "800", "ordinary members do not depend on a full bill rebuild")
    test.eq(#delayed, 0, "ordinary-member bill writes are not deferred")
    -- Use the real name reader at the auction completion boundary. Lua 5.1
    -- cannot create VM secret strings; proxies model forbidden concatenation
    -- and string inspection, and report string type as a WoW secret would.
    local secretMeta = {
        __eq = function() error("secret comparison") end,
        __concat = function() error("secret concatenation") end,
        __index = function() error("secret string inspection") end,
    }
    local secret = setmetatable({}, secretMeta)
    test.eq(pcall(function() return secret == setmetatable({}, secretMeta) end), false,
        "secret fixture rejects comparisons")
    test.eq(pcall(function() return secret .. " suffix" end), false,
        "secret fixture rejects concatenation")
    local initFile = assert(io.open("Core/DB/Init.lua", "rb"))
    local initSource = initFile:read("*a"):gsub("\r\n", "\n"); initFile:close()
    local nameSource = assert(initSource:match("(function BG.GN%(unit%).-)\nBG.playerName"))
    local first, surname, full = "Trade", "Partner", "Trade Partner"
    local nameEnv = setmetatable({ BG = flowBG,
        type = function(value) if rawequal(value, secret) then return "string" end return type(value) end,
        issecretvalue = function(value) return rawequal(value, secret) end,
        UnitName = function(unit) test.eq(unit, "NPC", "auction refresh queries the trade unit"); return first, surname end,
        GetUnitName = function() return full end,
    }, { __index = _G })
    local loadName = assert(compile(nameSource)); setfenv(loadName, nameEnv); loadName()
    flowBG.IsForever = true
    local updates, tradeRefreshes = rendererCalls, 0
    flowBG.tradelastAuctionFrame.frame.IsVisible = function() return true end
    flowBG.GetTargetAuctionTradeItems = function() tradeRefreshes = tradeRefreshes + 1 end
    flowBG.tradelastAuctionFrame.UpdateChooseType = function() end
    flowBG.tradelastAuctionFrame.UpdateAutoButtons = function() end
    local recordsBefore, savesBefore = #flowBiaoGe.TEST.auctionLog, saveCalls
    for _, values in ipairs({ { secret, "Partner", full }, { "Trade", secret, full },
        { secret, false, secret }, { false, false, secret } }) do
        first, surname, full = values[1], values[2], values[3]
        local completed, message = pcall(completeAuction, 1, "item:123", "真实买家", 900, {})
        test.eq(completed, true, "secret trade name must not abort auction completion: " .. tostring(message))
        test.eq(flowBG.GN("NPC"), nil, "protected name is unavailable, never guessed")
        test.eq(billBuyer, "真实买家", "trade unit cannot replace the winning buyer")
        test.eq(billAmount, "900", "winning amount survives unavailable trade name")
    end
    test.eq(#flowBiaoGe.TEST.auctionLog, recordsBefore + 4, "one record per distinct completed auction")
    test.eq(saveCalls, savesBefore + 4, "leader accounting completes exactly once per sale")
    test.eq(rendererCalls, updates + 4, "refresh after the name guard still completes")
    test.eq(tradeRefreshes, 0, "unavailable trade identity never selects another buyer's items")
    for _, record in ipairs(flowBiaoGe.TEST.auctionLog) do
        for _, value in pairs(record) do test.eq(rawequal(value, secret), false, "secret is never stored") end
    end
    local count = #flowBiaoGe.TEST.auctionLog
    for _, callback in ipairs(itemLoadCallbacks) do callback() end
    test.eq(#flowBiaoGe.TEST.auctionLog, count, "cache completion cannot duplicate protected-name sales")
    first, surname, full = "真实", "买家", "真实 买家"
    test.eq(flowBG.GN("NPC"), "真实 买家", "ordinary Forever full names remain intact")
    first, surname = nil, nil
    test.eq(flowBG.GN("NPC"), full, "ordinary fallback full name remains available")
    full = "ShortName"
    test.eq(flowBG.GN("NPC"), nil, "Forever never falls back to a colliding short name")
    nameEnv.issecretvalue = false
    first, surname = "Legacy", "Partner"
    test.eq(flowBG.GN("NPC"), "Legacy Partner", "clients without secret API retain ordinary names")
    BiaoGe, BG = completionOldBiaoGe, completionOldBG
end
