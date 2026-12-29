# BGNext data inventory

## Batch mail confirmation (2026-12-29, local test)

For a user-confirmed queue, the existing in-memory attempt also tracks a dialog
flag, a send receipt and the owner's pre-send copper balance already read for
the funds check. These are discarded on completion or stop. Ordinary attempts
use the native receipt alone (exact legacy info only if registration fails).
Only a native stranger prompt requires the secure post-hook on the public mail
button refresh, native success and a matching net debit. No dialog contents,
protected functions or controls are accessed. The receipt may precede close.
Once closed, compare the current balance with the frozen amount, allowing 0–100
copper for postage. This is a tolerance, not a claim about server fees.
A matching unrelated debit and untagged receipt cannot be distinguished reliably.
Uncertain attempts stop and lock the batch, identify the recipient locally for
manual checking and never write a sent record. No retry, new recipient, protocol,
persistent field, export or change to the seven-day settlement scope. Forever
treats a saved space separator as newline without rewriting the preference.
This updates the December 21 handling below. Real event order remains unverified.

## Untimed current-bill reminder and team mute (2026-12-28 local test)

`BiaoGe[fb].resetPromptMuted` is an optional boolean `true`, written only by the
owner's explicit "Mute for this team" choice. Subject/source: the current bill
and explicit local answer. Purpose: suppress that bill's six-hour reminder for
the accepted current team. Storage: existing local bill table, as authorized by
ADR-0011. It reuses `resetPromptKeptAt` (actual answer time) and replaces the one
existing `raidRoster` with at most 40 current cached names; no additional saved roster,
identifier, history or player profile. Recipients: local owner UI only; never sent
or exported. Controls/retention: any explicit row/range/table clear removes mute;
whole clear removes timestamps/roster too. At the next qualification check, a
below-0.6 overlap, unknown roster, invalid answer time or seven-day expiry removes
mute. Reads never renew expiry. The current settlement's seven-day lifecycle is
unchanged; mute does not authorize retaining any settlement record longer.
Risk: reminders are suppressed during a long same-team session; scope and maximum
duration are displayed before selection. Unknown evidence fails open to normal
reminders, never to indefinite suppression.

While a boss kill replaces the current settlement roster, the reminder can keep
one memory-only reference to the accepted roster for the active muted bill.
It reuses the same names only for stable overlap checks, with no recipients.
The weak bill key cannot keep a replaced bill alive. Clear, an ordinary answer,
mute revocation/expiry checks, a boss refresh for another bill or reload drops
the reference. After reload, comparisons use the one saved roster, so turnover
across that boundary is measured from the most recent saved team.

Old nonempty bills without a usable accounting, roster or answer timestamp now
qualify once after the existing stable-current-roster entry checks. Keep records
the actual server answer time and current cached roster; subsequent decisions use
normal strict six-hour / below-0.6 rules. No age is fabricated and no file time,
SavedVariables file, legacy history, mail/chat, account/device data or external
source is read. Existing new-bill constructors do not inherit the field.
No protocol, sending, transaction, migration or compatibility claim is added.

## Equipment catalog removal (2026-12-25, 0.8.45 local test)

The standalone equipment catalog and all six ItemLibrary runtime modules are
removed, together with their dedicated static source/name inventories and offline
maintenance tools. The three catalog sections dated 2026-12-24 below are historical,
not descriptions of the current runtime. ADR-0007 through ADR-0010 and prior design
records remain as historical decision evidence; their deleted inventory paths refer
to the preceding Git revisions. No new data source or third-party material is added.
Existing bill, wishlist, loot, auction and settlement data/lifecycles are unchanged.
Catalog filters were memory-only; unknown legacy settings are ignored without
reading or deleting them. An unregistered tab ID safely opens the raid bill,
including when old lastFrame metadata refers to a removed page. No persistent
migration, player-data collection, message, export or transmission is introduced.
Automated synthetic-state tests cover fallback; actual game login remains unverified.

## Six-hour clear reminder and ordinary-trade confirmation (2026-12-25)

This supersedes the 2026-12-18 clear reminder qualification only. Starting-balance
sampling and legacy scalar sanitization remain independent.

`BiaoGe[fb].lastAccountingAt` is one local server timestamp of the latest changed,
nonempty equipment/amount write to that current bill, from existing edit handlers.
Derived totals, same-value rendering and deletions do not refresh it. Missing or
invalid values fall back to the existing `raidRoster.time` for old bills; no old
history is read or migrated. `BiaoGe[fb].resetPromptKeptAt` is one local timestamp
of the latest explicit keep or partial-clear answer, used to suppress repeated
questions until another six idle hours or a further >40% team change. A keep
replaces the existing current `raidRoster` (realm/time/at most 40 current names);
the first accounting write may fill a missing current roster from the already
available roster cache. No additional roster collection, second roster, identity
hash, cross-raid archive, player profile or bill copy is persisted.

Subject/source: current owner-visible bill edits, explicit answer, existing local
current team cache and server clock. Purpose: only current-bill clearing advice.
Storage: existing local bill table. Retention: follows that current scoped bill's
existing lifecycle (no new history); explicit whole-table clear removes both
timestamps and the roster, and new-bill construction never inherits them.
Recipients: local owner UI only. Controls: existing reminder switches, explicit
keep/partial/full clear and existing data-clear controls. Unknown/future timestamps
do not fabricate age. A keep timestamp is a snooze, not an accounting entry.

Ordinary-trade confirmation adds no persistent field. One pending request holds
only a temporary bill/visible-row snapshot and the current trade for validation,
discarded on answer, hide, new trade, combat or world leave. Expected post-success
auction delivery flags are excluded from the bill snapshot; accounting-row changes
are still rejected. Safe default/Esc/cancel adds no income; only explicit second-copy
confirmation writes using the original row/bundle path. No message, recipient,
trade-send operation, external export, archive or profiling is added. Risk: legitimate
same-price second copies require one extra choice; changed state cancels safely
and may require manual reconciliation. Live event ordering and layout remain
unverified; automated tests use synthetic memory data only.

## Manual own-character visibility (2026-12-24 local test build)

`BiaoGe.BGNext.roleOverviewHiddenCharacters[clientFamily][realmId][player]`
stores only `true` entries for manually hidden, already recorded own characters.
Subject/source: the owner's existing local snapshot identity and explicit
checkbox choice; `player` is the complete stored name, including Forever's
two-part identity. Purpose: hide that row in both overview sections without
deleting its latest snapshot, stopping collection or altering saved order.
No account scan, other-player data, profile, time series or inferred preference.
Storage: existing local SavedVariables only, no additional schema version or
automatic migration. Absent/malformed entries mean visible; reads never write.
Retention: until rechecked, Show All Hidden Characters for that family,
matching character deletion, family clear or all-character/BGNext data clear.
Column and order resets preserve hiding. Recipients: owner UI only; no chat,
addon messages, export or external transmission. Controls: every recorded
character remains in Settings, with checkbox, hidden status and family count;
the bulk restore clears only the current family's hidden map. Unknown identities
cannot be added through the setter. Cross-realm/family/full-name keys stay
isolated. Totals include only displayed resource rows, with an explicit label;
an all-hidden empty state directs the owner to Settings. Risks: accidental
hiding and misunderstood smaller totals; reversible controls mitigate both.
Tests use synthetic roots and API stubs only; live layout, logout/reload and
client event order remain unverified. No third-party source/assets or baseline
runtime algorithm is imported. Baseline overrides are limited to six new
locale entries per language and the explicit local-test TOC version marker.

## Forever bid tiers (2026-12-24, local test)

Update (2026-12-29): on Forever the effective step also supplies the local
manual minimum and the existing automatic cap check for every tier. This
supersedes the separate minimum rules below. Stored values, read precedence,
receiver checks and the mixed-group wire protocol are unchanged. A cap too
low for a full step now prevents that raise.


`BiaoGe.BGNext.settings.foreverBidSteps`: explicit owner input only; a local
map of at most 13 recognized tier keys (decimal exclusive upper bounds and
`top`) to positive whole-number ordinary increments, bounded by Lua's exact
integer limit. Purpose: independently configure Forever automatic bid / +/-
steps. Stored until edited, individually reset, or BGNext settings/data clear;
no history. Recipients: none; the preferences are not sent/exported. A bid
amount still follows the existing current-auction protocol. Controls: Enter
saves, Esc/close discards drafts, each reset writes that tier's new default.
Invalid input resets the edited tier; malformed stored values are ignored.
Non-Forever clients ignore this map and cannot edit it through this module.

No load-time migration or default write occurs. Existing `settings.bidIncrement`
is preserved byte-for-value and remains the fallback step for both new
100–199 and 200–1999 tiers, and their minimum raise. Explicit per-tier choices
override only ordinary steps. Missing/invalid legacy preferences use new
Forever defaults 10/50 and minimum10; 2000–4999 defaults to step100/minimum100.
Other tiers' minimums and all non-Forever defaults remain unchanged. Resets
store explicit defaults so the old preference cannot reappear as a step.
The earlier single-tier inventory below describes the pre-change behavior;
this section supersedes its Forever UI/step scope only. Risks: tiny configured
steps do not reduce existing manual minimums; huge steps can prevent bidding;
real-client UI and mixed-group acceptance remain unverified. No player data,
new send trigger, recipient, message type, external service or baseline auction
file changes are introduced. See the 2026-12-24 design for exact keys and audit.

## Authorized static acquisition facts (2026-12-24)

ADR-0008 adds static item/source, quest, faction, rank, recipe and immediate
exchange facts from the explicitly designated local Miaoying data modules.
Only item identifiers and acquisition descriptors enter the read-only catalog;
source hashes and component versions stay in the maintenance inventory. The
runtime loads BGNext's own static module, never the installed source addon.
Subject: public game facts, not players. Storage: runtime module and visible
catalog memory only; no new SavedVariables or message fields. Retention and
controls: closing the page releases the existing item/cache views, filters are
memory-only, and the static definitions remain packaged data. Recipient: local
UI only. No export, upload, player profiling, account scan, protocol, automatic
action or collection is introduced. Wishlist, bill and auction behavior is
unchanged. Static source-version declarations do not prove live availability.

