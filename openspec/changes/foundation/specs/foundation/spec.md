# Foundation

## ADDED Requirements

### Requirement: Tri-target build
The project SHALL compile the same `src/` tree with Haxe 4.3 to `--interp`,
JS (`bin/breakdex.js`), and C++ (`bin/cpp/`) from `build.hxml` entries, with
zero target-conditional code in this change outside a single line-output shim
(`breakdex.Out`) — JS has no `Sys`, so stdout is the one legitimate seam.

#### Scenario: All targets compile
- GIVEN a clean checkout with Haxe 4.3.x installed
- WHEN `./verify.sh` runs
- THEN the interp, JS, and C++ builds each exit 0

### Requirement: Byte-parity smoke gate
`verify.sh` SHALL run a smoke program on `--interp` and on the compiled JS
(via `node`) and fail unless both outputs are byte-identical, and SHALL print
what it did not prove (C++ runtime parity deferred until a C++ gate exists).

#### Scenario: Parity holds
- GIVEN the smoke program prints one line per `LearningState` constructor via
  its wire mapping
- WHEN `verify.sh` compares interp and JS outputs
- THEN they are byte-equal and the gate reports green

#### Scenario: Parity broken
- GIVEN a target-specific divergence in the smoke output
- WHEN `verify.sh` compares outputs
- THEN it exits non-zero naming the differing bytes

### Requirement: LearningState closed algebra
`breakdex.schema.LearningState` SHALL be a closed Haxe enum with exactly the
constructors `New`, `Learning`, `Mastery`; `toWire` SHALL map them
exhaustively to the wire strings `"NEW"`, `"learning"`, `"mastery"` (matching
breakdex-flutter's moves.learningState values), and `fromWire` SHALL return
`haxe.ds.Option<LearningState>` — `None` for any other string, no exceptions,
no null.

#### Scenario: Round-trip
- GIVEN each constructor of `LearningState`
- WHEN mapped `toWire` then `fromWire`
- THEN the original constructor is recovered as `Some(value)`

#### Scenario: Unknown wire string
- GIVEN the string `"expert"`
- WHEN passed to `fromWire`
- THEN the result is `None`
