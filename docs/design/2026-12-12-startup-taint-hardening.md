# Startup registration and secret-input hardening

Scope: implement the approved startup-hardening task. This is a mitigation for
early shared-table writes and unreadable inputs, not proof of the cause of a
reported protected gamepad action. Gamepad-specific ESC exclusion is deferred.

## Runtime changes

`ClientCompat.registerEscClose` queues addon-owned window names until
`PLAYER_LOGIN`, using the existing `BG.Init3` lifecycle. After login it adds a
name only if absent. All seven existing ESC call sites use that boundary;
window names, close callbacks and focus behavior are unchanged. No Blizzard
function or table is replaced or intercepted by the shipped addon.

The difficulty-switch confirmation and duplicate-addon warning define their
StaticPopup entry only immediately before the first required display. The
existing auction repeat-bid confirmation already registers inside its click
handler; AuctionWA.lua therefore needs no change. AuctionPriceUI,
AuctionQueueRuntime, ChatYYCopy, CurrentSettlementUI, LeaderToolsRuntime/UI,
LegacyHistoryCleanup, RoleOverviewEntry/Settings and WishlistUI already define
their dialogs inside user-action or explicit request paths.

Receive, AuctionLog and main-window chat filters return no values immediately
for a secret message, preserving the chat API's pass-through convention. The
shared `BG.RegisterEvent` dispatcher rejects secret CHAT_MSG_ADDON arguments
before invoking any registered receiver; the independent AuctionWAEvent frame
does the same. Checks precede equality, truth tests, indexing and string parsing
of payload values. Older clients without `issecretvalue` retain existing paths.
No protocol, sending behavior, permission, persistent field or recipient changes.

Receive.lua remains excluded from the runtime/package graph. Its isolated code
is hardened as requested, but is never restored to the shipped addon.

## Reference study and provenance

Only installed addon Lua/TOC files were studied read-only. No WTF was accessed,
and no third-party implementation, text, asset or internal data was copied.
Implementation uses BGNext's existing lifecycle, verified BGLite baseline and
public API boundaries, consistent with ADR-0001/0003/0005.

| Reference/version | Behavior learned | BGNext requirement |
| --- | --- | --- |
| EllesmereUI family 10.1.3 | Secret checks, safe hooks and combat gates vary by module | Check inputs at each relevant boundary; do not infer blanket safety |
| BigWigs Core/Options 430.1, Forever 12.1.4 | Secret guards and staged event loading | Guard messages before parsing |
| DungeonsForever 2.2.58, extensions 2.0.3/2.0.4 | Window creation can deduplicate ESC registration | One entry per window |
| FojjiCore 4.1.9 | Explicit input-device check can exclude ESC entries in gamepad mode | Record as a separate future option |
| ForeverAuras 1.4.58 | Secret checks, secure hooks and combat gates coexist with static dialogs | Audit actual call timing rather than keyword counts |
| LycheeGroupForever family 1.0.14 | Guide registers an ESC handler on first open; combat opening is gated | Defer registration and deduplicate |
| MeetingHorn 4.2.9 | ESC/dialog/filter hooks and lifecycle events; no secret keyword found | No evidence for assuming secret-safe filters |
| Myslot 6.3.3 | Gamepad dialogs and controls have specialized taint precautions | Avoid expanding this patch into input-binding redesign |
| Auctionator 359 | Dialog creation registers ESC; some other popups remain static | Lazy registration is a useful pattern, not a universal taint cure |
| RXPGuides 4.11.43 | ESC, dialogs, hooks and lifecycle events; some guards belong to bundled libraries | Distinguish module behavior from bundled-library hits |
| MYLoots 0.5.1 | Main-window creation registers ESC; type declarations also match searches | Verify runtime paths |
| TinyInspect-Remake 1.5.8 | Chat filters, dialogs, safe hooks, login handling; no secret/gamepad keyword found | Independently cover BGNext secret inputs |

The study does not establish that gamepad ESC exclusion is widespread. The
approved task explicitly defers that change. No material from historical
BiaoGe, Polestar, EllesmereUI or RurutiaSuite enters the implementation.

The initial patch left upstream popup definitions in Trade.lua, AuctionLog.lua
and ClearBiaoGe.lua as startup writes. The follow-up below covers those remaining
definitions and the other eager definitions found in the runtime graph.

## Remaining popup follow-up

Twelve dialog keys now register only when first required: clear-all debt and
trade overpayment warning; re-auction, auction reminder and refund requests;
manual and automatic table clear; batch-mail confirmation; and four concurrent
raid-leader purchase accounting confirmations. Each local Ensure function keeps
an existing definition. Registration precedes dynamic callback/button updates
and the original display call. The fast-trade direct debt-clear callback also
ensures its dependency before invoking it. Auction accounting registers only
the selected free dialog slot.

