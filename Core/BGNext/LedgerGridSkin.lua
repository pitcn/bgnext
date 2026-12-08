local _, ns = ...
BG = BG or {}
BG.BGNext = BG.BGNext or {}

-- LedgerGridSkin: preview look for the bill grid cells (装备 / 买家 / 金额 edit
-- boxes), the column headers and the 总览/工资 summary values. Visual only:
-- every cell keeps its size, points, scripts, text and saved data. The skin
-- adds five textures per cell the first time that raid is seen in preview,
-- hides the template's Left/Middle/Right art by alpha, and restores both
-- exactly in classic. Hover and focus use HookScript; nothing is replaced.
local M = {}

local L = (type(ns) == "table" and type(ns.L) == "table") and ns.L
    or setmetatable({}, { __index = function(_, key) return key end })

local function style() return BG.BGNext and BG.BGNext.UIStyle end

-- DuiZhangFrame is the 对账 page: the same flat cells, with 我的金额 / 对方金额.
local ROOTS = { "Frame", "ReceiveFrame", "DuiZhangFrame" }
local CELL_KINDS = { zhuangbei = true, maijia = true, jine = true, myjine = true, otherjine = true }
-- Money columns: right aligned in preview so digits line up; classic restores
-- the saved justification and text insets exactly.
local AMOUNT_KINDS = { jine = true, myjine = true, otherjine = true }
M.AMOUNT_INSET = 6
local HEADER_TEXTS = { "  项目", "装备", "事由", "买家", "罚款人", "金额" }

-- Cell box inside the old template footprint: 4px left padding for the text,
-- a 2px gutter between neighbouring cells and between stacked rows.
M.BOX = { left = -4, right = -1, top = -1, bottom = 1 }

-- Preview paint per cell role. Alphas are white (or gold) overlays over the
-- ledger ground, so the row hover and leader highlight tints stay visible.
M.PAINT = {
    cell = { ground = { "white", 0.04 }, hover = { "white", 0.075 }, edge = { "white", 0.14 },
        altGround = { "white", 0.062 }, altHover = { "white", 0.095 } }, -- every second row: a quiet band
    summary = { ground = { "white", 0.05 }, hover = { "white", 0.08 }, edge = { "white", 0.16 } },
    key = { ground = { "accent", 0.10 }, hover = { "accent", 0.14 }, edge = { "accent", 0.55 } },
    expense = { ground = { "success", 0.05 }, hover = { "success", 0.09 }, edge = { "success", 0.35 } },
    focus = { "accent", 1 },
}
M.TEXT = {
    header = { size = 13, color = "textMuted" },
    summaryLabel = "textDim",
    expense = "success",
    summaryValue = "text",
    key = "accent",
}

local cells = setmetatable({}, { __mode = "k" })   -- cell -> entry
local headers = setmetatable({}, { __mode = "k" }) -- font string -> entry
local labels = setmetatable({}, { __mode = "k" })  -- boss name font string -> entry
local collected = {}                                 -- "Frame:NAXX" -> list of entries
local shownHooks = {}                                -- "Frame:NAXX" -> true
local current = "classic"
local generation = 0 -- bumped on every theme switch; a cell repaints once per switch
local regenFrame, pendingRegen

local function call(object, method, ...)
    if type(object) == "table" and type(object[method]) == "function" then
        return object[method](object, ...)
    end
end

local function rgba(spec)
    local s = style()
    if s and s.rgba then return s.rgba(spec[1], spec[2]) end
    return 1, 1, 1, spec[2]
end

local function headerSet()
    local set = {}
    for _, key in ipairs(HEADER_TEXTS) do
        set[L[key]] = true
        set[key] = true
    end
    return set
end

local function templateArt(cell)
    local left, middle, right = cell.Left, cell.Middle, cell.Right
    if type(left) == "table" and type(middle) == "table" and type(right) == "table"
        and type(left.SetAlpha) == "function" then
        return { left, middle, right }
    end
    return nil
end

local function maxBoss(rootTable, FB)
    local maxb = type(ns) == "table" and type(ns.Maxb) == "table" and tonumber(ns.Maxb[FB])
    if maxb then return maxb + 2 end
    local highest = 0
    for key in pairs(rootTable) do
        local n = type(key) == "string" and tonumber(key:match("^boss(%d+)$"))
        if n and n > highest then highest = n end
    end
    return highest
end

