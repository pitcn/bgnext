# Barrow Deeps versioned bill layout

New bills use `billLayoutVersion = 2`: nine bosses followed by miscellaneous,
fines, expenses and overview at 10/11/12/13. Existing bills without that marker
remain v1 with eight bosses and tails at 9/10/11/12, including empty legacy
bills. Reading never upgrades or moves a row or bundle. Unknown versions use
v1 conservatively. `ResolveBillLayout` is the shared authority; DB applies its
result to the existing Maxb/Maxi accessors before constructing UI, projection,
loot and trade views. It reruns after SavedVariables load, before UI creation.

Only full clearing of a v1 bill replaces it with v2. Partial clearing leaves v1
intact. Full clearing follows existing settlement/reset cleanup, invalidates
pending loot and bundled/auction trade references, constructs a fresh bill and
calls ReloadUI. This deliberately uses a complete UI lifecycle boundary rather
than reusing coordinate-capturing widget closures. The login is retained; one UI
reload occurs on this first full clear only. Existing current-auction state is
also discarded by reload. Only expense descriptions and optionally amounts
survive, according to the existing retain-expenses options; no buyer, item
metadata, bundle, overview result or other prior bill field is migrated.

Sonya remains bonusBoss 8 with four default rows. Umbrinoth has two ordinary
rows. Occupied legacy rows retain their visibility rules. Hidden-boss item
attribution resolves to v1 miscellaneous or v2 boss nine; it cannot write a
hidden-boss record into old fines/expenses. Shared overflow and unsold handling
are unchanged. Other raids retain their original counts and capacities.

## Provenance and limits

Official BGLite 2.4.2 baseline is pinned at 5649f58, with 186 inventoried files,
one exclusion and explicit override hashes (ADR-0005). Baseline verification
passed before edits. This implementation is independently authored; no third
party implementation, artwork or historical BiaoGe content was imported.

Twelve public item/source facts: 278613, 278655, 278913, 278924, 278925, 278946,
278951, 278956, 278970, 278988, 278678, 278985. Source: WOWTBC Barrow Deeps page
data, as recorded in the local candidate audit on 2026-12-17:
https://wowtbc.gg/page-data/warcraftforever/loot-tables/raids/barrow-deeps/page-data.json
Only factual IDs and membership are used. 269027 remains excluded. No filters
are bypassed. Umbrinoth's Chinese name is provisional, with an asterisk on the
compact label and an explicit unverified label in the full name. Candidate
encounter 3488 and creature 259913 are documentation-only, never registered.

## Manual security and compatibility review

No new player information, messages, channels, recipients, external services,
automatic send, trade/mail send or permission changes. The sole new stored
field is a local bill layout discriminator, inventoried separately. Current
settlement lifecycle and seven-day retention remain unchanged. No game install,
WTF, real saved data, secrets or credentials were accessed. Runtime packaging
continues to use the existing graph builder and exclusion checks.

Reviewed baseline changes individually: DB.lua sets and reapplies layout and
marks newly created bills; ClearBiaoGe.lua introduces the v1 full-clear reload
boundary; Loot.lua resolves hidden attribution before writing; three locales
add corresponding reviewed entries. Only those six override hashes change.
Existing complete test/security/protocol/migration/compatibility suites remain.
Automated and simulated evidence does not establish real-client support.

In-game acceptance remains required for old/new tables, all expense-retention
combinations, the one-time reload, long labels and scaling in English/zhTW,
loot metadata/events, overflow/unsold output, and BGLite mixed groups. No Release
or installation is authorized by this test build. A maintainer should confirm
the provisional Chinese name, actual drops and the one-time reload UX before
public release. Event identifiers remain unverified.

Cross-table bundles are also invalidated: clearing v1 removes only entries
whose FB points to the replaced bill from every active Forever table bundle.
Other items in a shared bundle remain. Empty bundles are dropped. This covers
both shared in-memory arrays and independently deserialized copies.
