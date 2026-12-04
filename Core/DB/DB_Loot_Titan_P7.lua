-- Titan P7 (Karazhan, Gruul's Lair, Magtheridon's Lair): deliberately empty.
--
-- The Titan client data has no boss-to-item table for these raids and the
-- official notice lists no drops. Items that merely exist in the client, or
-- that dropped from the same bosses in the anniversary TBC client, are not
-- evidence for Titan: Titan re-tuned many of them and its drops are expected
-- to differ. So no drop is invented here and the anniversary TBC catalog is
-- never loaded on Titan.
--
-- Ledger entries still work by hand; the equipment drop-down, wishlist and
-- price catalog are simply empty for these two tables until drops are
-- confirmed from real Titan loot.
if not BG.IsTitan then return end

-- Explicit empty lists (misc row included) so every consumer sees a table.
for b = 1, 12 do BG.Loot.KZtitan.N["boss" .. b] = {} end
for b = 1, 4 do BG.Loot.GLtitan.N["boss" .. b] = {} end
