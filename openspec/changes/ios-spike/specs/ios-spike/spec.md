# iOS spike

## ADDED Requirements

### Requirement: iOS simulator build produces an arm64 slice
The iOS build SHALL produce a static archive containing an `arm64` slice usable
by an iOS Simulator application on an Apple Silicon host, using only repo-local
configuration — no edit to the installed hxcpp, no file written outside this
repository, and no dependency on Lime or OpenFL. The arm64 flag SHALL be
supplied by `@:buildXml` on the iOS entry point so that it extends the
`iPhoneSim` compiler rather than replacing it, and precompiled headers SHALL be
disabled via `NO_PRECOMPILED_HEADERS` because clang refuses precompiled-header
output when more than one `-arch` is present.

#### Scenario: Archive carries arm64
- GIVEN a clean checkout with the installed hxcpp unmodified
- WHEN the iOS build line runs
- THEN `lipo -info` on the produced `.a` lists `arm64` among its architectures

#### Scenario: hxcpp install is untouched
- GIVEN the hxcpp installation directory before the build
- WHEN the iOS build line runs
- THEN no file under the hxcpp installation directory has been modified

### Requirement: Frame algebra is inert and canonically serializable
The spike SHALL express its drawing as a value — a `Frame` of integer geometry
holding only `DRect` and `DText` commands in painter's order, with no closures,
no floats, and no platform types — and SHALL serialize it through
`breakdex.canonical`, so the frame is diffable, replayable and byte-comparable
across targets exactly as wire records already are.

#### Scenario: Frame is a value, not a drawing call
- GIVEN the compiled spike module's public API
- WHEN searched for a function that draws
- THEN none exists; the module exposes only frame construction and serialization

#### Scenario: Cross-target frame parity
- GIVEN the spike frame serialized on `--interp`, on JS, and on C++
- WHEN the three outputs are compared
- THEN they are byte-identical

### Requirement: UIKit host renders the frame it was given
The host application SHALL obtain its frame by decoding the canonical bytes the
Haxe library emits — not by hardcoding geometry in Objective-C — such that
changing the frame in Haxe changes what appears on screen with no host edit,
and SHALL enter the Haxe runtime through hxcpp's static-link contract
(`hxRunLibrary`) rather than duplicating any logic.

#### Scenario: Host draws from decoded bytes
- GIVEN the spike frame edited in Haxe to add one rect
- WHEN the app is rebuilt and relaunched with no change to any file under `host/`
- THEN the rendered output contains the added rect

#### Scenario: Haxe runtime starts
- GIVEN the launched host application
- WHEN `hxRunLibrary` returns
- THEN it reports no error and the frame bytes have been logged

### Requirement: Simulator run is a separate, explicit gate
`verify.sh` SHALL gain a gate that proves the arm64 slice **builds** without
requiring a simulator, and SHALL state plainly that it does not prove the slice
*runs*. The run proof SHALL live in a separate explicit command
(`verify_ios.sh`) that boots and drives a simulator through flowdeck and fails
loudly when no simulator is available, rather than skipping silently.

#### Scenario: Cumulative gate stays runnable without a simulator
- GIVEN a machine with no booted simulator
- WHEN `./verify.sh` runs
- THEN every gate including the iOS build gate passes, and the iOS gate prints
  that the slice running is not proven

#### Scenario: Run gate refuses to fake a pass
- GIVEN no simulator runtime is installed
- WHEN `./verify_ios.sh` runs
- THEN it exits non-zero naming the missing simulator, and does not report green

#### Scenario: Bytes match on device-class target
- GIVEN the frame bytes logged by the app running on an arm64 simulator
- WHEN compared against the `--interp` serialization of the same frame
- THEN they are byte-identical
