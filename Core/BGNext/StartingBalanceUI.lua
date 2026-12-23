local _, ns = ...
local L = ns.L
local M, controller, request = {}, nil, nil
local function N() return BG.BGNext end
local function store() return N().StartingBalance end
local function safe()
    return not InCombatLockdown() and not UnitIsDeadOrGhost("player")
end
local function context()
    local c = controller.context() or { fb = BG.FB1, id = 0, diff = 0 }
    return c
end
local function stamp()
    local s = N().DB.startingBalance or {}
    return tostring(s.confirmed and s.confirmed.id) .. ":" .. tostring(s.pending and s.pending.id)
end
local function amount(r, title)
    if not r then return title .. "\n" .. L["尚未记录"] end
    local money = string.format(L["%d金%d银%d铜"], math.floor(r.money / 10000), math.floor(r.money / 100) % 100, r.money % 100)
    return title .. "\n" .. string.format(L["角色：%s；服务器：%s\n表格：%s；副本：%s；难度：%s\n实际记录时间：%s\n余额：%s；来源：%s"],
        r.player, r.realm, BG.GetFBinfo(r.fb, "shortName") or r.fb,
        r.instance ~= 0 and r.instance or L["未识别"], r.diff ~= 0 and r.diff or L["未识别"],
        date("%Y-%m-%d %H:%M:%S", r.at), money, r.source == "entry" and L["稳定入本采样"] or L["手动记录当前余额"])
end
function M.cancelConfirmation()
    request = nil
    if M.frame then M.refresh() end
end
function M.refresh()
    if not M.entry then return end
    local root = N().DB
    store().prune(root, GetServerTime())
    local s = root.startingBalance or {}
    M.entry:SetText(s.pending and L["起始金额：待确认"] or L["起始金额"])
    M.entry:SetSize(math.max(120, M.entry:GetFontString():GetStringWidth() + 24), 25)
    if not M.frame then return end
    local f = M.frame
    local text = amount(s.confirmed, s.pending and L["已确认金额（新归属确认前保留）"] or L["已确认的本团起始金额"])
        .. "\n\n" .. amount(s.pending, L["入本后余额，尚未确认"])
        .. "\n\n" .. L["记录的是实际采样时点余额，不保证是开团前金额。确认新团金额后删除旧团金额，不提供跨团回看。"]
    if request then text = text .. "\n\n" .. request.message end
    f.message:SetText(text)
    f:SetSize(760, math.max(400, f.message:GetStringHeight() + 180))
    for _, b in ipairs({ f.confirm, f.manual, f.clear, f.auto }) do if request then b:Hide() else b:Show() end end
    if request then f.accept:Show(); f.cancel:Show() else f.accept:Hide(); f.cancel:Hide() end
    local enabled = not (root.settings and root.settings.autoStartingBalance == false)
    f.auto:SetText(enabled and L["自动留待确认余额：开启"] or L["自动留待确认余额：关闭"])
    f.auto:SetSize(math.max(240, f.auto:GetFontString():GetStringWidth() + 30), 25)
end
local function review(kind)
    if not safe() then return end
    local root, c = N().DB, context()
    store().prune(root, GetServerTime())
    local r = { kind = kind, root = root, stamp = stamp(), sequence = root.startingBalanceSequence,
        fb = BG.FB1, instance = c.id, diff = c.diff, player = BG.playerName, realm = BG.realmName }
    if kind == "pending" then
        local p = root.startingBalance and root.startingBalance.pending
        if not p or p.player ~= BG.playerName or p.realm ~= BG.realmName or p.fb ~= BG.FB1 then return end
        r.id = p.id
        r.message = L["确认这是本团起始金额？旧团金额将被删除，无法回看。"]
    elseif kind == "manual" then
        local ok, money = pcall(GetMoney)
        if not ok then return end
        c = { fb = BG.FB1, id = c.id, diff = c.diff, player = BG.playerName, realm = BG.realmName }
        r.sample = store().sample(root, c, money, GetServerTime(), "manual")
        if not r.sample then return end
        r.sequence = root.startingBalanceSequence
        r.message = amount(r.sample, L["手动记录当前余额"])
            .. "\n" .. L["以现在的余额替换起始金额？记录时间会改为现在，旧金额和待确认余额将被删除。"]
    else
        r.message = L["删除起始金额和待确认余额？此操作不可恢复。"]
    end
    request = r
    M.refresh()
