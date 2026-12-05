return function(test)
    -- "生成表格账单" (BG.CreateBillByAuctionLog) is the manual, overwrite-style
    -- button in the auto auction log window. Player report: it cannot write the
    -- bill and leaves it cleared. These tests drive the production function
    -- sliced out of Core/Module/AuctionLog.lua.
    local file = assert(io.open("Core/Module/AuctionLog.lua", "rb"))
    local source = file:read("*a")
    file:close()
    local startMarker = "            local function PlanBillFromAuctionLog(FB)"
    local endMarker = "            -- Auction completion must not rebuild"
    local first = assert(source:find(startMarker, 1, true), "CreateBillByAuctionLog not found")
    local last = assert(source:find(endMarker, first, true), "end of CreateBillByAuctionLog not found")
    local compile = loadstring or load
    local factory = assert(compile([[
        return function(env)
            local Maxb, GetItemID, BillBuyer, GetClassColor =
                env.Maxb, env.GetItemID, env.BillBuyer, env.GetClassColor
            local AuctionTradeAccounting, L = env.AuctionTradeAccounting, env.L
            ]] .. source:sub(first, last - 1) .. [[
            return BG.CreateBillByAuctionLog
        end
    ]]))()

    local function editBox(text)
        return {
            text = text or "",
            GetText = function(self) return self.text end,
            SetText = function(self, value) self.text = value end,
            SetTextColor = function() end,
            SetCursorPosition = function() end,
        }
    end
    local function itemId(value)
        return tonumber(tostring(value):match("item:(%d+)"))
    end

    local oldBG, oldBiaoGe = BG, BiaoGe
    local ok, err = pcall(function()
        BG = { BGNext = {} }
        dofile("Core/BGNext/BillBuyer.lua")
        local billBuyer = BG.BGNext.BillBuyer
        local accounting = dofile("Core/BGNext/AuctionTradeAccounting.lua")
        local messages = {}

        local function build(fb1, fb2)
            local rows = {
                item1 = editBox("item:123"), buyer1 = editBox("旧买家"), money1 = editBox("999"),
                item2 = editBox("item:456"), buyer2 = editBox(""), money2 = editBox(""),
            }
            BiaoGe = { TEST = { boss1 = { qiankuan1 = 50 }, tradeTbl = { keep = true } }, OTHER = { boss1 = {} } }
            BG = {
                BGNext = { BillBuyer = billBuyer },
                FB1 = fb1, FB2 = fb2,
                playerClass = { class = true },
                GetMaxi = function() return 2 end,
                SendSystemMessage = function(text) messages[#messages + 1] = text end,
                Frame = {
                    TEST = { boss1 = {
                        zhuangbei1 = rows.item1, maijia1 = rows.buyer1, jine1 = rows.money1,
                        zhuangbei2 = rows.item2, maijia2 = rows.buyer2, jine2 = rows.money2,
                    } },
                    OTHER = { boss1 = {
                        zhuangbei1 = editBox("item:123"), maijia1 = editBox("别处买家"), jine1 = editBox("1"),
                    } },
                },
            }
            BiaoGe.TEST.boss1.maijia1 = "旧买家"
            BiaoGe.TEST.boss1.jine1 = 999
            local create = factory({
                Maxb = { TEST = 2, OTHER = 2 },
                GetItemID = itemId,
                BillBuyer = billBuyer,
                -- A real class colour has a non-integer blue channel; it must
                -- never be mistaken for the boss index.
                GetClassColor = function() return 0.41, 0.8, 0.94 end,
                AuctionTradeAccounting = accounting,
                L = setmetatable({}, { __index = function(_, key) return key end }),
            })
            return create, rows
        end

        -- (1) Core regression: a classed buyer must be written without an error
        -- and into the matching boss/slot, never into "boss0.94".
        local create, rows = build("TEST", nil)
        BiaoGe.TEST.auctionLog = {
            { type = 1, zhuangbei = "item:123", maijia = "新买家", jine = 500, class = "MAGE" },
        }
        local okRun, result = pcall(create, "TEST")
        test.eq(okRun, true, "generating a bill for a classed buyer must not raise: " .. tostring(result))
        test.eq(rows.buyer1:GetText(), "新买家", "the auction winner is written to the matching row")
        test.eq(rows.money1:GetText(), 500, "the auction amount is written to the matching row")
        test.eq(BiaoGe.TEST.boss1.jine1, 500, "the saved amount lands on boss1 slot1")
        test.eq(BiaoGe.TEST.boss1.class1, "MAGE", "the buyer class lands on boss1 slot1")
        test.eq(BiaoGe.TEST["boss0.94"], nil, "no phantom boss table is created from a colour channel")
        test.eq(BiaoGe.TEST.boss1.qiankuan1, 50, "an existing debt flag is not removed by a rebuild")

        -- (2) A bill with nothing to write must be left alone, not cleared.
        create, rows = build("TEST", nil)
        BiaoGe.TEST.auctionLog = {}
        test.eq(create("TEST"), false, "an empty auction log reports that nothing was generated")
        test.eq(rows.buyer1:GetText(), "旧买家", "an empty auction log keeps the existing buyer")
        test.eq(rows.money1:GetText(), "999", "an empty auction log keeps the existing amount")
        test.eq(BiaoGe.TEST.boss1.jine1, 999, "an empty auction log keeps the saved amount")
        test.eq(BiaoGe.TEST.tradeTbl.keep, true, "an empty auction log keeps the trade records")

        -- (3) Records for items that are not in the table, or non-sale records,
        -- would also match nothing: still no clearing.
        create, rows = build("TEST", nil)
        BiaoGe.TEST.auctionLog = {
            { type = 2, zhuangbei = "item:123", maijia = "流拍", jine = 0 },
            { type = 1, zhuangbei = "item:777", maijia = "无关", jine = 1, class = "MAGE" },
        }
        test.eq(create("TEST"), false, "unmatched records report that nothing was generated")
        test.eq(rows.buyer1:GetText(), "旧买家", "unmatched records keep the existing buyer")
        test.eq(rows.money1:GetText(), "999", "unmatched records keep the existing amount")
        test.eq(BiaoGe.TEST.tradeTbl.keep, true, "unmatched records keep the trade records")

        -- (4) A successful run still overwrites rows that have no log entry, as
        -- the button tooltip promises ("直接覆盖").
        create, rows = build("TEST", nil)
        BiaoGe.TEST.auctionLog = {
            { type = 1, zhuangbei = "item:456", maijia = "二号买家", jine = 70, class = "MAGE" },
        }
        test.eq(create("TEST"), true, "a matching record reports success")
        test.eq(rows.buyer2:GetText(), "二号买家", "the matching row is filled")
        test.eq(rows.buyer1:GetText(), "", "the overwrite semantics clear rows with no auction record")
        test.eq(BiaoGe.TEST.tradeTbl.keep, nil, "trade records are rebuilt on a successful overwrite")

        -- (5) With no explicit raid the button must act on the raid whose log is
        -- displayed (BG.FB1), not on the instance the player is standing in.
        create, rows = build("TEST", "OTHER")
        BiaoGe.TEST.auctionLog = {
            { type = 1, zhuangbei = "item:123", maijia = "显示团买家", jine = 5, class = "MAGE" },
        }
        BiaoGe.OTHER.auctionLog = {
            { type = 1, zhuangbei = "item:123", maijia = "副本团买家", jine = 6, class = "MAGE" },
        }
        create()
        test.eq(rows.buyer1:GetText(), "显示团买家", "the default target is the raid shown in the log window")
        test.eq(BG.Frame.OTHER.boss1.maijia1:GetText(), "别处买家", "the other raid is untouched")
    end)
    BG, BiaoGe = oldBG, oldBiaoGe
    if not ok then error(err, 0) end
end
