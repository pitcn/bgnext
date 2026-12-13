if not BG.IsForever then return end
local _, ns = ...
local L = ns.L

for _, raid in ipairs(BG.ForeverRaids) do
    local names = {}
    for _, name in ipairs(raid.bosses) do names[#names + 1] = name end
    names[#names + 1] = L["杂\n\n项"]
    names[#names + 1] = L["罚\n\n款"]
    names[#names + 1] = L["支\n\n出"]
    names[#names + 1] = L["总\n览"]
    BG.Boss[raid.id] = {}
    for b, name in ipairs(names) do
        local formatted, count = BG.FormatBossName(name)
        if (raid.players == 10 or raid.players == 20) and b <= #raid.bosses and not ns.enUS then
            local characters, lines = {}, {}
            for character in name:gmatch(".[\128-\191]*") do characters[#characters + 1] = character end
            -- Two-row 10-player bosses need three characters per line; UBRS
            -- keeps its declared 3-4 rows and the two-character labels.
            local width = (raid.players == 10 and not raid.rows) and 3 or 2
            for i = 1, #characters, width do
                lines[#lines + 1] = table.concat(characters, "", i, math.min(i + width - 1, #characters))
            end
            formatted, count = table.concat(lines, "\n"), 0
        end
        BG.Boss[raid.id]["boss" .. b] = {
            name = formatted, name2 = name:gsub("\n", ""), nCount = count,
            color = b == #names and "EE82EE" or b == #names - 1 and "00FF00" or "00BFFF",
        }
    end
end
