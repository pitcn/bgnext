BG = BG or {}
BG.BGNext = BG.BGNext or {}

local AddonName, ns = ...
local L = ns and ns.L or setmetatable({}, { __index = function(_, key) return tostring(key) end })

-- Tooltip line by role (title, body, hint, warn, danger); classic keeps the colour given.
local function tipLine(role, text, wrap, r, g, b)
    local Style = BG.BGNext and BG.BGNext.UIStyle
    if Style and Style.tooltipLine then return Style.tooltipLine(GameTooltip, role, text, wrap, r, g, b) end
    GameTooltip:AddLine(text, r, g, b, wrap)
end

-- Runtime wiring for the leader pending-auction queue. It owns one memory-only
-- queue, resolves each item's expected starting price from the active leader
-- scheme (read-only), gates every confirm, and reuses BG.StartAuction for the
-- actual send so every existing permission, validation, price and rate limit
-- stays authoritative. A queued item is only consumed after a matching local
-- created-auction round-trip (BG.HookCreateAuction); opening the confirm dialog,
-- cancelling it, or a failed send keeps the row. Nothing here is persisted and
-- nothing is sent except through the existing auction start path.
local M = {}

local Queue = assert(BG.BGNext.AuctionQueue, "AuctionQueue must load before AuctionQueueRuntime")
local Store = BG.BGNext.AuctionPriceStore
local PreSend = assert(BG.BGNext.AuctionPreSend, "AuctionPreSend must load before AuctionQueueRuntime")

local MAX_ROWS = Queue.MAX_ITEMS
local WINDOW_WIDTH = 420
local ROW_HEIGHT = 48
local HEADER_HEIGHT = 72
local BOTTOM_PADDING = 44
local EMPTY_HEIGHT = 170
local TIMEOUT_SECONDS = 10

-- `opening` is the pending whose confirm is inside BG.StartAuction right now.
local state = { queue = nil, frame = nil, pending = nil, opening = nil, gen = 0, itemLinkHooked = false }

-- Native WoW UI objects can be userdata while still exposing Frame methods and
-- writable addon fields. Runtime gates therefore validate object capability,
-- not only the Lua table representation used by the test harness.
local function isFrameObject(value)
    local kind = type(value)
    return kind == "table" or kind == "userdata"
end

local function releaseEditFocus(...)
    local release = BG.BGNext and BG.BGNext.releaseEditFocus
    if type(release) == "function" then
        return release(...)
    end
    for index = 1, select("#", ...) do
        local edit = select(index, ...)
        if isFrameObject(edit) and type(edit.ClearFocus) == "function" then
            edit:ClearFocus()
        end
    end
end

-- Screen-relative viewport height: rows are bound into a fixed pool whose
-- visible count never exceeds what actually fits, so the queue window stays
-- on-screen at any UIParent height instead of growing to 40*26 + header.
local function availableViewport()
    if not isFrameObject(UIParent) or type(UIParent.GetHeight) ~= "function" then
        return nil
    end
    local height = UIParent:GetHeight()
    if type(height) ~= "number" or height <= 0 then return nil end
    return height
end

function M.windowLayout(viewportHeight, itemCount)
    viewportHeight = tonumber(viewportHeight) or 768
    itemCount = math.max(0, math.min(MAX_ROWS, math.floor(tonumber(itemCount) or 0)))
    local maxHeight = math.max(EMPTY_HEIGHT, viewportHeight - 100)
    local visibleRows = math.max(1, math.min(MAX_ROWS,
        math.floor((maxHeight - HEADER_HEIGHT - BOTTOM_PADDING) / ROW_HEIGHT)))
    local height = itemCount == 0 and EMPTY_HEIGHT
        or math.min(maxHeight, HEADER_HEIGHT + math.min(itemCount, visibleRows) * ROW_HEIGHT + BOTTOM_PADDING)
    return {
        width = WINDOW_WIDTH,
        height = height,
        emptyHeight = EMPTY_HEIGHT,
        visibleRows = visibleRows,
        headerHeight = HEADER_HEIGHT,
        footerHeight = BOTTOM_PADDING,
        rowHeight = ROW_HEIGHT,
    }
end

local function maxVisibleRows()
    local viewport = availableViewport()
    return M.windowLayout(viewport or 768, MAX_ROWS).visibleRows
end

local REASON_TEXT = {
    [Queue.REASON_NO_PERMISSION] = L["只有团长或物品分配者可以发起拍卖"],
    [Queue.REASON_COMBAT] = L["战斗状态下无法发起拍卖"],
    [Queue.REASON_INVALID_ITEM] = L["物品无效"],
    [Queue.REASON_PRICE_UNRESOLVED] = L["请手动输入起拍价"],
    [Queue.REASON_AUCTION_LIMIT] = L["同时拍卖已达上限（10个）"],
    [Queue.REASON_PENDING_START] = L["已有待确认的拍卖"],
    [Queue.REASON_SCOPE_CHANGED] = L["团队或表格已变更"],
    [Queue.REASON_PRICE_CHANGED] = L["起拍价已变更，请重新确认"],
    [Queue.REASON_QUEUE_FULL] = L["待拍队列已满（最多40项）"],
    [Queue.REASON_SCHEME_CHANGED] = L["起拍价方案已变更，请重新确认"],
    [Queue.REASON_FAMILY_CHANGED] = L["客户端版本已变更，请重新确认"],
}

