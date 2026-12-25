-- Exercise real registration blocks and their display call sites in isolated
-- environments. Full-module/event coverage also lives in auto_clear_popup and
-- auction_start_hook; the full-game probe checks startup ordering as a whole.
return function(T)
    local function read(path)
        local f = assert(io.open('Core/Module/' .. path .. '.lua', 'rb'))
        local s = f:read('*a'):gsub('\r\n', '\n'); f:close(); return s
    end
    local function run(code, env)
        local fn = assert(loadstring(code)); setfenv(fn, env); return fn()
    end
    local cases = {
        {'Trade', 'BiaoGeClearAllQianKuan', 'EnsureClearAllQianKuan', '"BiaoGeClearAllQianKuan"', '是', '否', 3},
        {'Trade', 'BiaoGeTradeOverpayWarning', 'EnsureTradeOverpayWarning', '"BiaoGeTradeOverpayWarning"', '知道了', nil, 2},
        {'AuctionLog', 'BiaoGe_ReAuctionRequest', 'EnsureReAuctionRequest', 'name', '重拍', 'CANCEL', 1},
        {'AuctionLog', 'BiaoGe_RemindAuctionRequest', 'EnsureRemindAuctionRequest', 'name', '知道了', nil, 1},
        {'AuctionLog', 'BiaoGe_RefundAuctionToFailed', 'EnsureRefundAuctionToFailed', 'name', '是', '否', 1},
        {'ClearBiaoGe', 'QINGKONGBIAOGE', 'EnsureManualClear', '"QINGKONGBIAOGE"', '是', '否', 4},
        {'SendMail', 'BiaoGe_SendMail', 'EnsureSendMail', '"BiaoGe_SendMail"', '是', '否', 1},
    }
    for i = 1, 4 do
        cases[#cases + 1] = {'Auction', 'BiaoGe_SaveRaidLeaderBuyItem' .. i, 'EnsureSaveRLAuction', 'frameName .. i', 'YES', '记为欠款', 3, i}
    end
    local failures, count = {}, 0
    for _, c in ipairs(cases) do
        if not os.getenv('BGN_POPUP_GROUP') or os.getenv('BGN_POPUP_GROUP') == c[1] then
            count = count + 1
            local ok, err = pcall(function()
                local source = read(c[1])
                local key, helper, expression = c[2], c[3], c[4]
                local keyStart = source:find('local name = "' .. key .. '"', 1, true)
                if keyStart then source = source:sub(keyStart) end
                local pos = assert(source:find('StaticPopupDialogs[' .. expression .. '] = {', 1, true))
                local start = source:sub(1, pos - 1):match('.*\n()') or 1
                local indent = source:sub(start, pos - 1)
                local finish = assert(source:find('\n' .. indent .. '}', pos, true)) + #indent + 1
                local definition = source:sub(start, finish)
                local helperStart = source:find('local function ' .. helper .. '(', 1, true)
                local registration = definition
                if helperStart then
                    local hIndent = source:sub(1, helperStart - 1):match('\n([ ]*)$')
                    local helperEnd = assert(source:find('\n' .. hIndent .. 'end', finish, true)) + #hIndent + 3
                    registration = source:sub(helperStart, helperEnd)
                end
                local writes, store, shown = 0, {}, nil
                local dialogs = setmetatable({}, {
                    __index = store,
                    __newindex = function(_, k, v) writes = writes + 1; store[k] = v end,
                })
                local env = setmetatable({ StaticPopupDialogs = dialogs,
                    L = setmetatable({}, {__index = function(_, k) return k end}),
                    name = key, frameName = 'BiaoGe_SaveRaidLeaderBuyItem', i = c[8],
                    YES = 'YES', NO = 'NO', CANCEL = 'CANCEL', RR = '|r', color = 'ffffffff', target = 'Synthetic',
                    jine = '17', zhuangbei = 'item:123', message = 'synthetic prompt', pending = {},
                    BG = {FB1 = 'MC', tradeQianKuanListFrame = {Text2 = {text = {GetText = function() return '17' end}}}},
                    BiaoGe = { MC = {} },
                    StaticPopup_Show = function(...) shown = {n = select('#', ...), ...} end,
                }, {__index = _G})
                -- No UI/API call is made by loading a registration declaration.
                run(registration, env)
                T.eq(store[key], nil, key .. ' absent after startup declaration')
                T.eq(writes, 0, key .. ' no startup writes')
                local showPos = assert(source:find('StaticPopup_Show(' .. expression, 1, true))
                local showEnd = source:find('\n', showPos, true) or #source + 1
                local show = source:sub(showPos, showEnd - 1)
                local before = source:sub(1, showPos - 1)
                local ensure = before:match('([%w_]+%([^\n]*%))%s*$') or ''
                local invoke = ensure .. '\n' .. show
                if key == 'QINGKONGBIAOGE' then
                    local prepare = assert(before:find('                EnsureManualClear()', 1, true))
                    invoke = before:sub(prepare) .. show
                end
                if key == 'AUTO_QINGKONG_CONFIRM' then
                    local prepare = assert(before:find('            EnsureAutoClear()', 1, true))
                    invoke = before:sub(prepare) .. show
                    env.clearType = 2
                end
                if c[1] == 'Auction' then
                    local caller = assert(source:match('(        function BG.SaveRLAuction.-\n        end)'))
                    env.BG.ImMLorLeader = function() return true end
                    env.SamePlayer = function() return true end
                    env.StaticPopup_Visible = function(which)
                        return nil, which ~= key and {} or nil
                    end
                    invoke = caller .. '\nBG.SaveRLAuction(zhuangbei, "Synthetic", jine, "MC")'
                end
                local function display() run(registration .. '\n' .. invoke, env) end
                display()
                local dialog = assert(store[key], key .. ' registered on first display')
                T.eq(shown[1], key, key .. ' unchanged display key')
                T.eq(shown.n, c[7], key .. ' unchanged argument count')
                if c[7] == 2 then T.eq(shown[2], '17') end
                if c[7] == 3 then
                    T.eq(shown[2], c[1] == 'Trade' and '|cffffffffSynthetic|r' or '17')
                    T.eq(shown[3], c[1] == 'Trade' and '17' or 'item:123')
                end
                if c[7] == 4 then
                    if key == 'QINGKONGBIAOGE' then
                        T.eq(shown[2], nil); T.eq(shown[3], nil)
                        T.eq(shown[4].fb, 'MC'); T.eq(shown[4].bill, env.BiaoGe.MC)
                    else
                        T.eq(shown[2], env.message); T.eq(shown[3], nil); T.eq(shown[4], env.pending)
                    end
                end
                T.eq(dialog.button1, c[5]); T.eq(dialog.button2, c[6])
                T.eq(dialog.timeout, 0); T.eq(dialog.whileDead, true); T.eq(dialog.hideOnEscape, true)
                T.eq(type(dialog.OnAccept or dialog.OnButton3), 'function', key .. ' callback retained')
                if key == 'BiaoGeClearAllQianKuan' then
                    -- Fast trade calls this callback without displaying the
                    -- clear-all confirmation; it must ensure the dependency too.
                    store[key], shown = nil, nil
                    env.BG.GN = function() return nil end
                    local direct = assert(source:match('( *EnsureClearAllQianKuan%(%)\n *StaticPopupDialogs%["BiaoGeClearAllQianKuan"%]%.OnAccept%(%))'))
                    run(registration .. '\n' .. direct, env)
                    T.eq(type(store[key].OnAccept), 'function', 'fast trade initializes callback dependency')
                    T.eq(shown, nil, 'fast trade does not display an extra confirmation')
                    store[key], writes = dialog, 1
                end
                display()
                T.eq(store[key], dialog, key .. ' reuses definition')
                T.eq(writes, 1, key .. ' registered only once')
                -- A pre-existing entry is never replaced either.
                store[key] = { sentinel = true }; display()
                T.eq(store[key].sentinel, true, key .. ' preserves existing entry')
            end)
            if not ok then failures[#failures + 1] = c[2] .. ': ' .. tostring(err) end
        end
    end
    if #failures > 0 then error(table.concat(failures, '\n')) end
    print('lazy popup cases=' .. count)
end
