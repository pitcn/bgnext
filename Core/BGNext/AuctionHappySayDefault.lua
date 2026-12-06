-- One-time migration: turn 竞拍欢呼语 (autoAuctionHappySay) off once
-- after this update. After the marker is set, an explicit re-enable
-- is never flipped off again.

BG = BG or {}
BG.BGNext = BG.BGNext or {}

local M = {}
BG.BGNext.AuctionHappySayDefault = M

M.ONCE_NAME = "autoAuctionHappySay"
M.ONCE_DT = 261206
M.MARKER = "autoAuctionHappySay261206"

function M.apply(options)
    if type(options) ~= "table" then
        return options
    end
    if type(options.SearchHistory) ~= "table" then
        options.SearchHistory = {}
    end
    if not options.SearchHistory[M.MARKER] then
        options.autoAuctionHappySay = 0
        options.SearchHistory[M.MARKER] = true
    end
    return options
end

function M.refreshCheckbox()
    local bt = BG.options and BG.options["buttonautoAuctionHappySay"]
    if not (bt and type(bt.SetChecked) == "function") then
        return
    end
    local on = BiaoGe and BiaoGe.options and BiaoGe.options.autoAuctionHappySay == 1
    bt:SetChecked(on)
end

function M.run()
    if not (BiaoGe and type(BiaoGe.options) == "table") then
        return
    end
    if type(BiaoGe.options.SearchHistory) ~= "table" then
        BiaoGe.options.SearchHistory = {}
    end
    if type(BG.Once) == "function" then
        BG.Once("autoAuctionHappySay", 261206, function()
            BiaoGe.options.autoAuctionHappySay = 0
        end)
    else
        M.apply(BiaoGe.options)
    end
    M.refreshCheckbox()
end

if type(BG.Init) == "function" then
    BG.Init(function()
        M.run()
    end)
end

return M