end
local function accept()
    local r = request
    request = nil
    if not r then return end
    local root, c = N().DB, context()
    store().prune(root, GetServerTime())
    if safe() and r.root == root and r.stamp == stamp() and r.sequence == root.startingBalanceSequence
        and r.fb == BG.FB1 and r.player == BG.playerName and r.realm == BG.realmName
        and r.instance == c.id and r.diff == c.diff then
        if r.kind == "pending" then store().confirm(root, r.id, GetServerTime())
        elseif r.kind == "manual" then store().replace(root, r.sample, GetServerTime())
        else store().clear(root) end
    end
    M.refresh()
end
local function button(f, key, label, x, y, handler)
    local b = BG.CreateButton(f)
    b:SetText(L[label])
    b:SetSize(math.max(120, b:GetFontString():GetStringWidth() + 30), 25)
    b:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x, y)
    b:SetScript("OnClick", handler)
    f[key] = b
    return b
end
local function show()
    if not M.frame then
        local f = CreateFrame("Frame", "BGNextStartingBalanceFrame", UIParent, "BackdropTemplate")
        M.frame = f
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        f:SetFrameStrata("HIGH")
        f:EnableMouse(true)
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\ChatFrame\\ChatFrameBackground", edgeSize = 1 })
        f:SetBackdropColor(0, 0, 0, 0.95)
        f:SetBackdropBorderColor(1, 1, 1, 0.5)
        local title = f:CreateFontString(nil, "OVERLAY")
        title:SetFont(BIAOGE_TEXT_FONT, 16, "OUTLINE"); title:SetPoint("TOP", f, "TOP", 0, -12); title:SetText(L["起始金额"])
        f.message = f:CreateFontString(nil, "OVERLAY")
        f.message:SetFont(BIAOGE_TEXT_FONT, 14, "OUTLINE")
        f.message:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -42)
        f.message:SetWidth(720); f.message:SetJustifyH("LEFT"); f.message:SetWordWrap(true)
        button(f, "confirm", "确认待定余额", 20, 86, function() review("pending") end)
        f.manual = button(f, "manual", "手动记录当前余额", 0, 86, function() review("manual") end)
        f.manual:ClearAllPoints()
        f.manual:SetPoint("LEFT", f.confirm, "RIGHT", 12, 0)
        button(f, "auto", "自动留待确认余额：开启", 20, 49, function()
            local root = N().DB
            root.settings = root.settings or {}
            root.settings.autoStartingBalance = root.settings.autoStartingBalance == false
            controller.invalidate()
            M.refresh()
        end)
        button(f, "clear", "删除金额记录", 20, 12, function() review("clear") end)
        local close = button(f, "close", "关闭", 0, 12, function() f:Hide() end)
        close:ClearAllPoints()
        close:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -20, 12)
        button(f, "accept", "确认", 20, 86, accept)
        f.cancel = button(f, "cancel", "取消", 0, 86, M.cancelConfirmation)
        f.cancel:ClearAllPoints()
        f.cancel:SetPoint("LEFT", f.accept, "RIGHT", 12, 0)
        f:SetScript("OnHide", M.cancelConfirmation)
        N().ClientCompat.registerEscClose("BGNextStartingBalanceFrame")
    end
    M.refresh()
    M.frame:Show()
end
function M.install(c)
    controller = c
    M.entry = BG.CreateButton(BG.FBMainFrame)
    M.entry:SetPoint("TOPLEFT", BG.ButtonQingKong, "BOTTOMLEFT", 0, -3)
    M.entry:SetScript("OnClick", show)
    M.refresh()
    M.entry:Show()
    local elapsed = 0
    local monitor = CreateFrame("Frame")
    monitor:SetScript("OnUpdate", function(_, delta)
        elapsed = elapsed + delta
        if elapsed >= 60 then elapsed = 0; M.refresh() end
    end)
end
BG.BGNext.StartingBalanceUI = M
return M
