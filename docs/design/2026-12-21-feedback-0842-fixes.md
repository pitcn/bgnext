# Feedback 0.8.42 repair scope

This maintenance change implements the explicitly requested local repair scope:
Forever own-character ordering, non-overlapping union-hover previews and safe
batch-mail completion. It introduces no feature, protocol or release claim.

The ordering family allowlist gains Forever only. Existing snapshot sanitization,
full-name identities, rank storage, reset and unverified-family exclusions stay
in force. Review of OwnCharacters/RoleOverview modules found no additional missing
Forever family in an enabled-family allowlist.

Both themes share RoleOverviewEntry placement. Convert host rectangles from their
effective scale into UIParent units. Prefer above for footer/broker or below for
minimap, flip when needed, then try horizontal space. If no side fits, reduce the
preview to fit one side. Never rely on screen clamping to avoid the trigger.
Give pointer transitions between the source and preview a 0.2-second grace period;
maintenance accepts either hover, but hidden hosts invalidate the preview. Pin,
disable and source/main-window hide retain their cancellation behavior.

Mail remains behind the existing recipient/amount UI and batch confirmation.
Remove all social side effects. Keep exactly one frozen pending request, prefer
native result events and accept legacy info text only when native registration
is unavailable. Failure, timeout, hiding, mailbox/world leave or a thrown send
call stop without retry and keep a session lock. The owner sees a translated
reason and must reconcile before reload. Native events have no request ID, so
late events after cancellation are rejected by the session lock. An unrelated
pending UI error conservatively stops the batch. No payload/recipient change,
automatic external export, retained body or other-player profile is added.

The verified BGLite 2.4.2 baseline and its existing SendMail override are the only
upstream code involved. No historical BiaoGe/third-party addon implementation or
data is used. Only the already listed SendMail and locale overrides change hashes.
Current-settlement storage/lifecycle, auction gates and mixed-group protocol are
untouched. This corrective send-path change still requires game/platform review
before any release; automated simulation does not establish client support.

Regression coverage drives the actual sorting settings model, preview frame
callbacks and the actual batch-queue block with synthetic frames/events. Tests
cover nonfriends, single flight, duplicate result channels, success advance,
failure/timeout/close/world-leave interruption, late success and restart rejection,
plus legacy event fallback. Real-client checks remain outstanding.

Release decision (2026-12-21 19:55 CT): owner-waived pre-release game acceptance after disclosure of needs_game_validation; release 0.8.42 approved with automated gates required and in-game validation still outstanding. This is not a game-test PASS.
