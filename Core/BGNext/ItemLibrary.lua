-- Read-only catalog over existing declarations and official client recipe facts.
BG = BG or {}
BG.BGNext = BG.BGNext or {}
local M = {}
M.groups={}
for _,entry in ipairs(BG.BGNext.WishlistBrowse.groups) do
    M.groups[#M.groups+1]=entry
    if entry[1]=='WEAPON' then
        M.groups[#M.groups+1]={'ONEHAND','单手武器'}
        M.groups[#M.groups+1]={'TWOHAND','双手武器'}
    end
end

function M.readInfo(id)
    local info=BG.BGNext.WishlistBrowse.readInfo(id)
    local api=type(C_Item)=='table' and C_Item or {}
    local getter=api.GetItemInfo or GetItemInfo
    local values=type(getter)=='function' and {pcall(getter,id)} or {}
    if values[1] then
        info.itemLevel=values[5];info.bindType=values[15]
        info.classId=values[13];info.subclassId=values[14]
    end
    return info
end

function M.matchesProfile(row)
    if type(BG.FilterAll)~='function' or not row.info.classId or not row.info.equipLoc then return nil end
    local okay,excluded=pcall(BG.FilterAll,row.link or row.itemId,row.info.classId,
        row.info.equipLoc,row.info.subclassId)
    if not okay then return nil end
    return not excluded
end

function M.sources(bg, maxb)
    local limits, result = {}, {}
    if bg.IsForever then
        -- Catalog coverage follows public declarations, even if an old bill
        -- still uses the eight-boss Barrow Deeps layout.
        for _,raid in ipairs(bg.ForeverRaids or {}) do limits[raid.id]=#raid.bosses end
    else
        -- Titan layouts end with a miscellaneous row and a fines row.
        for id,count in pairs(maxb or {}) do limits[id]=math.max(0,count-2) end
    end
    for _,id in ipairs(bg.FBtable or {}) do
        result[#result+1]={id=id,category=id=='Worldtitan' and 'worldboss' or 'raid',
            difficulties=bg.difficultyTable[id],loot=bg.Loot[id],bossLimit=limits[id] or 0}
    end
    local crafts=bg.BGNext and bg.BGNext.ItemLibraryData
    local family=bg.IsForever and 'forever' or 'titan'
    if crafts and crafts[family] then
        result[#result+1]={id='client-recipes',recipes=crafts[family]}
    end
    local facts=bg.BGNext and bg.BGNext.ItemLibrarySources
    if facts and facts[family] then
        result[#result+1]={id='miaoying',facts=facts[family]}
    end
    return result
end

function M.collect(raids, readInfo)
    local rows, byId, pending = {}, {}, {}
    local infos={}
    local function read(id)
        if infos[id] then return infos[id] end
        local okay,info=pcall(readInfo,id)
        infos[id]=okay and type(info)=='table' and info or {}
        return infos[id]
    end
    local function add(id,source)
        if type(id)~='number' or id<=0 or id>=2147483648 or id%1~=0 then return end
        local row=byId[id]
        if not row then
            local info=read(id)
            local known=type(info.name)=='string' and info.name~=''
            row={itemId=id,name=known and info.name or ('item:'..id),link=info.link,
                group=BG.BGNext.WishlistBrowse.groupFor(info.equipLoc),info=info,sources={},seen={}}
            if not known then pending[id]=true end
            rows[#rows+1]=row;byId[id]=row
        end
        local key=table.concat({source.raidId or '',source.category or '',source.difficulty or '',
            source.bossIndex or '',source.detail or '',source.tokenId or '',source.spellId or ''},'\031')
        if not row.seen[key] then row.seen[key]=true;row.sources[#row.sources+1]=source end
    end
    for _, raid in ipairs(raids or {}) do
        local items = BG.BGNext.WishlistBrowse.collect(
            raid.difficulties, raid.loot, raid.bossLimit, read)
        for _, item in ipairs(items) do
            for _, source in ipairs(item.sources) do
                add(item.itemId,{raidId=raid.id,category=raid.category or 'raid',bossIndex=source.bossIndex,
                    detail='boss:'..raid.id..':'..source.bossIndex,
                    difficulty=source.difficulty,difficultyIndex=source.difficultyIndex})
                for _,reward in ipairs((raid.loot.ExchangeItems or {})[item.itemId] or {}) do
                    add(reward,{raidId=raid.id,category='exchange',tokenId=item.itemId,
                        detail='token:'..item.itemId,
                        bossIndex=source.bossIndex,difficulty=source.difficulty})
                end
            end
        end
        local loot=raid.loot or {}
        local function list(ids,category,detail,extra)
            for _,id in ipairs(ids or {}) do
                local source={raidId=raid.id,category=category,detail=tostring(detail or '')}
                for key,value in pairs(extra or {}) do source[key]=value end
                add(id,source)
            end
        end
        for _,difficulty in ipairs(raid.difficulties or {}) do
            local data=loot[difficulty] or {}
            for detail,ids in pairs(data.Quest or {}) do list(ids,'quest',detail,{difficulty=difficulty}) end
            for boss=1,raid.bossLimit or 0 do
                list(data['boss'..boss..'other'],'related','boss:'..raid.id..':'..boss,
                    {bossIndex=boss,difficulty=difficulty})
            end
        end
        for dungeon,bosses in pairs(loot.Team or {}) do
            for boss,ids in pairs(bosses) do list(ids,'dungeon',dungeon..' / '..boss) end
        end
        for _,entry in ipairs({{'Faction','reputation'},{'Profession','profession'},{'WorldBoss','worldboss'}}) do
            local skills={['锻造']=164,['制皮']=165,['炼金']=171,['裁缝']=197,
                ['工程']=202,['附魔']=333,['珠宝']=755,['铭文']=773}
            for detail,ids in pairs(loot[entry[1]] or {}) do
                local skill=entry[2]=='profession' and skills[detail] or nil
                list(ids,entry[2],skill and ('skill:'..skill) or detail,skill and {skillLine=skill} or nil)
            end
        end
        for id,cost in pairs(loot.Currency or {}) do
            add(id,{raidId=raid.id,category='currency',detail=tostring(cost.currencyID or ''),
                currencyId=cost.currencyID,count=cost.count,otherItemId=cost.otherItemID1,otherCount=cost.otherItemID1Count})
        end
        list(loot.World,'world')
        for _,holiday in ipairs(loot.Holiday or {}) do list(holiday.items,'holiday',holiday.name) end
        for _,shop in ipairs(loot.Shop or {}) do add(shop.id,{raidId=raid.id,category='vendor',money=shop.m}) end
        for _,recipe in ipairs(raid.recipes or {}) do
            add(recipe[1],{raidId=raid.id,category='profession',detail='skill:'..recipe[2],
                skillLine=recipe[2],spellId=recipe[3],clientDefinition=true})
        end
        for _,fact in ipairs(raid.facts or {}) do
            local source={raidId=raid.id}
            for key,value in pairs(fact) do if key~='items' then source[key]=value end end
            for _,id in ipairs(fact.items or {}) do add(id,source) end
        end
    end
    for _,row in ipairs(rows) do
        row.seen=nil
        table.sort(row.sources,function(a,b)
            local function key(s) return table.concat({s.category or '',s.raidId or '',s.detail or '',
                s.difficulty or '',s.bossIndex or '',s.tokenId or '',s.spellId or ''},'\031') end
            return key(a)<key(b)
        end)
    end
    table.sort(rows,function(a,b)
        if a.name ~= b.name then return a.name < b.name end
        return a.itemId < b.itemId
    end)
    return rows,pending
end

function M.newController(env)
    local self = {group='ALL',page=1,pageSize=12,rows={},pending={},generation=0}
    local timer
    local function cancel()
        self.generation=self.generation+1
        if timer then timer:Cancel();timer=nil end
    end
    function self:hide()
        cancel();self.rows={};self.pending={};self.catalog=nil
    end
    function self:refresh(reuse)
        if not env.visible() then self:hide();return end
        cancel()
        if not reuse or not self.catalog then self.catalog,self.pending=M.collect(env.raids(),env.readInfo) end
        local rows=self.catalog
        self.rows={}
        for _, row in ipairs(rows) do
            local sources={}
            for _, source in ipairs(row.sources) do
                if (not self.raidId or source.raidId==self.raidId)
                    and (not self.difficulty or source.difficulty==self.difficulty)
                    and (not self.category or source.category==self.category)
                    and (not self.detail or source.detail==self.detail) then
                    sources[#sources+1]=source
                end
            end
            local location=row.info.equipLoc
            local slotMatches=self.group=='ALL' or self.group==row.group
                or (self.group=='TWOHAND' and location=='INVTYPE_2HWEAPON')
                or (self.group=='ONEHAND' and (location=='INVTYPE_WEAPON' or location=='INVTYPE_WEAPONMAINHAND'))
            if #sources>0 and slotMatches
                and (not self.minLevel or (tonumber(row.info.itemLevel) or -1)>=self.minLevel)
                and (not self.boeOnly or row.info.bindType==2)
                and (not self.profileOnly or not env.matchesProfile or env.matchesProfile(row)~=false) then
                local copy={};for key,value in pairs(row) do copy[key]=value end
                copy.sources=sources;self.rows[#self.rows+1]=copy
            end
        end
        local pages=math.max(1,math.ceil(#self.rows/self.pageSize))
        self.page=math.max(1,math.min(pages,self.page))
        local shown={}
        for index=(self.page-1)*self.pageSize+1,math.min(#self.rows,self.page*self.pageSize) do
            shown[#shown+1]=self.rows[index]
        end
        env.render(shown,#self.rows,self.page,pages)
    end
    function self:setFilter(key,value)
        if not ({group=true,raidId=true,difficulty=true,category=true,detail=true,
            minLevel=true,boeOnly=true,profileOnly=true})[key] then return false end
        if key=='minLevel' then
            if value=='' then value=nil end
            if value~=nil then
                value=tonumber(value)
                if not value or value~=value or value<0 or value>10000 or value%1~=0 then return false end
                if value==0 then value=nil end
            end
        end
        if key=='raidId' then self.difficulty=nil end
        if key=='category' or key=='raidId' then self.detail=nil end
        self[key]=value;self.page=1;self:refresh(true);return true
    end
    function self:turnPage(delta)
        self.page=self.page+delta;self:refresh(true)
    end
    function self:resetFilters()
        self.group='ALL';self.raidId=nil;self.difficulty=nil;self.category=nil;self.detail=nil
        self.minLevel=nil;self.boeOnly=false;self.profileOnly=false;self.page=1;self:refresh(true)
    end
    function self:onItemInfo(id,success)
        if not env.visible() or not self.pending[id] then return end
        if success==false then self.pending[id]=nil;return end
        self.catalog=nil
        if timer then return end
        local generation=self.generation
        local callback=function()
            if generation~=self.generation then return end
            timer=nil;self:refresh()
        end
        if env.schedule then timer=env.schedule(callback) else callback() end
    end
    return self
end

BG.BGNext.ItemLibrary = M
return M
