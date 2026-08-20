# Tasks

## 1. Projection

- [ ] 1.1 `src/breakdex/domain/LearningProjection.hx` — `fromCard` and
      `changeFor`, one module (the M1 sub-type finding: no same-package
      sub-types without an explicit import).
      Verify: tri-target build gate stays green; the module contains no
      `Rating`, no clock, no random.

- [ ] 1.2 Prove the no-default-branch property is real rather than stylistic:
      add a fourth `CardState` constructor locally, observe the compile error
      naming `fromCard`, revert.
      Verify: the error names the unmatched constructor, not something
      unrelated (as gate 4's brand-check harness had to).

## 2. Manual override — blocked on D9

- [ ] 2.1 `src/breakdex/domain/ManualOverride.hx` — `cardFor(state, nowMs)`.
      Verify: `fromCard(cardFor(s, t)) == s` for `Learning` and `Mastery`;
      `None` for `New` and `Custom`; module reads no clock.
      **Blocked on the user promoting or rejecting D9** (does D3's
      no-client-card-writes law admit the manual override as an exception?).
      Not blocked on the *implementation* being correct — it is a pure value
      producer — but on whether this repo should own the backward map at all.
      If D9 is rejected, this task and the fixture's `manualOverride` rows
      drop and the change still lands 1.x + 3.x + 4.x complete.

## 3. Oracle fixture

- [ ] 3.1 Extend `tools/fixtures/` with a generator emitting
      `fixtures/learning_state.json`: `learningStateFromFsrsState` and
      `sync_service.dart`'s string-level `_learningStateFromFsrs` over
      `null, 0, 1, 2, 3, 47`, plus the manual-override table at one fixed
      timestamp. Run as `flutter test`, not `dart run` (M1 finding).
      Verify: second run byte-identical by sha256; the two oracle
      implementations agree on all six inputs (if they do not, that is an
      oracle bug and it stops this task).

- [ ] 3.2 Wire the fixture in as `-resource` in `build.hxml`.
      Verify: deleting the fixture is a compile error naming the file, and
      gate 0 catches it one step earlier.

## 4. Gate

- [ ] 4.1 `src/breakdex/LearningConformance.hx` replays the fixture; **gate 9**
      in `verify.sh` runs it on interp/JS/C++ and byte-diffs the three outputs.
      Verify: `./verify.sh` green; perturb the `1 || 3` fold to see red naming
      the diverging input; revert. Confirm gate 5 (encoder inventory) is
      unchanged and green.

- [ ] 4.2 Write the invariants the fixture cannot express: `changeFor` returns
      `None` on every state that already matches; `Custom("FLOW")` is
      overwritten to `Mastery`; the projection's codomain excludes `Custom`
      over every inhabited input.
      Verify: each fails when its rule is inverted.

## 5. Ledger

- [ ] 5.1 Record **D9** in `DOCS/DECISIONS.md` as `proposed` (D3 vs the manual
      override), and the proposed widening of **D8** from randomness to ambient
      inputs generally. Record **D-V18** in `DOCS/VALORIC-DELTAS.md`: a closed
      algebra's escape hatch is only as strong as the narrowest total function
      over it — `Custom` survives every M1 codec and dies at the first
      projection, and the substrate cannot see that from the type alone.
      Verify: all three recorded; D9 left unpromoted for the user.

## 6. Follow-ups surfaced by this change (not in scope, not started)

- [ ] 6.1 The reconcile *loop* — `changeFor` applied across every move, writing
      where it returns `Some`. Needs the store (M2 part 3). Note that the
      oracle's version runs on sync and can therefore overwrite a
      just-set manual state if the card row lost the race; whether our fold
      has the same hazard is a question for that change, not this one.
- [ ] 6.2 `reps` and `lapses` (deferred here from `domain-fsrs` 6.3, and still
      deferred): the manual override's table sets `reps` to 0 or 1 and
      `lapses` to 0, and this port drops both because `FsrsCard` does not carry
      them. They feed statistics, not scheduling. Whoever adds them must
      revisit `cardFor`.
- [ ] 6.3 The oracle's picker sheet cannot assign a custom state at all
      (`state_picker_sheet.dart:111-127` returns `LearningState.mastery` for
      every custom entry), so custom states are read-only labels and filters in
      the shipping app. Our `Custom` constructor is therefore currently
      reachable only from wire data written by some other client. If Breakdex
      ever means to make custom states first-class, that is a product decision
      with a real design question behind it — what should a review *do* to a
      move the user has pinned to a custom state? — and it should be answered
      before the write path exists, not after.
- [ ] 6.4 Labels and colours (`New`/`Practicing`/`Strong`,
      `LearningStateColors`) are display values and belong to the Face Law
      (D6, M3), together with the custom states' persisted labels.