## Official client names for catalog sources (2026-12-24)

ADR-0009 packages a static table of official client names (places, bosses, factions,
currencies, holidays, classes, ranks) used only to label existing catalog sources.
Subject: public game facts, not players. Storage: runtime module memory only; no new
SavedVariables or message fields. Recipient: local UI only. No export, upload,
collection or automatic action is introduced; wishlist, bill and auction behavior is
unchanged. ADR-0010 adds official item/spell names, creature/quest names from the client's
own caches and authorized-source name facts to the same static table; the addon still reads
only its packaged table and the client's item/spell name APIs, and stores nothing.

## Read-only equipment catalog expansion (2026-12-24)

No persistent field, message field or new player-data subject is introduced.
Sources are the repository's existing public loot declarations, pinned official
client recipe facts (ADR-0007), and item metadata APIs. Item names, equipment
locations, levels, binding types, class/subclass IDs and source IDs are static
game facts, kept only in memory for the visible catalog. Filters/pages are
memory-only and cache rows are released on hide. The optional class toggle reads
only the existing active local equipment-filter profile and evaluator; it never
initializes, switches, edits or migrates profiles or inspects character equipment.
Existing calendar-provided reward declarations may be displayed without adding
calendar queries. Recipients: the local UI only. Controls: filters, reset and
closing the page; no export, automatic action, transmission or new collection.
Wishlist, accounting, auction, current-settlement and own-character lifecycles
are unchanged. Static client definitions do not prove live availability.

## C3 local starting amount (2026-12-23)

All fields below live only under `BiaoGe.BGNext`; recipients: the owner's local
UI only. No game chat, addon message, export, external transmission, player
profile, roster copy or cross-raid history is added. Source: current logged-in
character's GetMoney, existing supported-instance context and current server
time. Automatic sampling is an unconfirmed proposal, never an accounting input.

- `startingBalance`: at most one `confirmed` amount and one `pending` replacement
  awaiting an explicit ownership decision. Each has only `id` (local sequence),
  `money` (nonnegative integer copper), `at` (actual sample epoch), `fb` (table),
  `instance`/`diff` (numeric context, 0 for unknown manual context), `player` and
  `realm` (owner observed while logged into that character), `source` (`entry`
  or `manual`). Purpose: separately confirm the actual sampled balance as the
  raid starting amount, without claiming a pre-raid balance. A new pending
  proposal preserves the old confirmed value until acceptance (D1); acceptance
  replaces the whole object, deleting the old amount. No previous field or
  history. Existing pending is never automatically overwritten. Each record
  expires seven days after sampling, unaffected by reads/acceptance/reload.
  Load/access/expiry maintenance enforce the limit. The independent confirmed
  delete action clears both amounts. Table clear does not confirm or resample.
- `startingBalanceSequence`: bounded nonnegative local integer, independent of
  bill generation, incremented for successful samples (including a manual draft
  later canceled). Contains no amount, time, raid or player identity. Survives
  amount deletion until BGNext data reset; prevents same-second/stale actions.
- `startingBalanceObservation`: one current scalar lock baseline, with only
  `instance`, `diff`, optional positive numeric `lock`, `player`, `realm`, `at`.
  Source: the current owner's saved-instance API; purpose: known lock change
  evidence independent of clear-prompt settings/answers. Replaced on a proven
  new team, scope/owner change or different known lock; expires seven days after
  baseline creation, reads do not renew it. Never copied to amounts or archived.
  Missing/expired data merely establishes a baseline. No roster/hash/signature.
- `settings.autoStartingBalance`: local boolean, absent means enabled without
  writing a default. The amount window's toggle writes only this setting, until
  edited/reset; disabling cancels pending sampling, retains prior amounts and
  does not toggle the clear reminder. Manual recording remains available.

Current/departed roster comparisons, three-second sample tasks (four attempts
maximum), and review/cancel callbacks stay in memory. UI acceptance revalidates
owner, realm, table, context, record identity and independent sequence; closing,
Esc, clear-reminder answers and expiry never confirm an amount. Invalid money
reads do not write zero or retry late. UI/control flow is automatically simulated;
real instance APIs, event ordering and layouts remain pending game validation.

## C1/C2/C4 local feedback changes (2026-12-23)

`BiaoGe.options.tradeMSG_details` is a local 0/1 preference, default 1,
under the existing trade-announcement master/success/channel switches. It is
retained until edited/reset/cleared; it contains no player data. Only when
the user already enabled announcements and selected WHISPER does a confirmed
successful trade send the current partner both sides' copper-precision money
and ordinary-slot item names/quantities. Group channels and failures still
carry only the result. Source: the current trade APIs at mutual acceptance;
the independent snapshot is memory-only, cleared on a new trade or offer
change and never written to settlement records. Missing/untrusted/oversized
details fall back to the result. Maximum one message per window, at most 255
bytes for detailed messages; no new recipient, addon protocol or external
transmission. Risk: client acceptance/event ordering, pending game validation.

`settings.roleOverviewRaidMaxLevelOnly` is a local owner display boolean,
default true on all clients, including Forever. It affects only raid rows;
resources retain leveling characters unless an explicit preexisting whole-row
filter says otherwise. No default or migration is written on reads. The new
checkbox writes only this preference, retained until changed or BGNext data
is cleared. Recipients: none. Existing whole-row boolean choices and all
snapshots remain unchanged. Risk: UI/cap API behavior, pending game validation.

Reconciliation now owns one memory-only 50-second request token from start,
including the wait for a header. Stop/success/restart invalidate old callbacks.
Timeout clears incomplete capture and restores the button with a local notice;
completed results still retain their existing leave-group behavior. Copying
asks for confirmation and rechecks the selected source and destination before
using the existing copy operation. No new persistent field, captured chat,
comparison algorithm, retention scope or recipient is added. No C3 starting
amount or settlement storage/lifecycle changes are included.

## Batch-mail result handling and Forever ordering (2026-12-21)

The existing explicitly confirmed batch-mail queue sends to the same selected
recipients and freezes one recipient and copper amount per attempt. Friend-list
queries, additions, removals and system-message suppression are removed. A native
`MAIL_SEND_SUCCESS` consumes the attempt once; only a client that rejects this
event registration uses the legacy `ERR_MAIL_SENT` info message. `MAIL_FAILED`,
pending-request UI errors, ten-second result timeout, mailbox/UI close and world
leave stop the queue without retry. A reason and blocked flag remain in memory
until reload; clearing attempts cannot unlock them. Local UI/system notices ask
the owner to reconcile the result before reloading. These are not stored failure
records. No new SavedVariables or message fields, recipient, history, mailbox read,
mail-body retention, social mutation or external transmission is introduced.
Existing current-settlement attribution and seven-day clearing remain unchanged.
Risk: an unrelated UI error may conservatively stop a pending send; an unknown
result must be checked manually. Event delivery and hardware restrictions are
automatically simulated, not verified in game.

Forever now uses the existing `roleOverviewCharacterOrder.forever` list of
`realmId`/full own-character name for explicit up/down ordering, under the same
controls and retention as other enabled families. No new field shape, migration,
other-player collection or history is added. Preview host/union-hover state and
screen-space placement are memory-only and have no recipients.

## New-activity bill reminder (2026-12-18)

`BiaoGe.BGNext.billResetGeneration` is a nonnegative local integer incremented
only by explicit whole-table clearing. It identifies a bill generation, never
a player or team session, and contains no raid history. It is retained until
BGNext data is reset. Partial clears and boss roster updates do not increment it.

`BiaoGe.BGNext.billResetActivity` contains only `generation`, `at`, and at most
64 `scopes` keyed by numeric instance ID and difficulty. Each scope contains
only a numeric `lockout` baseline and an `answered` boolean. Subject/source:
the current owner-visible saved-instance API, local generation and explicit
clear/keep answer. Purpose: combine team and progress reasons, including
combined-table ranges, without prompting twice after reload. Storage: existing
local BGNext namespace; one current set, deleted on full clear or after seven
days from initial creation (reads and boss kills never extend expiry). Recipients:
none. Controls: reminder checkbox, explicit answer, existing table/data clear.
Sanitization rebuilds every field, bounds scope count and rejects malformed or
future-dated metadata. No roster copy, name hash, team signature, bill snapshot,
message or history is persisted. Exact bill previews, current roster comparison,
observed group-leave evidence and unanswered activity candidates are memory-only. Preview
checks run only while a confirmation is visible and stop on close.

The older `billResetPrompt` marker below is retained only as legacy sanitized
metadata and is no longer consulted by runtime entry decisions. Missing old
rosters or missing lockout IDs are unknown. A reliable changed numeric lockout
is independent evidence even when the old roster is unknown; unknown evidence
alone never authorizes a modal prompt. Clearing always requires confirmation.
An answer applies to the current numeric lockout; a later different lockout
replaces that scalar baseline and resets the answer, without recording history.
Environment cancellation never stores a refusal. Stable sampling uses one
memory-only task with at most four three-second attempts; event bursts do not
restart its window. Existing single-settlement seven-day lifecycle remains in force.
Risk: fewer reminders when evidence is absent; the player can explicitly open
a confirmation from the non-modal new-bill entry. Live API/UI behavior remains
unverified on both client families.


## Boss overflow and unsold bill display (2026-12-17)

No fields or record shapes are added. A qualified current loot item that exceeds
its boss capacity uses the existing current-ledger Miscellaneous item/log fields
and existing clearing controls. Source, subject, storage and retention are the
same as ordinary loot rows. No original loot-message text is newly retained.
The fallback notice is local only. Manual bill announcements additionally show
already recorded items whose buyer and amount are empty, with the existing
unsold label; preview uses the same projection. Recipient and purpose remain
the user's existing selected game chat channel and current-raid reconciliation.
No buyer or amount is inferred, and there is no new automatic send, export,
history, identifier or player profile. Risk: longer manually requested bills;
existing paced sending and throttle-stop remain in effect. Actual client chat
limits and mixed-group operation still require game validation.

