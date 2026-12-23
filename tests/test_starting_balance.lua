return function(test)
    local old = BG
    BG = { BGNext = {} }
    local M = dofile("Core/BGNext/StartingBalance.lua")
    local root = {}
    local c = { fb = "MC", id = 409, diff = 14, player = "Owner", realm = "Realm" }
    local p = M.offer(root, c, 1234567, 1000, "entry")
    test.eq(p.money, 1234567, "candidate retains copper")
    test.eq(root.startingBalance.confirmed, nil, "sampling never confirms")
    test.eq(M.offer(root, c, 999, 1001, "entry").id, p.id, "events never replace pending sample")
    test.eq(root.startingBalance.pending.at, 1000, "real sample time remains fixed")
    test.eq(M.confirm(root, p.id, 1002), true, "separate confirmation")
    test.eq(root.startingBalance.pending, nil, "confirmed candidate consumed")
    local q = M.offer(root, c, 222, 1002, "entry")
    test.eq(q.id > p.id, true, "same-second activities use independent sequence")
    test.eq(root.startingBalance.confirmed.money, 1234567, "D1 keeps old until confirmed")
    test.eq(M.confirm(root, p.id, 1003), false, "stale confirmation cannot accept new sample")
    test.eq(M.confirm(root, q.id, 1003), true, "new activity confirmed")
    test.eq(root.startingBalance.confirmed.money, 222, "D1 replaces old value")
    test.eq(root.startingBalance.confirmed.previous, nil, "no archive")
    M.offer(root, c, 333, 1004, "entry")
    root.startingBalance.pending.roster = { "must not survive" }
    M.prune(root, 1005)
    test.eq(root.startingBalance.pending.roster, nil, "reload whitelist")
    M.prune(root, 1003 + M.MAX_AGE)
    test.eq(root.startingBalance.confirmed, nil, "expiry based on sample, never extended by reads")
    M.clear(root)
    test.eq(root.startingBalance, nil, "manual clear leaves no archive")
    for _, money in ipairs({ -1, math.huge, 0.5, "0" }) do
        test.eq(M.offer(root, c, money, 2000, "entry"), nil, "invalid read never writes zero")
    end
    test.eq(M.offer(root, c, nil, 2000, "entry"), nil, "missing read remains unrecorded")
    local zero = M.offer(root, c, 0, 2000, "entry")
    test.eq(zero.money, 0, "actual zero balance is valid")
    local DL = dofile("Core/BGNext/DataLifecycle.lua")
    local clock = GetServerTime
    GetServerTime = function() return 2000 + M.MAX_AGE end
    DL.ensureRoot({ BGNext = root })
    test.eq(root.startingBalance, nil, "load applies independent seven-day limit")
    GetServerTime = clock
    BG = old
end