local function cellRole(kind, index, isSummary, isExpense, active)
    if isExpense then return active and "expense" or "cell" end
    if not isSummary then return "cell" end
    if kind == "jine" and (index == 3 or index == 5) then return "key" end
    return "summary"
end

local function textRole(kind, index, isSummary, isExpense, active)
    if isExpense then return active and (kind == "zhuangbei" or kind == "jine") and "expense" or nil end
    if not isSummary then return nil end
    if kind == "zhuangbei" then return "summaryLabel" end
    if kind == "jine" then return (index == 3 or index == 5) and "key" or "summaryValue" end
    return nil
end

-- One hairline per cell (the bottom): neighbouring cells sit 2px apart, so a full
-- box on every cell read as doubled lines. Focus and the gold key cells keep the
-- whole frame. The three hidden sides stay in place with zero alpha.
local function paintEdge(entry)
    local parts = entry.parts
    if not parts then return end
    local spec = entry.focused and M.PAINT.focus or M.PAINT[entry.role].edge
    local boxed = entry.focused or entry.role == "key"
    for i = 1, 4 do
        local r, g, b, a = rgba(spec)
        if i ~= 2 and not boxed then a = 0 end
        parts[i]:SetColorTexture(r, g, b, a)
    end
end

local function paintGround(entry)
    local parts = entry.parts
    if not parts then return end
    local paint = M.PAINT[entry.role]
    local banded = entry.banded and paint.altGround
    local spec
    if entry.hovered then spec = banded and paint.altHover or paint.hover
    else spec = banded and paint.altGround or paint.ground end
    parts[5]:SetColorTexture(rgba(spec))
end

local function buildParts(cell)
    local box = M.BOX
    local ground = cell:CreateTexture(nil, "BACKGROUND", nil, -8)
    ground:SetPoint("TOPLEFT", cell, "TOPLEFT", box.left, box.top)
    ground:SetPoint("BOTTOMRIGHT", cell, "BOTTOMRIGHT", box.right, box.bottom)
    local function line(a1, x1, y1, a2, x2, y2)
        local tex = cell:CreateTexture(nil, "BACKGROUND", nil, -7)
        tex:SetPoint(a1, cell, a1, x1, y1)
        tex:SetPoint(a2, cell, a2, x2, y2)
        return tex
    end
    local top = line("TOPLEFT", box.left, box.top, "TOPRIGHT", box.right, box.top)
    top:SetHeight(1)
    local bottom = line("BOTTOMLEFT", box.left, box.bottom, "BOTTOMRIGHT", box.right, box.bottom)
    bottom:SetHeight(1)
    local left = line("TOPLEFT", box.left, box.top, "BOTTOMLEFT", box.left, box.bottom)
    left:SetWidth(1)
    local right = line("TOPRIGHT", box.right, box.top, "BOTTOMRIGHT", box.right, box.bottom)
    right:SetWidth(1)
    return { top, bottom, left, right, ground }
end

local function cellText(cell)
    local text = call(cell, "GetText")
    return type(text) == "string" and text:match("%S") ~= nil
end

-- A 补贴 row is "active" when the equipment or amount cell has content; empty
-- rows in the expense block stay on the neutral hairline.
local function rowActive(entry)
    if not entry or not entry.expense then return false end
    local row = entry.row
    if type(row) ~= "table" then return cellText(entry.frame) end
    for _, e in ipairs(row) do
        if (e.kind == "zhuangbei" or e.kind == "jine") and cellText(e.frame) then return true end
    end
    return false
end

local function applyExpenseState(entry, active)
    entry.role = active and "expense" or "cell"
    entry.textRole = active and (entry.kind == "zhuangbei" or entry.kind == "jine") and "expense" or nil
end

local function paintExpenseRow(entry)
    local row = entry.row
    if type(row) ~= "table" then return end
    local active = rowActive(entry)
    for _, e in ipairs(row) do
        applyExpenseState(e, active)
        if current == "preview" and e.parts then
            pcall(paintEdge, e)
            pcall(paintGround, e)
            if e.textRole then
                local r, g, b = rgba({ M.TEXT[e.textRole], 1 })
                call(e.frame, "SetTextColor", r, g, b, 1)
                if e.saved then e.saved.painted = { r, g, b } end
            end
        end
    end
end