## Local bid increment preference (2026-12-12)

| Field | Subject/source | Purpose | Storage and retention | Recipients | User control | Risk |
| --- | --- | --- | --- | --- | --- | --- |
| `BiaoGe.BGNext.settings.bidIncrement` | Owner's explicit positive whole-number input; default/invalid fallback is 10 on Forever (`BG.IsForever`), 100 elsewhere; valid saved values including the former default are preserved | Local +/- step and minimum raise for the existing 100–1999 gold auction tier only | One local numeric preference, until edited or BGNext data is cleared; no history or migration; reading an absent preference does not write it | None; preference is never sent or exported | Settings → Auto Auction → Bid increment; Enter saves, Esc or closing discards draft; enter the client default to restore it | Low; very large values can make a raise impractical; values beyond exact Lua integer precision are invalid |

Only the existing in-memory auction tier's step/minimum cells change. No auction is armed, no cap or live auction state is persisted, and no send trigger, protocol, recipient, player data, or automation is added. Other tiers and both protected auction/core files remain unchanged. New module/UI/localization text is independently authored against the verified repository baseline; no historical BiaoGe material is used. Mixed-group acceptance remains unverified in game: another client's local minimum may reject a smaller bid.

Forever starting-price default (2026-12-12): the existing `BiaoGe.Auction.money` initialization constant is 100 only on Forever. The local leader scheme inherits the saved global price when present, otherwise `AuctionPriceStore` explicitly supplies the `forever` base default of 100. The subsequent one-time migration below updates numeric old-default values; all other saved values and per-item prices remain unchanged. Players can edit prices again after migration. `Auction.lua` retains its previously reviewed override hash; this migration changes no send path.

## Forever one-time price-default migration (2026-12-12)

| Field | Subject/source | Purpose | Storage and retention | Recipients | User control | Risk |
| --- | --- | --- | --- | --- | --- | --- |
| `settings.forever_defaults_v1` | Plugin-generated boolean, only on `BG.IsForever` loads | Apply the old numeric starting/base default correction exactly once, before auction UI initialization | Existing local `BiaoGe.BGNext.settings`, until BGNext settings/data are cleared; no timestamps or history | None | Later edits are preserved; clearing settings/data forgets the marker | Low; clearing the marker allows the migration to run again |
| `BiaoGe.Auction.money` (existing field) | Existing local starting-price setting initialized by the old Forever runtime | On the first Forever load only, change exact numeric 10 to 100; all other values including strings are untouched | Existing local SavedVariables until edited/cleared; no additional copy | None | Auction starting-price editor, including setting 10 again after migration | A deliberately chosen numeric 10 is indistinguishable and is changed once |
| `leaderAuctionPricePresets.forever[raidId].presets[presetId].basePrice` (existing field) | Existing local scheme base, automatically inherited from the old global default when a scheme was initialized | On the same one-time pass, change exact numeric 10 to 100 in existing Forever schemes only | Existing local SavedVariables until edited/deleted/cleared; no history | None | Price preset base editor; later choices are preserved | A manually chosen/copied/imported numeric 10 is also indistinguishable and changed once |

`DataLifecycle.ensureRoot` records the marker even if no price matches. It never creates a scheme or rewrites a per-item price, personal expectation, other client-family scheme, or `settings.bidIncrement`. Non-Forever loads do not run or consume this migration. The historical increment read/apply paths did not persist their fallback; a saved increment cannot be proven to be an untouched default and is therefore retained. No player data, communication, external transmission, automation, schema-version bump or third-party source is introduced. See `docs/design/2026-12-12-forever-defaults-migration.md`; persistence/reload behavior is simulated in memory, with real-client acceptance outstanding.

## Forever price-namespace repair (0.8.34)

The live price UI, prefill and queue use the existing `vanilla` family for
Forever. The earlier migration above only visited the synthetic/legacy `forever`
family, so it missed real scheme bases. No family keys or user records move.

| Field | Subject/source | Purpose | Storage and retention | Recipients | User control | Risk |
| --- | --- | --- | --- | --- | --- | --- |
| `settings.forever_presets_v1` | Plugin-generated boolean on Forever only | Run the narrow live-namespace base correction once, independently of `forever_defaults_v1` consumed by prior test builds | Local `BiaoGe.BGNext.settings`, until settings/data cleared; no timestamp/history | None | Later base edits preserved; clearing marker permits another pass | An explicit old-default base is indistinguishable and changes once |
| `leaderAuctionPricePresets.vanilla[raidId].presets[presetId].basePrice` (existing) | Existing local schemes for exactly UBRSforever, BDforever, HSforever, ONYforever | Change exact numeric old default 10 to 100 on the first repair pass; never touch other raids/families or infer by suffix | Existing local preference until edited/deleted/cleared; no copy or history | None | Scheme editor; later setting 10 again survives reload | Explicit/copied/imported old-default values also change once |

The original global migration and its marker are left intact; consuming the new
marker never re-runs the old global correction. Per-item prices, personal
expectations and bid increments remain untouched. No scheme is created during
repair, malformed adjacent values are skipped, non-Forever loads consume no new
marker, and fresh Forever roots consume it even without schemes. New schemes
created by the actual UI now start at 100. Migration tests use synthetic memory
only; real SavedVariables and mixed-client acceptance are unverified. No player
data, message, send path, external service or third-party material is added.

## Optional secondary-skill columns: cooking, fishing, first aid (2026-11-28)

| Field | Subject/source | Purpose | Storage and retention | Recipients | User control | Risk |
| --- | --- | --- | --- | --- | --- | --- |
| `ownCharacters[clientFamily][realmId][player].secondarySkills.{cooking,fishing,firstAid}.skill` | Logged-in character only. Read from `GetProfessions`/`GetProfessionInfo` (skill-line ids 185/356/129) or, as a fallback, the character's own `GetNumSkillLines`/`GetSkillLineInfo` list matched by the client's localized spell names (spells 2550/7620/3273). Collected on login, world entry and `SKILL_LINES_CHANGED`/`TRADE_SKILL_UPDATE`. | Show the current skill level in optional, default-hidden overview columns | Part of the existing latest-snapshot record: integer 0–1000, only for learned skills, overwritten on re-observation; an unreadable read keeps the last valid value, a readable list without the skill removes it. Removed with the snapshot by character delete, family clear and clear all. No history series | Owner UI only; never sent, exported or synchronised | Three independent column checkboxes under Settings → 角色总览 (“副专业：烹饪 / 钓鱼 / 急救”), default off; feature disable, character delete, family/all clear | Low; own-character data only. Collection is not gated by column visibility (same as the other catalog columns), so a hidden column still holds the level locally |
| `ownCharacters[clientFamily][realmId][player].secondarySkills.{cooking,fishing,firstAid}.maxSkill` | Same source and read as `skill` | Show the level cap in the hover text | Same record and lifecycle; integer 0–1000, omitted when unreadable | Owner UI only | Same controls | Low; an unreadable cap stays empty and is never replaced by zero |

The whitelist stores only these two numbers. No skill name, icon, skill-line id, spell id, GUID or hash is written, and keys other than `cooking`, `fishing` and `firstAid` are dropped on write. Old snapshots without the field remain valid and are not migrated. Skill-line API availability on each client family is not yet verified in the real client; the reader degrades to an empty cell rather than guessing.

## Rested XP and automatic row sorting (2026-11-17)

Update (2026-12-29, test.5): all families retain the latest finite nonnegative
measurement without truncation. Forever snapshots cannot identify the rested
talent reliably, so offline rows show the last measurement. Other families
keep ordinary offline estimates unless inputs are missing or the measurement
already exceeds 150%, in which case they also show the last reading. No new
talent queries, fields, history or recipients. Old clipped values require
another valid observation of that character.


| Field | Subject/source | Purpose | Storage and retention | Recipients | User control | Risk |
| --- | --- | --- | --- | --- | --- | --- |
| `settings.roleOverviewSortMode` | Explicit owner choice: `default`, `class`, `itemLevel`, `level`, `name`, `updatedAt` | Account-wide display order; absent/invalid means existing default (including saved manual order) | Local `BiaoGe.BGNext.settings`, until changed/reset/cleared; no history | Owner UI only | Settings sort selector; default restores existing manual order | Low; uses existing own-character fields only |
| `ownCharacters[clientFamily][realmId][player].restXpPercent` | Logged-in character only, `GetXPExhaustion()` / `UnitXPMax("player")` * 100 (existing modern reader fallback) | Latest real rested percentage, finite and nonnegative; never backfilled from legacy raw XP without its denominator | Existing local snapshot, overwritten on relevant player events/login/logout; until re-observed or user deletes/clears; no historical series | Owner UI only; never sent/exported | Existing feature disable, character delete, family/all clear and column visibility | Local estimate may differ from server rules. A missing/protected API preserves the last valid reading if any |
| `ownCharacters[clientFamily][realmId][player].restXpObservedAt` | Current client's epoch time for that rested observation | Anchor local offline estimate independently of unrelated snapshot updates | Same latest snapshot and retention as percentage; derived estimates are never persisted | Owner UI only | Same controls | Clock changes clamp elapsed time to zero; stale/missing inputs do not fabricate growth |
| `ownCharacters[clientFamily][realmId][player].restXpResting` | `IsResting()` boolean for logged-in character, refreshed synchronously on logout | Choose ordinary offline rate: 5 percentage points/8h in rest area, 1.25/8h outside; cap 150% | Same latest snapshot and retention; stores no location, logout history or session identifiers | Owner UI only | Same controls | Last observed boolean cannot establish later server modifiers; estimates always marked approximate |

The rested column is declared and default-visible for every catalog family,
including Forever; existing explicit hide choices still win. Values are blank
below level 10, at/above the current client's API/constant level cap, or when
the cap/percentage is unavailable. Current-character values use real observations;
only eligible offline characters outside Forever are estimated. Ordinary rates are a local
approximation, not a claim of live verification on any client. No other-player
query, new messages, external transmission, raw API payload, XP denominator,
account scan, filesystem SavedVariables access or migration is introduced.

