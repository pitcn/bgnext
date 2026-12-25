return function(test)
    local old = BG
    BG = { BGNext = {} }
    local P = dofile('Core/BGNext/BillResetPrompt.lua')
    local bill = { lastAccountingAt = 100, raidRoster = { time = 100, realm = 'R', roster = {'A','B','C','D','E'} } }
    test.eq(P.needsReset(bill, {'A','B','C','D','E'}, 'R', 21701), true, 'over six hours asks without lockout')
    test.eq(P.needsReset(bill, {'A','B','C','D','E'}, 'R', 21700), false, 'exactly six hours is not over')
    test.eq(P.needsReset(bill, {'A','B','C','X','Y'}, 'R', 200), false, 'exactly forty percent keeps')
    test.eq(P.needsReset(bill, {'A','B','X','Y','Z'}, 'R', 200), true, 'over forty percent asks without leave')
    P.keep(bill, {'A','B','X','Y','Z'}, 'R', 200)
    test.eq(P.needsReset(bill, {'A','B','X','Y','Z'}, 'R', 201), false, 'keep survives a new module load')
    P = dofile('Core/BGNext/BillResetPrompt.lua')
    test.eq(P.needsReset(bill, {'A','B','X','Y','Z'}, 'R', 201), false, 'reload preserves current team answer')
    test.eq(P.needsReset(bill, {'A','B','X','Y','Z'}, 'R', 21801), true, 'six more idle hours renews question')
    test.eq(P.needsReset({raidRoster={time=100,realm='R',roster={'A'}}}, {'A'}, 'R', 21701), true, 'old bills fall back to roster time')
    test.eq(P.needsReset({}, {'A'}, 'R', 100), false, 'unknown old timestamps do not fabricate age')
    P.record(bill, 'jine', '250', '250', 300)
    test.eq(bill.lastAccountingAt, 100, 'unchanged presentation is not bookkeeping')
    P.record(bill, 'jine', '250', '500', 300)
    test.eq(bill.lastAccountingAt, 300, 'amount edits update timestamp')
    P.record(bill, 'zhuangbei', '', 'item:100', 400)
    test.eq(bill.lastAccountingAt, 400, 'equipment edits update timestamp')
    P.record(bill, 'zhuangbei', 'item:100', '', 500)
    test.eq(bill.lastAccountingAt, 400, 'clearing does not refresh bookkeeping')
    BG = old
end
