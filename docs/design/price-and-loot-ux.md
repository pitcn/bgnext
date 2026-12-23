# Price and loot preparation UX

Base: BGNext v0.8.42, c9699305ec05d5447b2a908c815ef0f5e5a662ef.

Scope: three additive local UI improvements requested by the maintainer.

- The leader price page can set one price for inherited-price items among current filtered results,
  including results outside the viewport. A separate scrollable review lists
  the raid, scheme, item IDs, names, old prices and new prices before writing.
  Cancel and page close discard the memory-only review. Confirmation rechecks
  the active scheme, scheme identity, base price, affected overrides, valid
  prices and the existing 500-item capacity before writing any item. It uses
  existing item-price fields; it does not alter base prices or other schemes.
  Items with any saved individual price are listed as skipped and never written,
  including explicit zero and prices equal to the base. The existing store keeps
  equal-to-base values as individual records; no history inference is needed.
  The review counts changes and skips separately; confirming an entirely skipped
  scope is a no-op with a local explanation. Concurrent per-item changes reject
  the whole preview before any writes.
- The equipment expiry panel retains its twelve existing rows, order, tooltip,
  highlight and clearing behavior. A footer reports the number omitted.
- The loot auction button tooltip lists eligible loot links, quantities and
  resolved starting prices before clicking. Unresolved prices are explicit.
  Clicking still uses the existing pending queue and per-item confirmation.

## Data and safety review

Inputs are the existing local price catalog/scheme, current loot slots and
existing expiry scan. Batch reviews and tooltip projections are memory-only.
The only persisted write uses existing leaderAuctionPricePresets itemPrices,
with the same subject, retention, recipients and controls already recorded in
the data inventory. No new persistent or message fields, migration, collection,
player records, export, network access or sending path are introduced.
Permission, combat, queue, auction limit, protocol and send-time checks stay in
their existing modules. Ledger and loot-record code are untouched.

No upstream file or baseline manifest is changed. The new translations extend
the existing locale table in BGNext Init after upstream locales load. Language
tests retain coverage of upstream assignments and require explicit runtime
translations (rawget) for extensions, including matching format signatures.

## Provenance

The prior BiaoGeX v3.2.1 research supplied only the three player-visible goals:
review filtered price changes, disclose omitted expiry rows, and show loot
auction contents before clicking. Implementation uses BGNext's existing store,
filter, reusable-row, tooltip and queue boundaries. No BiaoGe/BiaoGeX source,
algorithms, data, text or assets were copied or transplanted. The present task
did not open their source packages. This follows ADR-0003.

## Verification boundary

Automated tests exercise preview/cancel/confirm, off-screen results, stale
reviews, capacity failures, expiry overflow and loot tooltip contents. Existing
full-suite coverage remains required. Real-client rendering, longer English
layouts, input focus, scroll interaction and mixed-group operation remain
unverified until tested in game. This branch is a local test candidate only.
