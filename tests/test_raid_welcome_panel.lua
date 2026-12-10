-- 入团欢迎语 settings block under the preview theme (Pit: the 「启用入团欢迎语」
-- toggle looked like it could not be turned on). The mock normalises SetPoint to
-- the real client's GetPoint shape (point, relativeTo, relativePoint, x, y).
return function(test)
    local mock

    local function newFrame(kind, parent, template)
        local f
        if kind == "CheckButton" then
            f = mock.frame({button = true, check = true, width = 24, height = 24})
            f.Text = mock.font()
            f.Text:SetPoint("LEFT", f, "RIGHT", -2, 2)
            f:SetHitRectInsets(0, -145, 0, 0) -- ChatConfigCheckButtonTemplate
        elseif kind == "EditBox" then
            f = mock.frame({backdrop = true})
            f.Left, f.Middle, f.Right = mock.texture("BACKGROUND"), mock.texture("BACKGROUND"), mock.texture("BACKGROUND")
            function f:SetText(t) self.text = t end
            function f:GetText() return self.text or "" end
            function f:SetAutoFocus() end
            function f:SetMaxBytes() end
            function f:ClearFocus() end
        else
            f = mock.frame()
        end
        f.parent = parent
        local rawSetPoint = f.SetPoint
        function f:SetPoint(point, relativeTo, relativePoint, x, y)
            if type(relativePoint) == "number" then relativePoint, x, y = point, relativePoint, x end
            rawSetPoint(self, point, relativeTo, relativePoint, x or 0, y or 0)
        end
        return f
    end

    local function run(startTheme, palette, masks)
        mock = dofile("tests/options_skin_mock.lua")({ badFile = (not masks) and "toggle-" or nil, dropFailed = true })
        BG = { BGNext = { DB = { settings = { uiTheme = "classic" } } }, options = {} }
        BIAOGE_TEXT_FONT = "Fonts\\BGNEXT.TTF"
        CreateFrame = function(kind, _, parent, template) return newFrame(kind, parent, template) end
        BG.BGNext.UITheme = dofile("Core/BGNext/UITheme.lua")
        BG.BGNext.UITheme.setPalette(palette)
        local Style = dofile("Core/BGNext/UIStyle.lua")
        BG.BGNext.UIStyle = Style
        local Welcome = dofile("Core/BGNext/RaidWelcome.lua")
        local parent = newFrame("Frame")
        parent:SetSize(1, 1)
        parent.CreateFontString = function(self) local fs = mock.font(); self.fonts[#self.fonts + 1] = fs; return fs end
        local created = {}
        local rawCreate = CreateFrame
        CreateFrame = function(kind, name, p, template)
            local f = rawCreate(kind, name, p, template); created[kind] = f; return f
        end
        Style.refreshAll(startTheme)
        Welcome.buildPanel(parent, -300)
        local check, edit = created.CheckButton, created.EditBox
        local label = startTheme .. "/" .. palette .. (masks and "/textured" or "/stepped") .. ": "

        Style.refreshAll("preview")
        local previewY = check.points[1][5]
        test.eq(check:GetWidth(), 36, label .. "toggle has the capsule width")
        test.eq(check:GetHeight(), 18, label .. "toggle has the capsule height")
        local p = check.points[1]
        test.eq(p[1] == "TOPLEFT" and p[2] == parent and p[3] == "TOPLEFT" and p[4] == 20, true,
            label .. "toggle keeps its left anchor 20 from the parent")
        test.eq(check.Text.points[1][2], check, label .. "label stays anchored to the toggle")
        test.eq(check.hit[1], 0, label .. "click area starts at the toggle's left edge")
        test.eq(check.hit[2] < 0, true, label .. "label area stays clickable")

        local function knobX() return check.textures[masks and 3 or 11].points[1][4] end
        local offX = knobX()
        edit:SetText("123")
        check:SetChecked(true)
        check.scripts.OnClick(check)
        test.eq(BG.BGNext.DB.settings.raidWelcome and BG.BGNext.DB.settings.raidWelcome.enabled, true,
            label .. "click saves enabled with valid text")
        test.eq(knobX(), offX + 18, label .. "click repaints the toggle as on")
        check:SetChecked(false)
        check.scripts.OnClick(check)
        test.eq(BG.BGNext.DB.settings.raidWelcome.enabled, false, label .. "second click saves disabled")
        test.eq(knobX(), offX, label .. "second click repaints the toggle as off")

        Style.refreshAll("classic")
        test.eq(check:GetWidth(), 24, label .. "classic restores the toggle width")
        test.eq(check:GetHeight(), 24, label .. "classic restores the toggle height")
        p = check.points[1]
        test.eq(p[1] == "TOPLEFT" and p[2] == parent and p[4] == 20 and p[5] == previewY + 3, true,
            label .. "classic restores the anchor")
        test.eq(check.hit[1] == 0 and check.hit[2] == -145, true, label .. "classic restores the click area")
    end

    for _, palette in ipairs({ "blue", "black" }) do
        for _, masks in ipairs({ false, true }) do
            run("preview", palette, masks)
            run("classic", palette, masks)
        end
    end
end