local SOURCE_TEXT = {
    [Queue.SOURCE_OVERRIDE] = L["单件价"],
    [Queue.SOURCE_BASE] = L["基础价"],
    [Queue.SOURCE_MANUAL] = L["手动输入"],
}

local function storageRoot()
    return BG.BGNext and BG.BGNext.DB
end

local function featureEnabled()
    local settings = BG.BGNext and BG.BGNext.FeatureSettings
    if not settings then return true end
    if type(settings.isCurrentEnabled) == "function" then
        return settings.isCurrentEnabled("auction_queue", BG, storageRoot())
    end
    if type(settings.isEnabled) ~= "function" then return true end
    return settings.isEnabled(storageRoot(), "auction_queue", "wrath")
end

local function currentRaid()
    local raidId = BG.FB1
    return type(raidId) == "string" and raidId ~= "" and raidId or nil
end

-- Resolves one item's price + source from the active leader scheme. Returns
-- { price, source } or nil. Read-only; it never writes back to the scheme.
local function resolvePrice(itemId)
    local root = storageRoot()
    local family = PreSend.clientFamily()
    local raidId = currentRaid()
    if type(root) ~= "table" or type(family) ~= "string" or raidId == nil or not Store then
        return nil
    end
    return Store.resolveLeaderPriceDetail(root, family, raidId, itemId)
end

function M.scopeKey()
    return PreSend.scopeKey()
end

-- Read-only price projection shared with the loot-window tooltip.
function M.previewPrice(itemId)
    local detail = resolvePrice(itemId)
    return detail and detail.price or nil
end

function M.ensureQueue()
    local key = M.scopeKey()
    if state.queue == nil or Queue.scopeChanged(state.queue, key) then
        state.queue = Queue.create(key)
    end
    return state.queue
end

function M.queue()
    return M.ensureQueue()
end

-- The single shared pre-send gate owns the authoritative answers to these
-- environment questions, so the queue runtime never drifts from the preset
-- direct-start path. Delegated, not re-implemented.
function M.isController()
    return PreSend.isController()
end

function M.inCombat()
    return PreSend.inCombat()
end

function M.auctionInProgress()
    return PreSend.auctionInProgress()
end

function M.gateContext()
    return {
        isController = M.isController(),
        inCombat = M.inCombat(),
        -- Other running auctions never block; only the concurrent ceiling does.
        -- A confirm always starts exactly one item.
        auctionLimitReached = PreSend.auctionLimitReached(1),
    }
end

function M.add(item)
    return Queue.add(M.ensureQueue(), item)
end

-- Parses an item id out of typed text, an "item:123" hyperlink, or a full item
-- link. Returns the numeric id or nil. Used by the drag/typed add path so only
-- a valid positive integer id can ever enter the queue.
function M.parseItemText(text)
    if type(text) ~= "string" then return nil end
    local id = text:match("item:(%d+)")
    if id then return tonumber(id) end
    id = text:match("^(%d+)$")
    if id then return tonumber(id) end
    return nil
end

function M.captureFocusedItemLink(link)
    local input = state.frame and state.frame.input
    if not isFrameObject(input) or type(input.HasFocus) ~= "function" or not input:HasFocus() then
        return false
    end
    if not M.parseItemText(link) or type(input.SetText) ~= "function" then return false end
    input:SetText(link)
    return true
end

local function installItemLinkHook()
    if state.itemLinkHooked then return true end
    if type(hooksecurefunc) ~= "function" or type(ChatEdit_InsertLink) ~= "function" then return false end
    hooksecurefunc("ChatEdit_InsertLink", function(link)
        M.captureFocusedItemLink(link)
    end)
    state.itemLinkHooked = true
    return true
end

function M.addFromText(text, quantity)
    local itemId = M.parseItemText(text)
    if not itemId then
        if type(BG.SendSystemMessage) == "function" then
            BG.SendSystemMessage(L["物品无效"])
        end
        return nil
    end
    local link = "item:" .. itemId
    local id, reason = M.add({ itemId = itemId, link = link, quantity = quantity })
    if id == nil then
        local text = M.reasonText(reason)
        if text and type(BG.SendSystemMessage) == "function" then
            BG.SendSystemMessage(text)
        end
    end
    M.refreshUI()
    return id
end

function M.remove(id)
    return Queue.remove(M.ensureQueue(), id)
end

function M.move(id, delta)
    return Queue.move(M.ensureQueue(), id, delta)
end

function M.moveTo(id, index)
    return Queue.moveTo(M.ensureQueue(), id, index)
end

function M.setQuantity(id, quantity)
    return Queue.setQuantity(M.ensureQueue(), id, quantity)
end

function M.adjustQuantity(id, delta)
    return Queue.adjustQuantity(M.ensureQueue(), id, delta)
end