Dialog bodies, text, buttons, display arguments and callbacks are preserved.
The auto-clear guard, captured pending data, content/instance rechecks, refusal
and whole-table alternative remain unchanged. No sending behavior, protocol,
recipient, persistent field, data lifetime, permission or bid stop condition is
changed. The five existing upstream overrides are individually reviewed and
updated; baseline source, inventory, hashes and verification rules stay pinned.

The runtime graph has no other unconditional eager popup registration. Existing
DB.lua hardcore/conflict warnings register only inside the branch that actually
needs to display the warning; interactive BGNext definitions remain inside their
existing request paths. No additional direct ESC writes were found outside the
existing ClientCompat boundary. Quarantined history/Receive files stay excluded.

Focused Lua cases cover all twelve keys (no startup declaration write, first
display registration, idempotence, pre-existing entry preservation and unchanged
display arguments). The real clear UI/event fixtures cover startup absence,
manual click/reuse, non-Forever first use and Forever avoiding the legacy popup.
An independent normalized-body comparison against the preceding commit checks
that all popup definition bodies in the five files are unchanged. A final-package
Forever full-game simulation reuses the prior 43 checks and isolated snapshot;
Titan is intentionally not rerun for this follow-up. Real-client taint propagation
and mixed-group behavior remain unverified until game acceptance.

## Verification boundaries

Focused Lua tests exercise login queuing, deduplication, late registration,
actual dispatcher/filter/auction-handler code, and difficulty-popup
initialization/confirm/cancel/reuse. Existing standalone UI fixtures load the
real ClientCompat dependency in their post-login environment.

Both product simulations use build-release output and copies of the prior
isolated patched Blizzard UI snapshots. Probe addons and missing-emulator-API
fixtures are test artifacts outside the release. VM secret and partial taint
behavior are useful evidence; they do not establish real-client gamepad taint
propagation, real group delivery, migration against actual SavedVariables or
gamepad/client compatibility. Those remain explicit game-validation items.

Reviewed baseline overrides: BiaoGe.lua (ESC, lazy difficulty popup, chat guard),
Init.lua (addon-message dispatch guard), AuctionLog.lua (chat guard),
AuctionWAEvent.lua (independent receive guard), QuickAccounting.lua and
minimap.lua (ESC registration timing), and the quarantined Receive.lua (ESC
timing and chat guard, still excluded from the package). Each hash is updated individually;
the immutable upstream inventory and verification algorithm are unchanged.

## Combat ESC and popup option follow-up

After login, ESC registration during combat queues each name once and flushes
on PLAYER_REGEN_ENABLED only after lockdown ends. Existing names remain untouched.
The copy-money checkbox remains an addon-owned UIParent child, anchored beside
the current popup with matching strata/level. An external weak-key table tracks
OnHide hooks; no Blizzard popup field or parent is changed. Text, default and
click behavior are unchanged. This adds no stored/message field or sender.
Focused tests observe RED against the prior runtime for both behaviors and GREEN
with the follow-up. Real-client taint and focus behavior remain unverified.

## Login gamepad interact-target follow-up (2026-12-13)

A real Forever zhCN client taint log (taintLog enabled by the player, read
only) shows one fresh-login chain. PLAYER_ENTERING_WORLD runs before
VARIABLES_LOADED; BGNext's PLAYER_ENTERING_WORLD batch-mail setup created
`MailFrameTab3` and raised `MailFrame.numTabs`. In VARIABLES_LOADED, Blizzard's
zhCN/zhTW mail localization callback read both inside `LocalizeFrames` (its
`pcall` does not clear taint), and the same handler then ran the deferred
gamepad action-bar setup, so `SetPreferredGamepadInteractTarget` was blocked.
Closures registered by that tainted setup made later target/interact refreshes
in the same session fail at the same line.

The batch-mail tab is now built on the first mailbox open. A MailFrame
`HookScript("OnShow")` registered at the existing lifecycle point creates it
once; tab id, text, click behavior, skins and the batch window are unchanged.
On zhCN/zhTW the new tab copies the first native tab's label anchor, which the
localization pass would previously have applied to it. No protocol, sending,
recipient, persistent field or data lifetime changes. Only the
`Core/Module/SendMail.lua` override hash is updated. A focused test observes
RED against the prior runtime (login raised the tab count) and GREEN after the
change. Real-client confirmation remains a game-validation item.
