return function(test)
    local oldBG = BG
    BG = { BGNext = {} }
    local P = dofile("Core/BGNext/BillResetPrompt.lua")
    local root = {}
    local one = P.scope(root, 1, 14, 1000)
    one.answered = true
    test.eq(P.scope(root, 1, 14, 1001).answered, true, "same scope keeps answer")
    test.eq(P.scope(root, 2, 14, 1001).answered, nil, "combined table other range is separate")
    test.eq(P.scope(root, 1, 14, 1002).answered, true, "returning to first range preserves answer")
    test.eq(P.scope(root, 1, 15, 1002).answered, nil, "difficulty baseline isolated")
    P.newBill(root)
    test.eq(root.billResetGeneration, 1, "full clear increments stable generation")
    test.eq(P.scope(root, 1, 14, 1003).answered, nil, "new bill forgets answers")
    P.scope(root, 1, 14, 1004).answered = true
    test.eq(P.scope(root, 1, 14, 1003 + P.MAX_AGE).answered, nil, "seven day expiry")
    for i = 1, 64 do P.scope(root, i, 14, 1003 + P.MAX_AGE) end
    test.eq(P.scope(root, 999, 14, 1003 + P.MAX_AGE), nil, "bounded scope set fails closed")
    root = { billResetPrompt = { fb = "X", billStamp = 0, at = 1 } }
    P.prune(root, 1 + P.MAX_AGE)
    test.eq(root.billResetPrompt, nil, "old scalar marker expires")
    -- DataLifecycle.ensureRoot validates the persisted marker.
    local oldGetServerTime = GetServerTime
    GetServerTime = function() return 100000 end
    local DL = dofile("Core/BGNext/DataLifecycle.lua")
    local function marker(extra)
        local m = { fb = "HSforever", billStamp = 5, newTeamAsked = true, resetAskedKey = "1@5@none", at = 99000 }
        for k, v in pairs(extra or {}) do m[k] = v end
        return m
    end
    local saved = { BGNext = { billResetPrompt = marker({ name = "Player Name", guid = "Player-1-A", roster = { "x" } }) } }
    local r = DL.ensureRoot(saved)
    test.eq(r.billResetPrompt.fb, "HSforever", "valid marker is kept")
    test.eq(r.billResetPrompt.name, nil, "foreign name field is stripped")
    test.eq(r.billResetPrompt.guid, nil, "foreign guid field is stripped")
    test.eq(r.billResetPrompt.roster, nil, "foreign roster field is stripped")
    test.eq(DL.ensureRoot({ BGNext = { billResetPrompt = marker({ at = 100000 - 7 * 86400 }) } }).billResetPrompt, nil,
        "seven-day-old marker is pruned")
    test.eq(DL.ensureRoot({ BGNext = { billResetPrompt = marker({ fb = 3 }) } }).billResetPrompt, nil,
        "marker with a bad table id is dropped")
    test.eq(DL.ensureRoot({ BGNext = { billResetPrompt = "junk" } }).billResetPrompt, nil, "non-table marker is dropped")
    test.eq(DL.ensureRoot({ BGNext = { billResetPrompt = marker({ resetAskedKey = { 1 } }) } }).billResetPrompt.resetAskedKey,
        nil, "non-string reset key is dropped")
    test.eq(DL.ensureRoot({ BGNext = {} }).billResetPrompt, nil, "absent marker stays absent")
    local savedActivity = { generation = 2, at = 99000, scopes = {
        ["409:14"] = { answered = true, lockout = 77, name = "forbidden" },
        ["bad"] = { answered = true },
    }, roster = { "forbidden" } }
    local cleaned = DL.ensureRoot({ BGNext = { billResetGeneration = 2, billResetActivity = savedActivity } })
    test.eq(cleaned.billResetActivity.scopes["409:14"].answered, true, "reload preserves merged answer")
    test.eq(cleaned.billResetActivity.scopes["409:14"].lockout, 77, "reload preserves numeric baseline")
    test.eq(cleaned.billResetActivity.scopes["409:14"].name, nil, "scope whitelist strips identities")
    test.eq(cleaned.billResetActivity.scopes.bad, nil, "non numeric scope rejected")
    test.eq(cleaned.billResetActivity.roster, nil, "activity whitelist strips roster")
    savedActivity.at = 100000 - P.MAX_AGE
    test.eq(DL.ensureRoot({ BGNext = { billResetGeneration = 2, billResetActivity = savedActivity } }).billResetActivity, nil, "activity expires in seven days")
    GetServerTime = oldGetServerTime

    BG = oldBG
end
