# Forever equipment-filter evidence, 2026-12-21

Status at time of study: blocked for automatic presets. Superseded by the
2026-12-21 product decision in the specialization equipment-filter design:
Forever now uses the product-approved Vanilla baseline, pending in-game validation.
No preset, specialization mapping or runtime fallback is changed by this study.
No third-party addon code/data, WTF, SavedVariables or player data was read.

## Resolved sources

Installed `wowdata` CLI local CASC discovery identified `wowf`, region `cn`,
locale `zhCN`, build **1.60.1.71542**, build config
`8974db196b2e67b4609f41ce1a88f552`. All DB2 queries below explicitly pin this
target. Remote US `wow_classic_beta` is already **1.60.2.71567** and was not used
as a substitute for the requested 1.60.1 data. No live game install was modified.

Installed `wowdoc`: source `wow-ui-source`, product `forever`, exact tag `1.60.1`,
commit `ca8368f2f2380cbe696854f7f2646387c278a61b`. This is a versioned Blizzard
UI-source mirror, not runtime evidence that every project-specific file loads.

## Official static-table findings

| Table | Observed rows | What it establishes / what is absent |
| --- | ---: | --- |
| `ChrClasses` | 9 | Class IDs/tokens/names, raw `ArmorTypeMask` and `RolesMask`. All `DefaultSpec` and `PrimaryStatPriority` are 0. No per-tree main-stat or affix rule. |
| `ChrSpecialization` | 10 | Nine class-labelled entries and a class-0 default, not 27 talent trees. Real-class entries have `OrderIndex=0`, `PrimaryStatPriority=0`, `Role=2`; icons exist. No tree-to-stable-spec mapping or differentiated tank/healer rules. |
| `TalentTab` | 27 | Localized tree names, class masks, order and icon IDs. All `RoleMask=0`; schema has no primary-stat or item-affix policy. |
| `ItemSpec` | 0 | Schema contains `SpecializationID`, primary/secondary stat and item-type fields, but no rows to establish suitability rules. |
| `ItemSpecOverride` | 9 | All rows refer to item 276101 and the nine class-level spec IDs; not a general equipment policy. |
| `ItemSubClass` | 100 | Schema identifies armor/weapon subclasses and proficiency references. It has no specialization-specific affix or main-stat policy. Schema only was inspected. |

In particular, the presence of a class armor mask does not establish which
armor a specific healer/tank/DPS preset should exclude, or resolve level- and
proficiency-sensitive weapon rules. Names/icons alone cannot justify copying
Vanilla's equipment rules into Forever.

## UI API evidence

At the exact source commit above:

- `Interface/AddOns/Blizzard_APIDocumentationGenerated/SpecializationInfoDocumentation.lua:254–280`
  declares `C_SpecializationInfo.GetSpecializationInfo`, returning spec ID,
  name, icon, role, primaryStat and pointsSpent. The declaration provides no
  actual current-character values or guarantee that a returned class-level ID
  identifies the selected talent tree.
- `Interface/AddOns/Blizzard_DeprecatedSpecialization/Deprecated_Specialization_Vanilla.lua:10–18`
  wraps GetTalentTabInfo around that modern API and aliases GetPrimaryTalentTree.
  Presence in the tree is not proof of the Forever load closure or live results.
- `Interface/AddOns/Blizzard_APIDocumentationGenerated/MailInfoDocumentation.lua:130–135`
  declares MAIL_SEND_SUCCESS. `Blizzard_MailFrame/MailFrame.lua:33–35` registers
  MAIL_SEND_SUCCESS, MAIL_FAILED and MAIL_SUCCESS. The mail repair uses the
  send-specific success event; generic MAIL_SUCCESS is not treated as a send.

## Remaining evidence and choices

The approved specialization-filter design requires family-specific identity,
name, icon, attribute rules and API behavior. Missing: live current-player
tree/spec identity and change behavior; differentiated main attributes and
physical/spell/healing/mana/tank affix policy; validated weapon/armor policy.
Static DB2 inspection did not supply these rules. A single current-player
readout can settle an API sample, not all classes or the full filtering policy.

1. **A — gather scoped live evidence first.** Manually run a read-only command
   printing only build, current class token, current spec index and the returned
   spec ID/name/icon/role/main-stat values (omit names, realm, GUID and account
   information), repeat after a talent change, and review per-role filtering
   requirements/representative items before implementing the directory.
2. **B — retain manual custom filtering now.** Leave Forever automatic presets
   unverified and preserve the existing explicit UI notice and current custom
   selection. This is the behavior retained in this repair.

Local raw CLI outputs are retained alongside the task result outside the Git
tree, including schemas/rows, resolved target and exact wowdoc responses. The
first row-query attempt omitted PowerShell quoting around comma-separated field
names and returned `query_error`; the corrected quoted queries succeeded. No
missing-data conclusion is based on those failed attempts or on another build.
