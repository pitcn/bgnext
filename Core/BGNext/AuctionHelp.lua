-- Static, local-only help. No auction state, persistence or send path.
local _, ns = ...
local L = ns.L
BG.Init2(function()
    SlashCmdList.BGNAUCTION = function()
        local lines = {
            L["拍卖帮助 /bgnauction"],
            L["团长或分配者可开拍，战斗中不可。"],
            L["Alt+左键：确认后开拍。"],
            L["Alt+右键：按预设价直接开拍。"],
            L["/bgnq：待拍队列，逐项确认。"],
            L["未拍/流拍可多选，同时最多10件。"],
            L["团员在拍卖卡片输入价格并出价。"],
            L["加价幅度：设置→自动拍卖。"],
            L["拍卖记录可生成账单，请先核对。"],
        }
        for _, line in ipairs(lines) do BG.SendSystemMessage(line) end
    end
    SLASH_BGNAUCTION1 = "/bgnauction"
end)
