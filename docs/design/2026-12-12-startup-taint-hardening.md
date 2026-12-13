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

Unchanged upstream popup definitions in Trade.lua, AuctionLog.lua and
ClearBiaoGe.lua remain startup writes. This patch does not claim to remove all
Blizzard-table writes: the popup work targets independently authored BGNext
modules plus the explicitly requested main-window and repeat-bid confirmations.
These upstream definitions remain a possible taint source for game validation.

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
