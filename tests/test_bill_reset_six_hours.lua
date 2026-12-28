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
    test.eq(P.needsReset({}, {'A'}, 'R', 100), true, 'untimed old bill asks instead of silently keeping forever')
    for _, value in ipairs({0, -1, 200, 'bad', math.huge, 0/0}) do
        test.eq(P.needsReset({lastAccountingAt=value,raidRoster={time=value}}, {'A'}, 'R', 100), true,
            'invalid or future time never prevents untimed prompt')
    end
    local untimed = {raidRoster={realm='R',roster={'A'}}}
    test.eq(P.needsReset(untimed, {'A'}, 'R', 100), true, 'same old roster without time still asks')
    P.keep(untimed, {'A'}, 'R', 100)
    test.eq(untimed.resetPromptKeptAt, 100, 'keep records actual answer time')
    test.eq(P.needsReset(untimed, {'A'}, 'R', 101), false, 'untimed reason consumed by keep')
    test.eq(P.needsReset(untimed, {'A'}, 'R', 21701), true, 'kept untimed bill returns to normal six hour rule')
    P.mute(untimed, {'A','B','C','D','E'}, 'R', 100)
    test.eq(P.needsReset(untimed, {'A','B','C','X','Y'}, 'R', 21701), false, 'muted team suppresses even after six hours at sixty percent overlap')
    P = dofile('Core/BGNext/BillResetPrompt.lua')
    test.eq(P.needsReset(untimed, {'A','B','C','D','E'}, 'R', 21702), false, 'mute survives module reload')
    test.eq(P.needsReset(untimed, {'A','B','X','Y','Z'}, 'R', 21703), true, 'different team restores reminder')
    test.eq(untimed.resetPromptMuted, nil, 'different team removes mute')
    P.mute(untimed, {'A'}, 'R', 100)
    test.eq(P.needsReset(untimed, {'A'}, 'R', 100 + P.MAX_AGE), true, 'mute never exceeds seven days')
    P.mute(untimed, {'A'}, 'R', 100)
    P.keep(untimed, {'A'}, 'R', 200)
    test.eq(untimed.resetPromptMuted, nil, 'ordinary keep does not inherit mute')
    test.eq(P.needsReset({}, {'A'}, 'R', 201), true, 'another table is independent')
    P.mute(untimed, {'A'}, 'R', 100)
    untimed.raidRoster = nil
    test.eq(P.needsReset(untimed, {'A'}, 'R', 21701), true, 'missing roster cannot make mute permanent')
    test.eq(untimed.resetPromptMuted, nil, 'unknown roster removes mute')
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
