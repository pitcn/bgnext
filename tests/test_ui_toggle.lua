-- The preview toggle: a 36x18 pill with a round white knob. The round parts are our own
-- anti-aliased white TGA textures tinted with vertex colours (Media/textures/toggle-*.tga);
-- when textured creation fails the stepped-capsule fallback is drawn. Classic restores exactly.
return function(test)
    local PILL = "Interface/AddOns/BGNext/Media/textures/toggle-pill.tga"
    local KNOB = "Interface/AddOns/BGNext/Media/textures/toggle-knob.tga"

    local function setup(mockOpts, palette)
        local mock = dofile("tests/options_skin_mock.lua")(mockOpts)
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
        check.Text:SetPoint("LEFT", check, "RIGHT", 4, 1)
        check.Text:SetPoint("RIGHT", main, "RIGHT", -10, 1)
        return mock, Style, check
    end

    local function near(a, b) return math.abs((a or 9) - b) < 0.002 end
    local function colorIs(Style, tex, key, alpha)
        local r, g, b, a = Style.rgba(key, alpha or 1)
        local c = tex.vertex or {}
        return near(c[1], r) and near(c[2], g) and near(c[3], b) and near(c[4], a)
    end
    local function snapshot(frame)
        local parts = { frame:GetWidth(), frame:GetHeight(), frame:GetAlpha(), unpack(frame.hit) }
        for _, p in ipairs(frame.points) do for _, v in ipairs(p) do parts[#parts + 1] = tostring(v) end end
        local label = frame.Text
        if label then
            for _, p in ipairs(label.points) do
                for _, v in ipairs(p) do parts[#parts + 1] = "L" .. tostring(v) end
            end
        end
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
    local function knobX(check) return check.textures[3].points[1][4] end

    for _, palette in ipairs({ "blue", "black" }) do
        local label = "textured/" .. palette .. ": "
        local mock, Style, check = setup({ snap = true }, palette)
        local classic = snapshot(check)
        Style.applyToggle(check, { keepCenter = true })
        test.eq(#check.textures, 0, label .. "classic registration is lazy")
        Style.refreshAll("preview")

        -- Geometry: one pill edge, one pill track, one knob; no masks at all.
        local edge, track, knob = check.textures[1], check.textures[2], check.textures[3]
        test.eq(#check.textures, 3, label .. "edge + track + knob = three textures")
        test.eq(#check.maskTextures, 0, label .. "no mask textures are created")
        test.eq(edge.file, PILL, label .. "edge uses the pill texture")
        test.eq(track.file, PILL, label .. "track uses the pill texture")
        test.eq(knob.file, KNOB, label .. "knob uses the knob texture")
        test.eq(edge.layer .. "/" .. track.layer .. "/" .. knob.layer, "BACKGROUND/BORDER/OVERLAY", label .. "layers")
        test.eq(edge.width .. "x" .. edge.height, "36x18", label .. "edge is 36x18")
        test.eq(track.width .. "x" .. track.height, "34x16", label .. "track is 34x16")
        test.eq(knob.width .. "x" .. knob.height, "14x14", label .. "knob is 14x14")
        test.eq(edge.points[1][4] == 0 and edge.points[1][5] == 0, true, label .. "edge sits at the origin")
        test.eq(track.points[1][4] .. "," .. track.points[1][5], "1,-1", label .. "track is inset by 1")
        test.eq(knob.points[1][5], -2, label .. "knob is 2px from the top")
        for _, tex in ipairs(check.textures) do
            test.eq(tex.filter, "TRILINEAR", label .. "trilinear filtering requested")
            test.eq(tex.snapGrid, false, label .. "pixel-grid snapping is off")
            test.eq(tex.snapBias, 0, label .. "texel snapping bias is 0")
        end
        test.eq(check:GetWidth() .. "x" .. check:GetHeight(), "36x18", label .. "toggle is 36x18")
        test.eq(check.points[1][5] - check:GetHeight() / 2, -50 - 15, label .. "toggle centre preserved")
        test.eq(check.points[1][4], 20, label .. "left anchor preserved")

        -- Label (Task B): left edge 8px right of the pill, centred on it, hit rect covers it.
        local lp = check.Text.points
        test.eq(#lp, 1, label .. "label has a single point")
        test.eq(lp[1][1] .. "/" .. lp[1][3] .. "/" .. lp[1][4] .. "/" .. lp[1][5], "LEFT/RIGHT/8/0", label .. "label is LEFT -> RIGHT +8, y 0")
        test.eq(lp[1][2] == check, true, label .. "label is anchored to the toggle frame")
        test.eq(check:GetHeight(), 18, label .. "label is centred on the 18px pill (y offset 0)")
        test.eq(check.hit[2], -145 + (36 - 30) - 8, label .. "hit-rect right inset extended by the label gap")

        -- Off state: dark track, quiet outline, light knob on the left.
        test.eq(colorIs(Style, check.textures[1], "controlEdge"), true, label .. "off outline is the control edge")
        test.eq(colorIs(Style, check.textures[2], "control"), true, label .. "off track is the control grey")
        test.eq(colorIs(Style, check.textures[3], "textDim"), true, label .. "off knob is the dim text colour")
        test.eq(knobX(check), 2, label .. "off knob sits on the left")

        -- On state: accent track, white knob on the right (repaints on click).
        check:SetChecked(true); check.scripts.OnClick()
        test.eq(colorIs(Style, check.textures[2], "accent"), true, label .. "on track is the accent")
        test.eq(colorIs(Style, check.textures[3], "text"), true, label .. "on knob is white")
        test.eq(knobX(check), 20, label .. "on knob sits on the right")
        check:SetChecked(false); check.scripts.OnClick()
        test.eq(colorIs(Style, check.textures[2], "control"), true, label .. "off again: dark track")
        test.eq(knobX(check), 2, label .. "off again: knob back on the left")

        -- Hover brightens the outline; disabled drops hover feedback.
        check.scripts.OnEnter()
        test.eq(colorIs(Style, check.textures[1], "text"), true, label .. "hover brightens the outline")
        check.scripts.OnLeave()
        test.eq(colorIs(Style, check.textures[1], "controlEdge"), true, label .. "outline returns")

        -- Disabled: faded without double-covering the overlapped pieces (alpha 1, blended colour).
        check.enabled = false; check.scripts.OnDisable()
        test.eq(check:GetAlpha(), 1, label .. "textured disabled toggle keeps the frame alpha")
        test.eq(check.textures[2].vertex[4], 1, label .. "disabled pieces stay opaque so overlaps do not stack")
        test.eq(colorIs(Style, check.textures[2], "control"), false, label .. "disabled track is blended toward the ground")
        check.enabled = true; check.scripts.OnEnable()
        test.eq(colorIs(Style, check.textures[2], "control"), true, label .. "enabled track is the control grey again")

        -- Stability: refreshes never create anything new.
        local textures = #check.textures
        for _ = 1, 50 do Style.refreshAll("classic"); Style.refreshAll("preview") end
        test.eq(#check.textures, textures, label .. "no texture growth after 50 theme switches")

        -- Palette switch repaints live.
        local other = palette == "blue" and "black" or "blue"
        BG.BGNext.UITheme.setPalette(other)
        Style.refreshAll("preview")
        check:SetChecked(true); check.scripts.OnClick()
        test.eq(colorIs(Style, check.textures[2], "accent"), true, label .. "palette switch recolours the on track")
        test.eq(check.textures[2].vertex[1] > 0.5, other == "blue", label .. "accent follows the palette (gold vs cyan)")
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


    -- Toggles without a usable label never error and keep their hit rect.
    do
        local mock, Style, check = setup({ snap = true }, "blue")
        check.Text = nil
        local classic = snapshot(check)
        local ok = pcall(function() Style.applyToggle(check, { keepCenter = true }); Style.refreshAll("preview") end)
        test.eq(ok, true, "no label: styling never throws")
        test.eq(check.hit[2], -145 + 6, "no label: hit rect only follows the width change")
        Style.refreshAll("classic")
        test.eq(snapshot(check), classic, "no label: classic restores exactly")

        local mock2, Style2, check2 = setup({ snap = true }, "blue")
        check2.Text.SetPoint = nil
        local ok2 = pcall(function() Style2.applyToggle(check2, { keepCenter = true }); Style2.refreshAll("preview") end)
        test.eq(ok2, true, "label without SetPoint: styling never throws")
        test.eq(#check2.Text.points, 2, "label without SetPoint is left alone")

        -- A lowercase .text label is supported, and reanchored re-calls keep classic exact.
        local mock3, Style3, check3 = setup({ snap = true }, "blue")
        check3.text, check3.Text = check3.Text, nil
        local before = {}
        for i, p in ipairs(check3.text.points) do before[i] = table.concat({ p[1], tostring(p[3]), p[4], p[5] }, "/") end
        Style3.applyToggle(check3, { keepCenter = true }); Style3.refreshAll("preview")
        test.eq(check3.text.points[1][4], 8, ".text label is re-anchored")
        Style3.applyToggle(check3, { keepCenter = true, reanchored = true })
        test.eq(check3.text.points[1][4], 8, "reanchored call keeps the preview label anchor")
        Style3.refreshAll("classic")
        local after = {}
        for i, p in ipairs(check3.text.points) do after[i] = table.concat({ p[1], tostring(p[3]), p[4], p[5] }, "/") end
        test.eq(table.concat(after, ","), table.concat(before, ","), "reanchored then classic: label points restored exactly")
    end

    local function fallbackChecks(label, mockOpts)
        local mock, Style, check = setup(mockOpts, "blue")
        local classic = snapshot(check)
        local ok = pcall(function()
            Style.applyToggle(check, { keepCenter = true })
            Style.refreshAll("preview")
        end)
        test.eq(ok, true, label .. "styling never throws")
        test.eq(check:GetHeight(), 18, label .. "the toggle is styled")
        test.eq(shownCount(check.textures), 15, label .. "exactly the 15 stepped-capsule textures are visible")
        check:SetChecked(true); check.scripts.OnClick()
        test.eq(check.textures[#check.textures - 4].color ~= nil, true, label .. "knob is a solid colour strip")
        test.eq(check.textures[#check.textures - 4].points[1][4] >= 20, true, label .. "on knob sits on the right")
        local count = #check.textures
        for _ = 1, 10 do Style.refreshAll("classic"); Style.refreshAll("preview") end
        test.eq(#check.textures, count, label .. "no growth afterwards")
        Style.refreshAll("classic")
        test.eq(shownCount(check.textures), 0, label .. "classic hides everything")
        test.eq(snapshot(check), classic, label .. "classic restores exactly")
        return check
    end

    -- Quality calls are optional: no snap API and no filter support still textures the pill.
    do
        local label = "no quality API: "
        local mock, Style, check = setup({ noFilter = true }, "blue")
        Style.applyToggle(check, { keepCenter = true })
        Style.refreshAll("preview")
        test.eq(#check.textures, 3, label .. "still three textured pieces")
        test.eq(check.textures[1].file, PILL, label .. "plain SetTexture fallback applied")
        test.eq(check.textures[1].filter, nil, label .. "no filter argument after the fallback")
    end

    -- Fallback: SetTexture raises for the knob file (half-built pill must be hidden).
    do
        fallbackChecks("texture error: ", { badFile = "toggle-knob" })
    end

    -- Fallback: CreateTexture is the thing that fails on the third piece.
    do
        local label = "create error: "
        local mock, Style, check = setup({}, "blue")
        local rawCreate, n = check.CreateTexture, 0
        function check:CreateTexture(...)
            n = n + 1
            if n == 3 then error("no texture") end
            return rawCreate(self, ...)
        end
        local ok = pcall(function()
            Style.applyToggle(check, { keepCenter = true })
            Style.refreshAll("preview")
        end)
        test.eq(ok, true, label .. "styling never throws")
        test.eq(shownCount(check.textures), 15, label .. "partial textured pieces hidden, fallback shown")
    end
end
