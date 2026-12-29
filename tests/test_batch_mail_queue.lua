return function(T)
    local sourceFile = assert(io.open("Core/Module/SendMail.lua", "rb"))
    local source = sourceFile:read("*a"):gsub("\r\n", "\n"); sourceFile:close()
    local block = assert(source:match("        %-%- 开始批量邮寄\n(.-)        %-%- 刷新框架"))
    local function scenario(stopEvent, legacy, family, order, postage)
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
        local closed, balance = nil, 10000000
        local bg = { IsForever = family == "forever",
            IsTitan = family == "titan", BGNext = {}, CreateButton = frame, GSN = function(n) return n end }
        bg.SendMailMemberFrame = { buttons = {}, cancelChooseButton = { Click = function() end } }
        local env = setmetatable({ BG = bg, StaticPopupDialogs = {}, ERR_MAIL_SENT = "sent",
            BiaoGe = { sendMail = { member = "raid" } }, CreateFrame = frame,
            SendMail = function(name)
                calls[#calls+1] = name
                if stopEvent == "send-error" then error("synthetic send exception") end
            end,
            ClearSendMail = function() end, SetSendMailMoney = function() end,
            GetMoney = function() return balance end,
            SendMailFrame_EnableSendMailButton = function() error("never invoke Blizzard controls") end,
            hooksecurefunc = function(name, fn)
                T.eq(name, "SendMailFrame_EnableSendMailButton", "only observe the public outbound callback")
                if stopEvent == "unreadable" then error("unavailable") end
                closed = fn
            end,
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
        if stopEvent == "confirm" or stopEvent == "close" or stopEvent == "secure-cancel"
            or stopEvent == "unreadable" then
            local records = 0
            bg.BGNext.CurrentSettlementRuntime = {
                cancelMailAttempts = function() end, notifyMailAttempt = function() end,
                notifyMailSent = function() records = records + 1 end,
            }
            env.SecureTransferDialog = setmetatable({}, {
                __index = function() error("forbidden frame") end,
            })
            event("SECURE_TRANSFER_CONFIRM_SEND_MAIL")
            if stopEvent == "secure-cancel" then balance = balance - 1000030 end
            if order then
                -- R = native receipt, D = debit, C = observed close.
                for i = 1, #order do
                    local step = order:sub(i, i)
                    if step == "R" then event("MAIL_SEND_SUCCESS")
                    elseif step == "D" then balance = balance - 1000000 - postage
                    elseif step == "C" then closed() end
                    tick(0.1)
                    if i < 3 then
                        T.eq(records, 0, order .. ": incomplete evidence cannot settle")
                        T.eq(#calls, 1, order .. ": wait before sending again")
                    end
                end
                if stopEvent == "confirm" then
                    T.eq(records, 1, order .. ": one receipt suffices at postage " .. postage)
                    event("MAIL_SEND_SUCCESS"); tick(1)
                    T.eq(#calls, 2, order .. ": resume exactly once")
                    T.eq(records, 1, "duplicate receipt ignored")
                    event("MAIL_SEND_SUCCESS"); tick(1)
                    T.eq(records, 2, "ordinary next recipient needs no debit")
                    T.eq(rawget(main, "isSending"), nil, "mixed queue completes")
                    return
                end
            else
                event("MAIL_SEND_SUCCESS")
            end
            tick(20)
            T.eq(records, 0, "insufficient evidence never settles")
            T.eq(#calls, 1, "never advance while confirming")
            if not order and stopEvent ~= "unreadable" then
                T.eq(main.isSending, true, "confirmation pauses the ten-second timer")
                closed()
                if stopEvent == "secure-cancel" then event("SECURE_TRANSFER_CANCEL")
                else
                    tick(0.1); tick(11)
                end
            end
            event("MAIL_SEND_SUCCESS"); tick(20)
            for _, fn in ipairs(timers) do fn() end
            T.eq(records, 0, "stopped confirmations never settle")
            T.eq(#calls, 1, "no retry on cancel or silent close")
            T.eq(main.topText.text:find("Alpha", 1, true) ~= nil, true, "identify uncertain recipient")
            T.eq(main.topText.text:find("待核对", 1, true) ~= nil, true, "unknown result")
            T.eq(main.topText.text:find("整批", 1, true) ~= nil, true, "warn against batch resend")
            return
        end
        if stopEvent == "duplicate" then
            event("SECURE_TRANSFER_CONFIRM_SEND_MAIL"); closed()
            event("MAIL_SEND_SUCCESS"); tick(0.1)
            T.eq(#notices, 0, "wait for balance update when result comes first")
            balance = balance - 1000030
            tick(0.1); tick(1)
            T.eq(#calls, 2, "first debit and receipt permit next attempt")
            event("SECURE_TRANSFER_CONFIRM_SEND_MAIL"); closed()
            event("MAIL_SEND_SUCCESS"); tick(1)
            balance = balance - 2000000
            tick(0.1)
            T.eq(#notices, 1, "stale success cannot cover a second payment with an unrelated debit")
            tick(11)
            for _, fn in ipairs(timers) do fn() end
            T.eq(main.topText.text:find("Beta", 1, true) ~= nil, true, "verify second recipient")
            return
        end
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
            if reason == "timeout" or reason == "MAIL_CLOSED" or reason == "interrupted" then
                T.eq(main.topText.text:find("待核对", 1, true) ~= nil, true, "unknown recipient status")
                T.eq(main.topText.text:find("未邮寄", 1, true), nil, "unknown is not unsent")
            end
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
    for _, family in ipairs({"forever", "titan"}) do
        scenario(nil, false, family)
        scenario(nil, true, family)
        for _, order in ipairs({"RDC", "DRC", "RCD", "DCR", "CRD", "CDR"}) do
            scenario("confirm", false, family, order, 30)
        end
        for _, postage in ipairs({0, 15, 45, 100}) do
            scenario("confirm", false, family, "RDC", postage)
        end
        scenario("close", false, family, "RDC", 101) -- outside postage margin
        scenario("close", false, family, "DC", 30) -- debit alone
        scenario("close", false, family, "RDC", -1) -- short debit
    end
    scenario("duplicate", false, "forever")
    for _, mode in ipairs({"secure-cancel", "close", "unreadable"}) do scenario(mode, false, "titan") end
    for _, event in ipairs({ "MAIL_FAILED", "MAIL_CLOSED", "PLAYER_LEAVING_WORLD", "UI_ERROR_MESSAGE",
        "timeout", "hidden", "onhide", "cancel", "send-error" }) do scenario(event) end
    scenario(nil, true)

    local parser = assert(source:match("(local function ImportSeparator%(%).-)%s*local function StartImport"))
    local function imported(forever, split, text)
        local env = setmetatable({
            BG = { IsForever = forever }, BiaoGe = { sendMail = { split = split } },
            mainFrame = { importFrame = { edit = { GetText = function() return text end } } },
            string = { utf8len = string.len }, tinsert = table.insert, tremove = table.remove, MAXLETTER1 = 50,
            strsplit = function(sep, value)
                local parts = {}
                for part in value:gmatch("[^" .. sep .. "]+") do parts[#parts+1] = part end
                return unpack(parts)
            end,
        }, {__index = _G})
        local chunk = assert(loadstring(parser .. "\nreturn GetNameTbl()"))
        setfenv(chunk, env)
        return table.concat(chunk(), "|")
    end
    T.eq(imported(true, " ", "First Last\nNext Person"), "First Last|Next Person", "legacy space defaults to lines")
    T.eq(imported(true, ",", "First Last, Next Person,First Last"), "First Last|Next Person", "trim and deduplicate")
    T.eq(imported(false, " ", "One Two"), "One|Two", "other clients retain space delimiter")
end