Offline-rested correction (2026-11-18): a failed/unavailable rested read, including
a non-positive XP denominator at logout, preserves the existing percentage,
observation time and rest-area flag together. Full and scoped refreshes use the
same rule; only a successful observation replaces this triplet (including a real
zero). Characters never successfully observed remain blank. No field, retention
period, recipient, identity key or schema migration is added. Estimates remain
view-only and retain the original observation anchor after a failed read.

## Forever client catalog (2026-11-13)

The existing own-character snapshot and settings maps additionally accept the
`forever` client-family key, isolated from `vanilla`. Existing ledger/wishlist
keys additionally include `UBRSforever`, `BDforever`, `HSforever`, and
`ONYforever`. These are catalog identifiers, not new player fields. Only the
logged-in character's existing whitelisted data and opt-in raid-lock state are
read. Later currency additions are documented below. Existing local
storage, retention, clear controls, seven-day settlement limit and recipients
remain unchanged; no new message or external transmission is introduced.


BGNext stores new data only under the existing local SavedVariables namespace `BiaoGe.BGNext`. No field listed here is transmitted outside the game. Existing BGLite fields outside this namespace are not migrated, searched, aggregated, or exposed by BGNext enhancement modules except for the narrow Forever starting-price correction documented above. The sole history-cleanup exception is a direct existence check and user-confirmed deletion of the four legacy history roots described below; their contents are never traversed.

| Field | Subject/source | Purpose | Storage and retention | Recipients | User control | Risk |
| --- | --- | --- | --- | --- | --- | --- |
| `schemaVersion` | Plugin constant | Safe migrations | Local until BGNext data is cleared | None | Clear all BGNext data | Low |
| `settings` | User choices | Module preferences | Local until changed or cleared | None | Settings/reset | Low |
| `settings.uiTheme` | Explicit user choice (`classic` or `preview`) | Select the reversible ledger appearance; absence and invalid values behave as `classic` and are not migrated automatically | Local until changed or all BGNext data is cleared | None | Appearance settings buttons / existing full reset | Low |
| `settings.uiPalette` | Explicit user choice (`black` or `blue`) | Select the colour set of the preview appearance; absence and invalid values behave as the default palette (`UITheme.DEFAULT_PALETTE`, currently `black`); it is only written when the player chooses, never on load, and nothing is migrated | Local until changed or all BGNext data is cleared | None | Appearance settings 配色 buttons / existing full reset | Low |
| `settings.roleOverviewEnabled` | User toggle | Enable/disable the own-character overview module; disables collection and refresh, deletes nothing | Local until changed or cleared | None | Settings checkbox | Low |
| `settings.roleOverviewScale` | Explicit user scale choice; finite positive number bounded to 0.5–1.5 with 0.01 steps | Size only the own-character overview and hover preview; default 1 without writing absent/invalid settings; screen fit limits actual scale without overwriting the preference | Local until changed, reset to 1, or all BGNext data is cleared | None | Role overview scale slider / reset button | Low |
| `settings.roleOverviewShowNonMaxLevel` | Legacy explicit user display choice, boolean only | Read-only fallback when the new key is absent/invalid: false means max-level-only; true, absence and malformed values show all levels. The old checkbox wrote only on clicks, so absence means untouched rather than an explicit opt-out | Existing local SavedVariables until all BGNext data is cleared; never rewritten by migration, never deletes snapshots | None | New max-level-only checkbox overrides this legacy preference | Low |
| `settings.roleOverviewMaxLevelOnly` | Current user's explicit local display preference, boolean only | Filter the own-character overview to max-level characters only when true; default false shows leveling characters. A valid new value overrides the legacy key. Reads do not write migration data | Local `BiaoGe.BGNext.settings` until changed or all BGNext data is cleared; does not change snapshot retention | None | Settings → Role Overview → Max-Level Characters Only; clearing restores all levels immediately | Low: display preference only, no player profile, message, export or external transmission |
| `settings.features[featureId]` | Explicit user choice, boolean only | Enable or hide optional BGNext feature domains and select the reversible Full/Basic/Custom mode; required compatibility, safety, lifecycle and privacy features cannot be disabled | Local until changed, reset, or all BGNext data is cleared; disabling a feature does not delete its data | None | Feature Management settings | Low |
| `settings.roleOverviewPoint` | Window anchor (point, relativePoint, x, y only) | Restore the overview window position; frame references are never written | Local until moved or cleared | None | Drag window | Low |
| `roleOverviewColumns[clientFamily][section][columnId]` | User-hidden column choices, booleans only | Per-family column visibility | Local until reset or cleared | None | Settings checkboxes/reset | Low |
| `wishlist[realmId][player][raidId][difficultyIndex][bossIndex][slotIndex]` | Item IDs explicitly selected by the current player for their own logged-in character | Reproduce the original boss-and-slot wishlist and local reminders | Local until the user removes a slot, clears the raid, or clears BGNext data | Current player UI only | Edit slot/right-click remove/clear/import | Medium |
| `wishlist[realmId][player][raidId][difficultyIndex][bossIndex][slotIndex].priority` | The current player's own three-level local priority (`core`/`normal`/`backup`) chosen for one of their own wishlist slots | Show the local compact priority indicator and the full BIS / 次BIS / 备选 name and explanation in the tooltip, and name the hit priority in local wish reminders; it is never sent, broadcast, synced or recorded about other players | Stored inline inside the same slot record, so removing the slot removes its priority and no orphan data can remain; new selections explicitly store `backup`; historical plain-itemId slots and imported untagged tokens remain `normal` without reinterpretation or migration | Current player UI only | Mouse-wheel cycle on the wishlist slot, edit or clear slot, clear raid, import/export | Medium |
| `wishlistUnplaced[realmId][player][raidId][itemId]` | Items from the temporary BGNext flat wishlist that cannot be mapped reliably to one boss | Preserve user-entered test data without guessing a boss | Local until manually cleared or successfully placed | Current player UI only | Review and clear locally | Medium |
| Manual wishlist import/export text | Raid, difficulty, boss position, item IDs and optional local priority tokens selected by the current player | User-directed backup and restore | Visible edit box only; BGNext does not write it outside SavedVariables or send it; import defaults to an atomic merge, while an explicit replacement is limited to named raids | Recipient chosen manually by the user after copying | Explicit merge/replace choice, full change preview, separate confirmation, cancel available | Medium |
| `equipmentFilters[realmId][player]` (`.profiles`, `.order`, `.selectionMode`, `.selectedId`, `.enabled`) | Filter profiles selected or edited only for the currently logged-in character; built-in defaults are derived from that character's class, client family and current specialization, which is read transiently and never stored | Locally weaken unsuitable item rows in the current bill, loot list and auction log; `.enabled=false` temporarily bypasses all filtering without deleting or changing the selected profile | Local until that character's profiles are deleted/reset or all BGNext data is cleared | Current player UI only | Select/disable, create, edit, delete, reorder and reset | Low |
| `leaderAuctionPricePresets[clientFamily][raidId]` (`.presets[*].name`, `.presets[*].basePrice`, `.presets[*].itemPrices[itemId]`, `.activePresetId`) | Starting-price schemes the raid leader/assistant saves for a raid table | Reproduce the saved starting price in the existing auction window; the leader still confirms the auction manually | Local until the scheme is deleted or overwritten, or all BGNext data is cleared; no history and no cross-raid aggregation | None | Create/copy/rename/delete/switch scheme, edit base and per-item prices | Medium |
| `personalAuctionExpectations[clientFamily][realmId][player][raidId]` (`.itemPrices[itemId]`) | Item price expectations saved by the current player for their own logged-in character only | Silently prefill the bid box with the saved expectation; the player still confirms the bid manually | Local until the player clears the raid or all BGNext data is cleared; no history | None | Edit per-item price, clear raid | Medium |
| `leaderTools.expenseTemplates[*]` (`name`, `items[*].name`, `items[*].amount`) | Template names, local expense labels and whole-gold amounts entered by the user | Preview and fill only empty expense/subsidy rows in the current bill | Local; at most 12 templates and 20 items each, until individually deleted, imported as an atomic replacement, or BGNext data is cleared | None | Feature toggle, create/copy/rename/delete/clear, previewed manual import/export | Medium |
| `leaderTools.localHistory[*]` (`itemId`, `amount`, `sourceFb`, `time`, `mine`) | User-confirmed minimal summaries from valid sold rows in the current local bill | Show item price ranges and the current account's own spend total without storing counterparty identity | Local; feature defaults off, 30/90/180-day choice (90 default), maximum 500 rows, purged on load/open/append or explicit clear | None unless the user manually copies the displayed export | Feature toggle, explicit save confirmation, retention choice, export display, confirmed one-click clear | Medium |
| `leaderTools.historyRetentionDays` | Explicit 30/90/180-day user choice | Bound local summary retention | Local until changed or BGNext data is cleared | None | Retention button / clear all BGNext data | Low |
| `ownCharacters[clientFamily][realmId][player]` | Characters observed only while the user is logged into them | Own-character overview | Last-seen snapshot only, overwritten on re-login; raid and timed activity status expire at their reset; cleared per character, per family, or all | Current player UI only | Delete character/clear family/clear all | Medium |
| `roleOverviewCharacterOrder[clientFamily][*]` (`realmId`, `player`) | Existing local user's own-character realm ID and player name only | Order the local own-character overview | Until reset, matching character deletion, family clear, or all-data clear | None | Move up/down or restore default | Low |
| `currentRaid` | Current raid identity and the user’s current-raid purchases | Personal current-raid shopping summary | One current raid; cleared on new raid, settlement completion, or manual clear | None | Clear current raid | Medium |
| `currentSettlement.raidId` | Current raid context | Enforce one-settlement scope | One settlement, maximum seven days | None | New raid/manual clear/expiry | Medium |
| `currentSettlement.sourceFb` / `sourceRealm` | Existing BGLite table key and current realm | Keep the settlement identity stable when BGLite refreshes its roster timestamp after each boss | Cleared with settlement | None | New raid/manual clear/expiry | Low |
| `currentSettlement.startedAt` / `expiresAt` | Local/server time | Enforce retention | Cleared with settlement | None | Manual clear | Low |
| `currentSettlement.trades` | Current-settlement trade events | Reconciliation | One settlement, maximum seven days | None | Manual clear | Medium |
| `currentSettlement.mails` | Current-settlement mail events | Reconciliation | One settlement, maximum seven days | None | Manual clear | Medium |
| `currentSettlement.returns` | A completed incoming trade selected by the current raid leader/master looter and its explicitly chosen current-bill row | Remind the leader to correct the buyer/amount and handle any refund without changing the bill automatically | One settlement, maximum seven days; cleared with that settlement | None | Right-click the trade status, confirm the matching bill row, manually clear the reminder | Medium |
| Local addon conflict inventory | Addon folder name, enabled/loaded state, `X-Project`, `X-Upstream` | Prevent simultaneous local loading of known conflicting addons | Memory only; discarded after the login check | Current player UI only | Explicit confirmation before disabling; cancel leaves addon state unchanged | Low |
| Current reconciliation capture | Equipment identifier/link, buyer and amount from one bill announced by the current raid after the user clicks “Start reconciliation” | Compare the current raid's visible bill with the user's local table | Memory only; cleared on the next start, manual stop, reload/logout or any roster change | Current player UI only | Explicit start/stop; no background capture | Medium |
| `BiaoGe.options.foreverBillResetPrompt` | Explicit user choice (Forever client only): `1` on / `0` off. When unset it inherits an earlier `autoQingKong` "off", otherwise on | Enable the "clear the previous bill?" prompt after joining a new raid group or after a raid progress reset | Local option, until changed or cleared; no history | None | Settings checkbox | Low |
| `BiaoGe.BGNext.billResetPrompt` (`fb`, `billStamp`, `newTeamAsked`, `resetAskedKey`, `at`) | Existing BGLite table key; the existing bill roster/clear timestamp (`raidRoster.time` or `clearBiaoGeMoney[fb].time`, `0` when neither exists); one boolean; a string made of the numeric instance ID, that timestamp and the numeric saved-instance (lockout) ID or `none`; the local server time of the last answer | De-duplicate the prompt: ask once per party and once per progress reset, and recognise a changed lockout. It never stores names, GUIDs, hashes, roster content, mail or chat | Local, exactly one marker (never a list); `fb`/`billStamp`/`newTeamAsked` describe only the new-team answer for the last bill and a reset-only answer for another table replaces only `resetAskedKey`; deleted when that table is cleared, when the group is left or the character enters the world outside any group (`newTeamAsked` only), when the bill stamp changes (flags no longer match), by `DataLifecycle.ensureRoot` after seven days or when malformed, or when all BGNext data is cleared; ensureRoot rebuilds it from the five whitelisted fields | None | Answer the prompt, clear the table, leave the group, disable the switch | Low |

