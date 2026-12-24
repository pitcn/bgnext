return function(test)
    -- Fresh environment for this suite.
    BG = { BGNext = {} }
    BGA = { Frames = {} }
    GameTooltip = {
        SetOwner = function() end,
        SetHyperlink = function() end,
        ClearLines = function() end,
        AddLine = function() end,
        Show = function() end,
        Hide = function() end,
    }
    UIParent = { GetHeight = function() return 768 end }
    local secureHooks = {}
    ChatEdit_InsertLink = function() return false end
    hooksecurefunc = function(name, fn) secureHooks[name] = fn end

    -- Core queue must load first.
    local Queue = dofile("Core/BGNext/AuctionQueue.lua")
    BG.BGNext.AuctionQueue = Queue

    -- The runtime now delegates its shared environment checks and the pre-send
    -- gate to this module, so it must load before the runtime.
    dofile("Core/BGNext/AuctionPreSend.lua")

    -- --- Fake frame factory -------------------------------------------------

    local function fakeRegion()
        return {
            text = "",
            SetText = function(self, t) self.text = t end,
            GetText = function(self) return self.text end,
            SetPoint = function() end,
            SetFont = function() end,
            SetJustifyH = function() end,
            SetWordWrap = function() end,
            SetTextColor = function() end,
            SetWidth = function() end,
            GetStringWidth = function() return 10 end,
            Show = function() end,
            Hide = function() end,
            SetShown = function(self, value) self.shown = value end,
        }
    end

    local function fakeFrame(name)
        local f = {
            name = name or "frame",
            scripts = {},
            hooks = {},
            shown = false,
            text = "",
            enabled = true,
            fontString = nil,
            parent = nil,
            width = 0,
            height = 0,
        }
        function f:GetScript(script) return self.scripts[script] end
        function f:SetScript(script, fn) self.scripts[script] = fn end
        function f:HookScript(script, fn)
            self.hooks[script] = self.hooks[script] or {}
            self.hooks[script][#self.hooks[script] + 1] = fn
        end
        function f:Show()
            self.shown = true
            if self.scripts.OnShow then self.scripts.OnShow(self) end
        end
        function f:Hide()
            self.shown = false
            if self.scripts.OnHide then self.scripts.OnHide(self) end
            local hooked = self.hooks.OnHide
            if hooked then for _, h in ipairs(hooked) do h(self) end end
        end
        function f:IsShown() return self.shown end
        function f:IsVisible() return self.shown end
        function f:SetShown(v) if v then self:Show() else self:Hide() end end
        function f:SetSize(w, h) self.width, self.height = w, h end
        function f:SetWidth(w) self.width = w end
        function f:SetHeight(h) self.height = h end
        function f:GetWidth() return self.width end
        function f:GetHeight() return self.height end
        function f:SetText(t) self.text = t; if self.fontString then self.fontString:SetText(t) end end
        function f:GetText() return self.text end
        function f:SetEnabled(v) self.enabled = v end
        function f:GetParent() return self.parent end
        function f:SetPoint(...) self.point = { ... } end
        function f:ClearAllPoints() self.point = nil end
        function f:SetBackdrop() end
        function f:SetBackdropColor() end
        function f:SetBackdropBorderColor() end
        function f:SetFrameStrata() end
        function f:SetFrameLevel() end
        function f:SetClampedToScreen() end
        function f:SetMovable() end
        function f:EnableMouse() end
        function f:EnableMouseWheel(v) self.mouseWheelEnabled = v end
        function f:SetToplevel() end
        function f:SetAutoFocus() end
        function f:SetNumeric() end
        function f:SetMaxLetters() end
        function f:SetTextColor() end
        function f:ClearFocus() self.focused = false end
        function f:SetFocus() self.focused = true end
        function f:HasFocus() return self.focused == true end
        function f:StartMoving() end
        function f:StopMovingOrSizing() end
        function f:CreateFontString()
            self.fontString = fakeRegion()
            return self.fontString
        end
        return f
    end

    CreateFrame = function(frameType, name, parent, template)
        local f = fakeFrame(name or tostring(frameType))
        f.parent = parent
        return f
    end

    -- --- BG and WoW stubs ---------------------------------------------------

    local initCallbacks = {}
    local init2Callbacks = {}
    BG.Init = function(fn) initCallbacks[#initCallbacks + 1] = fn end
    BG.Init2 = function(fn) init2Callbacks[#init2Callbacks + 1] = fn end
    local events = {}
    BG.RegisterEvent = function(event, fn)
        events[event] = events[event] or {}
        events[event][#events[event] + 1] = fn
    end
    local messages = {}
    BG.SendSystemMessage = function(msg) messages[#messages + 1] = msg end
    local after = {}
    BG.After = function(delay, fn) after[#after + 1] = { delay = delay, fn = fn } end
    local sends = 0
    local sentRecords = {}
    local auctionIdSeq = 0
    local clearCalls = 0
    local directApprovalForNext
    local defaultResolve = function(root, family, raidId, itemId)
        if itemId == 1001 then return { price = 900, source = "override" } end
        if itemId == 1002 then return { price = 500, source = "base" } end
        return nil
    end
    -- The approval resolver carries the producing preset id so the shared
    -- pre-send gate can re-validate scheme identity at the actual send.
    local defaultApproval = function(root, family, raidId, itemId)
        if itemId == 1001 then return { price = 900, source = "override", activePresetId = "p1" } end
        if itemId == 1002 then return { price = 500, source = "base", activePresetId = "p1" } end
        return nil
    end
    BiaoGe = { Auction = { money = 100, duration = 40, fastMoney = { 300, 500, 1000, 2000, 3000 } } }
    BG.SendStartAuctionMsg = function(itemID, money, duration, link)
        auctionIdSeq = auctionIdSeq + 1
        sends = sends + 1
        sentRecords[#sentRecords + 1] = { auctionID = auctionIdSeq, itemID = itemID, money = money }
        return auctionIdSeq
    end
    -- Production-faithful start handler: mirrors the real Core/Module/Auction.lua
    -- Start_OnClick contract -- a private Start_OnClick that (1) honours an optional
    -- per-button onPreSend veto before any side effect, (2) schedules the send with
    -- BG.After(0), and (3) hands the returned auctionID to the optional per-button
    -- onAuctionSent. Edit2 Enter and quick-money both call the private Start_OnClick
    -- directly, exactly like the legacy dialog.
    BG.StartAuction = function(link, bt, isNotAuctioned, notAlt, isRightButton, noSound, callback)
        local itemId = tonumber(tostring(link):match("item:(%d+)")) or 1001
        local frame = fakeFrame("StartAucitonFrame")
        frame.Edit3 = fakeFrame("Edit3")
        frame.Edit3.text = "5"
        frame.Edit3.parent = frame
        frame.Edit2 = fakeFrame("Edit2")
        frame.Edit2.text = tostring(BiaoGe.Auction.money)
        frame.Edit2.parent = frame
        frame.bt = fakeFrame("bt")
        frame.bt.parent = frame
        frame.bt.items = { { id = itemId, link = link } }

        local function Start_OnClick(self)
            if self.onPreSend and not self.onPreSend(self) then
                return
            end
            if not self.noSound then BG.PlaySound(1) end
            local money = self.money or tonumber(BiaoGe.Auction.money)
            local duration = tonumber(BiaoGe.Auction.duration) or 40
            if not (money and duration) then return end
            local count = tonumber(self:GetParent().Edit3:GetText()) or 1
            for _ = 1, count do
                local itemID = self.items[1].id
                local lnk = self.items[1].link
                BG.After(0, function()
                    local auctionID = BG.SendStartAuctionMsg(itemID, money, duration, lnk)
                    if self.onAuctionSent then
                        self.onAuctionSent(auctionID, itemID, money, lnk)
                    end
                end)
            end
            if self.callback then self.callback() end
            self:GetParent():Hide()
        end

        frame.bt:SetScript("OnClick", Start_OnClick)
        frame.Edit2.num = 2
        frame.Edit2:SetScript("OnEnterPressed", function(edit)
            if edit.num == 2 then Start_OnClick(edit:GetParent().bt) end
        end)
        frame.fastMoney = {}
        for i, m in ipairs(BiaoGe.Auction.fastMoney or {}) do
            local fbtn = fakeFrame("fastMoney" .. i)
            fbtn.money = m
            fbtn:SetScript("OnClick", function(self)
                frame.Edit2:SetText(tostring(self.money))
                BiaoGe.Auction.money = self.money
                Start_OnClick(frame.bt)
            end)
            frame.fastMoney[i] = fbtn
        end

        -- Mirrors the price wrapper's direct-start contract: an Alt+right-click
        -- records an approval snapshot and pins the approved amount on the button.
        if directApprovalForNext then
            frame.bgnextDirectApproval = directApprovalForNext.approval
            frame.bt.money = directApprovalForNext.money
            frame.Edit2.text = tostring(directApprovalForNext.money)
            if directApprovalForNext.multi then
                frame.bt.items[2] = { id = 2001, link = "item:2001" }
                frame.Edit3.enabled = false
            end
            directApprovalForNext = nil
        end

        -- The real start path hides the previous dialog before building a new one.
        if BG.StartAucitonFrame then BG.StartAucitonFrame:Hide() end
        BG.StartAucitonFrame = frame
        return frame
    end
    BG.HookCreateAuction = function(frame) end
    BG.ClearBiaoGe = function(_type, FB) clearCalls = clearCalls + 1; return true end
    BG.CreateButton = function(parent)
        local button = fakeFrame("CreateButton")
        button.parent = parent
        return button
    end
    BG.CreateMainFrame = function()
        local frame = fakeFrame("MainFrameShell")
        frame.titleText = fakeRegion()
        frame.CloseButton = fakeFrame("CloseButton")
        frame.CloseButton.parent = frame
        frame.CloseButton:SetScript("OnClick", function() frame:Hide() end)
        return frame
    end
    BG.PlaySound = function() end
    BG.IsML = true
    BG.FB1 = "ULD"
    BG.raidRosterInfo = { { name = "Alice" }, { name = "Bob" } }
    BG.raidLeader = "Alice"
    BG.IsWLK = true
    BG.BGNext.DB = {}
    BG.BGNext.AuctionPriceStore = {
        resolveLeaderPriceDetail = defaultResolve,
        resolveLeaderApproval = defaultApproval,
    }
    InCombatLockdown = function() return false end
    IsInRaid = function() return true end
    SlashCmdList = {}
    StaticPopupDialogs = {}
    local shownPopup
    StaticPopup_Show = function(key) shownPopup = key end

    local M = dofile("Core/BGNext/AuctionQueueRuntime.lua")

    -- The hover projection resolves real scheme prices without initializing a
    -- scheme, queueing loot or converting gold to copper.
    local stubStore, oldRoot = BG.BGNext.AuctionPriceStore, BG.BGNext.DB
    local realStore = dofile("Core/BGNext/AuctionPriceStore.lua")
    BG.BGNext.AuctionPriceStore = stubStore
    stubStore.resolveLeaderPriceDetail = realStore.resolveLeaderPriceDetail
    local family = BG.BGNext.AuctionPreSend.clientFamily()
    BG.BGNext.DB = {}
    test.eq(M.previewPrice(1001), nil, "missing scheme stays unresolved")
    test.eq(next(BG.BGNext.DB), nil, "hover does not create storage")
    local prices = realStore.ensureLeaderRaid(BG.BGNext.DB, family, BG.FB1, 500)
    realStore.setLeaderItemPrice(BG.BGNext.DB, family, BG.FB1, "p1", 1001, 0)
    test.eq(M.previewPrice(1001), 0, "hover retains an explicit zero gold price")
    test.eq(M.previewPrice(1002), 500, "hover shows inherited price in gold")
    local second = realStore.createPreset(BG.BGNext.DB, family, BG.FB1, "Second", 725)
    realStore.selectPreset(BG.BGNext.DB, family, BG.FB1, second)
    test.eq(M.previewPrice(1001), 725, "hover follows the current active scheme")
    test.eq(prices.presets.p1.itemPrices[1001], 0, "hover never changes the old scheme")
    stubStore.resolveLeaderPriceDetail = defaultResolve
    BG.BGNext.DB = oldRoot

    local compact = M.windowLayout(768, 0)
    test.eq(compact.width, 420, "queue window uses the compact reviewed width")
    test.eq(compact.height, compact.emptyHeight, "empty queue has a deliberate empty-state height")
    local filled = M.windowLayout(768, 40)
    test.eq(filled.visibleRows < 40, true, "large queues stay bounded by the viewport")
    test.eq(filled.height <= 668, true, "queue leaves a screen-edge safety margin")

    -- Wire the runtime (wraps StartAuction / HookCreateAuction / ClearBiaoGe,
    -- registers events, installs the slash command and main-tab entry).
    for _, fn in ipairs(initCallbacks) do fn() end
    for _, fn in ipairs(init2Callbacks) do fn() end

    local function freshQueue()
        M.clear()
        M.onLeavingWorld()
        sends = 0
        sentRecords = {}
        auctionIdSeq = 0
        after = {}
        messages = {}
        BiaoGe.Auction.money = 100
    end

    local function flushZeroTimers()
        local zero, rest = {}, {}
        for _, t in ipairs(after) do
            if t.delay == 0 then zero[#zero + 1] = t else rest[#rest + 1] = t end
        end
        after = rest
        for _, t in ipairs(zero) do t.fn() end
    end

    local function clickStart()
        BG.StartAucitonFrame.bt.scripts.OnClick(BG.StartAucitonFrame.bt)
    end
    local function pressEnter()
        BG.StartAucitonFrame.Edit2.scripts.OnEnterPressed(BG.StartAucitonFrame.Edit2)
    end
    local function clickFast(index)
        BG.StartAucitonFrame.fastMoney[index].scripts.OnClick(BG.StartAucitonFrame.fastMoney[index])
    end

    local function lastAuctionID()
        return sentRecords[#sentRecords] and sentRecords[#sentRecords].auctionID
    end

    local function loopback(itemID, auctionID)
        BG.HookCreateAuction({ itemID = itemID, link = "item:" .. itemID, auctionID = auctionID })
    end

    -- --- Finding 1: opening the dialog never removes the row ----------------

    freshQueue()
    local id1 = M.add({ itemId = 1001, link = "item:1001" })
    test.eq(M.state().queueSize, 1, "one queued item before confirm")
    test.eq(M.confirm(id1), true, "confirm opens the dialog")
    test.eq(M.state().queueSize, 1, "opening the dialog keeps the row")
    test.eq(M.state().hasPending, true, "a pending confirm is armed")
    test.eq(sends, 0, "opening the dialog sends nothing")

    BG.StartAucitonFrame:Hide()
    test.eq(M.state().queueSize, 1, "cancelling keeps the row")
    test.eq(M.state().hasPending, false, "cancelling frees the pending slot")

    -- --- Finding 2: Edit3 is forced to 1 and locked, single send -------------

    freshQueue()
    local id2 = M.add({ itemId = 1001, link = "item:1001" })
    M.confirm(id2)
    test.eq(BG.StartAucitonFrame.Edit3.text, "1", "Edit3 is forced to one")
    test.eq(BG.StartAucitonFrame.Edit3.enabled, false, "Edit3 is locked")

    clickStart()
    flushZeroTimers()
    test.eq(sends, 1, "the start handler ran once")
    test.eq(M.state().queueSize, 1, "a send without a loopback keeps the row")
    test.eq(M.state().pendingFired, true, "the pending is marked fired")

    clickStart()
    test.eq(sends, 1, "a second click never re-sends")

    loopback(1001, lastAuctionID())
    test.eq(M.state().queueSize, 0, "the matching loopback removes the row")
    test.eq(M.state().hasPending, false, "the loopback clears the pending")

    -- --- Finding 1: quantity > 1 decrements by exactly one ------------------

    freshQueue()
    local qid = M.add({ itemId = 1001, link = "item:1001", quantity = 2 })
    test.eq(M.confirm(qid), true, "first confirm opens for a quantity-two row")
    clickStart()
    flushZeroTimers()
    loopback(1001, lastAuctionID())
    test.eq(M.state().queueSize, 1, "quantity two becomes one, not removed")
    test.eq(M.project()[1].quantity, 1, "remaining quantity is one")
    test.eq(M.state().hasPending, false, "pending cleared after the round-trip")

    test.eq(M.confirm(M.project()[1].id), true, "second confirm opens again")
    clickStart()
    flushZeroTimers()
    loopback(1001, lastAuctionID())
    test.eq(M.state().queueSize, 0, "the second confirm removes the last quantity")

    -- --- Finding 1: a timed-out send keeps the entry ------------------------

    freshQueue()
    local tid = M.add({ itemId = 1001, link = "item:1001" })
    M.confirm(tid)
    clickStart()
    local timeout
    for _, t in ipairs(after) do
        if t.delay == 10 then timeout = t end
    end
    test.eq(timeout ~= nil, true, "a timeout is armed after the send")
    timeout.fn()
    test.eq(M.state().queueSize, 1, "a timed-out send keeps the row")
    test.eq(M.state().hasPending, false, "the timeout frees the pending slot")

    -- --- Counterexample 1: all three start paths run the second gate ---------

    local paths = {
        { name = "button", run = clickStart },
        { name = "enter", run = pressEnter },
        { name = "fast", run = function() clickFast(1) end },
    }
    local conditions = {
        {
            name = "combat",
            setup = function() InCombatLockdown = function() return true end end,
            teardown = function() InCombatLockdown = function() return false end end,
        },
        {
            name = "permission",
            setup = function() BG.IsML = false end,
            teardown = function() BG.IsML = true end,
        },
        {
            -- A running auction no longer blocks; only the 10-card ceiling does.
            name = "auction-limit",
            setup = function()
                for i = 1, 10 do BGA.Frames[i] = { IsEnd = i > 5 } end
            end,
            teardown = function() BGA.Frames = {} end,
        },
        {
            name = "price-snapshot",
            setup = function() BG.BGNext.AuctionPriceStore.resolveLeaderApproval = function() return { price = 999, source = "override", activePresetId = "p1" } end end,
            teardown = function() BG.BGNext.AuctionPriceStore.resolveLeaderApproval = defaultApproval end,
        },
        {
            name = "scope",
            setup = function() BG.FB1 = "ICC" end,
            teardown = function() BG.FB1 = "ULD" end,
        },
    }
    for _, cond in ipairs(conditions) do
        for _, path in ipairs(paths) do
            freshQueue()
            M.add({ itemId = 1001, link = "item:1001" })
            test.eq(M.confirm(M.project()[1].id), true, cond.name .. "/" .. path.name .. ": confirm opens")
            cond.setup()
            path.run()
            flushZeroTimers()
            test.eq(sends, 0, cond.name .. "/" .. path.name .. ": second gate blocks the send")
            test.eq(M.state().pendingFired, false, cond.name .. "/" .. path.name .. ": veto never fires")
            cond.teardown()
            BG.StartAucitonFrame:Hide()
        end
    end

    -- --- Finding 3: the helper still reports live cards, but never blocks ----
    -- (the gate context only carries the concurrent-ceiling flag now)

    BGA.Frames = {}
    test.eq(M.gateContext().auctionLimitReached, false, "no cards: the ceiling is not reached")
    BGA.Frames[1] = { IsEnd = false }
    test.eq(M.gateContext().auctionLimitReached, false, "one live card does not reach the ceiling")
    test.eq(M.gateContext().auctionInProgress, nil, "a live card is no longer part of the gate context")
    for i = 2, 9 do BGA.Frames[i] = { IsEnd = i % 2 == 0 } end
    test.eq(M.gateContext().auctionLimitReached, false, "nine cards plus the queue's one item fits")
    BGA.Frames[10] = { IsEnd = true }
    test.eq(M.gateContext().auctionLimitReached, true, "ten cards (ended ones included) reach the ceiling")
    BGA.Frames = {}
    test.eq(M.auctionInProgress(), false, "no cards means not busy")
    BGA.Frames[1] = { IsEnd = true }
    BGA.Frames[2] = { IsEnd = true }
    BGA.Frames[3] = { IsEnd = true }
    test.eq(M.auctionInProgress(), false, "only ended linger cards are not busy")
    BGA.Frames[4] = { IsEnd = false }
    test.eq(M.auctionInProgress(), true, "one active card is busy")
    BGA.Frames = {}

    -- --- Finding 4: scope includes the raid session -------------------------

    freshQueue()
    M.add({ itemId = 1001, link = "item:1001" })
    test.eq(M.state().queueSize, 1, "queue populated under the current raid")
    BG.raidRosterInfo = { { name = "Alice" }, { name = "Bob" }, { name = "Carol" } }
    M.onRosterUpdate()
    test.eq(M.state().queueSize, 0, "switching raid (same table) clears the queue")

    M.add({ itemId = 1001, link = "item:1001" })
    IsInRaid = function() return false end
    M.onRosterUpdate()
    test.eq(M.state().queueSize, 0, "leaving the raid clears the queue")
    IsInRaid = function() return true end

    M.add({ itemId = 1001, link = "item:1001" })
    BG.FB1 = "ICC"
    M.ensureQueue()
    test.eq(M.state().queueSize, 0, "switching the table clears the queue")
    BG.FB1 = "ULD"

    freshQueue()
    M.add({ itemId = 1001, link = "item:1001" })
    BG.ClearBiaoGe(nil, "ULD")
    test.eq(M.state().queueSize, 0, "clearing the current table clears the queue")
    test.eq(clearCalls, 1, "the original clear still runs")

    M.add({ itemId = 1001, link = "item:1001" })
    for _, fn in ipairs(events["PLAYER_LEAVING_WORLD"] or {}) do fn() end
    test.eq(M.state().queueSize, 0, "leaving the world clears the queue")

    -- --- Finding 5: player-accessible UI ------------------------------------

    freshQueue()
    test.eq(type(M.parseItemText("item:1001")), "number", "hyperlink parses to an id")
    test.eq(M.parseItemText("|cff0070dd|Hitem:1001:0:0|h[Item]|h|r"), 1001, "full item link parses")
    test.eq(M.parseItemText("1002"), 1002, "a bare id parses")
    test.eq(M.parseItemText("garbage"), nil, "garbage does not parse")
    test.eq(M.parseItemText(""), nil, "empty text does not parse")

    test.eq(type(M.addFromText("item:1001")), "number", "drag/typed add accepts a hyperlink")
    test.eq(M.state().queueSize, 1, "typed add queues one item")
    test.eq(M.addFromText("not-an-item"), nil, "invalid typed text is rejected")

    local frame = M.openFrame()
    test.eq(frame.mouseWheelEnabled, true, "the scroll frame enables the mouse wheel")
    test.eq(type(frame.scripts.OnMouseWheel), "function", "the wheel handler is still wired")
    test.eq(type(frame.rows), "table", "frame exposes a row pool")
    test.eq(#frame.rows, 40, "row pool is fixed")
    test.eq(frame.rows[1].shown, true, "the first row is bound and shown")
    test.eq(frame.rows[2].shown, false, "the second pooled row stays hidden")
    test.eq(type(frame.closeButton), "table", "the queue window exposes an obvious close button")
    test.eq(type(secureHooks.ChatEdit_InsertLink), "function", "the queue installs a Shift-click item-link hook")
    frame.input:SetFocus()
    secureHooks.ChatEdit_InsertLink("|cff0070dd|Hitem:7001:0:0|h[Shift Item]|h|r")
    test.eq(frame.input:GetText():find("item:7001", 1, true) ~= nil, true,
        "Shift-click inserts the item link while the queue input has focus")
    frame.input:ClearFocus()
    secureHooks.ChatEdit_InsertLink("|cff0070dd|Hitem:7002:0:0|h[Ignored Item]|h|r")
    test.eq(frame.input:GetText():find("item:7002", 1, true), nil,
        "Shift-click does not capture links when the queue input is unfocused")
    test.eq(type(frame.input.scripts.OnEnter), "function", "the queue input explains accepted item sources")
    frame.input:SetFocus()
    frame.rows[1].priceEdit:SetFocus()
    frame.closeButton.scripts.OnClick(frame.closeButton)
    test.eq(frame.shown, false, "the close button hides the queue window")
    test.eq(frame.input:HasFocus(), false, "closing the queue releases its add-item input focus")
    test.eq(frame.rows[1].priceEdit:HasFocus(), false, "closing the queue releases pooled price-editor focus")
    M.openFrame()

    frame.rows[1].plus.scripts.OnClick(frame.rows[1].plus)
    test.eq(M.project()[1].quantity, 2, "the plus button increments quantity")
    frame.rows[1].minus.scripts.OnClick(frame.rows[1].minus)
    test.eq(M.project()[1].quantity, 1, "the minus button decrements quantity")

    M.addFromText("item:1002")
    test.eq(M.project()[1].itemId, 1001, "first added item stays first")
    frame.rows[2].up.scripts.OnClick(frame.rows[2].up)
    test.eq(M.project()[1].itemId, 1002, "move up reorders the queue")

    local removedId = M.project()[1].id
    frame.rows[1].remove.scripts.OnClick(frame.rows[1].remove)
    test.eq(M.state().queueSize, 1, "remove drops exactly one row")
    test.eq(M.project()[1].id ~= removedId, true, "the removed row is gone")

    local mrid = M.add({ itemId = 1003, link = "item:1003" })
    test.eq(M.project()[2].source, "manual", "unresolved item asks for manual input")
    test.eq(M.setPrice(mrid, 1200), true, "manual price is stored")
    test.eq(M.project()[2].price, 1200, "manual price resolves the row")
    test.eq(M.project()[2].source, "manual", "manual source is preserved")

    frame.clearButton.scripts.OnClick(frame.clearButton)
    test.eq(M.state().queueSize, 2, "the clear button never clears before confirmation")
    test.eq(shownPopup, "BGNextAuctionQueueClear", "clear opens the danger confirmation")
    StaticPopupDialogs[shownPopup].OnAccept()
    test.eq(M.state().queueSize, 0, "confirming the danger action empties the queue")

    local queueSourceFile = assert(io.open("Core/BGNext/AuctionQueueRuntime.lua", "rb"))
    local queueSource = queueSourceFile:read("*a")
    queueSourceFile:close()
    test.eq(queueSource:find("BG.CreateMainFrame", 1, true) ~= nil, true,
        "queue window uses the shared BGNext frame shell")
    test.eq(queueSource:find("frame.CloseButton", 1, true) ~= nil, true,
        "queue uses the shared always-visible close button")

    test.eq(type(SlashCmdList["BGNQUEUE"]), "function", "slash command is registered")
    test.eq(_G.SLASH_BGNQUEUE1, "/bgnqueue", "slash trigger is installed")
    local mainFrame = fakeFrame("MainFrame")
    BG.ButtonCurrentTradeRecord = nil
    BG.ButtonRoleOverview = nil
    local entry = M.installEntry(mainFrame)
    test.eq(type(entry), "table", "the main-tab entry button is built")
    test.eq(entry.text, "待拍队列", "the entry is labelled with the queue title")
    local roleEntry = fakeFrame("RoleOverview")
    local tradeEntry = fakeFrame("TradeRecord")
    BG.ButtonRoleOverview = roleEntry
    BG.ButtonCurrentTradeRecord = tradeEntry
    test.eq(M.installEntry(mainFrame), entry, "reinstall reuses the queue entry")
    test.eq(entry.point[2], tradeEntry,
        "a late footer relayout moves the queue left of the record buttons and keeps role overview far right")

    local queueFeatureEnabled = false
    BG.BGNext.FeatureSettings = { isEnabled = function() return queueFeatureEnabled end }
    test.eq(M.refreshFeatureState(), false, "disabled queue reports its feature state")
    test.eq(entry.shown, false, "disabled queue hides the main-window entry")
    local preservedId = M.add({ itemId = 1004, link = "item:1004" })
    local preservedCount = M.state().queueSize
    local opened, disabledReason = M.openFrame()
    test.eq(opened, nil, "disabled queue cannot open its window")
    test.eq(disabledReason, "feature-disabled", "disabled queue returns an explicit reason")
    test.eq(M.state().queueSize, preservedCount, "disabling never deletes queued data")
    queueFeatureEnabled = true
    test.eq(M.refreshFeatureState(), true, "queue can be enabled again")
    test.eq(entry.shown, true, "re-enabling restores the main-window entry")
    test.eq(M.project()[preservedCount].id, preservedId, "re-enabling keeps the prior queue row")
    BG.BGNext.FeatureSettings = nil

    local mainFile = assert(io.open("Core/BiaoGe.lua", "rb"))
    local mainSource = mainFile:read("*a")
    mainFile:close()
    test.eq(mainSource:find("AuctionQueueRuntime.installEntry", 1, true) ~= nil, true,
        "main footer asks the queue to relayout after role and settlement entries exist")

    -- --- Finding 7: exact loopback binding (auctionID, not itemID) ---------

    freshQueue()
    local b1 = M.add({ itemId = 1001, link = "item:1001", quantity = 2 })
    test.eq(M.confirm(b1), true, "confirm opens without starting")
    loopback(1001, 777)
    test.eq(M.project()[1].quantity, 2, "a same-item loopback before Start never consumes")
    test.eq(M.state().queueSize, 1, "the quantity-two row is still one row")

    clickStart()
    flushZeroTimers()
    test.eq(M.state().pendingFired, true, "Start marks the pending fired")
    loopback(1001, 999)
    test.eq(M.project()[1].quantity, 2, "a wrong auctionID loopback is ignored")
    loopback(1001, lastAuctionID())
    test.eq(M.project()[1].quantity, 1, "the exact auctionID decrements exactly once")
    test.eq(M.state().hasPending, false, "the round-trip clears the pending")
    loopback(1001, lastAuctionID())
    test.eq(M.project()[1].quantity, 1, "a repeated loopback never consumes again")

    -- --- Counterexample 3: causal binding in the BG.After(0) window ---------

    freshQueue()
    local cid = M.add({ itemId = 1001, link = "item:1001", quantity = 2 })
    test.eq(M.confirm(cid), true, "confirm opens")
    clickStart()
    test.eq(M.state().pendingFired, true, "Start marks the pending fired")
    -- A foreign same-item sender runs before the queue's own zero-delay send.
    local foreignID = BG.SendStartAuctionMsg(1001, 777, 40, "item:1001")
    flushZeroTimers()
    local ownID = lastAuctionID()
    test.eq(ownID ~= foreignID, true, "foreign and own sends have distinct ids")
    test.eq(M.state().pendingAuctionID, ownID, "the queue binds only its own auctionID")
    loopback(1001, foreignID)
    test.eq(M.project()[1].quantity, 2, "a foreign loopback never consumes the queue row")
    loopback(1001, ownID)
    test.eq(M.project()[1].quantity, 1, "the own loopback consumes exactly once")
    test.eq(M.state().hasPending, false, "the own round-trip clears the pending")

    -- --- Counterexample 2: quick-money success binds and consumes once -------

    freshQueue()
    local q2 = M.add({ itemId = 1002, link = "item:1002", quantity = 2 })
    test.eq(M.confirm(q2), true, "confirm opens the quantity-two row")
    test.eq(BG.StartAucitonFrame.bt.money, 500, "approved base price bound to the button")
    clickFast(2) -- the 500 fast-money button matches the approved amount
    test.eq(M.state().pendingFired, true, "the fast path marks the pending fired")
    flushZeroTimers()
    test.eq(sends, 1, "the fast path sends once")
    test.eq(sentRecords[1].money, 500, "the fast path sends the approved amount")
    local ownFastID = lastAuctionID()
    test.eq(M.state().pendingAuctionID, ownFastID, "the fast path records the exact own auctionID")
    loopback(1002, ownFastID)
    test.eq(M.project()[1].quantity, 1, "the correct loopback decrements 2 -> 1")
    test.eq(M.state().hasPending, false, "the round-trip clears the pending")
    loopback(1002, ownFastID)
    test.eq(M.project()[1].quantity, 1, "a repeated loopback never consumes again")

    -- --- Counterexample 4: approved 500 never replaced by 100 or 999 ---------

    -- Stale global 100 never wins (button + enter).
    for _, path in ipairs({ { name = "button", run = clickStart }, { name = "enter", run = pressEnter } }) do
        freshQueue()
        BiaoGe.Auction.money = 100
        local p = M.add({ itemId = 1003, link = "item:1003" })
        test.eq(M.setPrice(p, 500), true, path.name .. ": manual 500 stored")
        test.eq(M.confirm(p), true, path.name .. ": manual confirm opens")
        test.eq(BG.StartAucitonFrame.bt.money, 500, path.name .. ": approved bound")
        path.run()
        flushZeroTimers()
        test.eq(sends, 1, path.name .. ": sends once with a stale global")
        test.eq(sentRecords[1].money, 500, path.name .. ": never sends the stale global 100")
    end

    -- An edited 999 blocks button + enter (never 999).
    for _, path in ipairs({ { name = "button", run = clickStart }, { name = "enter", run = pressEnter } }) do
        freshQueue()
        BiaoGe.Auction.money = 100
        local p = M.add({ itemId = 1003, link = "item:1003" })
        test.eq(M.setPrice(p, 500), true, path.name .. ": manual 500 stored")
        test.eq(M.confirm(p), true, path.name .. ": manual confirm opens")
        BG.StartAucitonFrame.Edit2:SetText("999")
        path.run()
        flushZeroTimers()
        test.eq(sends, 0, path.name .. ": never silently sends the edited 999")
        test.eq(M.state().pendingFired, false, path.name .. ": edited 999 never fires")
        BG.StartAucitonFrame:Hide()
    end

    -- A non-matching fast amount is blocked, and the matching one succeeds.
    freshQueue()
    BiaoGe.Auction.money = 100
    local p3 = M.add({ itemId = 1003, link = "item:1003" })
    M.setPrice(p3, 500)
    M.confirm(p3)
    clickFast(1) -- 300
    flushZeroTimers()
    test.eq(sends, 0, "a fast 300 never replaces the approved 500")
    test.eq(M.state().pendingFired, false, "a fast 300 never fires")
    BG.StartAucitonFrame:Hide()

    freshQueue()
    BiaoGe.Auction.money = 100
    local p4 = M.add({ itemId = 1003, link = "item:1003" })
    M.setPrice(p4, 500)
    M.confirm(p4)
    clickFast(2) -- 500 == approved
    test.eq(M.state().pendingFired, true, "the matching fast 500 fires")
    flushZeroTimers()
    test.eq(sends, 1, "the matching fast 500 sends once")
    test.eq(sentRecords[1].money, 500, "the matching fast 500 sends the approved 500")

    -- --- Counterexample 5: integer zero and invalid amounts ------------------

    for _, path in ipairs({ { name = "button", run = clickStart }, { name = "enter", run = pressEnter } }) do
        freshQueue()
        local z = M.add({ itemId = 1003, link = "item:1003" })
        test.eq(M.setPrice(z, 0), true, path.name .. ": manual zero accepted")
        test.eq(M.confirm(z), true, path.name .. ": zero-price row confirmable")
        test.eq(BG.StartAucitonFrame.bt.money, 0, path.name .. ": zero bound to the button")
        path.run()
        flushZeroTimers()
        test.eq(sends, 1, path.name .. ": zero-price row sends once")
        test.eq(sentRecords[1].money, 0, path.name .. ": zero is sent as zero")
    end

    -- A fast amount would change the zero price, so it is blocked.
    freshQueue()
    local z2 = M.add({ itemId = 1003, link = "item:1003" })
    M.setPrice(z2, 0)
    M.confirm(z2)
    clickFast(1) -- 300
    flushZeroTimers()
    test.eq(sends, 0, "a fast amount never silently changes a zero-price row")

    -- Negative, fractional, NaN and over-ceiling amounts are all rejected.
    freshQueue()
    local bad = M.add({ itemId = 1003, link = "item:1003" })
    test.eq(M.setPrice(bad, -1), false, "negative price rejected")
    test.eq(M.setPrice(bad, 12.5), false, "fractional price rejected")
    test.eq(M.setPrice(bad, 0 / 0), false, "NaN price rejected")
    test.eq(M.setPrice(bad, 10000001), false, "over-ceiling price rejected")
    test.eq(M.project()[1].source, "manual", "the bad row stays unresolved")
    test.eq(M.confirm(bad), false, "an unresolved row cannot be confirmed")

    -- --- Counterexample 6: 40 rows stay on-screen with bounded scrolling -----

    freshQueue()
    for i = 1, 40 do
        M.add({ itemId = 5000 + i, link = "item:" .. (5000 + i) })
    end
    test.eq(M.state().queueSize, 40, "forty rows are accepted")

    -- The 41st row is rejected while the queue is full.
    local overflow = M.add({ itemId = 6000, link = "item:6000" })
    test.eq(overflow, nil, "the 41st row is rejected")
    M.addFromText("item:6000")
    test.eq(messages[#messages], "待拍队列已满（最多40项）", "a localized full-queue message is shown")
    test.eq(M.state().queueSize, 40, "a rejected typed add never grows the queue")

    local full = M.openFrame()
    test.eq(type(full.maxVisible), "number", "the viewport exposes a visible-row cap")
    test.eq(full:GetHeight() <= 768, true, "the frame height fits the 768 viewport")
    test.eq(type(M.scrollToBottom), "function", "a scroll API is exposed")
    M.scrollToBottom()
    local id40 = M.project()[40].id
    local lastSlot = full.rows[full.maxVisible]
    test.eq(lastSlot ~= nil, true, "the last visible slot exists")
    test.eq(lastSlot.id, id40, "the 40th row is reachable and bound after scrolling")
    lastSlot.remove.scripts.OnClick(lastSlot.remove)
    test.eq(M.state().queueSize, 39, "the 40th row is operable after scrolling")

    -- The up/down arrow buttons keep working alongside the wheel enable.
    M.scrollToTop()
    test.eq(full.scrollOffset, 0, "scrollToTop resets the offset")
    full.scrollDown.scripts.OnClick(full.scrollDown)
    test.eq(full.scrollOffset, 1, "the down arrow scrolls forward one")
    full.scrollUp.scripts.OnClick(full.scrollUp)
    test.eq(full.scrollOffset, 0, "the up arrow scrolls back to the top")

    -- --- Concurrent quick start: a running auction never blocks confirm ------
    do -- scoped: keeps the suite function clear of Lua's local-variable limit

    freshQueue()
    BGA.Frames = { { IsEnd = false, auctionID = 4242, itemID = 2001 } }
    local cc1 = M.add({ itemId = 1001, link = "item:1001" })
    test.eq(M.confirm(cc1), true, "confirm opens while another auction is running")
    clickStart()
    flushZeroTimers()
    test.eq(sends, 1, "the queue sends alongside a running auction")
    test.eq(sentRecords[1].money, 900, "the approved price is sent")
    loopback(1001, lastAuctionID())
    test.eq(M.state().queueSize, 0, "the matching loopback still consumes the row")

    -- Nine cards plus the queue's single item is exactly the ceiling.
    freshQueue()
    BGA.Frames = {}
    for i = 1, 9 do BGA.Frames[i] = { IsEnd = i > 3 } end
    local cc2 = M.add({ itemId = 1001, link = "item:1001" })
    test.eq(M.confirm(cc2), true, "nine cards still allow one more confirm")
    clickStart()
    flushZeroTimers()
    test.eq(sends, 1, "the ninth-card neighbour is sent")

    -- Ten cards refuse confirm with the localized ceiling message.
    freshQueue()
    BGA.Frames = {}
    for i = 1, 10 do BGA.Frames[i] = { IsEnd = false } end
    local cc3 = M.add({ itemId = 1001, link = "item:1001" })
    test.eq(M.confirm(cc3), false, "ten cards refuse the confirm")
    test.eq(messages[#messages], "同时拍卖已达上限（10个）", "the ceiling reason is shown in Chinese")
    test.eq(M.state().hasPending, false, "a refused confirm leaves no pending")
    test.eq(M.state().queueSize, 1, "a refused confirm keeps the row")
    test.eq(M.reasonText("auction-busy"), nil, "the old busy text is gone")
    BGA.Frames = {}

    -- A pending confirm row still blocks a second confirm.
    freshQueue()
    local cc4 = M.add({ itemId = 1001, link = "item:1001" })
    local cc5 = M.add({ itemId = 1002, link = "item:1002" })
    BGA.Frames = { { IsEnd = false } }
    test.eq(M.confirm(cc4), true, "first confirm opens")
    test.eq(M.confirm(cc5), false, "a second row cannot open while one is pending")
    test.eq(messages[#messages], "已有待确认的拍卖", "the pending-start reason is unchanged")
    BG.StartAucitonFrame:Hide()
    BGA.Frames = {}

    -- --- Alt+right-click direct start alongside a running auction ------------

    local function directApproval(price)
        return {
            clientFamily = "wrath",
            scopeKey = M.scopeKey(),
            items = { { itemId = 1001, raidId = "ULD", price = price, activePresetId = "p1" } },
        }
    end
    local function startDirect(price, approvalPrice)
        directApprovalForNext = { approval = directApproval(approvalPrice or price), money = price }
        BG.StartAuction("item:1001", nil, nil, nil, true)
        return BG.StartAucitonFrame
    end

    freshQueue()
    BGA.Frames = { { IsEnd = false, auctionID = 4242, itemID = 2001 } }
    local direct = startDirect(900)
    flushZeroTimers()
    test.eq(sends, 1, "a direct start succeeds alongside a running auction")
    test.eq(sentRecords[1].money, 900, "the direct start sends the preset price")
    test.eq(type(direct.bt.onPreSend), "function", "a passed direct start keeps its gate")

    -- A rejected direct click turns the window into an ordinary manual window.
    local function assertManualWindow(frame, label)
        test.eq(frame.bt.onPreSend, nil, label .. ": the gate no longer hangs on the button")
        test.eq(frame.bt.money, nil, label .. ": the button no longer pins the preset price")
        test.eq(frame.Edit3.enabled, true, label .. ": the quantity box is editable again")
    end

    freshQueue()
    BGA.Frames = {}
    InCombatLockdown = function() return true end
    direct = startDirect(900)
    flushZeroTimers()
    test.eq(sends, 0, "combat refuses the direct start")
    assertManualWindow(direct, "combat")
    InCombatLockdown = function() return false end
    BiaoGe.Auction.money = 321
    direct.Edit2:SetText("321")
    clickStart()
    flushZeroTimers()
    test.eq(sends, 1, "the restored window can be started by hand")
    test.eq(sentRecords[1].money, 321, "a manual start uses the ordinary price box, not the preset")

    freshQueue()
    for i = 1, 10 do BGA.Frames[i] = { IsEnd = false } end
    direct = startDirect(900)
    flushZeroTimers()
    test.eq(sends, 0, "ten cards refuse the direct start")
    test.eq(messages[#messages], "同时拍卖已达上限（10个）", "the direct start explains the ceiling")
    assertManualWindow(direct, "limit")
    BGA.Frames = {}

    freshQueue()
    direct = startDirect(900, 800)
    flushZeroTimers()
    test.eq(sends, 0, "a changed preset price refuses the direct start")
    test.eq(messages[#messages], "起拍价已变更，请重新确认", "the price change is explained")
    assertManualWindow(direct, "price-changed")
    BiaoGe.Auction.money = 450
    clickStart()
    flushZeroTimers()
    test.eq(sends, 1, "the window can then be started manually")
    test.eq(sentRecords[1].money, 450, "the manual start ignores the stale preset price")

    -- A multi-item window keeps its baseline-locked quantity box.
    freshQueue()
    InCombatLockdown = function() return true end
    directApprovalForNext = { approval = directApproval(900), money = 900, multi = true }
    BG.StartAuction("item:1001", nil, nil, nil, true)
    InCombatLockdown = function() return false end
    test.eq(BG.StartAucitonFrame.bt.onPreSend, nil, "a refused multi-item direct window is restored too")
    test.eq(BG.StartAucitonFrame.bt.money, nil, "its button no longer pins the preset price")
    test.eq(BG.StartAucitonFrame.Edit3.enabled, false, "a multi-item window keeps its baseline-locked quantity box")

    -- --- A manual window never inherits the queue gate -----------------------

    -- (a) A fired pending is still waiting for its loopback while the leader
    -- opens an ordinary window with Alt+left-click.
    freshQueue()
    BGA.Frames = {}
    local own = M.add({ itemId = 1001, link = "item:1001", quantity = 3 })
    test.eq(M.confirm(own), true, "the queue confirm opens")
    local queueFrame = BG.StartAucitonFrame
    test.eq(type(queueFrame.bt.onPreSend), "function", "the queue window carries the queue gate")
    clickStart()
    flushZeroTimers()
    test.eq(M.state().pendingFired, true, "the queue send is fired and awaits its loopback")
    local ownAuctionID = lastAuctionID()
    test.eq(M.state().pendingAuctionID, ownAuctionID, "the queue bound its own auction")

    BG.StartAuction("item:1001")
    local manual = BG.StartAucitonFrame
    test.eq(manual ~= queueFrame, true, "a separate manual window opened")
    test.eq(manual.bt.onPreSend, nil, "the manual window never inherits the queue gate")
    test.eq(manual.bt.money, nil, "the manual window keeps the ordinary price logic")
    test.eq(manual.Edit3.enabled, true, "the manual window keeps its quantity box")
    test.eq(manual.Edit3.text, "5", "the manual window keeps its own quantity")
    test.eq(M.state().hasPending, true, "the fired pending survives the new window")
    test.eq(M.state().pendingFired, true, "the fired pending stays fired")

    BiaoGe.Auction.money = 777
    clickStart()
    flushZeroTimers()
    local manualCount = #sentRecords - 1
    test.eq(manualCount, 5, "the manual window sends its own five copies")
    local manualAuctionID = lastAuctionID()
    test.eq(M.state().pendingAuctionID, ownAuctionID, "manual sends never rebind the pending auction")
    test.eq(sentRecords[#sentRecords].money, 777, "the manual window uses its own price")

    -- (b) An unfired pending is released by the old window's Hide.
    freshQueue()
    local own2 = M.add({ itemId = 1001, link = "item:1001" })
    test.eq(M.confirm(own2), true, "another queue confirm opens")
    BG.StartAuction("item:1001")
    test.eq(BG.StartAucitonFrame.bt.onPreSend, nil, "the second manual window also has no gate")
    test.eq(M.state().hasPending, false, "hiding the unfired confirm window releases its pending")
    test.eq(M.state().queueSize, 1, "the row survives")

    -- --- Loopback consumption is exact when several auctions run ------------

    freshQueue()
    BGA.Frames = {
        { IsEnd = false, auctionID = 9001, itemID = 1001 },
        { IsEnd = false, auctionID = 9002, itemID = 1001 },
    }
    local lb = M.add({ itemId = 1001, link = "item:1001", quantity = 3 })
    test.eq(M.confirm(lb), true, "confirm opens with same-item auctions running")
    clickStart()
    flushZeroTimers()
    local lbID = lastAuctionID()
    -- Another leader's card, our own manual card for the same item, and a card
    -- without an id all arrive first.
    loopback(1001, 9001)
    loopback(1001, 9002)
    loopback(1001, nil)
    test.eq(M.project()[1].quantity, 3, "cards with other auctionIDs never decrement the row")
    test.eq(M.state().hasPending, true, "foreign cards leave the pending in place")
    loopback(1001, lbID + 1000)
    test.eq(M.project()[1].quantity, 3, "a same-item manual card with another id never decrements")
    loopback(1001, lbID)
    test.eq(M.project()[1].quantity, 2, "only the matching auctionID decrements, once")
    test.eq(M.state().hasPending, false, "the matching card clears the pending")
    loopback(1001, lbID)
    loopback(1001, 9001)
    test.eq(M.project()[1].quantity, 2, "later cards never decrement without a pending")
    BGA.Frames = {}

    -- The manual-while-pending scenario: the pending's own card, not the
    -- manual window's, consumes the row.
    freshQueue()
    local lb2 = M.add({ itemId = 1001, link = "item:1001", quantity = 2 })
    test.eq(M.confirm(lb2), true, "queue confirm for the interleaving case")
    clickStart()
    flushZeroTimers()
    local queueOwnID = lastAuctionID()
    BG.StartAuction("item:1001")
    BiaoGe.Auction.money = 600
    BG.StartAucitonFrame.Edit3:SetText("1")
    clickStart()
    flushZeroTimers()
    local manualID = lastAuctionID()
    test.eq(manualID ~= queueOwnID, true, "the manual send has its own auctionID")
    loopback(1001, manualID)
    test.eq(M.project()[1].quantity, 2, "the manual card for the same item does not consume the row")
    loopback(1001, queueOwnID)
    test.eq(M.project()[1].quantity, 1, "the queue's own card consumes exactly one")
    end

    -- --- Finding 6: the runtime never sends directly ------------------------

    local file = assert(io.open("Core/BGNext/AuctionQueueRuntime.lua", "rb"))
    local source = file:read("*a")
    file:close()
    for _, token in ipairs({
        "BG.SendStartAuctionMsg(",
        "SendAddonMessage",
        "C_ChatInfo.SendAddonMessage",
        "SendChatMessage",
    }) do
        test.eq(source:find(token, 1, true), nil, "no direct " .. token .. " call in the runtime")
    end
    test.eq(source:find("BG.StartAuction", 1, true) ~= nil, true, "the runtime reuses the existing start path")
    test.eq(source:find("onPreSend", 1, true) ~= nil, true, "the runtime installs the authoritative pre-send gate")
    test.eq(source:find("onAuctionSent", 1, true) ~= nil, true, "the runtime captures the causal auctionID")
    test.eq(source:find("AUCTION_BUSY", 1, true), nil, "the runtime no longer maps an auction-busy reason")
end
