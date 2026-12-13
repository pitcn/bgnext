# Forever one-time default-price migration

Status: implementation scope approved by the local task; real-client acceptance pending.

## Scope and historical evidence

- Base `aa55884` supplies the new Forever defaults but deliberately preserves saved prices.
- Its parent `f948a55`, `Core/Module/Auction.lua`, initializes missing/invalid Forever starting prices to numeric 10.
- The same revision's `AuctionPriceStore.ensureLeaderRaid` persists `currentGlobalPrice` into the automatically created scheme. Its default table has no Forever entry, but the UI supplies the numeric global price, so numeric 10 was genuinely written automatically into scheme bases.
- `b57f403` introduced `BidIncrement`; its `read` returns the normalized fallback and `apply` only updates the in-memory auction tier. Only `save` writes the setting, via explicit editor submission. Before that commit, no `bidIncrement` setting existed. No saved value establishes untouched-default provenance, so increments are never migrated.

## Decision

Within the existing `DataLifecycle.ensureRoot` path, only on Forever and without a truthy `settings.forever_defaults_v1` marker, update exact numeric 10 to 100 in `BiaoGe.Auction.money` and existing Forever leader-scheme bases. Then persist the boolean marker even if no value matched. Initialization precedes auction and preset UI callbacks in the TOC; no displayed editor needs a late refresh.

All other global/base values, strings, per-item prices, personal expectations, increments and other families stay unchanged. No schemes are created. A later user choice of 10 is preserved across reloads. The marker remains until settings/data are cleared; clearing it permits the migration to run again.

An explicitly chosen numeric 10 is indistinguishable from the old automatically stored default and will also change once, including copied/imported scheme bases. This is the known limit of the requested value-based migration; no user-history inference is attempted.

## Verification and boundaries

Use synthetic in-memory SavedVariables only. Cover old defaults, custom values, one-time behavior, persisted marker with fresh module state, non-Forever isolation, per-item/increment preservation and malformed neighboring records. Run both-theme Lua tests, baseline verification, diff checks and the high-risk agent gate. Inspect the diff for data, protocol, provenance and compatibility effects; record actual game and mixed-group behavior as unverified.

The implementation is original BGNext code based on this repository's verified BGLite 2.4.2 baseline and its own Git history. No installed addon source is imported. No new player data, messages, recipients, sending, automatic bidding, external transmission, assets or compatibility claim is added. `Core/Module/AuctionWA.lua` and `Core/BiaoGe.lua` remain unchanged. Package through the existing runtime-only builder; back up the installed addon before replacing it, then compare every installed file hash. Never access real SavedVariables for this task.

## 0.8.34 audit correction: actual preset namespace

The original Store-only evidence used `forever`, but the actual AuctionPriceUI
client-family resolver uses `vanilla` for Forever, and its globalMoney helper
still returned the former base. The earlier pass therefore missed real bases.
The release audit classifies this as a deterministic medium-severity omission.

Use the actual UI local context/leaderRaid calls with the real Store to reproduce
new schemes using the old base, then change only the Forever base constant to
100. A separate `forever_presets_v1` marker repairs numeric old defaults under
exactly four Forever raid keys in `leaderAuctionPricePresets.vanilla`, including
roots that already consumed the prior global marker. It does not move namespaces,
repeat the global pass, create schemes, or change ordinary Vanilla/Titan raids,
per-item prices, expectations or bid steps. Explicit old-default bases share the
already disclosed indistinguishability limit and change once; later edits survive.

Observed RED/GREEN for both the real UI-created base and the live namespace.
Tests include prior test-build marker, non-Forever isolation, all four raids,
unknown keys, custom/string/malformed neighbors, item prices and fresh-module
reload. Data inventory records the new boolean and exact scope. No real
SavedVariables are accessed. Real-client and mixed-group validation remain open.
