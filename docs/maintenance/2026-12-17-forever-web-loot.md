# Forever web reference additions

This change records public game item IDs and boss attribution only, independently
arranged in BGNext's existing pools. No third-party code, private table layout,
artwork, translated text, drop rate or item-stat database is imported.

Sources: WOWTBC.GG public page data fetched 2026-12-17, HTTP 200:

- https://wowtbc.gg/page-data/warcraftforever/loot-tables/raids/barrow-deeps/page-data.json
  SHA256 d0aa4e15c42c83135926d8943933abcf593b700b2db0a326792de05b5d0a6d04
- https://wowtbc.gg/page-data/warcraftforever/loot-tables/raids/hyjal-summit/page-data.json
  SHA256 f31323d5af544d3d783fbb283bb175d5e908026874539d025885f0b10a61985f

Only explicitly named, discovered items are added: 34 BD items, 25 new HS items
and one reassignment (278441 from boss 6 to boss 12, removed from the former pool).
All 60 selected relations have public `bop` or `boe` binding metadata. Pickup
binding is not quest binding. Exclude 269027 because its quest/direct-drop status
is unresolved. Do not add Onyxia historical items or unattributed loot.
The HS additions by boss are 4:1, 8:1, 9:1, 10:2, 11:7, 12:4, 13:9.
BD additions are 6:10, 7:13, 8:11. Existing token handling and runtime quest
binding filters remain in force; reference membership never bypasses them.

Local wowdata, wowf/CN/zhCN, fixed build 1.60.1.71427, fails during preparation
with `preload_failed: encoding: EOF`, including with a fresh cache. Game and
launcher processes were present; neither was stopped or modified. Names and
binding are therefore client-unverified. Item display names continue to come
from the game API rather than new hardcoded labels. Web metadata is reference
evidence, not proof of this server's actual drops. Game acceptance remains open.

## Hidden boss deferred to protect old bills

Umbrinoth and its 12 candidate items are deliberately deferred. Current BD bills
use bosses 1-8, miscellaneous 9, fines 10, expenses 11 and overview 12. The DB
constructs global capacities and footer coordinates before rendering bills;
appending boss 9 would reinterpret existing data and bundle references. A safe
follow-up needs a versioned layout selected consistently by DB construction,
rendering, bill projection, loot attribution and trade reconciliation. Old bills
must retain their original coordinates; only explicitly newly created bills
may adopt the new layout. A separate raid-table key is another option but needs
explicit routing and preference handling. Neither can be established safely by
merely appending a boss. This change takes the staged delivery path and leaves
the declarations and saved data untouched. Sonya stays boss 8, default four slots
(two ordinary plus two final-boss slots). Hidden boss would have two slots.

No encounter IDs are invented. Existing item attribution handles BD/HS.
No new player data, persistent fields, schema, migration, communication,
recipients, automatic actions, clearing conditions or compatibility claims.
No baseline file or hash changes. Automated pool, attribution, exclusion,
cross-client isolation and capacity checks do not replace live-client testing.
