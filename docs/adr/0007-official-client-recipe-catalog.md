# ADR-0007: Official client recipe facts for the equipment catalog

- Status: Accepted for the local test build; not release approval
- Date: 2026-12-24
- Supplements: ADR-0003 and ADR-0006

## Scope and source identity

The equipment catalog may use public game facts from the official client through
the existing wowdata CLI, alongside BGNext's already reviewed loot declarations.
It must not infer server loot or use another addon's tables to fill missing data.

Two pinned targets were inspected in zhCN: local CN `wowf` 1.60.1.71619
(build config `2544a6cbf19971cf97258bcc87b3285c`) and remote CN
`wow_classic_titan` 3.80.2.71312 (build config
`2c426ea46e2da903830027acfbf91cdd`). Local CASC product discovery confirmed the
Forever slot; it was not inferred from the older classic-beta alias. No credentials,
private game configuration, WTF directory, player cache or SavedVariables were read.

The exact SQL, normalized facts, row counts, target identities and raw query-output
SHA-256 hashes are in `docs/maintenance/item-library-client-recipes.json`.
`tools/prepare-item-library-recipes.py` validates and deterministically normalizes
two successful SQL outputs into that inventory and `ItemLibraryData.lua`.
Inputs are passed explicitly; the converter does not discover or scan files.

The query joins SkillLineAbility, SpellEffect and ItemSparse. It selects only
effect 24 (Create Item), positive equipment inventory types, and the eight explicit
crafting skill lines. It retains only item ID, profession skill-line ID and recipe
spell ID: 1,643 facts / 1,641 items for Titan, 1,352 facts / 1,350 items for Forever.
No Blizzard program code, localized descriptions, UI, icons, audio or other assets
are extracted. This records the source of factual relationships, not a blanket
license for Blizzard content or any third-party addon.

## Limits

A client recipe definition is evidence of a recipe/output relationship, not proof
that its trainer, recipe, event or unlock can currently be obtained on a realm.
The UI marks this limit and displays the recipe spell ID. Removed, test, event or
otherwise inaccessible definitions can exist in a static client. There is no
claim that every listed recipe is currently available, or that every crafting
effect (such as triggered or random creation) is included. Non-equipment outputs
and effects other than 24 are deliberately excluded.

JournalEncounterItem has zero rows on both inspected targets. Forever
QuestPackageItem also has zero rows. ItemExtendedCost has 1,102 rows on Forever,
but its ItemID values are **cost inputs**, not a vendor's reward list. Neither
empty tables nor cost requirements establish boss, quest, dungeon or vendor
reward mappings. No such mappings are reconstructed from item names, ItemSparse
requirements or older expansion assumptions. These remain documented gaps.

Existing Titan declarations may be surfaced for dungeon, currency, reputation,
profession, quest, world, world-boss and vendor browsing. Explicit token mappings
are labeled exchanges; boss-related reward arrays are labeled related rewards,
never direct drops. No data is imported from BiaoGe/BiaoGeX. The scoped AtlasLootMY
permission in ADR-0006 remains limited to its existing approved Ulduar material.

## Runtime and validation

Catalog filters, pages and cache state are memory-only. The optional current-class
filter invokes the existing read-only BGNext evaluator and existing active profile;
it does not initialize, edit, switch or migrate a character's saved profile.
Missing cache or evaluator data is not proof of unsuitability. There is no new
collection, persistence, communication, export, automation or server request other
than normal item-cache reads. Tests cover both client branches and known source
boundaries. Actual game operation and availability remain unverified.
