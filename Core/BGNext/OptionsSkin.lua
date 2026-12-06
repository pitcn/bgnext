-- In-place settings skin. Only the addon's root is traversed; shared Blizzard
-- settings and LibUIDropDownMenu list frames are never registered.
BG = BG or {}
BG.BGNext = BG.BGNext or {}
local Style = BG.BGNext.UIStyle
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

function M.skinPass()
    if not Style then return end
    local ground = BG.optionsBackground
    local main = call(ground, "GetParent")
    if not main then return end
    local theme = Style.isPreviewActive() and "preview" or "classic"
    if done[main] == theme then return end
    done[main] = theme
    Style.applyPanel(ground, {surface = "window", alpha = 0.94})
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
                    local cover = {}
                    -- BG.CreateSrollBarBackdrop anchors its solid fill from the
                    -- up button to the down button; a solid colour cannot be read back.
                    local bar = scroll.ScrollBar
                    for _, region in ipairs(regions(bar)) do
                        if call(region, "GetObjectType") == "Texture" and bar and bar.ScrollUpButton then
                            local _, relativeTo = call(region, "GetPoint", 1)
                            if relativeTo == bar.ScrollUpButton then cover[#cover+1] = region end
                        end
                    end
                    Style.applyScrollBar(scroll, {cover = cover})
                    local content = call(scroll, "GetScrollChild")
                    for _, region in ipairs(regions(content)) do
                        if call(region, "GetObjectType") == "Line" then Style.applyHairline(region) end
                    end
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

if Style and type(BG.Init) == "function" then
    BG.Init(function()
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