function M.setPrice(id, price)
    return Queue.setPrice(M.ensureQueue(), id, price)
end

function M.clear()
    if state.queue then Queue.clear(state.queue) end
end

function M.requestClear()
    if not state.queue or Queue.size(state.queue) == 0 then return false, "empty" end
    if type(StaticPopupDialogs) ~= "table" or type(StaticPopup_Show) ~= "function" then
        return false, "ui-unavailable"
    end
    if not StaticPopupDialogs["BGNextAuctionQueueClear"] then
        StaticPopupDialogs["BGNextAuctionQueueClear"] = {
            text = L["确定清空待拍队列吗？\n关闭窗口不会清空队列。"],
            button1 = L["清空队列"],
            button2 = L["取消"],
            OnAccept = function()
                M.clear()
                M.refreshUI()
            end,
            timeout = 0,
            whileDead = true,
            hideOnEscape = true,
            showAlert = true,
        }
    end
    StaticPopup_Show("BGNextAuctionQueueClear")
    return true
end

function M.project()
    return Queue.project(M.ensureQueue(), resolvePrice)
end

function M.sourceText(source)
    return SOURCE_TEXT[source] or ""
end

function M.reasonText(reason)
    return REASON_TEXT[reason]
end

local function findRow(q, id)
    if type(id) ~= "number" then return nil end
    for _, candidate in ipairs(Queue.project(q, resolvePrice)) do
        if candidate.id == id then return candidate end
    end
    return nil
end

-- Re-resolves one queued item for the shared pre-send gate. The active scheme is
-- authoritative; a manual row (no scheme) falls back to its stored manual price.
-- Returns { price, source, activePresetId } or nil.
local function resolveApproval(q, id, itemId, raidId)
    if Store and type(Store.resolveLeaderApproval) == "function" then
        local root = storageRoot()
        local family = PreSend.clientFamily()
        local resolved = Store.resolveLeaderApproval(root, family, raidId, itemId)
        if resolved ~= nil and type(resolved.price) == "number" then
            return resolved
        end
    end
    local row = findRow(q, id)
    if type(row) == "table" and row.source == Queue.SOURCE_MANUAL and type(row.price) == "number" then
        return { price = row.price, source = Queue.SOURCE_MANUAL }
    end
    return nil
end

-- Re-runs the single shared pre-send gate against the approval snapshot captured
-- at confirm time. Returns nil when the send may proceed, or the blocking reason.
-- `pending` is the single in-flight confirm this button belongs to.
local function secondGate(pending)
    if type(pending) ~= "table" then return Queue.REASON_INVALID_ITEM end
    if state.pending ~= pending then return Queue.REASON_SCOPE_CHANGED end
    if pending.fired then return Queue.REASON_PENDING_START end
    local q = M.ensureQueue()
    return PreSend.gate(pending.approval, function(itemId, raidId)
        return resolveApproval(q, pending.id, itemId, raidId)
    end)
end

-- Arms the one-shot stale-pending timeout. A matching round-trip clears the
-- pending (and therefore the generation), so a late timer can never drop a
-- newer pending. On timeout the queued row is kept for a fresh confirm.
function M.armTimeout(pending)
    local gen = pending and pending.gen
    if type(BG.After) == "function" then
        BG.After(TIMEOUT_SECONDS, function()
            if state.pending and state.pending.gen == gen then
                state.pending = nil
                M.refreshUI()
            end
        end)
    end
end

