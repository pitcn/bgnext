return function(test)
    local previous = {}
    local function global(k, v) previous[k] = {_G[k]}; _G[k] = v end
    local L = setmetatable({}, {__index=function(_,k) return k end})
    local function cell(text)
        return {text=tostring(text or ''), GetText=function(s) return s.text end,
            SetText=function(s,v) s.text=tostring(v) end, Show=function() end}
    end
    local popup, combat, notice
    global('StaticPopupDialogs', {})
    global('StaticPopup_Show', function(_,_,_,data) popup=data end)
    global('StaticPopup_Hide', function() popup=nil end)
    global('InCombatLockdown', function() return combat end)
    global('IsInRaid', function() return true end)
    global('GetServerTime', function() return 1000 end)
    global('GetItemInfo', function() return nil,nil,nil,nil,nil,nil,nil,nil,nil,'icon' end)
    global('GetItemInfoInstant', function() return nil,nil,nil,nil,'icon' end)
    global('strfind', string.find)
    global('BG', {BGNext={}, FB1='MC', realmName='R', Frame={MC={}},
        playerClass={}, Boss={MC={boss1={color='ffffff',name2='Boss'},boss2={color='ffffff',name2='Misc'}}}})
    global('BiaoGe', {MC={boss1={},boss2={}}, options={autoTrade=1}})
    dofile('Core/BGNext/PlayerIdentity.lua')
    BG.BGNext.BillBuyer={set=function(edit,buyer) edit:SetText(buyer) end}
    BG.GetMaxi=function() return 1 end
    BG.IsAutoCreateBill=function() return false end
    BG.RegisterEvent=function() end
    BG.SendSystemMessage=function(text) notice=text end
    BG.STC_dis=function(s) return s end
    BG.CancelGuanZhuAndHopeInTrade=function() end
    local color={SetNormalColor=function() end,SetFalseColor=function() end,SetGreenColor=function() end}
    BG.tradeSeeFrame={frame=color,CheckButton={GetChecked=function() return true end},
        fakuanButton={},refundButton={}}
    BG.trade={player='Leader',target='Buyer',targetmoney=250,playermoney=0,
        playeritems={{link='item:100'}},targetitems={},autoAuction={},many={},playerinfo={},targetinfo={}}
    local f=assert(io.open('Core/Module/Trade.lua','rb')); local source=f:read('*a'); f:close()
    local start=source:find('        -- Ordinary trade confirmation',1,true) or source:find('        function BG.GetTradeSeeText',1,true)
    local finish=assert(source:find('\n    end\n\n    -- 欠款输入框',start,true))
    local code=source:sub(start,finish-1)
    local env=setmetatable({L=L, Maxb={MC=2}, GetItemID=function(link) return tonumber((link or ''):match('item:(%d+)')) end,
        GetClassRGB=function() return 1,1,1 end, SetClassCFF=function(s) return s end,
        AddTexture=function() return '' end, RR='', RN='\n', NN='\n', format=string.format,tinsert=table.insert}, {__index=_G})
    local chunk=assert(loadstring(code)); setfenv(chunk,env); chunk()
    local finishStart=assert(source:find('            function BG.FinishTradeAccounting',1,true))
    local finishEnd=assert(source:find('            function BG.tradeSeeFrame.frame:SaveMoney',finishStart,true))
    local complete=assert(loadstring(source:sub(finishStart,finishEnd-1))); setfenv(complete,env); complete()
    local function reset()
        popup,combat=nil,false
        BiaoGe.MC={boss1={maijia1='Buyer',jine1='250'},boss2={},tradeTbl={}}
        for b=1,2 do
            BG.Frame.MC['boss'..b]={zhuangbei1=cell('item:100'),maijia1=cell(b==1 and 'Buyer' or ''),
                jine1=cell(b==1 and '250' or ''),qiankuan1=cell()}
        end
        BG.trade.many={}
    end
    reset()
    BG.GetTradeSeeText(true)
    test.eq(popup~=nil,true,'ordinary duplicate asks before writing')
    test.eq(BiaoGe.MC.boss2.jine1,nil,'pending does not increase income')
    local data=popup
    StaticPopupDialogs.BGNEXT_ORDINARY_TRADE_DUPLICATE.OnCancel(nil,data)
    test.eq(BiaoGe.MC.boss2.jine1,nil,'already recorded does not add income')
    reset(); BG.GetTradeSeeText(true); data=popup
    StaticPopupDialogs.BGNEXT_ORDINARY_TRADE_DUPLICATE.OnHide()
    StaticPopupDialogs.BGNEXT_ORDINARY_TRADE_DUPLICATE.OnAccept(nil,data)
    test.eq(BiaoGe.MC.boss2.jine1,nil,'ESC/hide invalidates positive callback')
    reset(); BG.GetTradeSeeText(true)
    data=popup
    StaticPopupDialogs.BGNEXT_ORDINARY_TRADE_DUPLICATE.OnAccept(nil,data)
    test.eq(BiaoGe.MC.boss2.jine1,250,'explicit second copy writes normally')
    StaticPopupDialogs.BGNEXT_ORDINARY_TRADE_DUPLICATE.OnAccept(nil,data)
    test.eq(BiaoGe.MC.boss2.jine1,250,'callback is single use')
    reset()
    BiaoGe.MC.auctionLog={{trade=false}}
    BG.GetTradeSeeText(true); data=popup
    -- The real completion handler marks delivery after SaveMoney opens the dialog.
    BiaoGe.MC.auctionLog[1].trade=true
    StaticPopupDialogs.BGNEXT_ORDINARY_TRADE_DUPLICATE.OnAccept(nil,data)
    test.eq(BiaoGe.MC.boss2.jine1,250,'normal post-completion delivery update does not invalidate choice')
    for _,mutation in ipairs({'row','bill','clear','combat','buyer','disabled'}) do
        reset(); BG.GetTradeSeeText(true); data=popup
        if mutation=='row' then BG.Frame.MC.boss2.maijia1:SetText('Changed')
        elseif mutation=='bill' then BiaoGe.MC.boss2.zhuangbei1='item:300'
        elseif mutation=='clear' then BiaoGe.MC={boss1={},boss2={}}
        elseif mutation=='combat' then combat=true
        elseif mutation=='disabled' then BiaoGe.options.autoTrade=0
        else BG.trade.target='Other' end
        StaticPopupDialogs.BGNEXT_ORDINARY_TRADE_DUPLICATE.OnAccept(nil,data)
        test.eq(BiaoGe.MC.boss2.jine1,nil,'changed '..mutation..' safely cancels')
        BG.trade.target='Buyer'
        BiaoGe.options.autoTrade=1
    end
    reset(); BiaoGe.MC.boss1.jine1='200'; BG.Frame.MC.boss1.jine1:SetText('200')
    BG.GetTradeSeeText(true)
    test.eq(popup,nil,'different amount has no interruption')
    test.eq(BiaoGe.MC.boss2.jine1,250,'no duplicate writes directly')
    reset()
    BG.trade.playeritems={{link='item:200'},{link='item:100'}}
    BG.GetMaxi=function(_,b) return b==1 and 2 or 1 end
    BG.Frame.MC.boss1.zhuangbei2=cell('item:200')
    BG.Frame.MC.boss1.maijia2=cell()
    BG.Frame.MC.boss1.jine2=cell()
    BG.Frame.MC.boss1.qiankuan2=cell()
    BG.GetTradeSeeText(true)
    test.eq(popup~=nil,true,'a later bundle item also checks existing same-price records')
    test.eq(BiaoGe.MC.boss1.jine2,nil,'bundle confirmation is atomic before any income is added')
    data=popup
    StaticPopupDialogs.BGNEXT_ORDINARY_TRADE_DUPLICATE.OnAccept(nil,data)
    test.eq(BiaoGe.MC.boss1.jine2,250,'second bundle records numeric total once')
    test.eq(BiaoGe.MC.boss2.jine1,L['打包交易'],'second bundle preserves bundle labels')
    test.eq(#BiaoGe.MC.tradeTbl,1,'delayed confirmation persists one bundle association')
    test.eq(#BiaoGe.MC.tradeTbl[1],2,'bundle association includes both written rows')

    BG.GetMaxi=function() return 1 end
    BG.trade.playeritems={{link='item:100'}}
    reset(); BG.GetTradeSeeText(true); data=popup
    BG.trade.target=nil
    StaticPopupDialogs.BGNEXT_ORDINARY_TRADE_DUPLICATE.OnAccept(nil,data)
    test.eq(BiaoGe.MC.boss2.jine1,nil,'no write after losing the pending partner')
    test.eq(notice,L["无法确认交易对象，已跳过自动记账，请手动核对账单。"],'manual check after losing the pending partner')
    local saveEnd=assert(source:find('            BG.tradeSeeFrame.frame:SetNormalColor()',finishEnd,true))
    local loadSave=assert(loadstring(source:sub(finishEnd,saveEnd-1))); setfenv(loadSave,env); loadSave()
    local manual=L["无法确认交易对象，已跳过自动记账，请手动核对账单。"]
    local function missingPartner(target, bundle)
        reset()
        BG.trade.target=target
        BG.tradeQianKuanEdit=cell('20')
        BG.trade.playeritems={{link='item:100'}}
        BG.Frame.MC.boss1.zhuangbei1=cell('item:999')
        if bundle then
            BG.Frame.MC.boss1.zhuangbei1=cell('item:200')
            BG.Frame.MC.boss1.maijia1=cell()
            BG.Frame.MC.boss1.jine1=cell()
            BiaoGe.MC.boss1={}
            BG.trade.playeritems[2]={link='item:200'}
        end
        notice=nil
        local previewOK,preview=pcall(BG.GetTradeSeeText)
        local saveOK=pcall(color.SaveMoney,color)
        test.eq(BiaoGe.MC.boss2.jine1,nil,'unknown partner never writes income')
        test.eq(BiaoGe.MC.boss2.qiankuan1,nil,'unknown partner never writes debt')
        test.eq(BG.Frame.MC.boss2.maijia1:GetText(),'','no buyer written')
        test.eq(BG.Frame.MC.boss2.jine1:GetText(),'','no amount displayed')
        if bundle then
            test.eq(BiaoGe.MC.boss1.jine1,nil,'bundle stays empty')
            test.eq(BG.Frame.MC.boss1.maijia1:GetText(),'','bundle buyer stays empty')
        end
        test.eq(#BiaoGe.MC.tradeTbl,0,'no bundle association')
        test.eq(popup,nil,'no duplicate dialog')
        test.eq(previewOK,true,'preview safe')
        test.eq(preview,manual,'preview manual check')
        test.eq(saveOK,true,'save safe')
        test.eq(notice,manual,'manual check even when normal trade notices are disabled')
    end
    for _,bundle in ipairs({false,true}) do
        missingPartner(nil,bundle)
        missingPartner('',bundle)
        missingPartner('   ',bundle)
    end
    reset()
    BG.tradeQianKuanEdit=nil
    BG.trade.target='Buyer'
    BG.trade.player=nil
    BG.trade.playeritems={}
    BG.trade.targetitems={{link='item:100'}}
    BG.trade.playermoney=260
    BG.trade.targetmoney=0
    notice=nil
    color:SaveMoney()
    test.eq(BiaoGe.MC.boss2.jine1,nil,'unreadable own buyer cannot leave an ownerless purchase')
    test.eq(notice,manual,'unknown buyer prompts manual check')
    BG.trade.targetitems={}
    BG.tradeSeeFrame.fakuanButton.isChoose=true
    notice=nil
    test.eq(BG.GetTradeSeeText(),manual,'unknown payer cannot be formatted in a fine preview')
    color:SaveMoney()
    test.eq(notice,manual,'unknown payer skips fine without modifying the bill')
    BG.tradeSeeFrame.fakuanButton.isChoose=false

    reset()
    BG.trade.player='Leader'
    BG.trade.autoAuction={
        {player='Buyer',link='item:100',b=2,i=1,money=250,qiankuan=0},
        {link='item:200',b=1,i=1,money=30,qiankuan=0},
    }
    notice=nil
    color:SaveMoney()
    test.eq(BiaoGe.MC.boss2.jine1,nil,'preflight the whole auction bundle before the first row')
    test.eq(BiaoGe.MC.boss1.jine1,'250','invalid auction buyer preserves the other row')
    test.eq(notice,manual,'incomplete auction rows prompt manual check')
    -- Run real capture, settlement and bill handlers in registration order.
    -- A protected string must be rejected even when Lua reports type "string".
    local events={}
    local function fire(event,...)
        for _,fn in ipairs(events[event]) do fn(nil,event,...) end
    end
    local secret='Protected Name'
    local mode
    global('issecretvalue',function(v) return v==secret end)
    global('GetUnitName',function()
        if mode=='known' then return 'Plain Test' end
        if mode=='protected' then return secret end
    end)
    global('UnitName',function()
        if mode=='known' then return 'Plain','Test' end
        if mode=='protected' then return secret,'Test' end
    end)
    global('ERR_TRADE_COMPLETE','complete')
    global('GetTargetTradeMoney',function() return 2500000 end)
    global('GetPlayerTradeMoney',function() return 0 end)
    global('GetTradeTargetItemLink',function() end)
    global('GetTradePlayerItemLink',function(i) if i==1 then return 'item:100' end end)
    global('GetTradePlayerItemInfo',function() return nil,nil,1 end)
    local init=assert(io.open('Core/DB/Init.lua','rb'))
    local names=assert(init:read('*a'):match('(function BG.GN%(unit%).-)\nBG.playerName'))
    init:close()
    assert(loadstring(names))()
    local life=dofile('Core/BGNext/DataLifecycle.lua')
    dofile('Core/BGNext/CurrentTrade.lua')
    BG.FB2='MC'
    BG.Init=function(fn) fn() end
    BG.RegisterEvent=function(event,fn)
        events[event]=events[event] or {}
        table.insert(events[event],fn)
    end
    dofile('Core/BGNext/TradeCapture.lua')
    dofile('Core/BGNext/CurrentSettlementRuntime.lua')
    BG.RegisterEvent('UI_INFO_MESSAGE',function() color:SaveMoney() end)
    for _,forever in ipairs({true,false}) do
        BG.IsForever=forever
        for _,initial in ipairs({'known','missing','protected'}) do
            reset()
            BG.Frame.MC.boss1.zhuangbei1=cell('item:999')
            BiaoGe.MC.raidRoster={realm='R',time=950,roster={'Plain Test',secret}}
            local root=life.ensureRoot({})
            BG.BGNext.DB=root
            local original=root.currentSettlement
            mode=initial
            notice=nil
            fire('TRADE_SHOW')
            if initial=='known' then mode='missing' end
            BG.trade={player='Leader',target=BG.GN('NPC'),targetmoney=250,playermoney=0,
                playeritems={{link='item:100',count=1}},targetitems={},autoAuction={},many={}}
            fire('TRADE_ACCEPT_UPDATE',1,1)
            fire('TRADE_CLOSED')
            fire('UI_INFO_MESSAGE',nil,ERR_TRADE_COMPLETE)
            if initial=='known' then
                test.eq(BG.Frame.MC.boss2.maijia1:GetText(),'Plain Test','captured name survives close')
                test.eq(BiaoGe.MC.boss2.jine1,250,'captured trade writes full amount')
                test.eq(#root.currentSettlement.trades,1,'one real settlement row')
                test.eq(root.currentSettlement.trades[1].player,'Plain Test','same partner in settlement')
                test.eq(notice,nil,'no warning for a known partner')
            else
                test.eq(BiaoGe.MC.boss2.jine1,nil,'no income for '..initial)
                test.eq(root.currentSettlement,original,'no settlement replacement for '..initial)
                test.eq(original.raidId,nil,'no settlement started for '..initial)
                test.eq(#original.trades,0,'no settlement row for '..initial)
                test.eq(notice,manual,'manual check for '..initial)
            end
        end
    end
    -- Re-read at click time: the previously visible unit may have disappeared.
    local buttonStart=assert(source:find('BG.tradeQianKuanListFrame.ButtonClearAll = bt',1,true))
    local buttonEnd=assert(source:find('bt:SetScript("OnEnter"',buttonStart,true))
    local requested
    env.bt={SetScript=function(self,_,fn) self.click=fn end}
    env.UnitClass=function() return "Test","TEST" end
    env.GetClassColor=function() return 1,1,1,"ffffffff" end
    env.EnsureClearAllQianKuan=function() requested=true end
    BG.tradeQianKuanListFrame={Text2={text=cell('20')}}
    local setup=assert(loadstring(source:sub(buttonStart,buttonEnd-1)))
    setfenv(setup,env); setup()
    BG.IsForever=true
    mode='protected'
    env.bt.click()
    test.eq(requested,nil,'unknown target cannot open a debt confirmation')
    mode='known'
    env.bt.click()
    test.eq(requested,true,'known target keeps normal debt confirmation')
    local showStart=assert(source:find('        BG.trade.showedOverpayWarning = nil',1,true))
    local showEnd=assert(source:find('        BG.ResetAuctionTradeMoneyText()',showStart,true))
    local show=assert(loadstring(source:sub(showStart,showEnd-1)))
    setfenv(show,env)
    local selected
    env.player='Lead Test'
    BG.ImMLorLeader=function() return true end
    BG.GetTargetAuctionTradeItems=function(name) selected=name end
    mode='protected'
    show()
    test.eq(selected,nil,'missing partner never selects the leader as buyer')
    BG.IsForever=false
    show()
    test.eq(selected,nil,'protected full name must not become a table key')
    mode='known'
    show()
    test.eq(selected,'Plain Test','leader selects the current partner')
    BG.ImMLorLeader=function() return false end
    show()
    test.eq(selected,env.player,'member keeps own auction items')
    for k,v in pairs(previous) do _G[k]=v[1] end
end
