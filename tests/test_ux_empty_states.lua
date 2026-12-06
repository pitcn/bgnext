-- Empty states and hint text must follow the preview tokens, not hard-coded greys.
return function(test)
    local function read(path)
        local file = assert(io.open(path, "rb")); local s = file:read("*a"); file:close(); return s
    end
    local queue = read("Core/BGNext/AuctionQueueRuntime.lua")
    test.eq(queue:find('Style.applyInk(frame.emptyText, { role = "body", color = "textMuted" })', 1, true) ~= nil, true,
        "queue empty text follows the muted token in preview")
    test.eq(queue:find('Style.applyInk(frame.hintText, { role = "caption", color = "textMuted" })', 1, true) ~= nil, true,
        "queue hint text follows the muted token in preview")
    local leader = read("Core/BGNext/LeaderToolsUI.lua")
    test.eq(leader:find("panel.emptyHint:SetShown(#templates == 0)", 1, true) ~= nil, true,
        "template list shows its hint only while it is empty")
    test.eq(leader:find("M.historyEmptyText(#(BG.BGNext.DB.leaderTools.localHistory or {}), query)", 1, true) ~= nil, true,
        "history refresh picks the empty message by record count")
end