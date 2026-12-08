-- Compat follow-ups: LegacyLedgerSkin resolves UIStyle/UITheme lazily; unguarded
-- client globals in BGNext UI files are guarded.
return function(test)
    local function read(path)
        local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close(); return s
    end

    -- 1. LegacyLedgerSkin does not capture UIStyle/UITheme at load time.
    do
        local source = read("Core/BGNext/LegacyLedgerSkin.lua")
        test.eq(source:find("\nlocal UITheme = BG%.BGNext%.UITheme") == nil
            and source:find("\nlocal UIStyle = BG%.BGNext%.UIStyle") == nil, true, "no load-time capture of UITheme/UIStyle")

        BG = { BGNext = {} }
        local Skin = dofile("Core/BGNext/LegacyLedgerSkin.lua")
        test.eq(pcall(Skin.apply, "preview", {}), true, "apply before UITheme exists does not raise")
        local ok, reason = Skin.apply("preview", {})
        test.eq(ok, false, "apply without UITheme reports failure")
        test.eq(reason, "theme-missing", "apply without UITheme says why")
        test.eq(Skin.skinLedgerScrollBars(), 0, "scroll bar skinning without UIStyle is a no-op")

        BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
        BG.BGNext.UIStyle = dofile("Core/BGNext/UIStyle.lua")
        local _, late = Skin.apply("preview", {})
        test.eq(late, "ledger-not-ready", "a late UITheme is picked up by apply")
        BG.FrameDemo = { scrollFrame1 = { owner = { ScrollBar = {} } } }
        test.eq(Skin.skinLedgerScrollBars(), 1, "a late UIStyle is picked up by the scroll bar skin")
    end

    -- 2. Client globals that older flavours may lack are guarded.
    do
        local source = read("Core/BGNext/EquipmentFilterUI.lua")
        test.eq(source:find("BG.realmID or GetRealmID()", 1, true), nil, "GetRealmID is not called unguarded")
        test.eq(source:find('type(GetRealmID) == "function"', 1, true) ~= nil, true, "GetRealmID is type-checked")
    end
end
