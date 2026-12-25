-- Execute the actual equipment and amount edit handlers with synthetic cells.
return function(test)
    local old = BG
    BG = { BGNext = {}, Frame = { MC = { boss3 = {} } }, realmName = 'R', raidRosterInfo = {{name='Current'}} }
    local P = dofile('Core/BGNext/BillResetPrompt.lua')
    local f = assert(io.open('Core/FBUI/FBUIfunction.lua', 'rb'))
    local source = f:read('*a'):gsub('\r\n','\n'); f:close()
    local helper = assert(source:match('(local function recordBillEdit.-)\nlocal p = {}'))
    local equipment = assert(source:match('(local function OnTextChanged.-)\nfunction BG.FBZhuangBeiUI'))
    local amountStart = assert(source:find('function BG.FBJinEUI',1,true))
    local first = assert(source:find('    bt:SetScript("OnTextChanged"',amountStart,true))
    local last = assert(source:find('    bt:SetScript("OnMouseDown"',first,true))
    local saved = { options = {}, MC = { boss1 = { jine1 = 250 }, boss3 = {} } }
    local clock = 1000
    local function noop() end
    for _, key in ipairs({'UpdateTwo0','BindOnEquip','LevelText','IsHave','UpdateFilter'}) do BG[key]=noop end
    for _, key in ipairs({'GetTotalIncome','GetTotalExpenditure','GetNetIncome','GetWages'}) do BG[key]=function() return 0 end end
    local widget = { FB='MC',bossnum=1,i=1,text='500',icon={SetTexture=noop} }
    function widget:GetText() return self.text end
    function widget:HasFocus() return false end
    function widget:SetScript(_,fn) self.changed=fn end
    for i=1,5 do BG.Frame.MC.boss3['jine'..i]={SetText=noop,SetCursorPosition=noop} end
    local env = setmetatable({BG=BG,BiaoGe=saved,Maxb={MC=1},FB='MC',b=1,t=1,i=1,bt=widget,
        BossNum=function() return 1 end,GetItemID=function() end,GetServerTime=function() return clock end}, {__index=_G})
    local chunk = assert(loadstring(helper .. '\n' .. source:sub(first,last-1)))
    setfenv(chunk,env); chunk()
    widget.changed(widget)
    test.eq(saved.MC.lastAccountingAt,1000,'real amount handler stamps a write')
    test.eq(saved.MC.raidRoster.roster[1],'Current','first write stores only current team')
    clock=1100; widget.changed(widget)
    test.eq(saved.MC.lastAccountingAt,1000,'same amount rendering does not refresh')
    local run = assert(loadstring(helper .. '\n' .. equipment .. '\nreturn OnTextChanged'))
    setfenv(run,env); local onEquipment=run()
    widget.text='Manual equipment'; onEquipment(widget)
    test.eq(saved.MC.lastAccountingAt,1100,'real equipment handler stamps a write')
    clock=1200; widget.bossnum=3; widget.changed(widget)
    test.eq(saved.MC.lastAccountingAt,1100,'derived overview totals never refresh')
    BG=old
end
