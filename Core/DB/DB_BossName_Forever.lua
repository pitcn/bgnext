if not BG.IsForever then return end
local _, ns = ...
local L = ns.L

function BG.RefreshForeverBossNames(raid, layout)
    local names = {}
    for b = 1, layout.bosses do names[#names + 1] = raid.bosses[b] end
    names[#names + 1] = L["杂\n\n项"]
    names[#names + 1] = L["罚\n\n款"]
    names[#names + 1] = L["支\n\n出"]
    names[#names + 1] = L["总\n览"]
    BG.Boss[raid.id] = {}
    for b, name in ipairs(names) do
        local formatted, count = BG.FormatBossName(name)
        if (raid.players == 10 or raid.players == 20) and b <= layout.bosses and not ns.enUS then
            local characters, lines = {}, {}
            local label = raid.id == "BDforever" and b == 9 and L["翁布里诺斯*"] or name
            for character in label:gmatch(".[\128-\191]*") do characters[#characters + 1] = character end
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

for _, raid in ipairs(BG.ForeverRaids) do
    BG.RefreshForeverBossNames(raid, BG.ResolveBillLayout(raid.id,
        type(BiaoGe) == "table" and BiaoGe[raid.id] or nil))
end