local function installSecondGate(frame, pending)
    if not isFrameObject(frame) or not isFrameObject(frame.bt) then return end

    -- One item per confirmation: force the legacy quantity box to 1 and lock it
    -- so the existing start handler can never run its multi-send path.
    if isFrameObject(frame.Edit3) then
        if type(frame.Edit3.SetText) == "function" then frame.Edit3:SetText("1") end
        if type(frame.Edit3.SetEnabled) == "function" then frame.Edit3:SetEnabled(false) end
    end

    -- Bind the approved amount to the confirmation button's per-send money so the
    -- legacy handler (`self.money or BiaoGe.Auction.money`) can never fall back to
    -- a stale global preset. The saved preset is left untouched.
    local approved = type(pending.snapshot) == "table" and pending.snapshot.price or nil
    if approved ~= nil then
        frame.bt.money = approved
    end

    -- Show the approved amount in Edit2 without writing back to the saved preset
    -- (the legacy OnTextChanged stores whatever is typed into BiaoGe.Auction).
    if isFrameObject(frame.Edit2) and type(frame.Edit2.SetText) == "function" then
        local edit2 = frame.Edit2
        local onChanged
        if type(edit2.GetScript) == "function" then
            onChanged = edit2:GetScript("OnTextChanged")
            if type(edit2.SetScript) == "function" then
                edit2:SetScript("OnTextChanged", nil)
            end
        end
        edit2:SetText(tostring(approved))
        if onChanged and type(edit2.SetScript) == "function" then
            edit2:SetScript("OnTextChanged", onChanged)
        end
    end

    -- Authoritative pre-send gate. The legacy Start_OnClick invokes this before
    -- any side effect; every activation path (button click, Edit2 Enter,
    -- quick-price) funnels through Start_OnClick, so this single optional hook
    -- covers them all. Returning false/nil vetoes the send with no side effects.
    frame.bt.onPreSend = function()
        local reason = secondGate(pending)
        if reason then
            local text = M.reasonText(reason)
            if text and type(BG.SendSystemMessage) == "function" then
                BG.SendSystemMessage(text)
            end
            return false
        end
        -- Editing the price box after confirmation invalidates the approval;
        -- require a fresh confirm instead of silently sending a changed amount.
        if approved ~= nil and isFrameObject(frame.Edit2)
            and type(frame.Edit2.GetText) == "function" then
            local edited = tonumber(frame.Edit2:GetText())
            if edited ~= approved then
                local text = M.reasonText(Queue.REASON_PRICE_CHANGED)
                if text and type(BG.SendSystemMessage) == "function" then
                    BG.SendSystemMessage(text)
                end
                return false
            end
        end
        if isFrameObject(frame.Edit3) and type(frame.Edit3.SetText) == "function" then
            frame.Edit3:SetText("1")
        end
        pending.fired = true
        M.armTimeout(pending)
        return true
    end

    -- Causal auctionID capture. The legacy scheduled send closure hands the
    -- auctionID it just received to this callback, so the queue binds exactly its
    -- own send and never a foreign same-item sender racing in the BG.After(0)
    -- window. Other senders do not own this callback and cannot touch the pending.
    frame.bt.onAuctionSent = function(auctionID, itemID, money, link)
        if state.pending == pending and pending.fired then
            pending.auctionID = auctionID
        end
    end

    -- Cancelling (close or escape) keeps the row and frees the pending slot. A
    -- fired send keeps the pending so only its matching round-trip consumes it.
    if type(frame.HookScript) == "function" then
        frame:HookScript("OnHide", function()
            if state.pending == pending and not pending.fired then
                state.pending = nil
            end
        end)
    end
end

-- Installs the shared pre-send gate for a preset Alt+right-click direct start.
-- The Price wrapper already pre-filled the price box and recorded
-- `frame.bgnextDirectApproval`; it must NOT click on its own, because the queue
-- wrapper is the outermost layer and only here is the gate guaranteed to be
-- armed before the reused OnClick runs. We arm the gate, then invoke the real
-- Start_OnClick (the same closure every other entry path funnels through), so a
-- direct start can never bypass BG.SendStartAuctionMsg or the pre-send checks.
local function installDirectGate(frame)
    if not isFrameObject(frame) or not isFrameObject(frame.bt) then return end
    local approval = frame.bgnextDirectApproval
    if type(approval) ~= "table" then return end

    -- One item per direct start: force the legacy quantity box to 1 and lock it
    -- so the reused handler runs its single-send path.
    if isFrameObject(frame.Edit3) then
        if type(frame.Edit3.SetText) == "function" then frame.Edit3:SetText("1") end
        if type(frame.Edit3.SetEnabled) == "function" then frame.Edit3:SetEnabled(false) end
    end

    -- The gate only covers this one automatic click. `passed` records whether the
    -- click was allowed to send; anything else turns the window back into an
    -- ordinary manual window below.
    local passed = false
    frame.bt.onPreSend = function()
        local reason = PreSend.gate(approval, function(itemId, raidId)
            if Store and type(Store.resolveLeaderApproval) == "function" then
                return Store.resolveLeaderApproval(storageRoot(), PreSend.clientFamily(), raidId, itemId)
            end
            return nil
        end)
        if reason then
            local text = M.reasonText(reason)
            if text and type(BG.SendSystemMessage) == "function" then
                BG.SendSystemMessage(text)
            end
            return false
        end
        passed = true
        return true
    end

    frame.bgnextDirectApproval = nil
    if type(frame.bt.GetScript) == "function" then
        local click = frame.bt:GetScript("OnClick")
        if type(click) == "function" then
            click(frame.bt)
        end
    end

    if not passed then
        -- Refused (or never clicked): hand the window back to the leader as a
        -- plain manual window. No gate stays on the button, the button stops
        -- pinning the preset price (the ordinary starting-price box rules again),
        -- and the quantity box is editable unless the baseline locked it for a
        -- multi-item window.
        frame.bt.onPreSend = nil
        frame.bt.money = nil
        local items = frame.bt.items
        local multiItem = type(items) == "table" and #items > 1
        if not multiItem and isFrameObject(frame.Edit3) and type(frame.Edit3.SetEnabled) == "function" then
            frame.Edit3:SetEnabled(true)
        end
    end
end

