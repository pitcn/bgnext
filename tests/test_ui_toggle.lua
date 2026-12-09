-- The preview toggle: a 36x18 pill with a round white knob. Round parts come from solid
-- colour textures plus circle masks (the shipped TempPortraitAlphaMaskSmall file);
-- clients without mask support get the stepped-capsule fallback. Classic restores exactly.
return function(test)
    local MASK_FILE = "Interface/CharacterFrame/TempPortraitAlphaMaskSmall"

    local function setup(maskMode, palette)
        local mock = dofile("tests/options_skin_mock.lua")({ masks = maskMode })
        BG = { BGNext = { DB = { settings = { uiTheme = "classic" } } }, options = {} }
        BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
        BG.BGNext.UITheme.setPalette(palette or "blue")
        local Style = dofile("Core/BGNext/UIStyle.lua")
        BG.BGNext.UIStyle = Style
        local main = mock.frame()
        local check = mock.frame({ button = true, check = true, width = 30, height = 30 })
        check.parent = main
        check:SetPoint("TOPLEFT", main, "TOPLEFT", 20, -50)
        check:SetHitRectInsets(0, -145, 0, 0)
        check.Text = mock.font()
        return mock, Style, check
    end

    local function near(a, b) return math.abs((a or 9) - b) < 0.002 end
    local function colorIs(Style, tex, key, alpha)
        local r, g, b, a = Style.rgba(key, alpha or 1)
        local c = tex.color or {}
        return near(c[1], r) and near(c[2], g) and near(c[3], b) and near(c[4], a)
    end
    local function snapshot(frame)
        local parts = { frame:GetWidth(), frame:GetHeight(), frame:GetAlpha(), unpack(frame.hit) }
        for _, p in ipairs(frame.points) do for _, v in ipairs(p) do parts[#parts + 1] = tostring(v) end end
        for _, key in ipairs({ "normal", "pushed", "highlight", "disabled", "checked" }) do
            parts[#parts + 1] = frame[key] and frame[key]:GetAlpha() or "-"
        end
        return table.concat(parts, "|")
    end
    local function shownCount(list)
        local n = 0
        for _, t in ipairs(list) do if t.shown then n = n + 1 end end
        return n
    end
    local function knobX(check) return check.textures[7].points[1][4] end

    for _, palette in ipairs({ "blue", "black" }) do
        local label = "masked/" .. palette .. ": "
        local mock, Style, check = setup(true, palette)
        local classic = snapshot(check)
        Style.applyToggle(check, { keepCenter = true })
        test.eq(#check.textures, 0, label .. "classic registration is lazy")
        test.eq(#check.maskTextures, 0, label .. "classic creates no masks")
        Style.refreshAll("preview")

        -- Geometry: three pieces per pill, one knob circle, five circle masks in total.
        test.eq(#check.textures, 7, label .. "pill edge 3 + pill track 3 + knob 1 textures")
        test.eq(#check.maskTextures, 5, label .. "two circle masks per pill plus one for the knob")
        for index, mask in ipairs(check.maskTextures) do
            test.eq(mask.file, MASK_FILE, label .. "mask " .. index .. " uses the shipped circle mask file")
            test.eq(mask.hwrap, "CLAMPTOBLACKADDITIVE", label .. "mask " .. index .. " clamps horizontally")
            test.eq(mask.vwrap, "CLAMPTOBLACKADDITIVE", label .. "mask " .. index .. " clamps vertically")
            test.eq(mask.points[1][1], "ALL", label .. "mask " .. index .. " covers its texture")
        end
        local masked = 0
        for _, tex in ipairs(check.textures) do if tex.masks then masked = masked + #tex.masks end end
        test.eq(masked, 5, label .. "every mask is attached to one texture")
        test.eq(check.textures[1].width .. "x" .. check.textures[1].height, "18x18", label .. "edge end cap is an 18px circle")
        test.eq(check.textures[2].points[1][4], 18, label .. "right edge cap starts at x=18")
        test.eq(check.textures[3].width .. "x" .. check.textures[3].height, "18x18", label .. "edge centre fills between the caps")
        test.eq(check.textures[4].width .. "x" .. check.textures[4].height, "16x16", label .. "track end cap is a 16px circle")
        test.eq(check.textures[7].width .. "x" .. check.textures[7].height, "14x14", label .. "knob is a 14px circle")
        test.eq(#check.textures[7].masks, 1, label .. "the knob is masked")
        test.eq(check.textures[3].masks, nil, label .. "centre rectangles are not masked")
        test.eq(check:GetWidth() .. "x" .. check:GetHeight(), "36x18", label .. "toggle is 36x18")
        test.eq(check.points[1][5] - check:GetHeight() / 2, -50 - 15, label .. "toggle centre preserved")
        test.eq(check.points[1][4], 20, label .. "left anchor preserved")

        -- Off state: dark track, quiet outline, light knob on the left.
        test.eq(colorIs(Style, check.textures[1], "controlEdge"), true, label .. "off outline is the control edge")
        test.eq(colorIs(Style, check.textures[4], "control"), true, label .. "off track is the control grey")
        test.eq(colorIs(Style, check.textures[7], "textDim"), true, label .. "off knob is the dim text colour")
        test.eq(knobX(check), 2, label .. "off knob sits on the left")

        -- On state: accent track, white knob on the right (repaints on click).
        check:SetChecked(true); check.scripts.OnClick()
        test.eq(colorIs(Style, check.textures[4], "accent"), true, label .. "on track is the accent")
        test.eq(colorIs(Style, check.textures[7], "text"), true, label .. "on knob is white")
        test.eq(knobX(check), 20, label .. "on knob sits on the right")
        check:SetChecked(false); check.scripts.OnClick()
        test.eq(colorIs(Style, check.textures[4], "control"), true, label .. "off again: dark track")
        test.eq(knobX(check), 2, label .. "off again: knob back on the left")

        -- Hover brightens the outline; disabled drops hover feedback.
        check.scripts.OnEnter()
        test.eq(colorIs(Style, check.textures[1], "text"), true, label .. "hover brightens the outline")
        check.scripts.OnLeave()
        test.eq(colorIs(Style, check.textures[1], "controlEdge"), true, label .. "outline returns")

        -- Disabled: faded without double-covering the overlapped pieces (alpha 1, blended colour).
        check.enabled = false; check.scripts.OnDisable()
        test.eq(check:GetAlpha(), 1, label .. "masked disabled toggle keeps the frame alpha")
        test.eq(check.textures[4].color[4], 1, label .. "disabled pieces stay opaque so overlaps do not stack")
        test.eq(colorIs(Style, check.textures[4], "control"), false, label .. "disabled track is blended toward the ground")
        check.enabled = true; check.scripts.OnEnable()
        test.eq(colorIs(Style, check.textures[4], "control"), true, label .. "enabled track is the control grey again")

        -- Stability: refreshes never create anything new.
        local textures, masks = #check.textures, #check.maskTextures
        for _ = 1, 50 do Style.refreshAll("classic"); Style.refreshAll("preview") end
        test.eq(#check.textures, textures, label .. "no texture growth after 50 theme switches")
        test.eq(#check.maskTextures, masks, label .. "no mask growth after 50 theme switches")

        -- Palette switch repaints live.
        local other = palette == "blue" and "black" or "blue"
        BG.BGNext.UITheme.setPalette(other)
        Style.refreshAll("preview")
        check:SetChecked(true); check.scripts.OnClick()
        test.eq(colorIs(Style, check.textures[4], "accent"), true, label .. "palette switch recolours the on track")
        test.eq(check.textures[4].color[1] > 0.5, other == "blue", label .. "accent follows the palette (gold vs cyan)")
        BG.BGNext.UITheme.setPalette(palette)
        check:SetChecked(false)

        -- Classic restores exactly: everything hidden, size, anchors, hit rect, alpha, art.
        Style.refreshAll("classic")
        test.eq(shownCount(check.textures), 0, label .. "classic hides every toggle texture")
        test.eq(snapshot(check), classic, label .. "classic restores geometry, hit rect, alpha and native art")
        for _ = 1, 20 do
            Style.refreshAll("preview"); BG.BGNext.UITheme.setPalette("black"); Style.refreshAll("preview")
            BG.BGNext.UITheme.setPalette("blue"); Style.refreshAll("classic")
        end
        test.eq(snapshot(check), classic, label .. "classic is exact after 20 theme and palette switches")
        test.eq(shownCount(check.textures), 0, label .. "no texture is left visible in classic")
        test.eq(#check.textures, textures, label .. "no growth after palette switches")
    end

    -- Fallback: no CreateMaskTexture at all.
    do
        local label = "fallback: "
        local mock, Style, check = setup(false, "blue")
        local classic = snapshot(check)
        Style.applyToggle(check, { keepCenter = true })
        Style.refreshAll("preview")
        test.eq(#check.textures, 15, label .. "stepped capsules (5 + 5 + 5) are used")
        test.eq(check.maskTextures and #check.maskTextures or 0, 0, label .. "no masks")
        test.eq(check:GetWidth() .. "x" .. check:GetHeight(), "36x18", label .. "still 36x18")
        check:SetChecked(true); check.scripts.OnClick()
        test.eq(colorIs(Style, check.textures[6], "accent"), true, label .. "on track is the accent")
        test.eq(colorIs(Style, check.textures[11], "text"), true, label .. "on knob is white")
        test.eq(check.textures[11].points[1][4] >= 20, true, label .. "on knob sits on the right")
        Style.refreshAll("classic")
        test.eq(shownCount(check.textures), 0, label .. "classic hides everything")
        test.eq(snapshot(check), classic, label .. "classic restores exactly")
    end

    -- Fallback: the client has CreateMaskTexture but it raises. Never throws, never half-built.
    do
        local label = "mask error: "
        local mock, Style, check = setup("error", "blue")
        local classic = snapshot(check)
        local ok = pcall(function()
            Style.applyToggle(check, { keepCenter = true })
            Style.refreshAll("preview")
        end)
        test.eq(ok, true, label .. "styling never throws")
        test.eq(check:GetHeight(), 18, label .. "the toggle is styled")
        local visible = shownCount(check.textures)
        test.eq(visible, 15, label .. "exactly the 15 fallback textures are visible (no half-built pill)")
        check:SetChecked(true); check.scripts.OnClick()
        test.eq(colorIs(Style, check.textures[#check.textures - 4], "text"), true, label .. "knob repaints")
        Style.refreshAll("classic")
        test.eq(shownCount(check.textures), 0, label .. "classic hides everything")
        test.eq(snapshot(check), classic, label .. "classic restores exactly")
    end

    -- Fallback: masks exist but a mask call fails half-way (SetTexture raises on the third).
    do
        local label = "mask half-built: "
        local mock, Style, check = setup(true, "blue")
        local created = 0
        local rawCreate = check.CreateMaskTexture
        function check:CreateMaskTexture()
            local m = rawCreate(self)
            created = created + 1
            if created == 3 then function m:SetTexture() error("bad mask") end end
            return m
        end
        local ok = pcall(function()
            Style.applyToggle(check, { keepCenter = true })
            Style.refreshAll("preview")
        end)
        test.eq(ok, true, label .. "styling never throws")
        test.eq(shownCount(check.textures), 15, label .. "partial masked pieces are hidden, the fallback is shown")
        test.eq(check:GetHeight(), 18, label .. "the toggle is styled")
        local textures = #check.textures
        for _ = 1, 10 do Style.refreshAll("classic"); Style.refreshAll("preview") end
        test.eq(#check.textures, textures, label .. "no growth afterwards")
    end
end
