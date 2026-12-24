# ADR-0008: Scoped Miaoying acquisition facts for a local catalog test

- Status: Accepted for the requested local test build only; not publication approval
- Date: 2026-12-24
- Supplements: ADR-0003, ADR-0006 and ADR-0007

## Decision and permission scope

The maintainer supplied specific authorization to use acquisition facts from the
designated local Miaoying installations in BGNext's equipment catalog. This covers
item identifiers, explicit encounter/source associations, immediate exchanges and
reward relationships. It does not authorize copying addon implementation, UI,
authored descriptions, icons or other assets, or publication of this test build.
The private authorization record stays in the local task handoff, not this repository.
No BiaoGe or BiaoGeX code, data, descriptions or assets are imported.

The inspected Forever installation is MYLoots 0.5.2; its Craft, DungeonLoot, Misc,
PVP, Reputation and Token TOCs each declare 0.1.1. The inspected Titan installation
is AtlasLootMY v2.7.2; Collections declares v3.0.2 and Crafting, Data,
DungeonsAndRaids, Factions and PvP declare v3.0.0. These are component versions,
not assumptions that every component uses the main addon's version. Exact relative
input paths, hashes, sizes, component versions, normalized source facts and
exclusions are in `docs/maintenance/item-library-sources.json`.

## Independent implementation

`tools/prepare-item-library-sources.py` is an original offline literal-data reader.
It accepts the two explicit AddOns paths, reads only an explicit allowlist, and
never executes addon Lua or scans player files. Comments are excluded; unsupported
expressions remain uninterpreted. It independently normalizes acquisition records
into BGNext source descriptors and deduplicated item IDs. No third-party source
excerpts, UI structures, importer, algorithms, comments or assets are transplanted.
Game proper names and public numeric identifiers identify factual sources;
third-party descriptive prose is not retained.

At runtime BGNext loads only its own `ItemLibrarySources.lua`. This is a
catalog-only source: it does not register raids, replace bill tables, modify
wishlists, read another addon, or require Miaoying to be installed. The existing
BGNext collector, filters, cache loader and UI perform all display work.

## Attribution rules and exclusions

- Forever uses explicit Vanilla dungeon and raid encounter lists, own quest
  rewards, faction/standing rewards, the identified currency vendor, crafting
  outputs and PvP/rank facts. TBC/WLK files in this installation are not used as
  Forever loot. Example exchange relations are excluded.
- Forever's Forever, abc and DataMining files group items by level/quality.
  They provide no acquisition mapping and are excluded from the catalog. Misc
  collection lists, mining and writs do not establish equipment acquisition.
- Quest choices/items belong only to their explicit quest ID; afterRewards and
  questLine do not establish a starting quest's own reward.
- Atlas source pages must identify acquisition through encounters, faction,
  PvP, vendor, world-event or explicit WorldEpics records. Collection and set
  membership alone is insufficient. IgnoreAsSource and ExtraList pages, set IDs,
  achievements, shared references and synthetic IDs at 900000+ are excluded.
- A profession entry's second numeric field can be a spell, not a product.
  It is resolved only through the corresponding client's pinned official
  equipment recipe facts. Herbalism/fishing are not labeled crafted equipment.
- Only explicit token types 6/8 (forward exchange) and 7 (reverse purchase)
  establish immediate item exchanges. Generic additional/possible items, quest
  chains, objectives, ingredients and container contents are not promoted to
  exchanges or direct boss drops. Forever elite PvP outputs are labeled upgrades.
- Atlas Data's derived tooltip indexes are hashed for audit, not used to infer
  new direct boss loot. Missing expressions/references remain documented gaps.

## Evidence and limits

The static union is 11,441 Titan items and 5,119 Forever items, compared with
4,740 and 1,785 before this change. Totals include existing exchange/other entries;
they are not counts of currently obtainable equipment. Categories overlap.
Tests retain the old union checks, then verify the supplemented union, separate
exchange/direct attribution, per-client categories, source integrity, original
UI filtering/closing behavior and English locale fallback.

Only BGLite.toc's added BGNext data-load line changes an upstream file. Its override
hash is reviewed individually; the immutable 186-file baseline is not rewritten.
No persistent fields, player collection, communications, exports, automatic
actions or migration are introduced. Static acquisition declarations are not
live-server evidence. Forever world drops/world bosses, full seasonal coverage,
later updates and availability remain incomplete or unverified. Game validation
is still required before claiming actual client support or live completeness.