-- Opens the existing confirm dialog for the queued row. Returns true only when
-- the dialog opened; the row is never removed here.
function M.confirm(id)
    local q = M.ensureQueue()
    local row = findRow(q, id)
    local ctx = M.gateContext()
    ctx.scopeChanged = Queue.scopeChanged(q, M.scopeKey())
    ctx.pendingStart = state.pending ~= nil
    local reason = Queue.gate(row, ctx)
    if reason then
        local text = M.reasonText(reason)
        if text and type(BG.SendSystemMessage) == "function" then
            BG.SendSystemMessage(text)
        end
        return false
    end

    local link = row.link or ("item:" .. row.itemId)
    local family = PreSend.clientFamily()
    local raidId = currentRaid()
    local approvalItem
    if Store and type(Store.resolveLeaderApproval) == "function" then
        local resolved = Store.resolveLeaderApproval(storageRoot(), family, raidId, row.itemId)
        if resolved ~= nil and type(resolved.price) == "number" then
            approvalItem = {
                itemId = row.itemId,
                raidId = raidId,
                price = resolved.price,
                source = resolved.source,
                activePresetId = resolved.activePresetId,
            }
        end
    end
    if approvalItem == nil then
        -- No scheme produced a price: snapshot the manual row so the shared gate
        -- can still re-validate its stored manual price at the actual send.
        approvalItem = {
            itemId = row.itemId,
            raidId = raidId,
            price = row.price,
            source = row.source,
        }
    end
    state.gen = state.gen + 1
    local pending = {
        id = row.id,
        itemId = row.itemId,
        snapshot = { price = row.price, source = row.source },
        approval = {
            clientFamily = family,
            scopeKey = M.scopeKey(),
            items = { approvalItem },
        },
        fired = false,
        gen = state.gen,
    }
    state.pending = pending

    -- Mark exactly this call so the StartAuction wrapper arms the queue gate only
    -- on the window this confirm creates, never on a manual window opened while a
    -- pending exists. The mark is cleared even if the start path throws.
    local previous = BG.StartAucitonFrame
    state.opening = pending
    local started, startError = pcall(BG.StartAuction, link, nil, nil, true)
    state.opening = nil
    if not started then
        if state.pending == pending then state.pending = nil end
        error(startError, 0)
    end
    if BG.StartAucitonFrame == previous then
        -- The existing start path refused to open (its own gate or no item);
        -- drop the pending so the row can be retried, and keep the row.
        state.pending = nil
        return false
    end
    return true
end

-- A locally created auction that matches the pending item consumes exactly one
-- queued quantity (removing the row at quantity one).
local function onLoopback(frame)
    local pending = state.pending
    if not pending then return end
    if not pending.fired or pending.auctionID == nil then return end
    if not isFrameObject(frame) or frame.auctionID ~= pending.auctionID then return end
    local q = M.ensureQueue()
    Queue.decrement(q, pending.id)
    state.pending = nil
    M.refreshUI()
end

-- --- Player-accessible UI ------------------------------------------------

local function bindRow(rowFrame, projected, slot)
    rowFrame.id = projected.id
    rowFrame.link = projected.link or ("item:" .. projected.itemId)
    rowFrame:SetPoint("TOPLEFT", state.frame, "TOPLEFT", 12, -(state.frame.headerHeight + (slot - 1) * ROW_HEIGHT))
    if rowFrame.name then
        rowFrame.name:SetText(projected.link or tostring(projected.itemId))
    end
    if rowFrame.count then
        rowFrame.count:SetText("x" .. projected.quantity)
    end
    local manual = projected.source == Queue.SOURCE_MANUAL
    if rowFrame.price then
        if manual then
            rowFrame.price:Hide()
        else
            rowFrame.price:Show()
            rowFrame.price:SetText(tostring(projected.price or "") .. "G · " .. M.sourceText(projected.source))
        end
    end
    if rowFrame.priceEdit then
        if manual then
            rowFrame.priceEdit:Show()
            rowFrame.priceEdit:SetText(projected.price ~= nil and tostring(projected.price) or "")
        else
            rowFrame.priceEdit:Hide()
        end
    end
end

