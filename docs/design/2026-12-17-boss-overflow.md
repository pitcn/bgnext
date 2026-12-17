# Boss capacity, overflow and unsold bill rows

The last entry in each Forever raid's declared boss list receives two additional
default rows: UBRS 3→5, Barrow Deeps 2→4, Hyjal 4→6, Onyxia 10→12.
Occupied legacy rows and bundled coordinates retain the previous visibility
rule, including the previous uncompressed capacity when that rule applies.
No saved row is moved or rewritten during initialization.

The shared loot writer routes a full boss to the first available Miscellaneous
row on every client. It reuses the existing filtered item, writer and loot-log
path, returns immediately, and emits a localized local notice. It creates no
manual insertion link after success. A full Miscellaneous section retains the
existing failure notice and throttled sound. Existing item filters, delayed
metadata cancellation, and manual insertion handler remain in place.

The shared bill projection includes item-ID-bearing rows with exactly empty
buyer and amount before the fines section, matching the existing unsold list.
It renders the existing localized unsold prefix and item text. Explicit zero,
buyer-only entries and summary calculation remain unchanged. The projection
does not write amounts, buyers or saved data. Both hover and manual announcement
use this projection. Each unsold item occupies one existing chat line; the
existing two-lines-per-tick sender and throttle-error stop remain unchanged.
There is no concatenation of multiple item links into a single chat message.

## Layout review

Widgets and subsequent boss sections use GetMaxi for row creation and anchors;
scroll viewport sizing uses the same accessor. The change adds two rows only
to the final boss's column and leaves row pitch, label wrapping and scaling
unchanged. Existing 810/960-high frames have room for the two added rows in
fresh layouts. Existing expanded-ledger height handling remains intact.
Long labels and actual client scaling still require game validation.

## Security, privacy and provenance review

- Baseline: official BGLite 2.4.2, immutable commit and 186-file inventory in
  ADR-0005 and its hash manifest. Initial baseline verification passed.
- Independently authored changes against repository modules; no external code,
  assets or historical BiaoGe material were imported.
- Five modified baseline files were individually reviewed: Loot.lua changes
  full-row fallback; ZhangDan.lua changes display only; three locale files add
  one corresponding translation. Only those explicit override hashes changed.
- No new persistent fields, schema, migrations, player identifiers, recipients,
  channels or protocol types. Existing current-raid lifecycle is untouched.
- No automatic external transmission or automatic chat sending is added.
  Bill announcements still require the existing explicit user action and go
  to the user's existing selected game channel. Preview shows unsold items.
- No bidding, trade/mail send, permission or combat gate changes.
- No game installation or real SavedVariables were accessed. Packaging uses
  the existing runtime graph builder, including its denied legacy paths.
- Existing automated security, protocol, migration and compatibility suites
  are retained. Mixed BGLite groups, real-client UI, actual loot events and
  live chat throttling remain unverified; this is a local test build only.
