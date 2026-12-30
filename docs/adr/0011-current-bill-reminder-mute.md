# ADR-0011: Current-bill reminder mute

- Status: Accepted for 0.8.46 release preparation. Publication and in-game validation remain pending.
- Date: 2026-12-28

## Decision

Store only `resetPromptMuted = true` on the existing current bill, beside the
existing `resetPromptKeptAt` and single `raidRoster`. This is an explicit exception
to CONTEXT.md's default BGNext namespace rule, since the choice belongs to that
bill and must be deleted with it. An absent/invalid value means reminders enabled.
There is no global or permanent disable, second stored roster or team identifier.

The explicit mute choice accepts the current roster and answer time using the
same keep operation. Suppression requires a comparable same-realm roster with
overlap at least 0.6 and a valid answer less than seven days old. Different or
unknown roster evidence, invalid/future answer time, or expiry removes the mute
on the next qualification check. A detected overlap below 0.6 restores the prompt.
Any explicit bill-row clear removes mute; whole-table clear additionally removes
the existing answer/accounting times and roster. Existing settlement retention
and deletion rules are unchanged. No archive or player profile is introduced.

Boss kills still replace the settlement roster. For the active bill only, the
prompt keeps an in-memory reference to the accepted roster across replacements.
This lets the next stable sample detect cumulative turnover even after a kill
in combat. Clearing or revoking the mute releases the reference. A different
bill's boss refresh or a reload drops it too. After reload the sole saved
roster is the comparison point. No membership history is persisted.

An old nonempty bill without any usable accounting/roster/answer timestamp prompts
after the existing stable-roster qualification. Keep records the actual answer
time and current roster, then normal strict six-hour / below-0.6 rules resume.
No filesystem timestamp, historical record or inferred age is consulted.

The addon-owned frame supplies four explicit choices on all clients, preserving
partial clear, keep, whole clear and safe close behavior. Mute is a separate row
with measured localized width and visible scope/expiry wording.
Retrying without a current roster repeats the existing stable sample checks.
Answers must still refer to the same bill object, even for identical contents.

## Evidence and limits

The implementation is original work within existing BGNext modules and reviewed
BGLite overrides. No historical BiaoGe/Miaoying code, third-party asset, new
communication, automatic transaction or external transmission is introduced.
The upstream snapshot and its manifest remain immutable; only individually
reviewed existing override entries are updated. Automated Lua synthetic-state
tests cover qualification, answers, reload, clearing and environment cancellation.
Actual client event ordering, layout and mixed-group behavior remain unverified.