-- The owner repaints pure green on 补贴 rows whenever data loads; in preview
-- that exact green is toned to the success token, but only while the row has
-- content. Any other colour (a cleared row turns white) is the owner's and stays.
local function isPureGreen(r, g, b)
    return type(r) == "number" and type(g) == "number" and type(b) == "number"
        and r < 0.1 and g > 0.9 and b < 0.1
end

local function hookTextColor(cell, entry)
    if entry.textHooked or not (entry.expense or entry.greenTone) or type(hooksecurefunc) ~= "function"
        or type(cell.SetTextColor) ~= "function" then return end
    entry.textHooked = true
    hooksecurefunc(cell, "SetTextColor", function(_, r, g, b)
        if current ~= "preview" or entry.painting or not entry.saved then return end
        if (entry.textRole == "expense" or entry.greenTone) and isPureGreen(r, g, b) then
            entry.painting = true
            local nr, ng, nb = rgba({ M.TEXT.expense, 1 })
            pcall(cell.SetTextColor, cell, nr, ng, nb, 1)
            entry.saved.color = { r, g, b, 1 }
            entry.saved.painted = { nr, ng, nb }
            entry.painting = nil
        end
    end)
end

local function hook(cell, entry)
    if entry.hooked or type(cell.HookScript) ~= "function" then return end
    entry.hooked = true
    cell:HookScript("OnEditFocusGained", function()
        entry.focused = true
        if current == "preview" then pcall(paintEdge, entry) end
    end)
    cell:HookScript("OnEditFocusLost", function()
        entry.focused = nil
        if current == "preview" then pcall(paintEdge, entry) end
    end)
    cell:HookScript("OnEnter", function()
        entry.hovered = true
        if current == "preview" then pcall(paintGround, entry) end
    end)
    cell:HookScript("OnLeave", function()
        entry.hovered = nil
        if current == "preview" then pcall(paintGround, entry) end
    end)
    if entry.expense then
        cell:HookScript("OnTextChanged", function()
            if current == "preview" then pcall(paintExpenseRow, entry) end
        end)
    end
end

local function protectedInCombat(frame)
    return type(InCombatLockdown) == "function" and InCombatLockdown() and call(frame, "IsProtected") == true
end

local function previewCell(entry)
    if entry.expense then applyExpenseState(entry, rowActive(entry)) end
    local cell = entry.frame
    if not entry.parts then
        entry.broken = true -- a build that throws is never retried
        entry.parts = buildParts(cell)
        entry.broken = nil
    end
    if not entry.saved then
        local saved = { art = {} }
        for i, tex in ipairs(entry.art) do saved.art[i] = tex:GetAlpha() end
        if entry.textRole or entry.greenTone then saved.color = { call(cell, "GetTextColor") } end
        if entry.amount and type(cell.GetJustifyH) == "function" and type(cell.SetJustifyH) == "function" then
            saved.justify = call(cell, "GetJustifyH")
            if type(cell.GetTextInsets) == "function" and type(cell.SetTextInsets) == "function" then
                saved.insets = { call(cell, "GetTextInsets") }
            end
        end
        entry.saved = saved
    end
    if entry.saved.justify ~= nil then
        call(cell, "SetJustifyH", "RIGHT")
        local ins = entry.saved.insets
        if ins and #ins >= 4 then
            call(cell, "SetTextInsets", ins[1], math.max(ins[2], M.AMOUNT_INSET), ins[3], ins[4])
        end
    end
    if entry.greenTone and not entry.textRole then
        local r, g, b = call(cell, "GetTextColor")
        if isPureGreen(r, g, b) then
            local nr, ng, nb = rgba({ M.TEXT.expense, 1 })
            entry.painting = true
            call(cell, "SetTextColor", nr, ng, nb, 1)
            entry.painting = nil
            entry.saved.painted = { nr, ng, nb }
        end
    end
    for _, tex in ipairs(entry.art) do tex:SetAlpha(0) end
    paintEdge(entry)
    paintGround(entry)
    for _, tex in ipairs(entry.parts) do tex:Show() end
    if entry.textRole then
        local r, g, b = rgba({ M.TEXT[entry.textRole], 1 })
        call(cell, "SetTextColor", r, g, b, 1)
        entry.saved.painted = { r, g, b }
    end
end

-- The owner may recolour a cell while preview is shown (a cleared row turns
-- white). Classic then keeps the owner's newer colour instead of the snapshot.
local function stillPainted(cell, painted)
    if not painted then return false end
    local r, g, b = call(cell, "GetTextColor")
    if r == nil then return false end
    return math.abs(r - painted[1]) < 0.01 and math.abs(g - painted[2]) < 0.01 and math.abs(b - painted[3]) < 0.01