## Allowed settlement record fields

Loot metadata cache misses: the existing CHAT_MSG_LOOT parser may retain a parsed item link, recipient and quantity with its original table/boss/difficulty attribution in a memory-only pending callback. No raw chat body, new SavedVariables field or message is added. There are at most 128 pending item loads; each expires after 15 seconds with a local manual-record warning when still in the same scope. Completion is consumed once. Table/row clear, world/zone leave and group leave cancel pending entries; callbacks also recheck table identity, active instance/difficulty, recording toggle and group state. An accepted item still uses the existing short bill-write timer, which rechecks scope. No pending item survives reload and no recipient is added.

P6 own-character scope: the Titan catalog additionally permits the existing `raidStates.ULDtitan` key for instance/map 603, only when the logged-in character's API reports a 25-player lock. It uses the existing progress/total/completed/reset fields and last-seen snapshot retention. No lockout ID, raw tuple, other-player identity, extra history or communication is added. Its display preference uses the existing per-family column settings. Unknown-size and historical 10-player locks are ignored. The October 8 P6 loot catalog uses static item/boss/exchange facts within the source-specific permission recorded in ADR-0006. It adds no player-data field, no runtime access to AtlasLootMY and no transmission. Selecting a P6 wish or price uses the existing local-only fields above; installing the catalog neither clears nor migrates existing selections. Legendary chain pages are not converted into new collection or monitoring fields.

P7 (Titan, Karazhan / Gruul's Lair / Magtheridon's Lair) own-character scope: the Titan catalog additionally permits the existing `raidStates.KZtitan`, `raidStates.GLtitan` and `raidStates.MLtitan` keys for instance/map 532, 565 and 544, only for the logged-in character's own raid-lock rows. They use the existing progress/total/completed/reset fields and last-seen snapshot retention; no lockout ID, raw tuple, other-player identity, extra history or communication is added. No player-count filter is applied because the lock size the server reports is unconfirmed (Karazhan is announced as 25-player while the client map row says 10); this is pending in-game acceptance. The new ledger tables `KZtitan`/`GLtitan` reuse the existing per-raid ledger shape and the existing one-raid/seven-day retention and clear rules; no ledger field, message type or recipient is added. The P7 drop catalogs list anniversary-assigned basic item IDs that exist in the Titan client (Pit confirmed basic drops will not change) plus seven unattributed legendary upgrade IDs on the raid-wide misc row only; no new persistent field is added. The twelve Servants' Quarters rare-boss drops (30675-30678, 30680-30687; no encounter event or ledger row) are listed on and fixed to the Karazhan misc row, whose capacity grows from 12 to 20 rows inside the existing `zhuangbei`/`maijia`/`jine` row shape; the misc and fine row indexes do not move and no field, message or recipient is added. The IDs come from the Titan client item table (3.80.2.71312, epic, item level 251), with the boss association cross-checked against the local AtlasLootMY Titan data as facts only; no third-party code, text or assets are used and nothing is read at runtime. Display preferences use the existing per-family column settings.

P7 combined ledger (Titan, "P7三本"): the existing per-raid ledger root gains one more key, `BiaoGe.P7titan`, for one team that runs Karazhan, Gruul's Lair and Magtheridon's Lair together. It reuses the existing ledger shape (`bossN` rows with `zhuangbei`/`maijia`/`jine` and the existing auxiliary fields, `raidRoster`, `tradeTbl`) and the existing one-raid/seven-day retention, auto-clear confirmation and manual clear rules; no field, message type or recipient is added. Entering instance 532, 565 or 544 now selects this key, with instance boss ranges 1-11, 12-13 and 14, so the existing per-range auto-clear prompt can still clear one instance's rows. The `KZtitan` and `GLtitan` ledgers are neither migrated, copied, rewritten nor deleted; they stay selectable and keep their existing retention. The combined loot catalog is built at load time from the two existing P7 catalogs (same item IDs, renumbered rows; static facts only). `BG.combinedRaids` is an in-memory declaration that the combined table holds the same items as its two source tables; it lets the existing local start-price lookup resolve those items to the open table and is never saved or sent. Wishlist and price-preset data stay per table and are not shared or migrated between the old and new keys.

Trade records may contain only `player`, `time`, `completed`, `status`, `myGold`, `theirGold`, `myItems`, and `theirItems`. A trade is stored as one grouped transaction: `completed` is the trade fact (the game confirmed the trade), `status` is the reconciliation state, `myGold`/`theirGold` are the gold on each side (an explicit `0` is a valid value; `nil` means the API did not report that side and is never rewritten into `0`), and `myItems`/`theirItems` are the delivered items on each side, each entry holding only a numeric `itemId` and a positive whole `quantity` (or nil when the count is unknown). Gold is never netted, and a total shared by several delivered items is stored once on the transaction rather than duplicated per item. `status` is derived from the observed facts and stays `pending` unless exactly one side paid gold, no barter occurred, and every delivered unit is a known single item; a completed trade therefore keeps `completed = true` even while its reconciliation is still `pending`. Mail records may contain only `player`, `itemId`, `amount`, `time`, `status`, and `direction`. Both are accepted only when their `raidId` matches the active settlement, and the accepted record is rebuilt field by field from that whitelist, so `raidId` itself is never copied into a record: it exists only once, as `currentSettlement.raidId`.

The values of `status` and `direction` are whitelisted as well, so free text cannot reach storage through them. Trade `status` accepts only `complete`, `pending`, `failed`, or `cancelled`; mail `status` accepts only `sent`, `pending`, or `failed`; mail `direction`, when present, accepts only `outgoing` or `incoming`. Trade `completed` must be boolean `true`, `myGold`/`theirGold` accept only a non-negative number or nil, and each `myItems`/`theirItems` entry accepts only a numeric `itemId` plus a positive whole `quantity` (or nil). A record whose whitelisted fields are all equal to an already stored record is rejected (item lists are compared deep), so a repeated event cannot become a second row.

Trade-slot quantities are aggregated per item id and persisted as `quantity` inside `myItems`/`theirItems`. Identical items in one direction collapse into a single entry whose `quantity` is the summed count, so a repeated delivery of the same item is never dropped; two distinct trades at different times stay separate records. A stack, a missing or invalid count, or identifiable item exchange on both sides still leaves `status` as `pending` even if gold was observed, because the count alone cannot confirm a single bill sale. Observed gold and both item directions remain available for manual reconciliation. Legacy flat records written before the grouped model (with `itemId`, `amount`, `direction`, `quantity`) are still readable and are treated as unknown/legacy rather than migrated or fabricated; they are never rewritten. This introduces no additional recipient.

`currentSettlement.raidId` is initially derived from BGLite's existing per-table `BiaoGe[<table>].raidRoster` stamp (its raid table key and `time`). BGLite refreshes that timestamp after every boss, so BGNext keeps the first identity stable while BGLite's existing same-team check still identifies the group as the same. A different table, a same-instance new-team result, explicit table clear, or expiry replaces it. `sourceFb` and `sourceRealm` contain only that attribution metadata; roster content is never copied into `BiaoGe.BGNext`.

