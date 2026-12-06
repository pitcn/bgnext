-- In-place settings skin. Only the addon's root is traversed; shared Blizzard
-- settings and LibUIDropDownMenu list frames are never registered.
BG = BG or {}
BG.BGNext = BG.BGNext or {}
-- UIStyle is resolved when used, so file load order cannot disable the skin.
local function resolveStyle() return BG.BGNext and BG.BGNext.UIStyle end
local M = {}
local done = setmetatable({}, {__mode = "k"})
local function call(object, method, ...)
    if (type(object) == "table" or type(object) == "userdata") and type(object[method]) == "function" then
        return object[method](object, ...)
    end
end
local function beneath(frame, root)
    for _ = 1, 10 do
        if frame == root then return true end
        frame = call(frame, "GetParent")
        if not frame then return false end
    end
    return false
end
local function regions(frame) return {call(frame, "GetRegions")} end
local function children(frame) return {call(frame, "GetChildren")} end

-- A heading on the upstream pages is a whole string in the green STC_g1 markup.
local function isHeading(text)
    if type(text) ~= "string" then return false end
    local lower = text:lower()
    return lower:sub(1, 10) == "|cff00ff00" and lower:sub(-2) == "|r" and not lower:find("|c", 3, true)
end

local function skinText(Style, region)
    if Style.isStyled(region) then return end
    if isHeading(call(region, "GetText")) then
        Style.applyLabel(region, {role = "sectionTitle", color = "accent", stripMarkup = true, plain = true})
    else
        Style.applyFontOnly(region)
    end
end

-- Every control on a settings page, a few levels deep. Frames already owned
-- by an applier (BGNext-built tabs style their own widgets) are left alone.
local function skinContent(Style, node, depth)
    if not node or depth > 3 then return end
    for _, region in ipairs(regions(node)) do
        if call(region, "GetObjectType") == "FontString" then skinText(Style, region) end
    end
    for _, child in ipairs(children(node)) do
        local kind = call(child, "GetObjectType")
        if kind == "CheckButton" then
            if not Style.isStyled(child) then Style.applyToggle(child, {keepCenter = true}) end
            if child.Text and not Style.isStyled(child.Text) then
                if isHeading(call(child.Text, "GetText")) then
                    Style.applyLabel(child.Text, {role = "heading", color = "text", stripMarkup = true, plain = true})
                else
                    Style.applyFontOnly(child.Text)
                end
            end
        elseif kind == "Slider" then
            if not Style.isStyled(child) then Style.applySlider(child) end
        elseif kind == "Button" then
            -- Only BG.CreateButton buttons (flat .bg ground) lose their glow.
            if child.bg and not Style.isStyled(child) then Style.applySettingsButton(child) end
        elseif kind == "Frame" then
            skinContent(Style, child, depth + 1)
        end
    end
end

function M.skinPass()
    local Style = resolveStyle()
    if not Style then return end
    local ground = BG.optionsBackground
    local main = call(ground, "GetParent")
    if not main then return end
    local theme = Style.isPreviewActive() and "preview" or "classic"
    if done[main] == theme then return end
    done[main] = theme
    Style.applyPanel(ground, {surface = "window", alphaRole = "window"})
    local first = true
    for _, region in ipairs(regions(main)) do
        if call(region, "GetObjectType") == "FontString" then
            Style.applyLabel(region, {role = first and "windowTitle" or "body",
                color = first and "text" or "textMuted", stripMarkup = true})
            first = false
        end
    end
    for key, button in pairs(BG) do
        if type(key) == "string" and key:match("^ButtonOptions_") and beneath(button, main) then
            Style.applyTextTab(button)
            local page = BG["Frame" .. key:sub(7)]
            for _, scroll in ipairs(children(page)) do
                if call(scroll, "GetObjectType") == "ScrollFrame" then
                    local cover = Style.findScrollBarFill(scroll.ScrollBar)
                    Style.applyScrollBar(scroll, {cover = cover})
                    local content = call(scroll, "GetScrollChild")
                    for _, region in ipairs(regions(content)) do
                        if call(region, "GetObjectType") == "Line" then Style.applyHairline(region) end
                    end
                    if type(Style.isStyled) == "function" then skinContent(Style, content, 1) end
                end
            end
        end
    end
    for key, widget in pairs(BG.options or {}) do
        if type(key) == "string" and key:match("^button") and beneath(widget, main) then
            local kind = call(widget, "GetObjectType")
            if kind == "CheckButton" then Style.applyToggle(widget, {keepCenter = true})
            elseif kind == "Slider" then Style.applySlider(widget)
            elseif kind == "Frame" and (widget.Left or widget.Middle or widget.Right) then
                Style.applySquareControl(widget, {cover = {widget.Left, widget.Middle, widget.Right}})
            end
        end
    end
end

if type(BG.Init) == "function" then
    BG.Init(function()
        local Style = resolveStyle()
        if not Style then return end
        local main = call(BG.optionsBackground, "GetParent")
        if not main then return end
        call(main, "HookScript", "OnShow", M.skinPass)
        Style.onRefresh(M.skinPass)
        -- Init2 follows the complete Init queue, including BGNext-owned tabs.
        if type(BG.Init2) == "function" then BG.Init2(M.skinPass) end
    end)
end
BG.BGNext.OptionsSkin = M
return M