function M.refreshUI()
    local frame = state.frame
    if not frame or type(frame.rows) ~= "table" then return end
    local rows = M.project()
    local maxVisible = frame.maxVisible or MAX_ROWS
    local offset = frame.scrollOffset or 0
    local maxOffset = math.max(0, #rows - maxVisible)
    if offset > maxOffset then offset = maxOffset end
    if offset < 0 then offset = 0 end
    frame.scrollOffset = offset
    if frame.countText then frame.countText:SetText(tostring(#rows) .. " / " .. tostring(MAX_ROWS)) end
    if frame.emptyText then frame.emptyText:SetShown(#rows == 0) end
    for slot = 1, maxVisible do
        local rowFrame = frame.rows[slot]
        if not rowFrame then break end
        local projected = rows[offset + slot]
        if projected then
            bindRow(rowFrame, projected, slot)
            rowFrame:Show()
        else
            rowFrame:Hide()
        end
    end
    if type(frame.SetHeight) == "function" then
        frame:SetHeight(M.windowLayout(availableViewport() or 768, #rows).height)
    end
end

-- Clamps the scroll offset into [0, #rows - maxVisible] and rebinds the pool so
-- the offset stays legal after clear/delete/reorder/price edits change row count.
function M.scrollBy(delta)
    local frame = state.frame
    if not frame then return end
    frame.scrollOffset = (frame.scrollOffset or 0) + (delta or 0)
    M.refreshUI()
end

function M.scrollToTop()
    if state.frame then
        state.frame.scrollOffset = 0
        M.refreshUI()
    end
end

function M.scrollToBottom()
    local frame = state.frame
    if not frame then return end
    local rows = M.project()
    local maxOffset = math.max(0, #rows - (frame.maxVisible or 0))
    frame.scrollOffset = maxOffset
    M.refreshUI()
end

local function createRow(parent)
    local row = CreateFrame("Button", nil, parent, "BackdropTemplate")
    row:SetSize(WINDOW_WIDTH - 24, ROW_HEIGHT - 4)
    row:SetBackdrop({ bgFile = "Interface/ChatFrame/ChatFrameBackground" })
    row:SetBackdropColor(0.04, 0.11, 0.17, 0.88)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.name:SetPoint("TOPLEFT", 8, -6)
    row.name:SetWidth(188)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.count = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.count:SetPoint("BOTTOMLEFT", 8, 5)
    row.price = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.price:SetPoint("BOTTOMLEFT", row.count, "BOTTOMRIGHT", 8, 0)
    row.price:SetWidth(130)
    row.price:SetJustifyH("LEFT")
    row.price:SetWordWrap(false)
    row.priceEdit = CreateFrame("EditBox", nil, row)
    row.priceEdit:SetSize(82, 18)
    row.priceEdit:SetPoint("BOTTOMLEFT", row.count, "BOTTOMRIGHT", 8, -1)
    row.priceEdit:SetAutoFocus(false)
    row.priceEdit:Hide()
    -- Preview only (no-ops in classic): flat panel row, hairline, hover wash,
    -- primary item name over secondary quantity and price.
    local Style = BG.BGNext and BG.BGNext.UIStyle
    if Style and Style.applyPanel and Style.applyRow then
        Style.applyPanel(row, { surface = "panel", alpha = 1, lite = true })
        Style.applyRow(row)
        Style.applyInk(row.name, { role = "body", color = "text" })
        Style.applyInk(row.count, { role = "table", color = "textDim" })
        Style.applyInk(row.price, { role = "table", color = "textDim" })
    end

    row.minus = BG.CreateButton(row)
    row.minus:SetSize(24, 22)
    row.minus:SetPoint("RIGHT", row, "RIGHT", -164, 0)
    row.minus:SetText("-")
    row.plus = BG.CreateButton(row)
    row.plus:SetSize(24, 22)
    row.plus:SetPoint("LEFT", row.minus, "RIGHT", 4, 0)
    row.plus:SetText("+")

    row.up = BG.CreateButton(row)
    row.up:SetSize(24, 22)
    row.up:SetPoint("LEFT", row.plus, "RIGHT", 8, 0)
    row.up:SetText("↑")
    row.down = BG.CreateButton(row)
    row.down:SetSize(24, 22)
    row.down:SetPoint("LEFT", row.up, "RIGHT", 4, 0)
    row.down:SetText("↓")
    row.remove = BG.CreateButton(row)
    row.remove:SetSize(54, 22)
    row.remove:SetPoint("LEFT", row.down, "RIGHT", 8, 0)
    row.remove:SetText(L["移除"])

    row:SetScript("OnEnter", function(self)
        if self.link and type(GameTooltip) == "table" and type(GameTooltip.SetOwner) == "function" then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if type(GameTooltip.SetHyperlink) == "function" then GameTooltip:SetHyperlink(self.link) end
            GameTooltip:Show()
        end
    end)
    row:SetScript("OnLeave", function()
        if type(GameTooltip) == "table" and type(GameTooltip.Hide) == "function" then GameTooltip:Hide() end
    end)
    row:SetScript("OnClick", function(self)
        if self.id then M.confirm(self.id) end
    end)

    row.minus:SetScript("OnClick", function(self)
        local id = self:GetParent().id
        M.adjustQuantity(id, -1)
        M.refreshUI()
    end)
    row.plus:SetScript("OnClick", function(self)
        local id = self:GetParent().id
        M.adjustQuantity(id, 1)
        M.refreshUI()
    end)
    row.up:SetScript("OnClick", function(self)
        local id = self:GetParent().id
        M.move(id, -1)
        M.refreshUI()
    end)
    row.down:SetScript("OnClick", function(self)
        local id = self:GetParent().id
        M.move(id, 1)
        M.refreshUI()
    end)
    row.remove:SetScript("OnClick", function(self)
        local id = self:GetParent().id
        M.remove(id)
        M.refreshUI()
    end)
    row.priceEdit:SetScript("OnEditFocusLost", function(self)
        local parent = self:GetParent()
        if parent and parent.id then
            local value = tonumber(self:GetText())
            if value then M.setPrice(parent.id, value) else M.setPrice(parent.id, nil) end
            M.refreshUI()
        end
    end)
    row.priceEdit:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    if Style and Style.keepRowHover then
        Style.keepRowHover(row, { row.minus, row.plus, row.up, row.down, row.remove, row.priceEdit })
    end
    return row
end

function M.openFrame()
    if not featureEnabled() then return nil, "feature-disabled" end
    local frame = state.frame
    if not frame then
        if type(BG.CreateMainFrame) ~= "function" then return nil end
        frame = BG.CreateMainFrame()
        local layout = M.windowLayout(availableViewport() or 768, 0)
        frame:SetSize(layout.width, layout.height)
        frame:SetPoint("CENTER")
        frame:SetFrameStrata("DIALOG")
        frame:SetClampedToScreen(true)
        frame.title = frame.titleText or frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        frame.title:SetText(L["待拍队列"])
        frame.closeButton = frame.CloseButton
        frame.countText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        frame.countText:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -6)
        frame.countText:SetTextColor(0.55, 0.65, 0.73)
        local Style = BG.BGNext.UIStyle
        if Style and Style.applyTitleBand then
            Style.applyPanel(frame, {surface="window", cover={frame.Bg}})
            Style.applyTitleBand(frame, {titleBg=frame.titleBg, title=frame.titleText, closeButton=frame.CloseButton})
            Style.applyLabel(frame.countText, {color="textDim", role="caption"})
        end

        frame.input = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
        frame.input:SetSize(300, 24)
        frame.input:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -34)
        frame.input:SetAutoFocus(false)
        frame.input:SetScript("OnEnterPressed", function(self)
            M.addFromText(self:GetText())
            self:SetText("")
        end)
        frame.input:SetScript("OnEnter", function(self)
            if not GameTooltip then return end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT", 0, 0)
            GameTooltip:ClearLines()
            tipLine("body", L["点击输入框后 Shift+点击背包中的装备；也可粘贴物品链接或输入物品ID。"], true, 1, 1, 1)
            GameTooltip:Show()
        end)
        frame.input:SetScript("OnLeave", function()
            if GameTooltip then GameTooltip:Hide() end
        end)
        installItemLinkHook()
        if Style and Style.applyInput then Style.applyInput(frame.input) end

        frame.addButton = BG.CreateButton(frame)
        frame.addButton:SetSize(76, 24)
        frame.addButton:SetPoint("LEFT", frame.input, "RIGHT", 8, 0)
        frame.addButton:SetText(L["添加"])
        frame.addButton:SetScript("OnClick", function()
            M.addFromText(frame.input:GetText())
            frame.input:SetText("")
        end)

        frame.clearButton = BG.CreateButton(frame)
        frame.clearButton:SetSize(86, 24)
        frame.clearButton:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 10)
        frame.clearButton:SetText(L["清空队列"])
        frame.clearButton:SetScript("OnClick", function() M.requestClear() end)
        local style = BG.BGNext and BG.BGNext.UIStyle
        if style and type(style.registerButton) == "function" and type(style.setButtonState) == "function" then
            style.registerButton(frame.clearButton)
            style.setButtonState(frame.clearButton, "danger", 1)
        end

        frame.scrollUp = BG.CreateButton(frame)
        frame.scrollUp:SetSize(24, 24)
        frame.scrollUp:SetPoint("RIGHT", frame.clearButton, "LEFT", -12, 0)
        frame.scrollUp:SetText("↑")
        frame.scrollUp:SetScript("OnClick", function() M.scrollBy(-1) end)

        frame.scrollDown = BG.CreateButton(frame)
        frame.scrollDown:SetSize(24, 24)
        frame.scrollDown:SetPoint("RIGHT", frame.scrollUp, "LEFT", -2, 0)
        frame.scrollDown:SetText("↓")
        frame.scrollDown:SetScript("OnClick", function() M.scrollBy(1) end)

        frame:EnableMouseWheel(true)
        frame:SetScript("OnMouseWheel", function(self, delta) M.scrollBy(-delta) end)

        frame.rows = {}
        for i = 1, MAX_ROWS do
            local row = createRow(frame)
            row:Hide()
            frame.rows[i] = row
        end
        if type(frame.HookScript) == "function" then
            frame:HookScript("OnHide", function(self)
                releaseEditFocus(self.input)
                for _, row in ipairs(self.rows or {}) do
                    releaseEditFocus(row.priceEdit)
                end
            end)
        end
        frame.headerHeight = HEADER_HEIGHT
        frame.maxVisible = maxVisibleRows()
        frame.scrollOffset = 0
        frame.emptyText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        frame.emptyText:SetPoint("CENTER", frame, "CENTER", 0, -8)
        frame.emptyText:SetText(L["暂无待拍装备\n可粘贴装备链接，或从拾取窗口加入。"])
        frame.emptyText:SetTextColor(0.55, 0.65, 0.73)
        if Style and Style.applyInk then Style.applyInk(frame.emptyText, { role = "body", color = "textMuted" }) end
        frame.hintText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        frame.hintText:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 12, 15)
        frame.hintText:SetText(L["点击装备确认价格并开拍"])
        frame.hintText:SetTextColor(0.55, 0.65, 0.73)
        if Style and Style.applyInk then Style.applyInk(frame.hintText, { role = "caption", color = "textMuted" }) end
        state.frame = frame
    end
    frame:Show()
    M.refreshUI()
    return frame
end

function M.toggle()
    if not featureEnabled() then
        if state.frame then state.frame:Hide() end
        if type(BG.SendSystemMessage) == "function" then BG.SendSystemMessage(L["待拍队列已在功能管理中关闭。"] ) end
        return false, "feature-disabled"
    end
    if state.frame and state.frame:IsShown() then
        state.frame:Hide()
    else
        M.openFrame()
    end
end

local entryButton = nil
local function layoutEntry(button, mainFrame)
    if type(button.ClearAllPoints) == "function" then button:ClearAllPoints() end
    local anchor = BG.ButtonCurrentTradeRecord or BG.ButtonRoleOverview
    if anchor then
        button:SetPoint("RIGHT", anchor, "LEFT", -8, 0)
    else
        button:SetPoint("BOTTOMRIGHT", mainFrame, "BOTTOMRIGHT", -10, 8)
    end
end

function M.installEntry(mainFrame)
    if entryButton then
        layoutEntry(entryButton, mainFrame)
        if type(entryButton.SetShown) == "function" then entryButton:SetShown(featureEnabled())
        elseif featureEnabled() then entryButton:Show() else entryButton:Hide() end
        return entryButton
    end
    if type(mainFrame) ~= "table" or type(CreateFrame) ~= "function" or type(BG.CreateButton) ~= "function" then
        return nil
    end
    local button = BG.CreateButton(mainFrame)
    button:SetSize(100, 20)
    layoutEntry(button, mainFrame)
    button:SetText(L["待拍队列"])
    button:SetScript("OnClick", function()
        if type(BG.PlaySound) == "function" then BG.PlaySound(1) end
        M.toggle()
    end)
    entryButton = button
    BG.ButtonAuctionQueue = button
    if not featureEnabled() then button:Hide() end
    return button
end

function M.refreshFeatureState()
    local enabled = featureEnabled()
    if entryButton then
        if type(entryButton.SetShown) == "function" then entryButton:SetShown(enabled)
        elseif enabled then entryButton:Show() else entryButton:Hide() end
    end
    if not enabled and state.frame then state.frame:Hide() end
    return enabled
end

-- --- Lifecycle -----------------------------------------------------------

function M.onRosterUpdate()
    if type(IsInRaid) == "function" and not IsInRaid(1) then
        M.clear()
        state.pending = nil
        M.refreshUI()
        return
    end
    if state.queue and Queue.size(state.queue) > 0 then
        local key = M.scopeKey()
        if Queue.scopeChanged(state.queue, key) then
            M.clear()
            state.pending = nil
            M.refreshUI()
        end
    end
end

function M.onLeavingWorld()
    M.clear()
    state.pending = nil
    M.refreshUI()
end

function M.state()
    return {
        queueSize = state.queue and Queue.size(state.queue) or 0,
        scopeKey = state.queue and state.queue.scopeKey or nil,
        hasPending = state.pending ~= nil,
        pendingFired = state.pending and state.pending.fired or false,
        pendingItemId = state.pending and state.pending.itemId or nil,
        pendingAuctionID = state.pending and state.pending.auctionID or nil,
        frameShown = state.frame and state.frame:IsShown() and true or false,
    }
end

local installed = false
BG.Init(function()
    if installed then return end
    installed = true

    if type(BG.StartAuction) == "function" then
        local originalStart = BG.StartAuction
        BG.StartAuction = function(...)
            local previous = BG.StartAucitonFrame
            local result = originalStart(...)
            if BG.StartAucitonFrame ~= previous then
                local frame = BG.StartAucitonFrame
                if state.pending ~= nil and state.opening == state.pending then
                    -- The window M.confirm itself is opening.
                    installSecondGate(frame, state.pending)
                elseif type(frame.bgnextDirectApproval) == "table" then
                    installDirectGate(frame)
                end
            end
            return result
        end
    end

    if type(BG.HookCreateAuction) == "function" then
        local originalHook = BG.HookCreateAuction
        BG.HookCreateAuction = function(frame)
            if originalHook then originalHook(frame) end
            onLoopback(frame)
        end
    end

    if type(BG.ClearBiaoGe) == "function" then
        local originalClear = BG.ClearBiaoGe
        BG.ClearBiaoGe = function(_type, FB, ...)
            if FB == BG.FB1 then
                M.clear()
                state.pending = nil
                M.refreshUI()
            end
            return originalClear(_type, FB, ...)
        end
    end

    if type(BG.RegisterEvent) == "function" then
        BG.RegisterEvent("GROUP_ROSTER_UPDATE", function() M.onRosterUpdate() end)
        BG.RegisterEvent("PLAYER_LEAVING_WORLD", function() M.onLeavingWorld() end)
    end
end)

BG.Init2(function()
    if type(SlashCmdList) == "table" and type(_G) == "table" then
        SlashCmdList["BGNQUEUE"] = function() M.toggle() end
        _G.SLASH_BGNQUEUE1 = "/bgnqueue"
        _G.SLASH_BGNQUEUE2 = "/bgnq"
    end
    if type(BG.MainFrame) == "table" then
        M.installEntry(BG.MainFrame)
    end
end)

BG.BGNext.AuctionQueueRuntime = M
return M