Runtime attribution is stricter than storage validation: a trade or batch-mail result is accepted only when its counterparty appears in BGLite's existing roster for the active settlement. That roster is read transiently and is not copied. Batch mail must also originate from the existing `raid` recipient scope; custom recipient lists are rejected. Identical client result messages are guarded by memory-only attempt state before they reach storage.

Mail subject, body, unrelated attachments, chat text, account identifiers, device identifiers, GUIDs, private notes, and cross-raid aggregates are prohibited. BGNext never reads, displays, migrates, copies, aggregates, or reuses the contents of `BiaoGe.History`, `BiaoGe.HistoryList`, `BiaoGe.tradeHistory`, or `BiaoGe.mailHistory`.

Return-marker records may contain only `tradeIndex`, `itemId`, `boss`, `slot`, `player`, `originalBuyer`, `originalAmount`, `time`, and `status` (`pending` or `cleared`). They are created only after the leader/master looter explicitly selects and confirms a matching current-bill row for an incoming item in a completed trade. Duplicate matching items require a row choice. A marker never clears or edits the bill, never initiates a refund, sends no message, and is removed with the current settlement on new scope, expiry, or manual clear.

The Storage & Privacy settings page may check only whether each of those four top-level keys exists. It does not inspect their values. Nothing is deleted during login, upgrade, reload, detection, or cancellation. Only after the player selects “清理 BGNext 中的旧历史数据” and accepts a second irreversible-action warning are those exact four keys set to `nil`. Current bills, settings, wishlists, current-settlement records, and own-character overview data are outside the deletion whitelist and remain untouched. The cleanup creates no replacement copy or persistent marker and sends no message.

## Own-character overview data

Identity/cache repair (2026-11-16, surname follow-up): on Forever, the logged-in
`UnitName("player")` first-name/surname tuple supplies the complete space-separated
`player` and innermost `ownCharacters` key, ahead of an init-time identity that
may have lost its surname. Letter case follows the live tuple. A complete
`GetUnitName` or validated init key remains a fallback; a short display/init key
alone is rejected when the full-name API exists. Without that API, the legacy
UnitName-only reader remains available. No realm is inferred from the surname.
Only equivalent COMPLETE own-character names (ASCII case and space/hyphen
variants) coalesce within the same family/realm; known class mismatches abstain.
Forever invalid-single-name cleanup (2026-11-16 r3, explicitly requested):
`DataLifecycle.ensureRoot` runs the migration only when `BG.IsForever` is set,
including when overview collection is disabled or the live name is unavailable.
Within `ownCharacters.forever`, it removes character records whose key has no
whitespace or hyphen, and whose `player` and `realmId` match their storage keys.
Their nested raid completion/activity snapshots disappear with the record; there
is no separate per-character completion store. The matching single-name entries
in `roleOverviewCharacterOrder.forever` are removed, including orphan references.
`equipmentFilters` has no family dimension: only the current Forever realm and
realms evidenced by Forever character records or ordering identities are visited.
Only single-name entries with the established character-state `profiles`/`order`
table shape are removed there, including filter-only orphan keys. Complete
space/hyphen names, their filter profiles, metadata fields, other family subtrees
and unrelated realms remain unchanged. Non-Forever loads do not run this cleanup.
No backup, migration marker, persistent field, message or recipient is added.
Deletion is idempotent and irreversible: these invalid snapshots may contain
mixed observations from multiple surnames, so none of their data is merged into
a complete identity. Valid observations must come from logging into that character.
Other families retain the prior unique-candidate short-key migration using
existing own snapshot/filter keys; unknown or multiple possible owners abstain.
Surviving filter rules are neither copied nor changed. Complete aliases preserve missing
equipment slots and update saved ordering references. No identity field, history,
recipient, other-player read, or old BiaoGe migration is added. Storage remains
local last-seen snapshots under the existing per-character/family/all controls;
the migration risk is discarding an invalid first-name record, never assigning
its potentially mixed observations to a valid character. This narrow cleanup
supersedes r2's retention of ambiguous Forever single-name rows only.

An observed equipment link survives a cold item cache. Missing cache fields are
filled from the same link only. A temporarily missing or unreadable slot cannot
erase an existing observation. `equipment[slot].empty = true` is the sole new
equipment field (2026-12-20): a boolean for the logged-in own character, sourced
only when both `GetInventoryItemLink("player", slot)` and
`GetInventoryItemID("player", slot)` succeed and return nil. It replaces that
slot's old item fields, distinguishing a confirmed empty slot from an unknown
read. A present ID with a missing link, absent API, exception or abnormal result
keeps the last observation. Empty markers follow existing local latest-snapshot
retention and character/family/all clear controls, have no recipients, and are
replaced on the next observation; no equipment history is added. Risk: incorrect
client inventory responses; real-client semantics remain unverified. Old
snapshots need no migration and remain unknown until reliably observed.
`GET_ITEM_INFO_RECEIVED` requests an equipment-only scan. Incomplete scans also
get at most three delayed retries (2/4/8 seconds), using `C_Timer.After` or a
temporary frame `OnUpdate` callback. Retry counters/tokens exist in memory only,
do not restore cleared characters, and stop after disabling or identity change.
All data remains local with the existing per-character/family/all clear controls.

The manually opened local equipment detail window reads only an exact existing
family/realm/player snapshot through the model. Links, slot labels and the
unknown/empty distinction are rendered locally, never inspected or transmitted.
Its provider identity and render references are memory-only, released on close;
deletion/family changes refresh or close it, and hiding the overview closes it.
Spell cooldown/charges, learned-spell/talent and recipe-list events use the
existing one-second coalesced current-character cooldown refresh and catalog
whitelist. They add no persistent field, raw event payload, recipient or scan of
offline characters.

Titan weeklies add `activityStates.raidWeekly` and `activityStates.zgWeekly` to the existing own-character snapshot, each allowing only `status`, `observedAt`, and the official weekly `resetsAt`. The source is the logged-in player's quest completion flags and `C_DateAndTime.GetSecondsUntilWeeklyReset`; fixed public quest identifiers are declared in source and independently checked against Blizzard QuestV2 data, with the primary-data evidence in docs/maintenance/titan-weekly-data.json. They are not saved in per-character records. No task title, quest log, other-player state, new raw payload or recipient is stored. Missing/abnormal completion or reset evidence remains unknown. Current-character events and the existing visible maintenance ticker perform scoped activity refreshes; offline rows expire without being queried, disabling stops collection, and old snapshots are not migrated. The memory-only Titan activity deadline now covers both profession dailies and weeklies. Existing gold, token counts, daily states, wishes and welcome settings remain intact.

Wishlist slot browsing adds no persistent field: mode, selected equipment category, candidate/source rows, pagination, requested item IDs and cancellable cache-refresh timer exist only in memory. It reads the current raid's already loaded direct-drop arrays and Blizzard item metadata, reuses the current player's original wishlist add/remove paths, and never promotes exchange products into direct drops. Unknown metadata remains visible in an unclassified group. Only a visible enabled page responds to item-cache events; hidden/changed scope rejects stale callbacks and clicks. Original store capacity and duplicate protection apply, and import/clear/original add/remove paths update visible selection markers. It exports or sends nothing and does not migrate the saved wishlist.

The existing current-table auction purchase filter now compares complete normalized character/realm identities. It retains the original same-realm locally observed own-character scope from BiaoGe.playerInfo and always recognizes the current logged-in character even if that cache is empty. Cache entries are read on demand rather than captured at initialization. It reads only existing current-table auction records; no history, row, name, sum, payment status, recipient or communication is added or changed. An auction success remains distinct from a completed trade, and same-name characters on other realms are excluded.

Titan profession dailies use only `activityStates.fishingDaily`, `activityStates.jewelcraftingDaily`, and `activityStates.cookingDaily` in the existing own-character snapshot. Each record contains only `status`, `observedAt`, and, when reliably available, the next official daily `resetsAt`. The subject is the logged-in own character; sources are the existing Blizzard completion flag, profession/skill-list and daily-reset APIs. Fixed public quest IDs live in the source catalog, not in per-character storage. The purpose is three local daily-status columns, separate from existing token counts. No quest title, quest list/log, quest ID, profession query result, other-player data, recipient or message is stored or transmitted. Snapshot writes overwrite the previous observation; states expire for display at reset and are pruned by existing expiry maintenance, rather than archived. Unlearned professions are not applicable; incomplete evidence stays unknown. Existing overview enable, column hide, single-character deletion, family/all clear controls apply. The only new timer state is a memory-only current-character daily-reset deadline: the existing visible countdown can trigger one scoped refresh after that deadline, never a scan of offline characters. Hiding stops that countdown and disabling clears the deadline. Old snapshots are read without migration and show unknown until observed; token counts, gold and other snapshot sections remain intact. Risk is limited to incorrect local status if a client changes its public quest/profession semantics; current-client in-game evidence remains unverified.

