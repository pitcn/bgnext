return function(T)
    local sourceFile = assert(io.open("Core/Module/SendMail.lua", "rb"))
    local source = sourceFile:read("*a"):gsub("\r\n", "\n"); sourceFile:close()
    local block = assert(source:match("        %-%- 开始批量邮寄\n(.-)        %-%- 刷新框架"))
    local function scenario(stopEvent, legacy)
        local frames, calls, notices, timers = {}, {}, {}, {}
        local function frame()
            local f = { scripts = {}, events = {}, text = "", visible = true }
            function f:SetScript(k, fn) self.scripts[k] = fn end
            function f:HookScript(k, fn) self.scripts[k] = fn end
            function f:RegisterEvent(k)
                if legacy and k == "MAIL_SEND_SUCCESS" then error("unsupported") end
                self.events[k] = true
            end
            function f:SetText(v) self.text = v end
            function f:GetText() return self.text end
            function f:IsVisible() return self.visible end
            function f:GetParent() return self end
            function f:GetFrameLevel() return 1 end
            function f:Hide() self.visible = false end
            function f:Show() self.visible = true end
            frames[#frames+1] = f
            return setmetatable(f, { __index = function(_, key)
                if key:match("^%u") then return function() end end
            end })
        end
        local main = frame(); main.topText = frame(); main.disFrame = frame()
        main.lastFocus = false; main.importFrame = false; main.isSending = false
        main.moneyEdit = frame(); main.moneyEdit.text = "100"
        main.Edit1 = frame(); main.Edit2 = frame()
        local bg = { BGNext = {}, CreateButton = frame, GSN = function(n) return n end }
        bg.SendMailMemberFrame = { buttons = {}, cancelChooseButton = { Click = function() end } }
        local env = setmetatable({ BG = bg, StaticPopupDialogs = {}, ERR_MAIL_SENT = "sent",
            BiaoGe = { sendMail = { member = "raid" } }, CreateFrame = frame,
            SendMail = function(name)
                calls[#calls+1] = name
                if stopEvent == "send-error" then error("synthetic send exception") end
            end,
            ClearSendMail = function() end, SetSendMailMoney = function() end,
            GetMoney = function() return 10000000 end,
            C_FriendList = { GetFriendInfo = function() return nil end,
                AddFriend = function() error("must not add friends") end },
            wipe = function(t) for k in pairs(t) do t[k] = nil end end,
            tinsert = table.insert, sort = table.sort, format = string.format,
            StaticPopup_Show = function() end,
            ChatFrame_AddMessageEventFilter = function() end,
        }, { __index = _G })
        local module = assert(loadfile("Core/BGNext/MailSendAttempt.lua")); setfenv(module, env)
        local tracker = module()
        local chunk = assert(loadstring("local mainFrame, MailSendAttempt, L, LibBG, choose, After, SendSystemMessage, ToGold, SwitchVar, sendStartTime, sendCD, mailResultTimeOutCD = ...\n" .. block))
        setfenv(chunk, env)
        chunk(main, tracker, setmetatable({}, { __index = function(_, k) return k end }),
            { CloseDropDownMenus = function() end },
            { {name="Alpha",colorName="Alpha",num=1}, {name="Beta",colorName="Beta",num=2} },
            function(_, fn) timers[#timers+1] = fn end,
            function(msg) notices[#notices+1] = msg end,
            function(n) return n/10000 end, function(s) return s end, 0.5, 1, 10)
        main.startButton.scripts.OnClick(main.startButton)
        local function start() env.StaticPopupDialogs.BiaoGe_SendMail.OnAccept() end
        local function tick(seconds)
            for _, f in ipairs(frames) do if f.scripts.OnUpdate then f.scripts.OnUpdate(f, seconds) end end
        end
        local function event(k, ...)
            for _, f in ipairs(frames) do if f.events[k] and f.scripts.OnEvent then f.scripts.OnEvent(f,k,...) end end
        end
        start(); tick(1)
        T.eq(#calls, 1, "nonfriend is sent without social side effects")
        tick(1); T.eq(#calls, 1, "unresolved request locks next payment")
        if stopEvent then
            if stopEvent == "timeout" then tick(20)
            elseif stopEvent == "hidden" then main.visible=false; tick(1)
            elseif stopEvent == "onhide" then main.scripts.OnHide(main)
            elseif stopEvent == "cancel" then main.EndSend()
            else event(stopEvent) end
            event("MAIL_SEND_SUCCESS"); tick(20)
            for _, fn in ipairs(timers) do fn() end
            start(); tick(20)
            T.eq(#calls, 1, "failure or interruption never retries, even on restart")
            local reason = (stopEvent == "hidden" or stopEvent == "onhide" or stopEvent == "cancel")
                and "interrupted" or stopEvent
            T.eq(main.mailFailureReason, reason, "stop exposes the specific failure reason")
        else
            if not legacy then
                event("UI_INFO_MESSAGE", 1, "sent"); tick(1)
                T.eq(#calls, 1, "native clients ignore duplicate/localized info success")
                event("MAIL_SEND_SUCCESS"); event("MAIL_SEND_SUCCESS")
            else event("UI_INFO_MESSAGE", 1, "sent") end
            tick(1); T.eq(#calls, 2, "confirmed success advances to next recipient once")
            event(legacy and "UI_INFO_MESSAGE" or "MAIL_SEND_SUCCESS", 1, "sent")
            tick(1); T.eq(rawget(main, "isSending"), nil, "completed queue stops")
        end
    end
    scenario()
    for _, event in ipairs({ "MAIL_FAILED", "MAIL_CLOSED", "PLAYER_LEAVING_WORLD", "UI_ERROR_MESSAGE",
        "timeout", "hidden", "onhide", "cancel", "send-error" }) do scenario(event) end
    scenario(nil, true)
end
