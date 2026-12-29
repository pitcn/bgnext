BG = BG or {}
BG.BGNext = BG.BGNext or {}

-- Transient, single-flight state for the batch-mail flow. This Module owns
-- no SavedVariables: it only freezes recipients and copper amounts between
-- one SendMail call and its confirmed client result.
local M = {}

function M.new()
    local pending
    local blocked
    local tracker = {}

    function tracker:begin(values)
        values = type(values) == "table" and values or {}
        if pending or blocked then return nil end
        local snapshot = {
            fullName = values.fullName,
            name = values.name,
            colorName = values.colorName,
            money = tonumber(values.money),
            balance = values.balance,
        }
        pending = snapshot
        return snapshot
    end

    function tracker:confirming()
        if not pending then return end
        pending.dialog = true
        pending.receipt = nil
    end

    function tracker:isConfirming()
        return pending and pending.dialog
    end

    function tracker:dialogClosed()
        if pending then pending.dialog = nil end
    end

    -- These events carry no recipient or request ID. A fresh debit is a
    -- corroborating signal only, never a substitute for the send receipt.
    function tracker:takeResult(balance)
        if not pending or pending.dialog or not pending.receipt then return nil end
        if pending.balance then
            -- Gold-only mail: allow waived postage or the same 30 copper
            -- reserved by the queue. Other changes require reconciliation.
            local debit = balance and pending.balance - balance
            if debit ~= pending.money and debit ~= pending.money + 30 then return nil end
        end
        local snapshot = pending
        pending = nil
        return snapshot
    end

    function tracker:consume(message, successMessage, balance)
        if not successMessage or message ~= successMessage or not pending or pending.dialog then return nil end
        pending.receipt = true
        return self:takeResult(balance)
    end

    function tracker:isPending()
        return pending ~= nil
    end

    function tracker:clear()
        pending = nil
    end

    -- An uncertain payment must never be retried or confused with a late
    -- result. This lock lasts until reload; clearing the queue cannot reset it.
    function tracker:abort(reason)
        blocked = reason or "interrupted"
        pending = nil
    end

    function tracker:isBlocked()
        return blocked ~= nil
    end

    return tracker
end

BG.BGNext.MailSendAttempt = M
return M
