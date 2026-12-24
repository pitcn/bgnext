-- Independent browse page, authored against BGNext's catalog and UI helpers.
local _, ns = ...
local L = ns and ns.L or setmetatable({}, {__index=function(_,key) return key end})
BG = BG or {}
BG.BGNext = BG.BGNext or {}
local M = {}

function M.install()
    if M.view then return M.view end
    if not (BG.IsTitan or BG.IsForever) or not BG.MainFrame then return end
    local Catalog, Browse = BG.BGNext.ItemLibrary, BG.BGNext.WishlistBrowse
    if not Catalog or not Browse or not BG.Create_TabButton then return end
    local main = BG.MainFrame
    local panel = CreateFrame('Frame',nil,main)
    panel:SetAllPoints(main);panel:Hide()
    local view = {frame=panel}
    M.view = view
    local function text(parent,size)
        local font=parent:CreateFontString(nil,'OVERLAY')
        font:SetFont(BIAOGE_TEXT_FONT,size,'OUTLINE')
        font:SetJustifyH('LEFT');font:SetWordWrap(false)
        return font
    end
    local function button(parent,label,width)
        local bt=BG.CreateButton(parent)
        bt:SetText(label);bt:SetSize(math.max(width,bt:GetFontString():GetStringWidth()+18),24)
        return bt
    end
    local raidNames={}
    for _, raid in ipairs(BG.FBtable2 or {}) do raidNames[raid.FB]=raid.localName or raid.shortName or raid.FB end
    raidNames['client-recipes']=L['官方客户端配方']
    raidNames.miaoying=L['喵影来源记录']
    local categories={
        {'raid',L['团本掉落']},{'worldboss',L['世界首领']},{'dungeon',L['五人本']},
        {'quest',L['任务奖励']},{'currency',L['货币兑换']},{'reputation',L['声望奖励']},
        {'profession',L['专业制作']},{'world',L['世界掉落']},{'exchange',L['物品兑换']},
        {'related',L['关联奖励（非直接掉落）']},{'vendor',L['商人出售']},
        {'holiday',L['节日奖励']},
        {'pvp',L['PVP / 军衔']},
    }
    local categoryNames={};for _,entry in ipairs(categories) do categoryNames[entry[1]]=entry[2] end
    local professions={[164]=L['锻造'],[165]=L['制皮'],[171]=L['炼金'],[197]=L['裁缝'],
        [202]=L['工程'],[333]=L['附魔'],[755]=L['珠宝'],[773]=L['铭文']}
    local function raids()
        return Catalog.sources(BG,ns.Maxb)
    end
    local hint=text(panel,12)
    hint:SetPoint('TOPLEFT',main,'TOPLEFT',25,-185)
    hint:SetText(L['仅显示有来源记录的物品；客户端配方不保证当前可获取，未缓存物品在待分类。'])
    hint:SetWordWrap(true);hint:SetHeight(36)
    local empty=text(panel,14)
    empty:SetPoint('TOPLEFT',main,'TOPLEFT',25,-230)
    empty:SetText(L['此筛选范围暂无已收录装备。'])
    local prev=button(panel,L['上一页'],90)
    prev:SetPoint('BOTTOMLEFT',main,'BOTTOMLEFT',25,65)
    local pageText=text(panel,13);pageText:SetPoint('LEFT',prev,'RIGHT',10,0)
    local nextPage=button(panel,L['下一页'],90);nextPage:SetPoint('LEFT',pageText,'RIGHT',10,0)
    local selectors, menus, rowFrames={},{},{}
    local controller
    local requested,queue={},{}
    local function closeMenus() for _,menu in ipairs(menus) do menu:Hide() end end
    local function difficultyLabel(code)
        return ({N=L['普通掉落'],H=L['英雄掉落'],M=L['史诗掉落']})[code] or code
    end
    local function drainRequests()
        for count=1,20 do
            local id=table.remove(queue)
            if not id then panel:SetScript('OnUpdate',nil);return end
            if C_Item and type(C_Item.RequestLoadItemDataByID)=='function' then
                pcall(C_Item.RequestLoadItemDataByID,id)
            end
        end
    end
    local function detailLabel(source)
        if source.skillLine then return professions[source.skillLine] or tostring(source.skillLine) end
        if source.raidId=='miaoying' then return source.detail or '' end
        if source.category=='currency' then return string.format(L['货币 ID %s'],source.detail or '') end
        if source.category=='reputation' then return string.format(L['声望 ID / 等级 %s'],source.detail or '') end
        return source.detail or ''
    end
    local function sourceLabel(source)
        local boss=source.bossIndex and BG.Boss and BG.Boss[source.raidId]
            and BG.Boss[source.raidId]['boss'..source.bossIndex]
        local parts={categoryNames[source.category] or source.category,raidNames[source.raidId] or source.raidId}
        if source.bossIndex then parts[#parts+1]=boss and boss.name2 or ('Boss '..source.bossIndex)
        else
            local detail=detailLabel(source);if detail~='' then parts[#parts+1]=L[detail] end
        end
        if source.difficulty then parts[#parts+1]=difficultyLabel(source.difficulty) end
        if source.tokenId then parts[#parts+1]=string.format(L['兑换物 ID %d'],source.tokenId) end
        if source.count then parts[#parts+1]=string.format(L['数量 %d'],source.count) end
        if source.otherItemId then
            parts[#parts+1]=string.format(L['另需物品 %d × %d'],source.otherItemId,source.otherCount or 0)
        end
        if source.spellId then parts[#parts+1]=string.format(L['配方技能 ID %d（获取条件待核）'],source.spellId) end
        return table.concat(parts,' / ')
    end
    local function render(shown,total,page,pages)
        pageText:SetText(string.format(L['第%d/%d页，共%d件'],page,pages,total))
        pageText:SetWidth(pageText:GetStringWidth()+8)
        prev:SetEnabled(page>1);nextPage:SetEnabled(page<pages);empty:SetShown(total==0)
        hint:SetWidth(math.max(150,main:GetWidth()-50))
        empty:SetWidth(math.max(150,main:GetWidth()-50))
        for index=1,20 do
            local row=rowFrames[index]
            if not row then
                row=CreateFrame('Frame',nil,panel)
                row:SetPoint('TOPLEFT',main,'TOPLEFT',25,-230-(index-1)*36)
                row:SetHeight(34)
                row.label=text(row,14);row.label:SetPoint('TOPLEFT',row,'TOPLEFT',0,0)
                row.source=text(row,11);row.source:SetPoint('TOPLEFT',row.label,'BOTTOMLEFT',0,-3)
                row:SetScript('OnEnter',function(self)
                    if not self.entry or not panel:IsVisible() or not GameTooltip then return end
                    GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
                    local okay=pcall(GameTooltip.SetHyperlink,GameTooltip,self.entry.link or ('item:'..self.entry.itemId))
                    if okay then
                        for _,source in ipairs(self.entry.sources) do
                            GameTooltip:AddLine(sourceLabel(source),1,0.82,0,true)
                        end
                        GameTooltip:Show()
                    else GameTooltip:Hide() end
                end)
                row:SetScript('OnLeave',function() if GameTooltip then GameTooltip:Hide() end end)
                row:EnableMouse(true)
                rowFrames[index]=row
            end
            row:SetWidth(math.max(150,main:GetWidth()-50))
            row.label:SetWidth(row:GetWidth());row.source:SetWidth(row:GetWidth())
            row.entry=shown[index];row:SetShown(row.entry~=nil)
            if row.entry then
                local level=row.entry.info and tonumber(row.entry.info.itemLevel)
                row.label:SetText((level and ('['..level..'] ') or '')..(row.entry.link or row.entry.name))
                local sources={}
                for _,source in ipairs(row.entry.sources) do sources[#sources+1]=sourceLabel(source) end
                row.source:SetText(table.concat(sources,'; '))
            end
        end
        -- Request uncached items even when a slot filter hides their rows.
        for id in pairs(controller.pending) do
            if not requested[id] then requested[id]=true;queue[#queue+1]=id end
        end
        if #queue>0 then panel:SetScript('OnUpdate',drainRequests);drainRequests() end
    end
    controller=Catalog.newController({visible=function() return panel:IsVisible() end,
        raids=raids,readInfo=Catalog.readInfo,matchesProfile=Catalog.matchesProfile,render=render,
        schedule=C_Timer and C_Timer.NewTimer and function(fn) return C_Timer.NewTimer(0.1,fn) end or nil})
    view.controller=controller
    function view:refresh()
        controller.pageSize=math.max(1,math.min(20,math.floor((main:GetHeight()-330)/36)))
        controller:refresh()
    end
    local function choices(key)
        local result={}
        if key=='group' then
            for _,entry in ipairs(Catalog.groups) do result[#result+1]={value=entry[1],label=L[entry[2]]} end
        elseif key=='raidId' then
            result[1]={label=L['全部来源资料表']}
            for _,raid in ipairs(raids()) do result[#result+1]={value=raid.id,label=raidNames[raid.id] or raid.id} end
        elseif key=='category' then
            result[1]={label=L['全部来源类型']}
            local seen={}
            for _,row in ipairs(controller.catalog or {}) do
                for _,source in ipairs(row.sources) do seen[source.category]=true end
            end
            for _,entry in ipairs(categories) do
                if seen[entry[1]] then result[#result+1]={value=entry[1],label=entry[2]} end
            end
        elseif key=='detail' then
            result[1]={label=L['全部子分类']}
            local seen={}
            for _,row in ipairs(controller.catalog or {}) do
                for _,source in ipairs(row.sources) do
                    if source.detail and source.detail~='' and not seen[source.detail]
                        and (not controller.category or source.category==controller.category)
                        and (not controller.raidId or source.raidId==controller.raidId) then
                        seen[source.detail]=true
                        local label=source.bossIndex and sourceLabel(source) or detailLabel(source)
                        result[#result+1]={value=source.detail,label=L[label]}
                    end
                end
            end
            table.sort(result,function(a,b)
                if a.value==nil then return b.value~=nil end
                if b.value==nil then return false end
                return a.label<b.label
            end)
        else
            result[1]={label=L['所有难度']}
            local seen={}
            for _,raid in ipairs(raids()) do
                if not controller.raidId or raid.id==controller.raidId then
                    for _,difficulty in ipairs(raid.difficulties or {}) do
                        if not seen[difficulty] then
                            seen[difficulty]=true;result[#result+1]={value=difficulty,label=difficultyLabel(difficulty)}
                        end
                    end
                end
            end
        end
        return result
    end
    local function selectionLabel(key)
        for _,choice in ipairs(choices(key)) do if choice.value==controller[key] then return choice.label end end
        return ''
    end
    local function updateSelectors()
        for _,selector in ipairs(selectors) do selector.button:SetText(selectionLabel(selector.key)) end
    end
    for index,entry in ipairs({{'group',L['装备部位']},{'category',L['来源类型']},{'raidId',L['来源资料表']},
        {'detail',L['来源子分类']},{'difficulty',L['掉落难度']}}) do
        local key,title=entry[1],entry[2]
        local x=25+((index-1)%3)*245
        local y=index<=3 and -38 or -92
        local label=text(panel,12)
        label:SetPoint('TOPLEFT',main,'TOPLEFT',x,y);label:SetText(title)
        local bt=button(panel,'',235)
        bt:SetPoint('TOPLEFT',main,'TOPLEFT',x,y-20)
        local menu=CreateFrame('Frame',nil,panel,'BackdropTemplate')
        menu:SetPoint('TOPLEFT',bt,'BOTTOMLEFT',0,-2);menu:SetWidth(280)
        menu:SetFrameLevel(panel:GetFrameLevel()+30)
        menu:SetBackdrop({bgFile='Interface/ChatFrame/ChatFrameBackground'})
        menu:SetBackdropColor(0.04,0.04,0.04,1);menu:Hide()
        menus[#menus+1]=menu
        local buttons={}
        selectors[#selectors+1]={key=key,button=bt}
        local menuPage=1
        local back=button(menu,L['上一页'],100)
        local forward=button(menu,L['下一页'],100)
        local function showOptions()
            local options=choices(key)
            local pages=math.max(1,math.ceil(#options/10))
            menuPage=math.max(1,math.min(pages,menuPage))
            local count=math.min(10,#options-(menuPage-1)*10)
            menu:SetHeight(count*24+42)
            back:SetPoint('TOPLEFT',menu,'TOPLEFT',5,-count*24-10)
            forward:SetPoint('LEFT',back,'RIGHT',10,0)
            back:SetEnabled(menuPage>1);forward:SetEnabled(menuPage<pages)
            for _,existing in ipairs(buttons) do existing:Hide() end
            for i=1,count do
                local choice=options[(menuPage-1)*10+i]
                local option=buttons[i]
                if not option then
                    option=button(menu,'',270);option:SetPoint('TOPLEFT',menu,'TOPLEFT',5,-5-(i-1)*24)
                    buttons[i]=option
                end
                option:SetText(choice.label);option:Show()
                option:SetWidth(360);menu:SetWidth(370)
                option:SetScript('OnEnter',function(self)
                    if not GameTooltip then return end
                    GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
                    GameTooltip:AddLine(choice.label,1,1,1,true);GameTooltip:Show()
                end)
                option:SetScript('OnLeave',function() if GameTooltip then GameTooltip:Hide() end end)
                option:SetScript('OnClick',function()
                    closeMenus();controller:setFilter(key,choice.value);updateSelectors()
                end)
            end
            menu:Show()
        end
        back:SetScript('OnClick',function() menuPage=menuPage-1;showOptions() end)
        forward:SetScript('OnClick',function() menuPage=menuPage+1;showOptions() end)
        menu:EnableMouseWheel(true)
        menu:SetScript('OnMouseWheel',function(_,delta) menuPage=menuPage+(delta>0 and -1 or 1);showOptions() end)
        bt:SetScript('OnClick',function()
            local open=not menu:IsShown();closeMenus();if not open then return end
            menuPage=1;showOptions()
        end)
    end
    local levelLabel=text(panel,12);levelLabel:SetPoint('TOPLEFT',main,'TOPLEFT',515,-92)
    levelLabel:SetText(L['最低装等（含）'])
    local level=CreateFrame('EditBox',nil,panel,'InputBoxTemplate')
    level:SetSize(100,24);level:SetPoint('TOPLEFT',main,'TOPLEFT',520,-112)
    level:SetAutoFocus(false);level:SetMaxLetters(5);level:SetText('')
    view.levelInput=level
    level:SetScript('OnEnterPressed',function(self)
        controller:setFilter('minLevel',self:GetText())
        self:SetText(controller.minLevel and tostring(controller.minLevel) or '');self:ClearFocus()
    end)
    level:SetScript('OnEscapePressed',function(self)
        self:SetText(controller.minLevel and tostring(controller.minLevel) or '');self:ClearFocus()
    end)
    local boe=button(panel,'',150);boe:SetPoint('TOPLEFT',main,'TOPLEFT',25,-150)
    local profile=button(panel,'',230);profile:SetPoint('LEFT',boe,'RIGHT',12,0)
    local function updateAdvanced()
        boe:SetText(controller.boeOnly and L['仅装绑：开'] or L['仅装绑：关'])
        profile:SetText(controller.profileOnly and L['当前职业方案：开'] or L['当前职业方案：关'])
        boe:SetWidth(math.max(150,boe:GetFontString():GetStringWidth()+18))
        profile:SetWidth(math.max(230,profile:GetFontString():GetStringWidth()+18))
    end
    profile:SetScript('OnEnter',function(self)
        if not GameTooltip then return end
        local active=BG.BGNext.GetActiveEquipmentFilterProfile
        local selected=active and active()
        GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
        GameTooltip:AddLine(selected and selected.name or L['请先在装备过滤器中启用方案。'],1,1,1,true)
        GameTooltip:Show()
    end)
    profile:SetScript('OnLeave',function() if GameTooltip then GameTooltip:Hide() end end)
    boe:SetScript('OnClick',function()
        closeMenus();controller:setFilter('boeOnly',not controller.boeOnly);updateAdvanced()
    end)
    profile:SetScript('OnClick',function()
        closeMenus()
        local active=BG.BGNext.GetActiveEquipmentFilterProfile
        if active and active() then controller:setFilter('profileOnly',not controller.profileOnly)
        else controller:setFilter('profileOnly',false) end
        updateAdvanced()
    end)
    local reset=button(panel,L['重置目录筛选'],160);reset:SetPoint('LEFT',profile,'RIGHT',12,0)
    reset:SetScript('OnClick',function()
        closeMenus();controller:resetFilters();level:SetText('');level:ClearFocus()
        updateSelectors();updateAdvanced()
    end)
    updateAdvanced()
    updateSelectors()
    prev:SetScript('OnClick',function() closeMenus();controller:turnPage(-1) end)
    nextPage:SetScript('OnClick',function() closeMenus();controller:turnPage(1) end)
    panel:EnableMouseWheel(true)
    panel:SetScript('OnMouseWheel',function(_,delta) closeMenus();controller:turnPage(delta>0 and -1 or 1) end)
    panel:SetScript('OnShow',function()
        panel:RegisterEvent('GET_ITEM_INFO_RECEIVED')
        pcall(panel.RegisterEvent,panel,'ITEM_DATA_LOAD_RESULT')
        view:refresh()
        updateSelectors();updateAdvanced()
    end)
    panel:SetScript('OnEvent',function(_,_,id,success) controller:onItemInfo(id,success) end)
    panel:SetScript('OnHide',function()
        closeMenus();controller:hide();panel:UnregisterAllEvents();panel:SetScript('OnUpdate',nil)
        level:ClearFocus();level:SetText(controller.minLevel and tostring(controller.minLevel) or '')
        requested={};queue={}
        for _,row in ipairs(rowFrames) do row.entry=nil end
        if GameTooltip then GameTooltip:Hide() end
    end)
    panel:SetScript('OnSizeChanged',function() if panel:IsVisible() then view:refresh() end end)
    local sizing=text(panel,14);sizing:SetText(L['装备目录'])
    view.entry=BG.Create_TabButton(8,L['装备目录'],panel,math.max(100,sizing:GetStringWidth()+24))
    sizing:Hide()
    return view
end

if type(BG.Init2)=='function' then BG.Init2(M.install) end
BG.BGNext.ItemLibraryUI=M
return M
