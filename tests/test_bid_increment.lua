return function(test)
    local function read(path)
        local f = assert(io.open(path, 'rb')); local s = f:read('*a'); f:close(); return s
    end
    -- Exercise the real auction table and price functions without constructing WoW frames.
    local source = read('Core/Module/AuctionWA.lua')
    local tableSource = assert(source:match('wa%.MiniMoneyTbl = ({.-\n  })'))
    local function prices()
        return assert(loadstring('return ' .. tableSource))()
    end
    local callbacks = {}
    BG = {BGNext = {}, Init = function(fn) callbacks[#callbacks + 1] = fn end}
    BGA = {aura_env = {MiniMoneyTbl = prices()}}
    local M = assert(dofile('Core/BGNext/BidIncrement.lua'))
    local root = {settings = {unrelated = true}}
    test.eq(M.read(root), 100, 'missing setting defaults to 100')
    local original = prices()
    local function compare(expected)
        for i, row in ipairs(original) do
            for col = 1, 3 do
                local value = i == 3 and col > 1 and expected or row[col]
                test.eq(BGA.aura_env.MiniMoneyTbl[i][col], value, 'only 2000 tier columns 2/3 may change')
            end
        end
    end
    M.apply(root); compare(100)
    test.eq(root.settings.bidIncrement, nil, 'reading defaults does not create a saved preference')
    BG.IsForever = true
    test.eq(M.read(root), 10, 'Forever unset increment defaults to 10')
    M.apply(root); compare(10)
    test.eq(root.settings.bidIncrement, nil, 'Forever default remains unsaved')
    root.settings.bidIncrement = 100
    M.apply(root); compare(100)
    test.eq(root.settings.bidIncrement, 100, 'saved former default is preserved on Forever')
    root.settings.bidIncrement = nil
    M.apply(root); compare(10)
    local defaultWA = BGA.aura_env
    local defaultFunctions = assert(source:match('(  function wa%.JiaJian.-)  function wa%.TooSmall%(self%)'))
    assert(loadstring('local wa = ...\n' .. defaultFunctions))(defaultWA)
    test.eq(defaultWA.Addmoney(100, '+'), 110, 'Forever default plus uses 10')
    test.eq(defaultWA.TooSmallMoney(110, 100), false, 'Forever default accepts +10')
    test.eq(defaultWA.TooSmallMoney(109, 100), 10, 'Forever default rejects +9')
    BG.IsForever = false
    M.save(root, '10'); compare(10)
    local wa = BGA.aura_env
    local functions = assert(source:match('(  function wa%.JiaJian.-)  function wa%.TooSmall%(self%)'))
    assert(loadstring('local wa = ...\n' .. functions))(wa)
    test.eq(wa.Addmoney(500, '+'), 510, 'native plus uses configured step')
    test.eq(wa.Addmoney(500, '-'), 490, 'native minus uses configured step')
    test.eq(wa.TooSmallMoney(510, 500), false, 'native validation accepts +10')
    test.eq(wa.TooSmallMoney(509, 500), 10, 'native validation rejects +9')
    test.eq(wa.Addmoney(99, '+'), 109, 'under 100 tier unchanged')
    test.eq(wa.Addmoney(2000, '+'), 2200, '2000 boundary uses original next tier')
    test.eq(M.read(root), 10, 'saved text input reads as a number')
    test.eq(root.settings.bidIncrement, 10, 'only normalized numeric preference saved')
    test.eq(root.settings.unrelated, true, 'other settings preserved')
    M.save(root, 50); compare(50)
    for _, value in ipairs({'', 'abc', '0', '-1', '1.5', '1e2', '0x10', {}, true, 0, -10, 1.5, math.huge, 0/0}) do
        M.save(root, value); compare(100)
        test.eq(M.read(root), 100, 'invalid input falls back')
        root.settings.bidIncrement = value
        test.eq(M.read(root), 100, 'corrupt stored input falls back')
    end
    M.save(root, nil); compare(100)
    M.save(root, '10')
    -- Fresh module plus saved root simulates a reload, not a live WTF file read.
    BG.BGNext.DB = root
    BGA.aura_env.MiniMoneyTbl = prices()
    M = assert(dofile('Core/BGNext/BidIncrement.lua'))
    callbacks[#callbacks]()
    compare(10)
    test.eq(M.read(root), 10, 'preference survives module reload')
    local toc = read('BGLite.toc')
    local module = assert(toc:find('Core\\BGNext\\BidIncrement.lua', 1, true))
    test.eq(module > assert(toc:find('Core\\Module\\AuctionWA.lua', 1, true)), true, 'apply after auction Init')
    test.eq(module < assert(toc:find('Core\\Options.lua', 1, true)), true, 'settings builder available before options Init')

    -- Drive the actual UI callbacks. Merely editing or closing must not save a draft.
    local oldCreateFrame = CreateFrame
    local function frame()
        return {
            scripts = {}, text = '', width = 1, height = 1,
            CreateFontString = function() return frame() end,
            SetFont = function() end, SetPoint = function() end, SetJustifyH = function() end,
            SetAutoFocus = function() end, ClearFocus = function() end,
            SetWidth = function(self, value) self.width = value end,
            SetSize = function(self, w, h) self.width, self.height = w, h end,
            GetWidth = function(self) return self.width end,
            GetHeight = function(self) return self.height end,
            GetStringHeight = function() return 48 end,
            SetText = function(self, text) self.text = text end,
            GetText = function(self) return self.text end,
            SetScript = function(self, event, fn) self.scripts[event] = fn end,
            HookScript = function(self, event, fn) self.scripts[event] = fn end,
        }
    end
    CreateFrame = frame
    local parent = frame()
    local edit = M.buildPanel(parent, -1000)
    test.eq(edit:GetText(), '10', 'settings control shows saved preference')
    edit:SetText('50'); edit.scripts.OnEnterPressed()
    test.eq(M.read(root), 50, 'Enter saves and applies'); compare(50)
    edit:SetText('10'); edit.scripts.OnEscapePressed()
    test.eq(edit:GetText(), '50', 'Escape restores saved preference'); compare(50)
    edit:SetText('10'); parent.scripts.OnHide()
    test.eq(edit:GetText(), '50', 'closing discards draft'); compare(50)
    edit:SetText('invalid'); edit.scripts.OnEnterPressed()
    test.eq(edit:GetText(), '100', 'invalid UI input visibly resets to 100'); compare(100)
    test.eq(parent:GetHeight() >= 1176, true, 'scroll child includes wrapped labels')
    BG.IsForever = true
    root.settings.bidIncrement = nil
    edit = M.buildPanel(parent, -1000)
    test.eq(edit:GetText(), '10', 'Forever settings show default')
    edit:SetText('100'); edit.scripts.OnEnterPressed()
    test.eq(M.read(root), 100, 'Forever can explicitly keep previous default'); compare(100)
    BGA.aura_env.MiniMoneyTbl = prices()
    callbacks[#callbacks]()
    compare(100)
    test.eq(root.settings.bidIncrement, 100, 'Forever saved preference survives Init')
    edit:SetText('25'); edit.scripts.OnEnterPressed(); compare(25)
    edit:SetText('50'); edit.scripts.OnEscapePressed()
    test.eq(edit:GetText(), '25', 'Forever Escape preserves saved preference')
    edit:SetText('50'); parent.scripts.OnHide()
    test.eq(edit:GetText(), '25', 'Forever closing preserves saved preference')
    for _, value in ipairs({'', 'abc', '0', '-1', '1.5', math.huge, 0/0}) do
        root.settings.bidIncrement = value
        test.eq(M.read(root), 10, 'Forever corrupt stored value falls back')
    end
    edit:SetText('invalid'); edit.scripts.OnEnterPressed()
    test.eq(edit:GetText(), '10', 'Forever invalid UI input visibly resets to default'); compare(10)
    BG.IsForever = false
    CreateFrame = oldCreateFrame
end
