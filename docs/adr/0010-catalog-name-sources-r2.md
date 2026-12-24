# ADR-0010: Extra name sources and item/spell names for catalog source lines

- Status: Accepted for the local test build; not release approval
- Date: 2026-12-24
- Supplements: ADR-0008 and ADR-0009

## Decision

Chinese catalog source lines use, in this order, only name facts from:

1. official client DB2 tables (ADR-0009, plus ItemSparse and SpellName for the ids a line can
   show), read through the existing wowdata CLI in zhCN and enUS;
2. the official client's own name caches, `creaturecache.wdb` and `questcache.wdb` (zhCN) of the
   local Forever install: creature names and quest titles the client received from the game
   server, looked up by id. The Titan caches are empty and are not used;
3. name facts of the authorized source addons (ADR-0008): English -> Chinese name pairs from
   their zhCN locale files, and quest titles written beside quest ids in the Forever quest
   data. An English name with several different Chinese values is a conflict and is never picked.

Only names are taken. No code, interface structure, introduction text, icon or other asset of
those addons is copied, and no WTF, SavedVariables, credential or player file is read. The two
caches are read by the maintenance tool only; the addon at runtime reads nothing beyond its packaged
table and the client's own item/spell name APIs. Other installed addons that happen to contain
quest titles are not authorized sources and are not used.

Item and spell ids that a line shows (exchange token, extra item, recipe spell) become the
official client item/spell names from the packaged table; ids missing from it fall back to the
running client's localized item/spell name, and then to a neutral phrase. A number is never shown.

## Inputs and outputs

`tools/list-item-library-ids.lua` lists the ids, `tools/dump-item-library-names.py` (DB2) and
`tools/dump-item-library-supplement.py` (cache and authorized names) write maintenance bundles,
`tools/prepare-item-library-names.py` writes `Core/BGNext/ItemLibraryNamesData.lua` and
`docs/maintenance/item-library-names.json` (bundle hashes, per-origin counts, unresolved lists,
conflicts, cache/author title disagreements). No acquisition fact, persistent field or message is added.
Real-client display has not been verified in game.

## Wowhead Simplified Chinese names (last priority)

For names no earlier source has, `docs/maintenance/item-library-wowhead-names.json` records Chinese
names read on 2026-12-24 from Wowhead's Simplified Chinese pages (quest, NPC by id; the English page
of the same id was compared with the source fact). Only the name is stored, with the client
version page it came from and its address; page text, comments and images are not copied. It ranks
after official data, the client cache and the authorized names. A page that only shows the English
name in brackets, or no page, leaves the neutral phrase. Names from another game version are kept
only for the same object and are labelled with that version. Forever world bosses/world drops are not added.

## Local term library and Chinese-article project names (after Wowhead)

`docs/maintenance/item-library-localterm-names.json` lists Chinese names that already exist in the
maintainer's own local term library (SQLite, opened read-only) and Chinese-article project (files and
its SQLite, read-only). It ranks last, after Wowhead. Each name records the table row or file it was
read from and a kind: `library` (a term-library row matching the catalog object), `article` (a name
the article project already published or confirmed, not claimed as a client name) or
`article-forced` (a name the article project chose on purpose where no client name exists). Names are
copied as found; nothing is translated or transliterated. An English name is adopted only when the
same object is confirmed (an id, the dungeon context or the same boss pair); several different
Chinese values for one English name, or only a similar-looking different object, leave the neutral
phrase. Scarlet Monastery wings keep the whole-instance name. Forever world bosses/world drops are not
added. The file is a maintenance input and is not shipped. Real-client display has not been verified in game.

## Forever Chinese pages (Wowhead, round 3)

The maintainer opened the public Forever Chinese pages (`/forever/cn/<type>=<id>`) from another
machine and recorded the names they show; those names are added to
`item-library-wowhead-names.json` (34 quests, 8 NPCs by number, `Kroog` and `Fel Steed` by English
name) and rank where the earlier Wowhead names rank: after official data, the client cache and the
authorized names, so no existing Chinese name is replaced. `Kroog` is adopted because the English
name and the Krol'dok Stronghold place both match its page. `Fel Steed` (the Shadowfang Keep creature,
npc 3864) is named for both clients; `Shadow Charger` keeps its Forever name, and the Timewalking row now takes
「暗影军马」 from the Classic Chinese page (npc 3865, Wowhead title, recorded by the maintainer; not re-visited by this tool run). Quest 6201 (its Forever page
title is still English) and the four Scarlet Monastery wings (no wing name on the page) stay as before.
Forever world bosses/world drops and Classic PVP/event group keys are not added. This tool run did not
visit Wowhead again. Real-client display has not been verified in game.

## Maintainer-supplied names (round 4)

On 2026-12-24 the maintainer asked to translate the last nine placeholder rows by hand. These names come
from the maintainer, not from a client, Wowhead or any local library, and are recorded under
`maintainerManualNames` in `item-library-names.json`:

- Forever quest 6201 (The Legacy of the Ashbringer) is shown as 「灰烬使者的遗产」.
- The eight Timewalking world-boss rows (`WorldBosses4ll`, `WorldBosses81`, `WorldBossesBC80`) use the unified
  place text 「世界首领」 followed by the boss name already carried in the data (艾莫莉丝, 莱索恩, 泰拉尔,
  伊森德雷, 艾索雷苟斯, 卡扎克, 末日领主卡扎克, 末日行者).

No other name changes; Tor'Rel and Iza'Rel, the Scarlet Monastery wings and English-client text are untouched.
The Chinese client now shows no placeholder phrase on any source row (the test ceiling is 0 for both clients).
`tools/prepare-item-library-names.py` does not generate these nine rows, so a regeneration must re-apply
them. Real-client display has not been verified in game.
