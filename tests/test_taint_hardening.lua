return function(T)
    local savedBG, savedFrames, savedLogin = BG, UISpecialFrames, IsLoggedIn
    local login
    BG = { BGNext = {}, Init3 = function(fn) login = fn end }
    UISpecialFrames = {}
    IsLoggedIn = function() return false end
    local compat = dofile('Core/BGNext/ClientCompat.lua')
    compat.registerEscClose('BGNextTestWindow')
    compat.registerEscClose('BGNextTestWindow')
    T.eq(#UISpecialFrames, 0, 'no shared ESC writes before login')
    login()
    T.eq(#UISpecialFrames, 1, 'login flushes each queued window once')
    compat.registerEscClose('BGNextTestWindow')
    T.eq(#UISpecialFrames, 1, 'repeated registration is idempotent')
    compat.registerEscClose('BGNextOtherWindow')
    T.eq(UISpecialFrames[2], 'BGNextOtherWindow', 'late-created window registers immediately')
    BG, UISpecialFrames, IsLoggedIn = savedBG, savedFrames, savedLogin

    -- Run the actual event-dispatch block with a frame boundary. A secret in
    -- any addon-message argument must never reach a protocol parser.
    local function read(path)
        local f = assert(io.open(path, 'rb'))
        local value = f:read('*a'):gsub('\r\n', '\n'); f:close(); return value
    end
    local secret = setmetatable({}, { __index = function() error('secret inspected') end })
    local frames = {}
    local env = setmetatable({ BG = {}, tinsert = table.insert,
        issecretvalue = function(v) return rawequal(v, secret) end,
        securecall = function(fn, ...) return fn(...) end,
        CreateFrame = function()
            local f = { RegisterEvent = function() end }
            function f:SetScript(_, fn) self.handler = fn end
            frames[#frames + 1] = f; return f
        end,
    }, { __index = _G })
    local source = read('Core/DB/Init.lua')
    local block = source:match('local addonLoadedFuncs = {}(.-)\n%-%- 版本号')
    local chunk = assert(loadstring('do local addonLoadedFuncs = {}' .. block))
    setfenv(chunk, env); chunk()
    local calls = 0
    env.BG.RegisterEvent('CHAT_MSG_ADDON', function() calls = calls + 1 end)
    for index = 1, 5 do
        local args = { 'prefix', 'message', 'RAID', 'Synthetic', 'target' }; args[index] = secret
        frames[4].handler(nil, 'CHAT_MSG_ADDON', unpack(args))
    end
    T.eq(calls, 0, 'secret addon-message arguments bypass all registered receivers')
    frames[4].handler(nil, 'CHAT_MSG_ADDON', 'prefix', 'message', 'RAID', 'Synthetic')
    T.eq(calls, 1, 'ordinary addon messages retain their dispatch')
    env.issecretvalue = nil
    frames[4].handler(nil, 'CHAT_MSG_ADDON', 'prefix', 'message')
    T.eq(calls, 2, 'legacy clients without secret APIs retain dispatch')

    local auctionEnv = setmetatable({ issecretvalue = function(v) return rawequal(v, secret) end,
        wa = { AddonChannel = 'BiaoGeAuction', AddonChannel2 = 'BiaoGeAuction2' },
    }, { __index = _G })
    local eventSource = read('Core/Module/AuctionWAEvent.lua'):match('(local function eventHandler.-)\n BGA.Event =')
    local eventChunk = assert(loadstring(eventSource .. '\nreturn eventHandler'))
    setfenv(eventChunk, auctionEnv); local receiver = eventChunk()
    for index = 1, 5 do
        local args = { 'prefix', 'message', 'RAID', 'Synthetic', 'target' }; args[index] = secret
        T.eq(receiver(nil, 'CHAT_MSG_ADDON', unpack(args)), nil, 'direct auction receiver skips secret arguments')
    end

    local filterEnv = setmetatable({
        issecretvalue = auctionEnv.issecretvalue, BiaoGe = { options = {
            autoAuctionLogLink = 1, ERR_CHAT_THROTTLED = 1, joinorleavePlayercolor = 1,
        } },
        strfind = string.find, ERR_CHAT_THROTTLED = 'throttled',
    }, { __index = _G })
    local receive = read('Core/Module/Receive.lua'):match('(local function ChangSendLink.-)\n        ChatFrame_AddMessageEventFilter')
    local color = read('Core/BiaoGe.lua'):match('(local function MsgClassColor.-)\n        end') .. '\nend'
    local log = read('Core/Module/AuctionLog.lua'):match('(ChatFrame_AddMessageEventFilter%("CHAT_MSG_RAID_LEADER", function.-\n        end%))')
    local functions = {}
    for _, entry in ipairs({ {receive, 'ChangSendLink'}, {color, 'MsgClassColor'} }) do
        local fn = assert(loadstring(entry[1] .. '\nreturn ' .. entry[2]))
        setfenv(fn, filterEnv); functions[#functions + 1] = fn()
    end
    filterEnv.ChatFrame_AddMessageEventFilter = function(_, fn) functions[#functions + 1] = fn end
    local chunk = assert(loadstring(log)); setfenv(chunk, filterEnv); chunk()
    for _, fn in ipairs(functions) do
        T.eq(fn(nil, 'CHAT_MSG_SYSTEM', secret), nil, 'secret chat passes through without inspection')
    end

    local popupEnv = setmetatable({ StaticPopupDialogs = {}, BG = { FrameHide = function() end },
        L = setmetatable({}, { __index = function(_, key) return key end }),
        IsInInstance = function() return true end, GetRaidDifficultyID = function() return 3 end,
        PlaySound = function() end,
    }, { __index = _G })
    local info, changed, shown
    popupEnv.SetRaidDifficultyID = function(id) changed = id end
    popupEnv.StaticPopup_Show = function(key) shown = key end
    popupEnv.LibBG = { UIDropDownMenu_CreateInfo = function() return {} end,
        UIDropDownMenu_AddButton = function(_, value) info = value end }
    local block = read('Core/BiaoGe.lua'):match('if not BG.onlyOneHard then(.-)        BG.NanDuDropDown = {}')
    local chunk = assert(loadstring(block .. '\nreturn AddButton')); setfenv(chunk, popupEnv)
    local addButton = chunk()
    T.eq(next(popupEnv.StaticPopupDialogs), nil, 'difficulty popup is absent during initialization')
    addButton(5); info.func()
    T.eq(shown, 'QIEHUANFUBEN', 'difficulty click opens the existing confirmation')
    T.eq(changed, nil, 'showing a confirmation does not switch difficulty')
    local dialog = popupEnv.StaticPopupDialogs.QIEHUANFUBEN
    dialog.OnCancel()
    T.eq(changed, nil, 'cancel preserves difficulty')
    dialog.OnAccept()
    T.eq(changed, 5, 'accept changes to the selected difficulty')
    addButton(4); info.func()
    T.eq(popupEnv.StaticPopupDialogs.QIEHUANFUBEN, dialog, 'repeated popup use keeps one definition')
    dialog.OnAccept()
    T.eq(changed, 4, 'reused confirmation has the current selection')

    -- Esc registration in combat is deferred until PLAYER_REGEN_ENABLED.
    do
        local combat, handlers, regs = false, {}, {}
        local savedCombat, savedCreate = InCombatLockdown, CreateFrame
        BG = { BGNext = {}, Init3 = function(fn) login = fn end }
        UISpecialFrames = { 'Other' }
        IsLoggedIn = function() return true end
        InCombatLockdown = function() return combat end
        CreateFrame = function()
            local f = {}
            function f:RegisterEvent(e) regs[e] = true end
            function f:UnregisterEvent(e) regs[e] = nil end
            function f:SetScript(_, fn) self.handler = fn end
            handlers[#handlers + 1] = f; return f
        end
        local c = dofile('Core/BGNext/ClientCompat.lua')
        combat = true
        c.registerEscClose('CombatWindow'); c.registerEscClose('CombatWindow')
        T.eq(#UISpecialFrames, 1, 'no shared ESC write while in combat lockdown')
        T.eq(regs.PLAYER_REGEN_ENABLED, true, 'waits for PLAYER_REGEN_ENABLED')
        handlers[1].handler(handlers[1], 'PLAYER_REGEN_ENABLED')
        T.eq(#UISpecialFrames, 1, 'still nothing written if combat persists')
        combat = false
        handlers[1].handler(handlers[1], 'PLAYER_REGEN_ENABLED')
        T.eq(#UISpecialFrames, 2, 'queued window written once after combat')
        T.eq(UISpecialFrames[2], 'CombatWindow', 'queued name written')
        T.eq(regs.PLAYER_REGEN_ENABLED, nil, 'event unregistered after flush')
        InCombatLockdown, CreateFrame = savedCombat, savedCreate
        UISpecialFrames, IsLoggedIn = savedFrames, savedLogin
    end

    -- Trade copy-money option uses an addon-owned frame, never a Blizzard popup child.
    do
        local source = read('Core/Module/Trade.lua')
        local block = assert(source:match('(local wh = "BiaoGe_Copy_Money".-)\n    end\n\n    %-%- 交易状态变化时'))
        local allowed = { name = true, parent = true, shown = true, points = true, w = true }
        local function frame()
            local f = { shown = false, hooks = {}, scripts = {}, writes = {} }
            function f:SetSize() end
            function f:SetWidth(w) self.w = w end
            function f:GetWidth() return 300 end
            function f:SetHitRectInsets() end
            function f:ClearAllPoints() self.points = {} end
            function f:SetPoint(...) self.points = self.points or {}; self.points[#self.points + 1] = { ... } end
            function f:SetParent(p) self.parent = p end
            function f:GetParent() return self.parent end
            function f:SetFrameStrata() end
            function f:SetFrameLevel() end
            function f:GetFrameStrata() return 'DIALOG' end
            function f:GetFrameLevel() return 5 end
            function f:Show() self.shown = true end
            function f:Hide() self.shown = false end
            function f:SetChecked() end
            function f:GetChecked() return true end
            function f:SetScript(n, fn) self.scripts[n] = fn end
            function f:HookScript(n, fn) self.hooks[n] = fn end
            f.Text = { SetFont = function() end, SetText = function() end, SetWidth = function() end }
            return setmetatable(f, { __newindex = function(t, k, v)
                if not allowed[k] then rawget(t, 'writes')[k] = v end
                rawset(t, k, v)
            end })
        end
        local created = {}
        local dialog = frame()
        local env = setmetatable({
            BG = { PlaySound = function() end }, BiaoGe = { options = { autoShowTradeCopyMoney = 1 } },
            L = setmetatable({}, { __index = function(_, k) return k end }),
            BIAOGE_TEXT_FONT = 'x', UIParent = frame(),
            CreateFrame = function() local f = frame(); created[#created + 1] = f; return f end,
            StaticPopup_Visible = function() return 'StaticPopup1', dialog end,
            StaticPopup_Hide = function() end,
            StaticPopup1 = dialog,
        }, { __index = _G })
        local chunk = assert(loadstring(block)); setfenv(chunk, env); chunk()
        env.BG.ShowAutoShowTradeCopyMoneyButton()
        local check
        for _, f in ipairs(created) do if f.name == 'autoShowTradeCopyMoney' then check = f end end
        T.eq(check ~= nil, true, 'option check exists')
        T.eq(check.parent ~= dialog, true, 'option is not parented to the Blizzard popup')
        T.eq(next(dialog.writes), nil, 'no fields are written on the Blizzard popup')
        T.eq(check.shown, true, 'option shows with the popup')
        T.eq(type(dialog.hooks.OnHide), 'function', 'popup hide is followed with HookScript')
        dialog.hooks.OnHide(dialog)
        T.eq(check.shown, false, 'option hides with the popup')
    end
end
