return function(T)
    local function read(path)
        local file = assert(io.open(path, "rb"))
        local text = file:read("*a"); file:close(); return text
    end
    T.run("equipment catalog is absent from the runtime load graph", function()
        T.eq(read("BGLite.toc"):find("ItemLibrary", 1, true), nil)
        for _, suffix in ipairs({"", "UI", "Data", "Sources", "Names", "NamesData"}) do
            local file = io.open("Core/BGNext/ItemLibrary" .. suffix .. ".lua", "rb")
            if file then file:close(); error("retired catalog module remains: " .. suffix) end
        end
        T.eq(read("Core/BGNext/Init.lua"):find("Equipment catalog", 1, true), nil)
    end)
    T.run("retired tab state falls back to the raid bill without touching old settings", function()
        local source = read("Core/BiaoGe.lua")
        local first = assert(source:find("        function BG.ClickTabButton(num)", 1, true))
        local last = assert(source:find("        function BG.Create_TabButton", first, true))
        local oldBG, oldBiaoGe = BG, BiaoGe
        local ok, reason = pcall(function()
            local function widget()
                return { Show = function(self) self.shown = true end,
                    Hide = function(self) self.shown = false end,
                    Enable = function() end, Disable = function() end,
                    GetFontString = function() return {SetTextColor = function() end} end }
            end
            BG = {FBMainFrameTabNum = 1, tabButtons = {}, ItemLibraryMainFrameTabNum = 8,
                ItemLibraryMainFrame = {}, DuiZhangMainFrameTabNum = 2}
            for _, num in ipairs({1, 2, 5}) do
                BG.tabButtons[#BG.tabButtons + 1] = {num = num, button = widget(), frame = widget()}
            end
            local chunk = assert(loadstring(source:sub(first, last - 1)))
            setfenv(chunk, setmetatable({BG = BG, SetColor = function() end}, {__index = _G}))
            chunk()
            BG.ClickTabButton(8)
            T.eq(BG.tabButtons[1].frame.shown, true, "removed numeric tab returns to bill")
            BG.ClickTabButton(5)
            T.eq(BG.tabButtons[3].frame.shown, true, "existing tab still works")
            local start = assert(source:find("    ----------初始显示----------", 1, true))
            local finish = assert(source:find("    ----------检查版本过期----------", start, true))
            BG.Init2 = function(callback) callback() end
            for _, saved in ipairs({"ItemLibrary", "ItemLib", "Unknown"}) do
                local residue = {source = "retired", minLevel = 60}
                BiaoGe = {lastFrame = saved, BGNext = {itemLibrary = residue}}
                assert(loadstring(source:sub(start, finish - 1)))()
                T.eq(BG.tabButtons[1].frame.shown, true, "login selects bill")
                T.eq(BiaoGe.lastFrame, saved, "legacy preference left intact")
                T.eq(BiaoGe.BGNext.itemLibrary, residue, "unrelated saved data left intact")
            end
        end)
        BG, BiaoGe = oldBG, oldBiaoGe
        if not ok then error(reason) end
    end)
end
