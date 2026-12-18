return function(test)
    local old = BG
    BG = { BGNext = {} }
    local P = dofile("Core/BGNext/BillResetPrompt.lua")
    local c = { forever = true, enabled = true, fb = "MC", hasContent = true,
        billStamp = 0, reset = { instanceID = 409, locked = false } }
    test.eq(P.shouldAsk(c, nil), nil, "no lockout is not evidence of reset")
    BG = old
end