Snapshots are stored at `BiaoGe.BGNext.ownCharacters[clientFamily][realmId][player]`, keyed by the realm and name of the character the user is logged into, and are overwritten on each re-login (last-seen only, no history array). The allowed fields are `player`, `realmId`, `realmName`, `faction`, `class`, `level`, `itemLevel`, `money`, `updatedAt`, `equipment`, `currencies`, `items`, `raidStates`, `professions`, `professionCooldowns`, `activityStates`, `restXpPercent`, `restXpObservedAt`, and `restXpResting`; every nested table is whitelisted and sanitized on write. Equipment and profession textures accept only a Blizzard string path or numeric file ID. Grouped raid states may additionally store numeric `completedParts` and `totalParts`, and — on Retail only — the numeric `difficulty` together with a `difficultyLabel` of "LFR", "N", "H" or "M" for the highest cleared difficulty; raid status is dropped once its weekly `resetsAt` timestamp has passed. On Retail, a grouped raid state may also store a `difficulties` array whose entries are per-difficulty records (`difficulty`, `difficultyLabel`, `completedParts`, `totalParts`, `resetsAt`, `encounters`) so Raid Finder/Normal/Heroic/Mythic lockouts never merge and each difficulty expires on its own reset timestamp. A retail difficulty is published only when its saved-instance boss total (`numEncounters`) and its farthest-reached `encounterProgress` (an encounter index, not a kill count) form one valid whole-number pair (`0 <= progress <= total`, total of at least one boss); a missing, protected or out-of-range value leaves the difficulty absent rather than fabricating a 0/N. When a difficulty's `encounters` list is present, its `completedParts` is the number of bosses whose `killed` flag is true, and the representative cell's `completedParts`/`totalParts` are that killed count and the boss total for the highest-progress difficulty (or the highest difficulty when none has progress yet), so a partially cleared raid shows `X/N` and reads as complete only when every boss in that difficulty is down. When the per-boss API is missing or abnormal, the difficulty keeps its label and its reliable `totalParts` (`numEncounters`) but a blank `completedParts`: the farthest-reached `encounterProgress` is never exposed as a killed count, so the cell body and tooltip render the numerator as the localized unknown marker rather than a fabricated `X/N`, and the raid is never marked complete, because the farthest index cannot prove every boss is killed. A retail difficulty also carries an `encounters` array of per-boss records, each holding only a boss's localized `name` and its boolean `killed` flag read from the real `GetSavedInstanceEncounterInfo` API. The whole list is dropped (nil) when that API is missing or any boss tuple is abnormal, so per-boss completion is never reconstructed from the aggregate kill count or the encounter-journal ordering; texture IDs, encounter IDs and unknown returns are never stored. The `difficulties` array is whitelisted and deep-sanitized on write and stores no lockout ID, GUID, raw tuple, or other-player data.

The optional MoP `activityStates` map accepts only `status` (`completed`, `incomplete`, `unknown`, `locked`, or `not-applicable`), `observedAt`, `resetsAt`, and a fixed evidence-gap reason. Daily and weekly observations are deleted at their Blizzard-provided reset timestamp. It records only the current logged-in character's latest result: no task history, dungeon run, crop count, location, raw loot text, item identifier, quantity, or other-player data is retained. Four Winds farm harvest starts as `unknown` and becomes `completed` only when a localized Blizzard self-loot line proves that the current character harvested a known crop while at Sunsong Ranch; the message is discarded immediately and no absence is treated as proof of incomplete work.

On every client, `currencies` and `items` may contain only values whose keys are present in that client family's explicit resource-column whitelist. An available API alone does not authorize collection. The permanent-60 and TBC catalogs declare only their verified gold, badge, arena, honor, Atiesh-fragment / badge-item and rested-experience columns; the Mists catalog declares its verified Valor, Justice and Warforged-badge columns plus additional confirmed currencies and profession cooldowns that stay hidden until each API is confirmed (six unverified candidate currencies/items were removed from the runtime catalog and ID maps; the research remains only in docs and tests); and the Retail catalog declares only candidate currency columns that register no ID and are never read or stored until a currency ID is verified.

On the Titan client, `currencies` may contain only the locally read values for the explicitly declared currency columns. `items` may additionally contain numeric counts keyed as `legendary:<itemId>` or `upgrade:<itemId>` for the fixed legendary-summary item lists. These values come only from `GetItemCount` for the logged-in character and are used only to reproduce the local “已有橙武” and “升级物品” columns; they are not inventory history and are overwritten with the next character snapshot.

A `currencies` entry is either a plain numeric count (the legacy Titan shape) or a record whose allowed fields are `quantity`, `maxQuantity`, `quantityEarnedThisWeek`, and `maxWeeklyQuantity`. `quantity` is required and all four fields are numeric; a record without a numeric `quantity` is dropped, and a cap field the API did not provide stays absent rather than being invented. Each primary-profession record may additionally store Blizzard's numeric `skillLineId`; it is used only to prove that the character owns the profession associated with a cooldown. Legacy profession records without that ID do not authorize a cooldown check and render blank until that character is observed again. `professionCooldowns` is a map keyed by the declared column key whose allowed fields are `ready` (boolean) and `endsAt` (numeric timestamp); an entry records at most one of the two meaningful states — either the cooldown is ready, or it ends at the recorded time. No spell texture, item link, or localized name is stored for a cooldown.

No other-player, cross-account, historical, communication, or migration data is accepted: BGNext never reads or stores another player's identity or information, never keeps a previous-value or profile history, and never persists chat, mail body, account/device identifiers, GUIDs, notes, or cross-raid aggregates for this feature. Currency columns whose reliable in-game API is not yet verified render blank rather than fabricating a value.

## Runtime-only data

Raid welcome stores only the owner's explicitly edited `settings.raidWelcome.enabled` boolean and `text` string under `BiaoGe.BGNext`. Text is one ordinary line of at most 240 bytes without control characters or pipe markup. It remains local until the owner enables it and, as current home-raid leader, a new member joins; the exact configured text is then visible to all current raid members in RAID chat. This adds a disclosed automatic chat trigger, not an addon protocol, whisper, external endpoint, player name template or arbitrary execution path. There is no default text or automatic opt-in. The settings UI warns about the audience and sensitive content; Enter saves, Escape discards the draft, unchecking disables immediately even with an invalid draft, and clearing while disabled removes the saved text. Configuration persists until edited/reset, with no history. Current roster GUIDs and pending newcomer keys exist only in memory for membership comparison; they are never saved, transmitted, logged, or linked across sessions. A three-second batch and minimum thirty-second send interval limit duplication. Existing members are baselined on enable, text change, login/reload, world entry or leadership gain. Leave, leadership loss, disable, combat, instance-group state and world leave discard pending work; world transitions suppress intermediate events. A single cancellable timer rechecks eligibility and current membership before sending, consumes the batch before sending, and does not retry errors. No polling, other-player profile, retained join history or saved send log is introduced. Original settings and load-graph edits are explicit reviewed baseline overrides. Local simulation does not establish real-client or platform approval; see the dedicated design/assessment and Issue #141.

The settlement readiness checklist is derived on demand from the already stored `currentSettlement` records and the current raid table's bill rows, and exists only in memory while the checklist window shows it. Bill edits are observed through event-driven hooks (one `HookScript` per edit frame, installed when the checklist first reaches that scope) rather than polling; settlement expiry is handled by one cancellable, scope-bound one-shot timer armed for the current deadline, re-armed only when the scope or deadline changes, and cancelled on hide. Nothing recomputes while the window is hidden. The checklist adds no SavedVariables field, reads no mailbox, no history and no other player's data, never modifies records or sends anything, and its derived report, rendered rows and locate closures are discarded when the window closes, the settlement is cleared or the raid scope changes.

Automatic-bidding state is memory-only. Its auction identity, item identity, current price, increment, cap, next bid, status, and stop reason must not be written to SavedVariables. Reloading the UI destroys the state.

Auction protocol authorization, version-response limits and team auction readiness are also memory-only. Readiness contains only the current raid roster names and the main-addon/auction-endpoint versions that reply during the current session. BGNext compares each message sender with the live raid roster; it does not retain a sender or readiness history. The cached roster, response tables and cooldown counters are cleared on raid leave, discarded on reload and never written to SavedVariables. Automatic readiness checks are event-driven and sent only by the active raid auction controller; leader/master-looter manual checks are locally rate-limited. Both paths reuse the existing RAID version messages and add no recipients or message fields.

Trade-result announcements are user-enabled in-game chat messages. They are gated by the `tradeMSG` master switch and the `tradeMSG_success`/`tradeMSG_false` sub-switches, and fire only on reliable evidence: `ERR_TRADE_COMPLETE` for a finished trade, or an explicit cancel / bag-full error for a failure — closing the trade window never announces. The single `SendChatMessage` goes only to the configured channel: a whisper to the exact trade target, or the raid channel (party when grouped but not in a raid). Group messages carry only the target and result. Successful whispers may additionally include this trade's accepted money and items under the C1 controls documented above; no mail or unrelated player data are included. Per-trade state is memory-only and guards duplicate completion; no transaction detail is saved or archived. Only the local announcement preferences persist.

Current reconciliation is disabled until the user explicitly starts it. The first recognized bill sender is bound to the capture and must remain in the current raid; later chat and addon-message fragments from any other identity are ignored. The capture keeps fixed counters and only the normalized equipment, buyer and amount needed for immediate comparison. It never stores raw chat, a copied raid roster or multiple historical bills. `BiaoGe.duizhang` is neither read nor written by the active BGNext reconciliation path; old values are left untouched on disk so an upgrade does not silently destroy user data.

The "auto clear table on a new lockout" confirmation is memory-only. When auto-clear is enabled and a new lockout is detected while the target table still holds old content, the runtime keeps only a pending request (the table id and the clear reason) in memory and shows a confirmation; nothing is cleared until the user accepts and the captured table is re-checked for content. Refusing, pressing Esc or cancelling drops the pending request without touching the table or the matching current settlement. This introduces no SavedVariables field, no new message and no new recipient; the deletion still goes through the existing `BG.ClearBiaoGe` path, which also invalidates the settlement exactly as before. If the guard module is unavailable (failed to load), auto-clear is skipped with a local warning and the table and settlement are left intact.

For a range-based new-lockout prompt, the partial action keeps shared miscellaneous rows and the current settlement. A separate complete-clear action is available on both single-raid and combined tables, labelled as clearing the table or all raids in that combined phase respectively. It revalidates the captured instance and content before calling the existing full cleanup; expense retention follows the user's existing settings. No additional pending state is persisted.

Local addon conflict detection reads only the current client’s addon metadata and enabled/loaded state. It sends no channel messages, writes no SavedVariables and does not inspect other players’ addon versions.

