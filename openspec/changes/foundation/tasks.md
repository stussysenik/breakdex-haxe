# Tasks

## 1. Scaffold

- [x] 1.1 Create `build.hxml` (interp/JS/C++ sections), `.gitignore` (`bin/`),
      `src/breakdex/Main.hx` printing the smoke lines.
      Verify: `haxe build.hxml` (each section) exits 0.
- [x] 1.2 Create `src/breakdex/schema/LearningState.hx` (enum + toWire +
      fromWire returning Option, exhaustive switch only).
      Verify: interp smoke run prints three round-tripped lines and one
      `None` probe for `"expert"`.

## 2. Gate

- [x] 2.1 Create `verify.sh`: builds all three targets, runs smoke on interp
      and node, diffs outputs byte-wise, prints unproven items (C++ runtime
      parity), exits non-zero on any failure.
      Verify: `./verify.sh` green; then deliberately break `toWire` on one
      target-conditional line, observe red, revert.
