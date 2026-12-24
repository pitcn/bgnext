-- Read-only catalog over BGNext's own direct-drop arrays. No character state.
BG = BG or {}
BG.BGNext = BG.BGNext or {}
local M = {}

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
        result[#result+1]={id=id,difficulties=bg.difficultyTable[id],loot=bg.Loot[id],bossLimit=limits[id] or 0}
    end
    return result
end

function M.collect(raids, readInfo)
    local rows, byId, pending = {}, {}, {}
    for _, raid in ipairs(raids or {}) do
        local items, missing = BG.BGNext.WishlistBrowse.collect(
            raid.difficulties, raid.loot, raid.bossLimit, readInfo)
        for id in pairs(missing) do pending[id] = true end
        for _, item in ipairs(items) do
            local row = byId[item.itemId]
            if not row then
                row = {itemId=item.itemId,name=item.name,link=item.link,group=item.group,sources={}}
                byId[row.itemId] = row
                rows[#rows+1] = row
            end
            for _, source in ipairs(item.sources) do
                row.sources[#row.sources+1] = {raidId=raid.id,bossIndex=source.bossIndex,
                    difficulty=source.difficulty,difficultyIndex=source.difficultyIndex}
            end
        end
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
        cancel();self.rows={};self.pending={}
    end
    function self:refresh()
        if not env.visible() then self:hide();return end
        cancel()
        local rows
        rows,self.pending=M.collect(env.raids(),env.readInfo)
        self.rows={}
        for _, row in ipairs(rows) do
            local sources={}
            for _, source in ipairs(row.sources) do
                if (not self.raidId or source.raidId==self.raidId)
                    and (not self.difficulty or source.difficulty==self.difficulty) then
                    sources[#sources+1]=source
                end
            end
            if #sources>0 and (self.group=='ALL' or self.group==row.group) then
                row.sources=sources;self.rows[#self.rows+1]=row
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
        if key~='group' and key~='raidId' and key~='difficulty' then return false end
        if key=='raidId' then self.difficulty=nil end
        self[key]=value;self.page=1;self:refresh();return true
    end
    function self:turnPage(delta)
        self.page=self.page+delta;self:refresh()
    end
    function self:onItemInfo(id,success)
        if not env.visible() or not self.pending[id] then return end
        if success==false then self.pending[id]=nil;return end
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
