BG = BG or {}
BG.BGNext = BG.BGNext or {}

-- Transient, single-flight state for the batch-mail flow. This Module owns
-- no SavedVariables: it only freezes recipients and copper amounts between
-- one SendMail call and its confirmed client result.
local M = {}
local MAX_POSTAGE_COPPER = 100 -- one silver, including discounted or waived postage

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
        pending.requiresDebit = true
        pending.dialog = true
    end

    function tracker:isConfirming()
        return pending and pending.dialog
    end

    function tracker:dialogClosed()
        if pending then pending.dialog = nil end
    end

    -- These events carry no recipient or request ID. A fresh debit is a
    -- corroborating signal only, never a substitute for the send receipt.
    function tracker:takeResult(readBalance)
        if not pending or pending.dialog or not pending.receipt then return nil end
        if pending.requiresDebit then
            local balance = readBalance and readBalance()
            if not pending.balance or not balance then return nil end
            local postage = pending.balance - balance - pending.money
            if not (postage >= 0 and postage <= MAX_POSTAGE_COPPER) then return nil end
        end
        local snapshot = pending
        pending = nil
        return snapshot
    end

    function tracker:consume(message, successMessage, readBalance)
        if not successMessage or message ~= successMessage or not pending then return nil end
        -- Acceptance may deliver the receipt before the close callback.
        pending.receipt = true
        return self:takeResult(readBalance)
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
