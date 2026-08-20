# Tasks

## 1. Toolchain

- [x] 1.1 Establish that hxcpp can emit an arm64 iOS-simulator slice using only
      repo-local configuration; record the recipe.
      Verify: `lipo -info` on the produced archive lists `arm64`.
      Done during proposal authoring, empirically, against hxcpp 4.3.2 (the
      current release — `haxelib info hxcpp` shows no newer version). Three
      findings: (a) `toolchain/iphonesim-toolchain.xml` emits only
      `-arch i386` / `-arch x86_64` and has **no** `HXCPP_ARM64` branch, unlike
      `iphoneos-` and `watchsimulator-toolchain.xml`; (b) clang accepts two
      `-arch` flags for a `-c` compile and yields a universal object, so
      *appending* arm64 suffices and nothing needs removing; (c) hxcpp's
      `case "compiler": mCompiler = createCompiler(el, mCompiler)` **extends**
      the current compiler, so `@:buildXml` adds the flag without discarding
      the sysroot or version-min. Precompiled headers must be off
      (`-D NO_PRECOMPILED_HEADERS`, hxcpp's own `unless=` switch) because clang
      refuses PCH output with multiple architectures. Proven recipe:
      `haxe -cp src -main <M> -cpp bin/iossim -D iphonesim -D HXCPP_M64
      -D static_link -D NO_PRECOMPILED_HEADERS` with
      `@:buildXml('<compiler id="iPhoneSim"><flag value="-arch"/><flag
      value="arm64"/></compiler>')` on `<M>`. Result: fat archive,
      `x86_64 arm64`. **Not proven:** that the arm64 slice *runs* — only that
      it compiles and links as a slice. That is task 3.2.

- [x] 1.2 Record the hxcpp gap in DOCS/VALORIC-DELTAS.md as a Track-B delta:
      Valoric hits this identically on any iOS target, and the fix belongs
      upstream in hxcpp, not in either repo.
      Verify: delta entry present with the reproduction and the workaround.
      Done — **D-V15**, with the three properties a naive fix breaks on
      (compiler elements extend rather than replace; two `-arch` flags yield a
      universal object so the x86_64 need not be removed; PCH must be off) and
      the one-line upstream fix.

## 2. Haxe side

- [x] 2.1 `src/breakdex/ios/Frame.hx` — `DrawCmd` enum (`DRect`, `DText`,
      integer geometry only) and `Frame` with a `ser` through
      `breakdex.canonical`. No floats, no closures, no platform types.
      Verify: compiles on interp/JS/C++; serialization is byte-identical
      across the three (new smoke line, compared like gate 2).
      Done as **gate 6**. One deviation from the proposal: `fill` is a literal
      `#rrggbb` carried *in the command*, not a colour resolved host-side as the
      proposal first sketched. Carrying it in the frame is what makes the spec's
      "changing the frame in Haxe changes the screen with no host edit" true;
      keeping it a hex literal rather than a role name is what keeps this module
      from quietly becoming the origin of the Face Law (M3, D6).
- [x] 2.2 `src/breakdex/ios/Spike.hx` — the `@:buildXml` entry point; builds one
      hardcoded frame and prints its canonical bytes.
      Verify: `--interp` run prints stable bytes; second run diff-clean.
      Done; bytes are identical on interp, JS and C++ (gate 6).

## 3. Host & gates

- [ ] 3.1 `host/ios/` — UIKit app target linking the fat archive: `main` calls
      `hxRunLibrary()` per hxcpp's static-link contract, a `UIView` decodes the
      frame's canonical bytes and draws them in `drawRect:` (colours come from
      the frame; the host is dumb).
      Verify: app builds via flowdeck for an arm64 simulator destination.
      **Next burst starts here.** Everything below the host is green.
- [ ] 3.2 `verify_ios.sh` — boot a simulator via flowdeck, install, launch,
      capture the frame bytes from the log, byte-compare against `--interp`.
      Fails loudly when no simulator runtime exists; never skips silently.
      Verify: green run on a booted simulator; with the runtime absent it exits
      non-zero naming what is missing.
- [x] 3.3 `verify.sh` gate — run the iOS build line and assert `lipo -info`
      lists `arm64`. No simulator required. Prints that it does **not** prove
      the slice runs (that is `verify_ios.sh`), and does not prove Metal.
      Verify: `./verify.sh` green on a machine with no booted simulator;
      breaking the `@:buildXml` flag turns the gate red (red/green proven).
      Done as **gate 7** (gate 6 is 2.1's frame parity, which did not exist when
      this task was written). Red/green proven both ways: with the `@:buildXml`
      line disabled the archive is `Non-fat ... x86_64` and the gate goes red
      naming the exact line; restored, `./verify.sh` exits 0 with all eight
      gates green. Gate 7 exits red rather than skipping when no
      iPhoneSimulator SDK is present — this project targets iOS, so the iOS
      gate is not optional.

## 4. Follow-ups surfaced by this change (not in scope, not started)

- [ ] 4.1 Metal DrawCmd backend (D4, M5 proper). The spike's CoreGraphics
      `drawRect:` is a proof surface and must not be extended into one — the
      rendering-API risk is untouched by this change.
- [ ] 4.2 Device (`iphoneos`) build and code signing. The device toolchain
      already has arm64, so the 1.1 workaround is simulator-only; the device
      path is unproven for a different reason (signing, not architecture).
- [ ] 4.3 The fat archive carries a dead x86_64 slice, because the toolchain's
      `-arch x86_64` cannot be removed repo-locally — only added to. Harmless
      but wasteful; an upstream hxcpp fix (1.2) removes the need.
