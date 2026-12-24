# ADR-0009: Official client names for equipment catalog sources

- Status: Accepted for the local test build; not release approval
- Date: 2026-12-24
- Supplements: ADR-0007 and ADR-0008

## Decision

Catalog source lines must not show English place/boss names or internal codes
(`npc:`, `map:`, `instance:`, `currency:`, `quest:`, `faction:`, `standing:`, `rank:`,
`skill:`, `spell:`, `token:`) to Chinese clients. Chinese names are copied only from
the official client tables already pinned by ADR-0007 (local CN `wowf`
1.60.1.71619 and remote CN `wow_classic_titan` 3.80.2.71312), read through the
existing wowdata CLI in zhCN and enUS: Map, DungeonEncounter, LFGDungeons, AreaTable,
Faction, CurrencyTypes, Creature, HolidayNames, SkillLine, ChrClasses, ItemSubClass and
GlobalStrings. English names are matched to the enUS row of the same table and the
zhCN row of that ID is used; ambiguous matches (several different Chinese names)
are rejected. Nothing is translated from memory or from another addon.

A few repository-owned terms are reused unchanged: `Trash` → 小怪 and `Plans` → 计划
(already used by BGNext's loot data). Chinese names that the committed facts already
contained are carried through and reported in `docs/maintenance/item-library-names.json`
(`carriedChinese`), separately from names that were re-confirmed against client data
(`officialMatchedChinese`).

## Names without a reliable official row

The Creature table holds only a few hundred rows and Quest titles are not client
tables, so many NPCs, new-expansion dungeons and all Forever quest titles have no
official Chinese name. They are never guessed. Chinese clients show a neutral phrase
(`未收录中文名的首领/地点/任务/NPC/来源`) and never the English name or the number. English
clients keep the English name where the source facts carry one, without internal codes.
Several sources sharing one label are numbered in the sub-category selector.
The unresolved names are listed in the maintenance inventory.

## Inputs, outputs and limits

`tools/dump-item-library-names.py` runs the read-only SQL listed in the script against
the two pinned targets and writes a maintenance bundle (not shipped).
`tools/prepare-item-library-names.py` reads that bundle plus the committed source facts
and writes `Core/BGNext/ItemLibraryNamesData.lua` and
`docs/maintenance/item-library-names.json` (bundle SHA-256, queries, targets, counts,
unresolved lists). No WTF, SavedVariables, cache, credential or player file is read, and
nothing is read at runtime beyond the packaged static table. The change adds no
acquisition fact, no persistent field, no message and no collection.

Traditional Chinese clients receive the same Simplified official names (the existing
catalog strings are likewise not converted); this is a known limitation, not a claim of
zhTW name coverage. Real-client display has not been verified in game.
