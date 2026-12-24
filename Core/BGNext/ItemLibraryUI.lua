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
    local function raids()
        return Catalog.sources(BG,ns.Maxb)
    end
    local hint=text(panel,12)
    hint:SetPoint('TOPLEFT',main,'TOPLEFT',25,-97)
    hint:SetText(L['仅浏览已收录的首领直接掉落；未缓存物品显示在待分类。'])
    hint:SetWordWrap(true);hint:SetHeight(32)
    local empty=text(panel,14)
    empty:SetPoint('TOPLEFT',main,'TOPLEFT',25,-140)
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
    local function sourceLabel(source)
        local boss=BG.Boss and BG.Boss[source.raidId] and BG.Boss[source.raidId]['boss'..source.bossIndex]
        return (raidNames[source.raidId] or source.raidId)..' / '
            ..(boss and boss.name2 or ('Boss '..source.bossIndex))..' / '..difficultyLabel(source.difficulty)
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
                row:SetPoint('TOPLEFT',main,'TOPLEFT',25,-140-(index-1)*36)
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
                row.label:SetText(row.entry.link or row.entry.name)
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
        raids=raids,readInfo=Browse.readInfo,render=render,
        schedule=C_Timer and C_Timer.NewTimer and function(fn) return C_Timer.NewTimer(0.1,fn) end or nil})
    view.controller=controller
    function view:refresh()
        controller.pageSize=math.max(1,math.min(20,math.floor((main:GetHeight()-240)/36)))
        controller:refresh()
    end
    local function choices(key)
        local result={}
        if key=='group' then
            for _,entry in ipairs(Browse.groups) do result[#result+1]={value=entry[1],label=L[entry[2]]} end
        elseif key=='raidId' then
            result[1]={label=L['所有已收录副本']}
            for _,id in ipairs(BG.FBtable or {}) do result[#result+1]={value=id,label=raidNames[id] or id} end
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
    for index,entry in ipairs({{'group','装备部位'},{'raidId','副本来源'},{'difficulty','掉落难度'}}) do
        local key,title=entry[1],entry[2]
        local label=text(panel,12)
        label:SetPoint('TOPLEFT',main,'TOPLEFT',25+(index-1)*245,-38);label:SetText(L[title])
        local bt=button(panel,'',235)
        bt:SetPoint('TOPLEFT',main,'TOPLEFT',25+(index-1)*245,-58)
        local menu=CreateFrame('Frame',nil,panel,'BackdropTemplate')
        menu:SetPoint('TOPLEFT',bt,'BOTTOMLEFT',0,-2);menu:SetWidth(280)
        menu:SetFrameLevel(panel:GetFrameLevel()+30)
        menu:SetBackdrop({bgFile='Interface/ChatFrame/ChatFrameBackground'})
        menu:SetBackdropColor(0.04,0.04,0.04,1);menu:Hide()
        menus[#menus+1]=menu
        local buttons={}
        selectors[#selectors+1]={key=key,button=bt}
        bt:SetScript('OnClick',function()
            local open=not menu:IsShown();closeMenus();if not open then return end
            local options=choices(key)
            menu:SetHeight(#options*24+10)
            for _,existing in ipairs(buttons) do existing:Hide() end
            for i,choice in ipairs(options) do
                local option=buttons[i]
                if not option then
                    option=button(menu,'',270);option:SetPoint('TOPLEFT',menu,'TOPLEFT',5,-5-(i-1)*24)
                    buttons[i]=option
                end
                option:SetText(choice.label);option:Show()
                option:SetWidth(math.max(270,option:GetFontString():GetStringWidth()+18))
                menu:SetWidth(math.max(menu:GetWidth(),option:GetWidth()+10))
                option:SetScript('OnClick',function()
                    closeMenus();controller:setFilter(key,choice.value);updateSelectors()
                end)
            end
            menu:Show()
        end)
    end
    updateSelectors()
    prev:SetScript('OnClick',function() closeMenus();controller:turnPage(-1) end)
    nextPage:SetScript('OnClick',function() closeMenus();controller:turnPage(1) end)
    panel:EnableMouseWheel(true)
    panel:SetScript('OnMouseWheel',function(_,delta) closeMenus();controller:turnPage(delta>0 and -1 or 1) end)
    panel:SetScript('OnShow',function()
        panel:RegisterEvent('GET_ITEM_INFO_RECEIVED')
        pcall(panel.RegisterEvent,panel,'ITEM_DATA_LOAD_RESULT')
        view:refresh()
    end)
    panel:SetScript('OnEvent',function(_,_,id,success) controller:onItemInfo(id,success) end)
    panel:SetScript('OnHide',function()
        closeMenus();controller:hide();panel:UnregisterAllEvents();panel:SetScript('OnUpdate',nil)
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
