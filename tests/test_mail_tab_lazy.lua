-- The batch-mail tab must not exist while the client finishes login.
-- On a zhCN/zhTW client Blizzard's mail localization runs during
-- VARIABLES_LOADED (after PLAYER_ENTERING_WORLD on a fresh login) and walks
-- MailFrame.numTabs / MailFrameTab<n>. An addon-written tab there taints the
-- rest of that login handler, including the gamepad interact-target setup.
return function(T)
    local file = assert(io.open("Core/Module/SendMail.lua", "rb"))
    local source = file:read("*a"):gsub("\r\n", "\n")
    file:close()
    local block = assert(source:match("\n(    %-%- TAB按钮\n.-)\n    %-%- 主界面\n"), "batch-mail tab block found")

    local function newText()
        local text = { points = {} }
        function text:ClearAllPoints() self.points = {} end
        function text:SetPoint(...) self.points[#self.points + 1] = { ... } end
        function text:GetPoint(index) local p = self.points[index or 1]; if p then return unpack(p) end end
        return text
    end
    local function newFrame(name)
        local frame = { name = name, hooks = {}, scripts = {}, Text = newText() }
        function frame:SetID(id) self.id = id end
        function frame:GetID() return self.id end
        function frame:SetPoint() end
        function frame:ClearAllPoints() end
        function frame:SetText(value) self.text = value end
        function frame:SetScript(kind, fn) self.scripts[kind] = fn end
        function frame:HookScript(kind, fn)
            self.hooks[kind] = self.hooks[kind] or {}
            table.insert(self.hooks[kind], fn)
        end
        function frame:IsShown() return true end
        return frame
    end

    local mailFrame = newFrame("MailFrame")
    mailFrame.numTabs = 2
    local tab1, tab2 = newFrame("MailFrameTab1"), newFrame("MailFrameTab2")
    tab1.Text:SetPoint("CENTER", tab1, "CENTER", 0, 5)
    tab2.Text:SetPoint("CENTER", tab2, "CENTER", 0, 5)
    local namedCreates = 0
    local env
    env = setmetatable({
        BG = {},
        MailFrame = mailFrame, MailFrameTab1 = tab1, MailFrameTab2 = tab2,
        GetLocale = function() return "zhCN" end,
        CreateFrame = function(_, name)
            local frame = newFrame(name)
            if name then
                namedCreates = namedCreates + 1
                rawset(env, name, frame)
            end
            return frame
        end,
        PanelTemplates_SetNumTabs = function(frame, count) frame.numTabs = count end,
        hooksecurefunc = function() end,
    }, { __index = _G })
    env._G = env

    local mainFrame = newFrame()
    local chunk = assert(loadstring(
        "local L, After, IsAddOnLoaded, mainFrame = ...\n" .. block))
    setfenv(chunk, env)
    chunk(setmetatable({}, { __index = function(_, key) return key end }),
        function(_, fn) fn() end, function() return false end, mainFrame)

    -- Login (PLAYER_ENTERING_WORLD) state: what Blizzard's localization would read.
    T.eq(mailFrame.numTabs, 2, "login leaves the Blizzard tab count untouched")
    T.eq(rawget(env, "MailFrameTab3"), nil, "login creates no MailFrameTab3 global")
    T.eq(env.BG.SendMailButton, nil, "batch tab is not built at login")
    T.eq(namedCreates, 0, "no named frame is created at login")
    T.eq(type(mailFrame.hooks.OnShow), "table", "mailbox show is followed with HookScript")

    local function showMail()
        for _, fn in ipairs(mailFrame.hooks.OnShow) do fn(mailFrame) end
    end
    showMail()
    local tab = rawget(env, "MailFrameTab3")
    T.eq(tab ~= nil, true, "first mailbox open creates the batch tab")
    T.eq(mailFrame.numTabs, 3, "first mailbox open registers the third tab")
    T.eq(env.BG.SendMailButton, tab, "batch tab is published once created")
    T.eq(tab.frame, mainFrame, "batch tab keeps its batch window reference")
    T.eq(tab:GetID(), 3, "batch tab id follows the native tabs")
    local _, _, _, _, y = tab.Text:GetPoint(1)
    T.eq(y, 5, "batch tab text follows the native tab text anchor")

    showMail()
    T.eq(namedCreates, 1, "reopening the mailbox does not create another tab")
    T.eq(mailFrame.numTabs, 3, "reopening keeps three tabs")
end
