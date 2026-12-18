return function(T)
    local callbacks = {}
    local bg = { IsForever = true, Init = function(fn) callbacks[#callbacks+1] = fn end }
    local ns = { L = setmetatable({}, {__index=function(_, k) return k end}) }
    local env = setmetatable({BG=bg}, {__index=_G})
    setfenv(assert(loadfile("Core/BGNext/ForeverRaids.lua")), env)("BGNext", ns)
    local old = { boss9={zhuangbei1="misc"}, boss10={jine1="fine"},
        boss11={zhuangbei1="expense",jine1="expense-value",maijia1="discard"},
        boss12={jine4="overview"}, tradeTbl={{{FB="BDforever",b=9,i=1}}} }
    local v1 = bg.ResolveBillLayout("BDforever", old)
    T.eq(v1.version, 1, "unversioned ledger stays v1")
    T.eq(v1.misc, 9); T.eq(v1.fines,10); T.eq(v1.expense,11); T.eq(v1.overview,12)
    T.eq(old.tradeTbl[1][1].b,9,"bundle coordinate stays unchanged")
    local fresh = bg.NewForeverBill("BDforever", old, {retainExpenses=1,retainExpensesMoney=1})
    local v2 = bg.ResolveBillLayout("BDforever",fresh)
    T.eq(v2.bosses,9); T.eq(v2.misc,10); T.eq(v2.fines,11)
    T.eq(v2.expense,12); T.eq(v2.overview,13)
    T.eq(fresh.boss12.zhuangbei1,"expense"); T.eq(fresh.boss12.jine1,"expense-value")
    T.eq(fresh.boss12.maijia1,nil); T.eq(fresh.boss9,nil)
    T.eq(next(fresh.tradeTbl),nil,"new ledger never reuses old bundles")
    T.eq(old.boss9.zhuangbei1,"misc","constructor never rewrites old ledger")

    local function read(path)
        local f=assert(io.open(path,"rb")); local s=f:read("*a"); f:close(); return s
    end
    local db=read("Core/DB/DB.lua")
    local layout= assert(db:match("(BG%.Maxi%s*= 40.-)    %-%- 表格基础信息"))
    local accessor=assert(db:match("(local HopeMaxi%s+if BG%.IsWLK_80.-)    local function UnitRealm"))
    local function boot(saved)
        local callbacks={}
        local bg={IsForever=true, IsVanilla=true, difficultyTable={},diffIDTbl={},zaxiang={},fakuanIsFirst={},
            Init=function(fn) callbacks[#callbacks+1]=fn end}
        local ns={L=setmetatable({}, {__index=function(_,k) return k end})}
        local env=setmetatable({BG=bg,ns=ns,tinsert=table.insert},
            {__index=function(_,k) if k~="BiaoGe" then return _G[k] end end})
        setfenv(assert(loadfile("Core/BGNext/ForeverRaids.lua")),env)("BGNext",ns)
        setfenv(assert(loadstring(layout..accessor)),env)()
        bg.Boss={}; bg.FormatBossName=function(s) return s,0 end
        setfenv(assert(loadfile("Core/DB/DB_BossName_Forever.lua")),env)("BGNext",ns)
        env.BiaoGe={BDforever=saved} -- SavedVariables arrive AFTER file execution.
        for _,fn in ipairs(callbacks) do fn() end
        return bg,ns,env
    end
    local bg, ns, env=boot(old)
    T.eq(ns.Maxb.BDforever,10,"late-loaded old ledger controls keep fines at ten")
    T.eq(bg.GetMaxi("BDforever",9,true),15,"old miscellaneous capacity")
    T.eq(bg.GetMaxi("BDforever",10,true),8,"old fines capacity")
    T.eq(bg.GetMaxi("BDforever",11,true),8,"old expense capacity")
    T.eq(bg.GetMaxi("BDforever",12,true),5,"old overview capacity")
    T.eq(bg.Boss.BDforever.boss9.name2,ns.L["杂\n\n项"]:gsub("\n",""),"old misc label")
    local function widget()
        return {SetText=function() end,Hide=function() end}
    end
    for _, retain in ipairs({0,1}) do
        for _, money in ipairs({0,1}) do
            local bg,ns,env=boot(old)
            local bill=bg.NewForeverBill("BDforever")
            bill.billLayoutVersion=nil
            bill.boss11={zhuangbei1="expense",jine1="expense-value",maijia1="discard",loot1="discard"}
            bill.tradeTbl={{{FB="BDforever",b=9,i=1}}}
            env.BiaoGe={UBRSforever={tradeTbl={{{FB="BDforever",b=9,i=1},{FB="UBRSforever",b=1,i=1}}}},BDforever=bill,options={retainExpenses=retain,retainExpensesMoney=money}}
            bg.Frame={BDforever={}}; bg.DuiZhangFrame={BDforever={}}; bg.playerClass={}
            for b=1,22 do
                bill["boss"..b]=bill["boss"..b] or {}
                bg.Frame.BDforever["boss"..b]={}
                bg.DuiZhangFrame.BDforever["boss"..b]={}
                for _,field in ipairs({"zhuangbei1","maijia1","jine1","qiankuan1","guanzhu1","jine4"}) do
                    bg.Frame.BDforever["boss"..b][field]=widget()
                end
            end
            bg.GetFBinfo=function() return 10 end
            bg.UpdateAuctionLogFrame=function() end
            bg.auctionLogFrame={changeFrame=widget()}
            bg.UpdateButtonClearBiaoGeMoney=function() end
            local invalidated, reloaded=0,0
            bg.InvalidatePendingLoot=function() invalidated=invalidated+1 end
            bg.trade={many={{b=9}},autoAuction={{b=9}}}
            env.GetMoney=function() return 0 end; env.floor=math.floor
            env.GetServerTime=function() return 0 end
            env.Maxb=ns.Maxb; env.ReloadUI=function() reloaded=reloaded+1 end
            local clear=read("Core/Module/ClearBiaoGe.lua")
            local start=assert(clear:find("    function BG.ClearBiaoGeByIndex",1,true))
            local finish=assert(clear:find("    local function EnsureManualClear",start,true))
            setfenv(assert(loadstring(clear:sub(start,finish-1))),env)()
            -- Exercise the merged generation path during the real v1 replacement.
            setfenv(assert(loadfile("Core/BGNext/BillResetPrompt.lua")),env)()
            bg.BGNext.DB={billResetGeneration=7,billResetActivity={generation=7,at=0,scopes={}}}
            bg.ClearBiaoGe("biaoge","BDforever")
            T.eq(bg.BGNext.DB.billResetGeneration,8,"v1 full clear advances generation once")
            T.eq(bg.BGNext.DB.billResetActivity,nil,"v1 replacement discards old scope answers")
            local fresh=env.BiaoGe.BDforever
            T.eq(env.BiaoGe.UBRSforever.tradeTbl[1][1].FB,"UBRSforever","cross-table bundles drop stale deep references")
            T.eq(#env.BiaoGe.UBRSforever.tradeTbl[1],1,"other bundle items survive")
            T.eq(reloaded,1,"v1 full clear rebuilds the UI through reload")
            T.eq(fresh.billLayoutVersion,2); T.eq(next(fresh.tradeTbl),nil)
            T.eq(next(bg.trade.many),nil); T.eq(next(bg.trade.autoAuction),nil)
            T.eq(invalidated>0,true,"pending loot invalidated before replacement")
            T.eq(fresh.boss12 and fresh.boss12.zhuangbei1,retain==1 and "expense" or nil)
            T.eq(fresh.boss12 and fresh.boss12.jine1,retain==1 and money==1 and "expense-value" or nil)
            T.eq(fresh.boss12 and fresh.boss12.loot1,nil)
            local nextBG,nextNS=boot(fresh)
            T.eq(nextNS.Maxb.BDforever,11,"reload constructs nine boss widgets")
            T.eq(nextBG.GetMaxi("BDforever",8),4,"Sonya keeps two additional rows")
            T.eq(nextBG.GetMaxi("BDforever",9),2,"hidden boss has ordinary capacity")
        end
    end

    local source=read("tests/test_loot_item_cache.lua")
    source=source:sub(1,assert(source:find("\n    local f = fixture()",1,true))-1)
    source=source:gsub("return function%(test%)","",1)
    local fixture=assert(loadstring(source.."\nreturn fixture"))()
    for _,id in ipairs({269027,278613,278608,278917,278922,278923,278926,278986,278990,280573}) do
        for _,version in ipairs({1,2}) do
            local f=fixture("BDforever")
            f.bg.IsForever=true; f.bg.ForeverRaids=bg.ForeverRaids
            f.bg.ResolveBillLayout=bg.ResolveBillLayout
            if version==2 then f.env.BiaoGe.BDforever.billLayoutVersion=2 end
            for _,raid in ipairs(bg.ForeverRaids) do f.bg.Loot[raid.id]={N={}} end
            setfenv(assert(loadfile("Core/DB/DB_Loot_Forever.lua")),f.env)()
            -- 269027 is explicitly approved for reference inclusion; live acceptance pending.
            -- A quest-bound API result must still be filtered from every bill row.
            if id==269027 then
                f.ready=true; f.bindType=4
                f.emit("CHAT_MSG_LOOT","LOOT_ITEM_SELF:item:"..id); f.advance(.2)
                for b=1,16 do T.eq(f.item(b),nil,"quest-bound G2 remains filtered") end
                T.eq(f.bg.Loot.whitelist[id],nil,"G2 has no whitelist bypass")
                f.bindType=1
            end
            f.ready=true
            f.emit("CHAT_MSG_LOOT","LOOT_ITEM_SELF:item:"..id)
            f.advance(.2)
            T.eq(f.item(id==269027 and 8 or 9),"item:"..id,"hidden loot routes through the real event writer")
            T.eq(f.bg.ResolveBillLayout("BDforever",f.env.BiaoGe.BDforever).misc,
                version==1 and 9 or 10,"v1 miscellaneous and v2 boss nine remain distinct")
        end
    end
end
