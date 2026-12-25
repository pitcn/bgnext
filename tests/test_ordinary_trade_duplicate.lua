return function(test)
    local previous = {}
    local function global(k, v) previous[k] = {_G[k]}; _G[k] = v end
    local L = setmetatable({}, {__index=function(_,k) return k end})
    local function cell(text)
        return {text=tostring(text or ''), GetText=function(s) return s.text end,
            SetText=function(s,v) s.text=tostring(v) end, Show=function() end}
    end
    local popup, combat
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
    for k,v in pairs(previous) do _G[k]=v[1] end
end
