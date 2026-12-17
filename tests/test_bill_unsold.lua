return function(T)
local function read(p) local f=assert(io.open(p,"rb")); local s=f:read("*a"); f:close(); return s end
local bill=read('Core/TongBao/ZhangDan.lua')
local a=assert(bill:find('        for b = 1, Maxb[FB] do',assert(bill:find('local function CreateListTable',1,true)),true))
local z=assert(bill:find('            if #tbl_boss ~= 0 then',a,true))
local loop=bill:sub(a,z-1)..'\n result = result or {}; for _, text in ipairs(tbl_boss) do table.insert(result, text) end\n end'
local function w(text) return {GetText=function() return text end,GetTextColor=function() return 1,1,1 end} end
local function included(buyer,amount,mode)
 local row={zhuangbei1=w('item:279024'),maijia1=w(buyer),jine1=w(amount)}
 local e=setmetatable({BG={Frame={HSforever={boss1=row,boss2={}}},GetMaxi=function() return 1 end},FB='HSforever',Maxb={HSforever=2},GetItemID=function(t) return tonumber(t:match("item:(%d+)")) end,onClick=mode,RGB_16=function(t)return t end,L=setmetatable({},{__index=function(_,k)return k end})},{__index=_G})
 local before = tonumber(row.jine1:GetText()) or 0
 setfenv(assert(loadstring(loop)),e)()
 T.eq(row.jine1:GetText(),amount,'projection never fills an unsold amount')
 T.eq(tonumber(row.jine1:GetText()) or 0,before,'projection leaves income contribution unchanged')
 return #e.result, e.result[1]
end
for _,mode in ipairs({true,false}) do
 local n, line = included('','',mode)
 T.eq(n,1,'item-only row included')
 T.eq(line,'流拍：item:279024','unsold row has no fictional sale amount')
 T.eq(included('','0',mode),1,'explicit zero retained')
 T.eq(included('fixture','',mode),1,'buyer-only row retained')
 T.eq(included('fixture','25',mode),1,'paid sale retained')
end
end
