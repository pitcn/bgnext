return function(T)
    local keys={'BG','CreateFrame','C_Item','C_Timer','GetItemInfo','GetItemInfoInstant','GameTooltip'}
    local old={};for _,key in ipairs(keys) do old[key]=_G[key] end
    local okay,reason=pcall(function()
        local frames,callbacks,timers,requests={},{},{},{}
        local function widget(parent)
            local f={parent=parent,shown=true,scripts={},events={},width=1000,height=800}
            frames[#frames+1]=f
            function f:SetPoint(...) self.point={...} end
            function f:SetAllPoints(p) self.width=p.width;self.height=p.height end
            function f:SetSize(w,h) self.width=w;self.height=h end
            function f:SetWidth(w) self.width=w end
            function f:SetHeight(h) self.height=h end
            function f:GetWidth() return self.width end
            function f:GetHeight() return self.height end
            function f:SetText(s) self.text=s end
            function f:GetText() return self.text end
            function f:ClearFocus() self.focused=false end
            function f:GetStringWidth() return #(self.text or '')*6 end
            function f:GetFontString() return self end
            function f:GetFrameLevel() return 1 end
            function f:SetEnabled(value) self.enabled=value end
            function f:SetScript(event,fn) self.scripts[event]=fn end
            function f:RegisterEvent(event) self.events[event]=true end
            function f:UnregisterAllEvents() self.events={} end
            function f:IsShown() return self.shown end
            function f:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
            function f:SetShown(value)
                if self.shown==value then return end
                self.shown=value
                local fn=self.scripts[value and 'OnShow' or 'OnHide'];if fn then fn(self) end
            end
            function f:Show() self:SetShown(true) end
            function f:Hide() self:SetShown(false) end
            function f:CreateFontString() return widget(self) end
            for _,key in ipairs({'SetFont','SetJustifyH','SetWordWrap','SetFrameLevel','SetBackdrop',
                'SetBackdropColor','EnableMouseWheel','EnableMouse','SetAutoFocus','SetNumeric',
                'SetMaxLetters','SetFontObject'}) do f[key]=function() end end
            return f
        end
        CreateFrame=function(_,_,parent) return widget(parent) end
        local infoReady=false
        C_Item={GetItemInfo=function(id)
            if id==2 and not infoReady then return nil end
            return 'Equipment '..id,'item:'..id,nil,nil,nil,nil,nil,nil,'INVTYPE_HEAD'
        end,RequestLoadItemDataByID=function(id) requests[#requests+1]=id end}
        C_Timer={NewTimer=function(_,fn)
            local timer={callback=fn,Cancel=function(self) self.cancelled=true end}
            timers[#timers+1]=timer;return timer
        end}
        GetItemInfo=nil;GetItemInfoInstant=nil;GameTooltip=nil
        for _,family in ipairs({'IsTitan','IsForever'}) do
            frames={};requests={}
            local ns={L=setmetatable({}, {__index=function(_,key) return key end}),Maxb={A=3,B=3}}
            BG={BGNext={},[family]=true,FB1='A',FBtable={'A','B'},
                FBtable2={{FB='A',localName='Raid A'},{FB='B',localName='Raid B'}},
                difficultyTable={A={'N','H'},B={'N'}},
                Loot={A={N={boss1={1,2}},H={boss1={1}}},B={N={boss1={3}}}},
                Boss={A={boss1={name2='Boss A'}},B={boss1={name2='Boss B'}}},
                Init2=function(fn) callbacks[#callbacks+1]=fn end,
                CreateButton=function(parent) return widget(parent) end,
                Create_TabButton=function(num,label,panel,width)
                    T.eq(num,8);local bt=widget(BG.MainFrame);bt:SetText(label);bt:SetWidth(width)
                    bt:SetScript('OnClick',function() panel:Show() end);return bt
                end,
            }
            BG.MainFrame=widget()
            if family=='IsForever' then BG.ForeverRaids={{id='A',bosses={'Boss A'}},{id='B',bosses={'Boss B'}}} end
            dofile('Core/BGNext/WishlistBrowse.lua')
            dofile('Core/BGNext/ItemLibraryNamesData.lua');dofile('Core/BGNext/ItemLibraryNames.lua')
            dofile('Core/BGNext/ItemLibrary.lua')
            local M=assert(loadfile('Core/BGNext/ItemLibraryUI.lua'))('BGNext',ns)
            callbacks[#callbacks]()
            local view=M.view
            T.eq(view.frame:IsShown(),false,'catalog remains lazy')
            T.eq(#requests,0)
            view.entry.scripts.OnClick()
            T.eq(view.frame.events.GET_ITEM_INFO_RECEIVED,true)
            T.eq(#view.controller.rows,3,'both raids available without changing the ledger')
            T.eq(#requests,1)
            local hovered
            for _,frame in ipairs(frames) do if frame.entry and frame.entry.itemId==1 then hovered=frame;break end end
            local lines={}
            GameTooltip={SetOwner=function() end,SetHyperlink=function() end,Show=function() end,
                Hide=function() end,AddLine=function(_,line) lines[#lines+1]=line end}
            hovered.scripts.OnEnter(hovered)
            T.eq(#lines,2,'tooltip preserves all visible sources when the row text is clipped')
            view.controller:setFilter('raidId','B')
            T.eq(#view.controller.rows,1);T.eq(BG.FB1,'A')
            T.eq(BG.BGNext.DB,nil,'browsing never creates personal storage')
            view.controller:setFilter('raidId',nil)
            view.controller:setFilter('group','HEAD')
            infoReady=true
            view.frame.scripts.OnEvent(view.frame,'GET_ITEM_INFO_RECEIVED',2,true)
            timers[#timers].callback()
            T.eq(#view.controller.rows,3)
            local function find(label)
                for _,frame in ipairs(frames) do
                    if frame.text==label and frame.scripts.OnClick then return frame end
                end
                error('missing control: '..label)
            end
            BG.Loot.A.Currency={[4]={currencyID=12,count=3}}
            view:refresh()
            find('全部来源类型').scripts.OnClick()
            find('货币兑换').scripts.OnClick()
            T.eq(#view.controller.rows,1,'UI category selects existing currency rewards')
            T.eq(view.controller.rows[1].itemId,4)
            T.eq(BG.FB1,'A','source browsing leaves ledger context untouched')
            find('重置目录筛选').scripts.OnClick()
            T.eq(view.controller.category,nil)
            T.eq(#view.controller.rows,4,'reset restores cached catalog without source loss')
            find('仅装绑：关').scripts.OnClick()
            T.eq(view.controller.boeOnly,true,'UI binding filter is connected')
            find('重置目录筛选').scripts.OnClick()
            view.levelInput:SetText('200')
            view.levelInput.scripts.OnEnterPressed(view.levelInput)
            T.eq(view.controller.minLevel,200,'Enter applies minimum item level')
            view.levelInput:SetText('-1')
            view.levelInput.scripts.OnEnterPressed(view.levelInput)
            T.eq(view.controller.minLevel,200,'invalid input preserves applied value')
            find('重置目录筛选').scripts.OnClick()
            local sourceFacts={{category='pvp',detail='rank:14',items={4}}}
            BG.BGNext.ItemLibrarySources={titan=sourceFacts,forever=sourceFacts}
            view:refresh()
            find('全部来源类型').scripts.OnClick()
            find('PVP / 军衔').scripts.OnClick()
            T.eq(#view.controller.rows,1,'PvP source selector is available on both clients')
            T.eq(view.controller.rows[1].sources[1].raidId,'miaoying')
            T.eq(view.controller.rows[1].sources[1].detail,'rank:14')
            T.eq(BG.BGNext.DB,nil,'source browsing introduces no personal storage')
            find('重置目录筛选').scripts.OnClick()
            local duplicates={{category='quest',detail='quest:9990001',items={4}},
                {category='quest',detail='quest:9990002',items={4}}}
            BG.BGNext.ItemLibrarySources={titan=duplicates,forever=duplicates}
            view:refresh()
            find('全部来源类型').scripts.OnClick()
            find('任务奖励').scripts.OnClick()
            find('全部子分类').scripts.OnClick()
            local neutral=BG.BGNext.ItemLibraryNames.expand('{other}')
            local first,second
            for _,frame in ipairs(frames) do
                if frame.text==string.format('%s（%d）',neutral,1) then first=frame end
                if frame.text==string.format('%s（%d）',neutral,2) then second=frame end
            end
            T.eq(first~=nil and second~=nil,true,'sources sharing one name stay distinguishable in the selector')
            T.eq(neutral:find('%d'),nil,'selector label never shows the internal quest number')
            find('重置目录筛选').scripts.OnClick()
            view.levelInput.focused=true;view.levelInput:SetText('123')
            view.frame:Hide()
            T.eq(view.levelInput.focused,false,'hiding releases keyboard focus')
            T.eq(view.levelInput:GetText(),'','hiding discards unapplied level edits')
            T.eq(next(view.frame.events),nil);T.eq(#view.controller.rows,0)
            T.eq(view.frame.scripts.OnUpdate,nil,'hidden catalog stops requesting data')
            T.eq(hovered.entry,nil,'hidden rows release item bindings')
            infoReady=false
        end
    end)
    for _,key in ipairs(keys) do _G[key]=old[key] end
    if not okay then error(reason) end
end