end

local function restoreCell(entry)
    if entry.parts then
        for _, tex in ipairs(entry.parts) do tex:Hide() end
    end
    local saved = entry.saved
    if not saved then return end
    for i, tex in ipairs(entry.art) do
        if saved.art[i] ~= nil then tex:SetAlpha(saved.art[i]) end
    end
    if saved.justify ~= nil then call(entry.frame, "SetJustifyH", saved.justify) end
    if saved.insets and #saved.insets >= 4 then call(entry.frame, "SetTextInsets", unpack(saved.insets)) end
    if saved.color and #saved.color >= 3 and stillPainted(entry.frame, saved.painted) then
        call(entry.frame, "SetTextColor", unpack(saved.color))
    end
    entry.saved = nil
end

local function previewHeader(entry)
    local fs = entry.frame
    if not entry.saved then
        entry.saved = { font = { fs:GetFont() }, color = { call(fs, "GetTextColor") } }
    end
    local path = entry.saved.font[1]
    local s = style()
    if s and s.fontPath then path = s.fontPath(path) end
    if path then fs:SetFont(path, M.TEXT.header.size, "") end
    call(fs, "SetTextColor", rgba({ M.TEXT.header.color, 1 }))
end

local function restoreHeader(entry)
    local saved = entry.saved
    if not saved then return end
    if saved.font[1] then entry.frame:SetFont(unpack(saved.font)) end
    if #saved.color >= 3 then call(entry.frame, "SetTextColor", unpack(saved.color)) end
    entry.saved = nil
end

-- Boss block separator: one hairline in the gap above every block after the
-- first, on the raid frame so the scroll clipping never touches it.
local function previewSeparator(entry)
    if not entry.tex then
        entry.broken = true
        local tex = entry.frame:CreateTexture(nil, "BACKGROUND", nil, -7)
        tex:SetPoint("TOPLEFT", entry.owner, "TOPLEFT", -48, 7)
        tex:SetPoint("TOPRIGHT", entry.owner, "TOPRIGHT", 0, 7)
        tex:SetHeight(1)
        entry.tex = tex
        entry.broken = nil
    end
    local s = style()
    entry.tex:SetColorTexture(1, 1, 1, s and s.overlay and s.overlay("hairline") or 0.10)
    entry.tex:Show()
end

local function restoreSeparator(entry)
    if entry.tex then entry.tex:Hide() end
end

-- Boss names: same font and size, the stroke is dropped (the label colour
-- token carries the contrast). Classic puts the saved font back.
M.LABEL_SPACING = -2 -- one character per line: slightly tighter, text stays centred

local function previewLabel(entry)
    local fs = entry.frame
    if not entry.saved then entry.saved = { font = { fs:GetFont() }, spacing = call(fs, "GetSpacing") } end
    local path, size = entry.saved.font[1], entry.saved.font[2]
    local s = style()
    if s and s.fontPath then path = s.fontPath(path) end
    if path and size then fs:SetFont(path, size, "") end
    if entry.saved.spacing ~= nil then call(fs, "SetSpacing", M.LABEL_SPACING) end
end

local function restoreLabel(entry)
    local saved = entry.saved
    if not saved then return end
    if saved.font[1] then entry.frame:SetFont(unpack(saved.font)) end
    if saved.spacing ~= nil then call(entry.frame, "SetSpacing", saved.spacing) end
    entry.saved = nil
end

local function syncEntry(entry)
    if entry.broken or entry.generation == generation then return end
    if protectedInCombat(entry.frame) then
        pendingRegen = true
        return
    end
    if current == "preview" then
        if entry.header then previewHeader(entry)
        elseif entry.separator then previewSeparator(entry)
        elseif entry.label then previewLabel(entry)
        else previewCell(entry) end
    elseif entry.header then
        restoreHeader(entry)
    elseif entry.separator then
        restoreSeparator(entry)
    elseif entry.label then
        restoreLabel(entry)
    else
        restoreCell(entry)
    end
    entry.generation = generation
end

