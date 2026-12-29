return function(test)
    local file = assert(io.open('Core/Module/AuctionWA.lua', 'rb'))
    local source = file:read('*a'); file:close()
    local tableSource = assert(source:match('wa%.MiniMoneyTbl = ({.-\n  })'))
    local function setup(forever)
        local init
        BG = {IsForever = forever, BGNext = {}, Init = function(fn) init = fn end}
        BGA = {aura_env = {MiniMoneyTbl = assert(loadstring('return ' .. tableSource))()}}
        local functions = assert(source:match('(  function wa%.JiaJian.-)  function wa%.TooSmall%(self%)'))
        assert(loadstring('local wa = ...\n' .. functions))(BGA.aura_env)
        local module = assert(dofile('Core/BGNext/BidIncrement.lua'))
        return module, BGA.aura_env, init
    end
    local M, wa = setup(true)
    local root = {settings = {unrelated = true}}
    M.apply(root)
    for _, case in ipairs({{0,1}, {49,1}, {50,10}, {99,10}, {100,10}, {199,10}, {200,50}, {1999,50},
        {2000,100}, {4999,100}, {5000,500}, {10000,1000}, {20000,2000},
        {50000,5000}, {100000,10000}, {200000,20000}, {500000,50000}, {1000000,100000}}) do
        test.eq(wa.Addmoney(case[1], '+'), case[1] + case[2], 'Forever default at ' .. case[1])
        test.eq(wa.TooSmallMoney(case[1]+case[2]-1, case[1]), case[2], 'minimum at ' .. case[1])
        test.eq(wa.TooSmallMoney(case[1]+case[2], case[1]), false, 'allow plus at ' .. case[1])
    end
    test.eq(root.settings.bidIncrement, nil, 'no implicit legacy save')
    test.eq(root.settings.foreverBidSteps, nil, 'no implicit tier save')
    root.settings.bidIncrement = 25
    M.apply(root)
    test.eq(wa.Addmoney(100, '+'), 125, 'legacy preference covers lower split')
    test.eq(wa.Addmoney(200, '+'), 225, 'legacy preference covers upper split')
    test.eq(wa.TooSmallMoney(224, 200), 25, 'legacy minimum is preserved')
    M.saveStep(root, '2000', '75')
    test.eq(wa.Addmoney(200, '+'), 275, 'new tier overrides legacy step')
    test.eq(wa.Addmoney(100, '+'), 125, 'neighbor is independent')
    test.eq(wa.TooSmallMoney(274, 200), 75, 'manual minimum follows edited step')
    test.eq(wa.TooSmallMoney(275, 200), false, 'manual step accepted')
    M.saveStep(root, '2000', 5)
    test.eq(wa.TooSmallMoney(205, 200), false, 'small step replaces old minimum')
    test.eq(wa.TooSmallMoney(204, 200), 5, 'cannot raise by less than the step')
    M.resetStep(root, '2000')
    test.eq(wa.Addmoney(200, '+'), 250, 'reset overrides legacy with new default')
    test.eq(root.settings.bidIncrement, 25, 'legacy value is never overwritten')
    test.eq(wa.TooSmallMoney(249, 200), 50, 'reset updates local minimum')
    M.saveStep(root, '50', 5)
    test.eq(wa.Addmoney(5, '-'), 0, 'equal small step cannot go negative')
    M.saveStep(root, '200', 100)
    test.eq(wa.Addmoney(100, '-'), 0, 'equal large step subtracts exactly once')
    M.resetStep(root, '50')
    M.resetStep(root, '200')
    BG.BGNext.DB = root
    local oldCreateFrame = CreateFrame
    local function frame()
        return {scripts = {}, text = '', width = 600, height = 1,
            CreateFontString = function() return frame() end,
            SetFont = function() end, SetPoint = function() end, SetJustifyH = function() end,
            SetAutoFocus = function() end, ClearFocus = function() end,
            SetWidth = function(self, w) self.width = w end,
            SetSize = function(self, w, h) self.width, self.height = w, h end,
            GetWidth = function(self) return self.width end,
            GetHeight = function(self) return self.height end,
            GetStringHeight = function() return 80 end,
            SetText = function(self, text) self.text = text end,
            GetText = function(self) return self.text end,
            SetScript = function(self, event, fn) self.scripts[event] = fn end,
            HookScript = function(self, event, fn) self.scripts[event] = fn end}
    end
    CreateFrame = frame
    local parent = frame()
    local controls = M.buildPanel(parent, -1000)
    test.eq(#controls, 13, 'every Forever tier has an editor')
    local control = controls[4]
    test.eq(control.edit:GetText(), '50', 'editor shows effective tier')
    control.edit:SetText('80'); control.edit.scripts.OnEnterPressed()
    test.eq(wa.Addmoney(200, '+'), 280, 'Enter applies one tier')
    control.edit:SetText('90'); control.edit.scripts.OnEscapePressed()
    test.eq(control.edit:GetText(), '80', 'Escape discards draft')
    control.edit:SetText('90'); parent.scripts.OnHide()
    test.eq(control.edit:GetText(), '80', 'closing discards draft')
    control.reset.scripts.OnClick()
    test.eq(control.edit:GetText(), '50', 'reset displays new default')
    test.eq(root.settings.bidIncrement, 25, 'UI never rewrites legacy preference')
    test.eq(parent:GetHeight() > 1500, true, 'all tier rows fit scroll child')
    control.edit:SetText('invalid'); control.edit.scripts.OnEnterPressed()
    test.eq(control.edit:GetText(), '50', 'invalid editor restores this tier default')
    CreateFrame = oldCreateFrame

    -- Every tier can be edited/reset independently, including the unbounded row.
    local boundaries = {0, 50, 100, 200, 2000, 5000, 10000, 20000, 50000,
        100000, 200000, 500000, 1000000}
    root = {settings = {unrelated = true}}
    M.apply(root)
    for i, tier in ipairs(M.tiers) do
        local price = boundaries[i]
        M.saveStep(root, tier[1], '123')
        test.eq(wa.Addmoney(price, '+'), price + 123, 'independent tier save ' .. tier[1])
        test.eq(wa.TooSmallMoney(price + 122, price), 123, 'edited minimum ' .. tier[1])
        test.eq(wa.TooSmallMoney(price + 123, price), false, 'accept plus ' .. tier[1])
        test.eq(wa.Addmoney(price, '-'), math.max(0, price - 123), 'minus uses current price tier ' .. tier[1])
        M.resetStep(root, tier[1])
        test.eq(wa.Addmoney(price, '+'), price + tier[2], 'independent reset ' .. tier[1])
    end
    test.eq(root.settings.unrelated, true, 'unrelated settings preserved')
    M.saveStep(root, '2000', '75')
    local init
    M, wa, init = setup(true)
    BG.BGNext.DB = root; init(); init()
    test.eq(#wa.MiniMoneyTbl, 13, 'repeated Init does not duplicate split')
    test.eq(wa.Addmoney(200, '+'), 275, 'saved tier survives fresh module and Init')
    for _, value in ipairs({'', 'abc', '0', '-1', '1.5', '1e2', '0x10', {}, true,
        0, -10, 1.5, math.huge, 0/0, 9007199254740992}) do
        M.saveStep(root, '2000', value)
        test.eq(M.readStep(root, '2000'), 50, 'invalid input restores tier default')
        local malformed = {settings = {bidIncrement = value, foreverBidSteps = value}}
        M.apply(malformed)
        test.eq(wa.Addmoney(200, '+'), 250, 'corrupt preferences use new defaults')
    end
    M.apply({settings = false}); M.apply(nil)
    test.eq(wa.Addmoney(200, '+'), 250, 'malformed roots are read safely')
    -- Exercise the unchanged real automatic sender with captured local output.
    local oldTimer = C_Timer
    C_Timer = {NewTicker = function() return {Cancel = function() end} end}
    wa.IsMe = function() return false end
    local sent
    wa.SendMyMoneyMsg = function(_, amount) sent = amount end
    local autoSource = assert(source:match('(  function wa%.AutoSendMyMoney.-)  function wa%.AutoSendEndPlaySound'))
    assert(loadstring('local wa = ...\n' .. autoSource))(wa)
    for _, case in ipairs({{100,100,true,100}, {100,99,true,false},
        {199,1000,false,209}, {200,1000,false,250}, {1999,5000,false,2049},
        {2000,5000,false,2100}, {5000,10000,false,5500},
        {200,225,false,false}, {200,209,false,false}, {2000,2050,false,false},
        {2000,2100,false,2100}, {200,200,false,false}}) do
        sent = nil
        wa.AutoSendMyMoney({money = case[1], autoMoney = case[2], start = case[3], isAuto = true})
        test.eq(sent or false, case[4], 'automatic first bid / boundary / hard cap')
    end
    for _, flags in ipairs({{isAuto = false}, {isAuto = true, isPaused = true},
        {isAuto = true, IsEnd = true}}) do
        flags.money, flags.autoMoney = 200, 1000; sent = nil
        wa.AutoSendMyMoney(flags)
        test.eq(sent, nil, 'existing automatic stop gate preserved')
    end
    C_Timer = oldTimer
    -- Non-Forever clients ignore all new tier preferences and keep old defaults.
    M, wa = setup(false)
    root = {settings = {foreverBidSteps = {['2000'] = 75, ['5000'] = 80}}}
    M.apply(root)
    test.eq(#wa.MiniMoneyTbl, 12, 'other client table is not split')
    test.eq(wa.TooSmallMoney(2100, 2000), false, 'other clients retain existing lower minimum')
    test.eq(wa.TooSmallMoney(2099, 2000), 100, 'other client minimum remains 100')
    test.eq(wa.Addmoney(200, '+'), 300, 'other client default remains 100')
    test.eq(wa.Addmoney(2000, '+'), 2200, 'other client higher tier remains 200')
    M.saveStep(root, '2000', 999)
    test.eq(root.settings.foreverBidSteps['2000'], 75, 'other clients cannot overwrite Forever tiers')
end
