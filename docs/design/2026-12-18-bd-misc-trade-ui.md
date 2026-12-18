# Barrow Deeps miscellaneous capacity and current trade amount display

Only BDforever miscellaneous grows from ten to fifteen rows, in both v1 and
v2. ResolveBillLayout and every boss/misc/fines/expense/overview index remain
unchanged. No old bill is rewritten or migrated. Other raids retain their
capacities. The existing shared loot writer handles overflow and full misc.

After legacy boss-row preservation, BDforever window height is bounded by the
largest actual column: 23 pixels per row, 20 per section, plus 180 for top and
bottom controls. The existing 960 minimum remains; ordinary new bills fit it.
The same declaration serves main and reconciliation tables and the existing
screen-constrained scale adapter. Existing fines/expense scroll viewports
continue to use GetMaxi; miscellaneous rows precede them in a separate column.
No boss split, row anchor, label, pitch or bottom-button anchor is changed.

The current trade amount column grows from 80 to 320 logical pixels. Headers,
cells, content width, child and scrolling geometry use the same column table.
Both trade and mail amount cells expose the complete existing formatted amount
through a wrapped tooltip; two-way trades retain both directions and explicit
zero without netting. Existing localized strings are reused. No static text,
window size preference or persistent field is introduced.

## Manual security, privacy, provenance and compatibility review

Reviewed the complete diff against the task base. No new collection, stored
fields, player profiles, history, external transfer, channels, recipients,
protocol, trade/mail sending, bid automation, permission or combat changes.
The single current-raid/seven-day lifecycle is untouched. Tooltips derive only
from the already visible scoped row. No data-inventory schema update required.

Source is independently authored against repository code. Official BGLite
2.4.2 is pinned at 5649f58 with 186 inventoried files and one exclusion.
The sole upstream override changed is Core/DB/DB.lua: adjust the BDforever
misc capacity only. Its explicit override hash is updated; the upstream hash
inventory and all other overrides are unchanged. No third-party source,
assets, game installation, real SavedVariables, WTF or secrets were accessed.
Existing packaging tools and the runtime graph/exclusion rules are unchanged.

Automated evidence covers capacity, coordinates, occupied legacy rows,
conservative column height, overflow, full misc, amount-cell width and full
hover text, alongside the complete existing regression/audit suites. It is
simulation and code coverage, not game validation. Client compatibility claims
are unchanged. This artifact is a local test package, not a public Release.

Game acceptance remains unverified: main/reconciliation v1/v2, last misc row,
old ledgers with extra rows, footer buttons and all tail sections, scrolling,
English/zhTW long labels and real fonts, low resolution and preferred scaling,
large two-way amounts and tooltip updates after scope clearing, and existing
BGLite mixed-group behavior. No live-client check is marked PASS.