Wishlist import/export never calls `SendChatMessage`, `C_ChatInfo.SendAddonMessage`, clipboard APIs, HTTP, telemetry or file APIs. BGNext only displays or accepts the text after an explicit user action. Import parses and previews the complete change in memory first. Merge is the default and preserves slots absent from the text; replacement must be selected explicitly, is limited to the raids named by the text, and is confirmed after showing add/overwrite/delete counts. A memory-only fingerprint of the affected local raid slots invalidates a stale preview before commit. Cancellation, concurrent local changes, or any invalid context leaves the prior wishlist untouched.

Wishlist priority is local-only and belongs to the current player. The export text extends the historical format with an optional `itemId@priority` suffix on non-default slots only; the historical token shape stays valid, so old strings import unchanged, every missing/unknown/corrupt priority falls back to `normal`, and no automatic migration rewrites existing wishlist records. The priority value is only a display and reminder label: it never changes bid amounts, auction payloads or any send behavior, and no player-ranking, competition or preference history is derived from it.

Equipment-filter profiles are not read from or migrated into the legacy `BiaoGe.FilterClassItemDB` path. They contain rule identifiers and presentation choices only; they do not contain inspected equipment, suitability judgments or records about another player.

`selectionMode` is a two-value flag (`"follow-spec"` or `"manual"`) and `selectedId` is the id of the selected profile; both are per-character choices, not history. `enabled` is a boolean global bypass: `false` makes the runtime expose no active filter profile, while the selected profile and selection mode remain unchanged for restoration. Choosing a profile, choosing follow-specialization or resetting defaults sets it back to `true`. A pre-feature character migrates to `"manual"` with its saved selection preserved and `enabled=true`, while a new character starts in `"follow-spec"` with filtering enabled. The current specialization is read transiently through `GetSpecialization`/`GetSpecializationInfo` (modern clients) or `GetTalentTabInfo` (tree clients) for the logged-in character only; BGNext stores neither talent points, talent history, nor a cross-session specialization record, and never reads `BiaoGe.FilterClassItemDB`.

## Auction price presets

The leader starting-price schemes (`leaderAuctionPricePresets`) and per-character personal expectations (`personalAuctionExpectations`) are local-only: neither field has recipients, is transmitted, or is aggregated across raids or sessions, and neither keeps a history. Prefill reads these fields and writes into the existing auction/bid input boxes only. Opening the auction window remains manual; the explicit leader gesture Alt+right-click may reuse the existing validated start button after the preset has been written, while an unresolved price leaves the window open without starting. Import/export uses only manual, previewed, cancellable copy/paste text (`BGNP-L1` / `BGNP-P1`). Leader import additionally accepts the previous BGLite one-raid price string as a one-way compatibility input and converts it into a sanitized BGNext scheme; BGNext never exports that legacy format. These paths never call clipboard, HTTP, telemetry, or chat APIs. The retired `BiaoGe.BGNext.auctionPresets` field is never read or migrated.

The leader pending-auction queue (待拍队列) is memory-only and scoped to the current session and current raid table. Its rows hold only the queued item id, quantity and resolved starting-price source, and it writes no SavedVariables field, no history and no cross-raid aggregate. Resolving a row's expected starting price only reads the active leader scheme read-only (never writes it back), and a price the runtime cannot resolve requires an explicit manual entry before the row can be confirmed. Every confirmed row is sent through the existing `BG.StartAuction` path, so no new auction protocol, chat message or background polling is introduced. The queue is discarded on raid leave, table clear or reload.

Forever own-character overview adds `activityStates.bootyBayWeekly` with only `status`, `observedAt`, and the official weekly `resetsAt`. The public quest IDs 96075/96076/96087/96088 are a shared completion rotation and stay in the catalog, never in character records. Only the logged-in player is queried. Current-player quest events and one visible reset refresh update this field; offline rows only expire. There is no separate Booty Bay daily: the user-supplied quest was confirmed to be weekly.

Forever declares five `professionCooldowns` keys: `transmute` (shared category 310: Arcanite, Legionite, essences, elemental fire), `mooncloth`, `saltShaker`, `ironToGold`, and `mithrilToTruesilver`. Each stores only `ready` or `endsAt`. Spell timers require a learned recipe; Salt Shaker requires learned Leatherworking and ownership of public item 15846, then reads its item cooldown. Item count is checked transiently and is not stored. No cooldown duration is hardcoded. Existing debounced profession/bag events update only relevant sections. No messages, history, external service, account scan, migration or other-player data is introduced.

Forever currency columns (2026-11-15): `currencies.undermineReal` reads public currency 3469 and is visible by default. `currencies.honorPoints` (1792) and `currencies.merchantsFavor` (3402) are optional columns hidden by default. Only the logged-in character's current numeric balance is retained in the existing own-character snapshot; declaration authorizes collection independent of column visibility, as for existing resource columns. No earnings/spending history or currency API payload is stored. Existing currency-update events, feature disable/clear controls and per-family visibility preferences apply. IDs/names are independently confirmed in local Blizzard CurrencyTypes for wowf/CN/zhCN/1.60.1.70938; no other currencies are added.

## Auto Master Looter on raid entry (2026-11-19)

| Field | Subject/source | Purpose | Storage and retention | Recipients | User control | Risk |
| --- | --- | --- | --- | --- | --- | --- |
| `BiaoGe.options.autoMasterLoot` | Explicit user checkbox (0/1), default 0 | When the user is the raid leader and enters a raid instance, call the client's own loot-method API once to set Master Looter to the user's own character | Local SavedVariables (existing `BiaoGe.options` table) until changed or cleared | None; the only effect is the standard client loot-method change visible to the group | Settings checkbox / reset | Low |

Runtime state (the identity of the instance already handled, and a "deferred until combat ends" flag) is memory-only, never saved, transmitted or linked across sessions. No addon message, chat message to others, or other-player data is involved; the only output is one local system-message line.

## Auction result display time (auction result card)

| Field | Subject/source | Purpose | Storage and retention | Recipients | User control | Risk |
| --- | --- | --- | --- | --- | --- | --- |
| `BiaoGe.options.auctionEndDisplayTime` | Explicit user dropdown choice: `5`, `10` or `15` seconds. Any other or missing value is treated as 15 | How long the local auction result card (sold, unsold or cancelled) stays on screen before it fades; clicking the card closes it earlier | Local SavedVariables (existing `BiaoGe.options` table) until changed or cleared; one number, no history | None; never sent, shared or linked to players | Settings dropdown (Auto Auction page) | Low |

The click-to-close state (`isClosing`, press position) lives only on the in-memory card frame and is discarded with it. No addon message, chat message or other-player data is involved.

## Auction cheer default-off migration (2026-12-06)

| Field | Subject/source | Purpose | Storage and retention | Recipients | User control | Risk |
| --- | --- | --- | --- | --- | --- | --- |
| `BiaoGe.options.autoAuctionHappySay` | Existing settings checkbox (0/1). New and unset users default to 0. A one-time migration also writes 0 for existing users who still have 1 | Controls whether the raid leader may send a random cheer line to the raid channel during an auction. Sending still requires the option to equal 1; this change only sets the default and applies one forced off | Local SavedVariables (existing `BiaoGe.options` table) until changed or cleared | None stored. When the option is on, existing raid-channel cheer text may be sent; the migration itself sends nothing | Settings → Auto Auction → 竞拍欢呼语. After the one-time off, turning it back on is kept | Low |
| `BiaoGe.options.SearchHistory.autoAuctionHappySay261206` | One-time local migration marker written by the existing `BG.Once` helper | Remember that the one-time "turn cheers off" pass has already run, so a later explicit on is never flipped off again | Local SavedVariables (existing `BiaoGe.options.SearchHistory` table used by all `BG.Once` migrations) until the options table is cleared | None; never sent, shared or linked to players | None (automatic, once). Clearing addon data would forget the marker and apply the off default again on the next load | Low |

The migration runs in a BGNext `BG.Init` callback after SavedVariables are loaded and after `Core/Options.lua` has applied checkbox defaults and built the settings control. The already-created checkbox is then refreshed from the saved value. No new chat channel, message type, recipient or auction protocol is added. The raid-cheer send path in `Core/Module/Auction.lua` is unchanged.

## Forever Diligent Study cooldown (2026-12-16)

`professionCooldowns.diligentStudy` adds a sixth Forever cooldown key. Subject and source: only the logged-in character, positive ownership evidence from a spell-known API for public talent spell 1225469, and the client spell cooldown API. Purpose: display that character's talent cooldown. Stored fields: only `ready` or epoch `endsAt`, in the existing local own-character latest snapshot; replaced on collection, retained under existing snapshot retention and removed by feature clear/delete controls. No talent tree, ranks or history are stored. Recipients: none. No messages, other-player reads, account scans or export are added. Risk: unavailable ownership/cooldown APIs omit the entry; live talent API behavior remains unverified. The Titan legendary additions use the already inventoried fixed `legendary:<itemId>` counts and introduce no new record shape.

## Barrow Deeps layout version (2026-12-17)

`BiaoGe.BDforever.billLayoutVersion`: local bill metadata, number 2 for newly
created or explicitly fully cleared bills only. Source: the addon's new-bill
constructor, never a player or message. Purpose: distinguish nine-boss tail
coordinates from unversioned eight-boss bills without moving old records.
Storage: existing local bill table; follows that table's existing clear and
retention lifecycle. Recipients: none. Controls: full clear creates a new bill;
partial clear and reading never upgrade. Risk: coordinate confusion, addressed
by one resolver before widget creation and a full UI reload at v1-to-v2 clear.
No player identifiers, history, protocol or export fields are introduced.

## Forever equipment-filter Vanilla baseline (2026-12-21)

The approved Vanilla presets use existing local equipmentFilters profile fields,
with Forever-scoped builtInKey values. Missing presets are appended for existing
characters without replacing their rules or selection. No new field/schema,
recipient, export, collection subject or retention rule is introduced. Only the
logged-in character's transient talent points are compared; class-level spec IDs
and labels do not identify a tree. No points or talent history are retained.
Controls remain manual selection, follow-spec, reset and feature/data clear.
Compatibility is automatically simulated; Forever 1.60.1 live validation remains
outstanding. No third-party addon material, send path or baseline file changes.
