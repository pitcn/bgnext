# Manual character visibility — local test scope

Authorized implementation starts at published 0.8.43 merge
`7d28a7a85e0df920a553a253a13f5e6d643d022f`. The approved review's sections
4–6 and the owner's explicit requirements define the behavior. This is a local
test build only: no push, PR, tag, release, external comments or game install.

Keep visibility separate from snapshots, collection, level switches, column
visibility and saved order. Store only explicit hidden identities by family,
numeric realm ID and exact full name; no short-name fallback on Forever.
The model validates against existing snapshots and supplies a family-scoped map
to the pure projection. Apply realm scope, manual hiding, whole-row level
filter, then raid-only level filter. Empty/missing maps preserve 0.8.43 results.

The full Settings list gets a checkbox below each existing ordering row to
allow English labels without crowding move/delete controls. It keeps hidden
and leveling characters, marks hidden status, reports the family hidden count
and offers a family-scoped Show All Hidden Characters action. Restoring display
does not bypass either level switch or change saved ranks. A visible-only total
label explains sums; empty views caused by hiding point back to Settings.
Delete and family/all clear remove matching preferences. No new send path,
collection source, public compatibility claim, player profile or third-party
material. Data scope and lifecycle are recorded in the data inventory.

Verification: test-first public model/projection paths, settings click simulation,
runtime collection/login/scoped refresh simulation, three locales, both themes,
Lua syntax, baseline verification and whitespace gate. Required live validation
is reported as missing; no tests imply platform approval or release readiness.

Baseline review: BGLite.toc changes only X-BGNext-Version to an explicit test
suffix. Locales/{zhCN,zhTW,enUS}.lua add only original visibility/recovery/total
strings with matching %d placeholders. No remaining baseline file is changed;
only those four reviewed override hashes may be refreshed.