local function addLabel(list, fontString)
    if type(fontString) == "table" and type(fontString.SetFont) == "function" and not labels[fontString] then
        local entry = { frame = fontString, label = true }
        labels[fontString] = entry
        list[#list + 1] = entry
        return true
    end
    return false
end

-- Boss names (stored on each boss table) and the 工资 label, which the owner
-- creates on its own small frame and never stores. Cheap enough to repeat on
-- every skin call, so a label built after the first pass is still picked up.
local wageFound = {}
local function scanLabels(rootName, FB, list)
    local root = type(BG[rootName]) == "table" and BG[rootName][FB]
    if type(root) ~= "table" then return end
    for bossKey, boss in pairs(root) do
        if type(bossKey) == "string" and bossKey:match("^boss%d+$") and type(boss) == "table"
            and type(boss.bossName) == "table" then
            addLabel(list, boss.bossName.text)
        end
    end
    local id = rootName .. ":" .. tostring(FB)
    local parent = BG[rootName .. tostring(FB)]
    if not wageFound[id] and type(parent) == "table" and type(parent.GetChildren) == "function" then
        local wanted = L["工\n资"]
        for _, child in ipairs({ parent:GetChildren() }) do
            local text = type(child) == "table" and child.text
            if type(text) == "table" and type(text.GetText) == "function" then
                local value = text:GetText()
                if value == wanted or value == "工\n资" then
                    wageFound[id] = addLabel(list, text) or true
                end
            end
        end
    end
end

-- collect(rootName, FB): one walk per raid table per session. Returns the
-- cached entry list on later calls.
function M.collect(rootName, FB)
    local id = rootName .. ":" .. tostring(FB)
    if collected[id] then return collected[id] end
    local root = type(BG[rootName]) == "table" and BG[rootName][FB]
    if type(root) ~= "table" then return nil end
    local list = {}
    local summary = maxBoss(root, FB)
    for bossKey, boss in pairs(root) do
        local bossNum = type(bossKey) == "string" and tonumber(bossKey:match("^boss(%d+)$"))
        if bossNum and type(boss) == "table" then
            local isSummary = rootName == "Frame" and bossNum == summary
            local isExpense = rootName == "Frame" and bossNum == summary - 1
            local rows = {}
            for key, cell in pairs(boss) do
                local kind, index = nil, nil
                if type(key) == "string" then
                    kind, index = key:match("^(%a+)(%d+)$")
                end
                index = tonumber(index)
                if kind and CELL_KINDS[kind] and type(cell) == "table" and type(cell.CreateTexture) == "function" then
                    local art = templateArt(cell)
                    if art and not cells[cell] then
                        local entry = {
                            frame = cell, art = art, kind = kind, index = index,
                            expense = isExpense or nil,
                            role = cellRole(kind, index, isSummary, isExpense, false),
                            textRole = textRole(kind, index, isSummary, isExpense, false),
                            banded = index ~= nil and index % 2 == 0,
                            amount = AMOUNT_KINDS[kind] or nil,
                            greenTone = (rootName == "DuiZhangFrame") or nil,
                        }
                        cells[cell] = entry
                        hook(cell, entry)
                        hookTextColor(cell, entry)
                        list[#list + 1] = entry
                        if isExpense and index then
                            rows[index] = rows[index] or {}
                            rows[index][#rows[index] + 1] = entry
                        end
                    end
                end
            end
            for _, row in pairs(rows) do
                for _, entry in ipairs(row) do
                    entry.row = row
                    applyExpenseState(entry, rowActive(entry))
                end
            end
        end
    end
    local parent = BG[rootName .. tostring(FB)]
    if type(parent) == "table" and type(parent.GetRegions) == "function" then
        local wanted = headerSet()
        for _, region in ipairs({ parent:GetRegions() }) do
            if call(region, "GetObjectType") == "FontString" and wanted[call(region, "GetText") or false]
                and not headers[region] then
                local entry = { frame = region, header = true }
                headers[region] = entry
                list[#list + 1] = entry
            end
        end
    end
    if type(parent) == "table" and type(parent.CreateTexture) == "function" then
        local blocks = {}
        for key, child in pairs(parent) do
            local n = type(key) == "string" and tonumber(key:match("^scrollFrame(%d+)$"))
            if n and type(child) == "table" and type(child.owner) == "table" then blocks[#blocks + 1] = { n, child.owner } end
        end
        table.sort(blocks, function(a, b) return a[1] < b[1] end)
        -- A block that starts a table (anchored under the column headers) gets no line.
        local top = type(BG[rootName]) == "table" and type(BG[rootName].p) == "table" and BG[rootName].p.preWidget0
        for i = 2, #blocks do
            local owner = blocks[i][2]
            local _, relativeTo = call(owner, "GetPoint", 1)
            if not (top and relativeTo == top) then
                list[#list + 1] = { frame = parent, owner = owner, separator = true }
            end
        end
    end
    scanLabels(rootName, FB, list)
    collected[id] = list
    return list
end

local function syncList(list)
    for _, entry in ipairs(list) do pcall(syncEntry, entry) end
end

local function ensureRegen()
    if regenFrame or type(CreateFrame) ~= "function" then return end
    regenFrame = CreateFrame("Frame")
    regenFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    regenFrame:HookScript("OnEvent", function()
        if pendingRegen then
            pendingRegen = nil
            M.apply(current)
        end
    end)
end

-- skin(FB): collect (once) and paint the given raid in the current theme.
function M.skin(FB)
    if FB == nil then return 0 end
    local count = 0
    for _, rootName in ipairs(ROOTS) do
        local list = (current == "preview") and M.collect(rootName, FB) or collected[rootName .. ":" .. tostring(FB)]
        if list and current == "preview" then pcall(scanLabels, rootName, FB, list) end
        if list then
            syncList(list)
            count = count + #list
        end
    end
    if pendingRegen then ensureRegen() end
    return count
end

local function hookShown()
    if type(BG.FBtable) ~= "table" then return end
    for _, FB in ipairs(BG.FBtable) do
        for _, rootName in ipairs(ROOTS) do
            local id = rootName .. ":" .. tostring(FB)
            local frame = BG[rootName .. tostring(FB)]
            if not shownHooks[id] and type(frame) == "table" and type(frame.HookScript) == "function" then
                shownHooks[id] = true
                frame:HookScript("OnShow", function()
                    if current == "preview" then pcall(M.skin, FB) end
                end)
            end
        end
    end
end

-- The module tabs' click handler (upstream) recolours their text white / gold
-- after painting; in preview the navigation look is repainted right after it.
-- A secure post-hook: the handler itself is never replaced.
local clickHooked = false
function M.hookModuleTabs()
    if clickHooked or type(hooksecurefunc) ~= "function" or type(BG.ClickTabButton) ~= "function" then return false end
    clickHooked = true
    hooksecurefunc(BG, "ClickTabButton", function()
        if current ~= "preview" then return end
        local skin = BG.BGNext and BG.BGNext.LegacyLedgerSkin
        if not (skin and skin.buildRuntimeRegistry and skin.refreshNavigation) then return end
        local registry = skin.buildRuntimeRegistry()
        local alpha = type(BiaoGe) == "table" and type(BiaoGe.options) == "table" and BiaoGe.options.alpha or nil
        if registry then pcall(skin.refreshNavigation, registry, alpha) end
    end)
    return true
end

-- The raid tab strip's class-coloured underline Lines (upstream) join the
-- shared hairline applier once; UIStyle switches them with every refresh.
local stripLinesDone = false
function M.skinTabStripLines()
    local s = style()
    if stripLinesDone or not (s and s.applyHairline) then return 0 end
    local count = 0
    for _, key in ipairs({ "TabButtonsFB", "TabButtonsFB_TBC" }) do
        local strip = BG[key]
        if type(strip) == "table" and type(strip.GetRegions) == "function" then
            for _, region in ipairs({ strip:GetRegions() }) do
                if call(region, "GetObjectType") == "Line" then
                    s.applyHairline(region)
                    count = count + 1
                end
            end
        end
    end
    stripLinesDone = count > 0
    return count
end

-- apply(themeId): live switch. Preview paints the visible raid now and every
-- other raid when it is first shown; classic restores every painted raid.
function M.apply(themeId)
    current = themeId == "preview" and "preview" or "classic"
    generation = generation + 1
    pcall(M.hookModuleTabs)
    if current == "preview" then pcall(M.skinTabStripLines) end
    pcall(hookShown)
    for _, list in pairs(collected) do syncList(list) end
    if current == "preview" then
        local FB = BG.FB1 or (type(BiaoGe) == "table" and BiaoGe.FB)
        if FB then M.skin(FB) end
    end
    if pendingRegen then ensureRegen() end
    return true
end

function M.getTheme() return current end

-- Test helper: cached entry for a cell or header.
function M.entryOf(region) return cells[region] or headers[region] end

BG.BGNext.LedgerGridSkin = M
return M
