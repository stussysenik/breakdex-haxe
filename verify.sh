#!/bin/sh
# Cumulative verify gate — additive only, gates are never removed.
# Each gate prints what it did NOT prove.
set -e
cd "$(dirname "$0")"

CONF_RES="-resource fixtures/moves.json@moves -resource fixtures/review_events.json@reviewEvents"
FSRS_RES="-resource fixtures/fsrs_steps.json@fsrsSteps"

echo "== gate 0: fixtures present =="
# The oracle's output is never fabricated. Say so plainly before the compiler
# says it in resource-loader terms.
for f in fixtures/moves.json fixtures/review_events.json fixtures/fsrs_steps.json; do
	if [ ! -s "$f" ]; then
		echo "gate 0 RED: missing or empty fixture '$f'." >&2
		echo "  Fixtures are generated from breakdex-flutter's codecs and committed." >&2
		echo "  Regenerate with tools/fixtures/generate.sh — never hand-author them." >&2
		exit 1
	fi
done
echo "gate 0 green (not proven: that the fixtures are CURRENT with the Flutter codecs — regeneration is explicit, never a verify step)"

echo "== gate 1: tri-target build =="
haxe build.hxml
echo "gate 1 green (builds only; runtime behavior is gates 2-3)"

echo "== gate 2: smoke byte parity across interp/js/cpp =="
haxe -cp src -main breakdex.Main --interp > bin/smoke.interp.txt
node bin/breakdex.js > bin/smoke.js.txt
./bin/cpp/Main > bin/smoke.cpp.txt
if ! diff -u bin/smoke.interp.txt bin/smoke.js.txt; then
	echo "gate 2 RED: interp and JS smoke outputs differ" >&2
	exit 1
fi
if ! diff -u bin/smoke.interp.txt bin/smoke.cpp.txt; then
	echo "gate 2 RED: interp and C++ smoke outputs differ" >&2
	exit 1
fi
echo "gate 2 green (C++ runtime parity now proven for the smoke; covers LearningState wire mapping only)"

echo "== gate 3: wire conformance vs committed Flutter fixtures, all three targets =="
haxe -cp src -main breakdex.Conformance $CONF_RES --interp > bin/conf.interp.txt
node bin/conformance.js > bin/conf.js.txt
./bin/cppconf/Conformance > bin/conf.cpp.txt
for t in interp js cpp; do
	if ! grep -q "^CONFORMANCE GREEN$" "bin/conf.$t.txt"; then
		echo "gate 3 RED: conformance failed on $t" >&2
		grep -n "^FAIL" -A 2 "bin/conf.$t.txt" >&2 || true
		exit 1
	fi
done
if ! diff -u bin/conf.interp.txt bin/conf.js.txt; then
	echo "gate 3 RED: interp and JS conformance outputs differ" >&2
	exit 1
fi
if ! diff -u bin/conf.interp.txt bin/conf.cpp.txt; then
	echo "gate 3 RED: interp and C++ conformance outputs differ" >&2
	exit 1
fi
echo "gate 3 green (not proven: combos/decks/notes codecs — not written yet; non-ASCII payloads; fsrsCards decode)"

echo "== gate 4: branded ids do not unify (expected compile error) =="
if haxe -cp src -cp tools/brandcheck -main BrandCheck --no-output >/dev/null 2>&1; then
	echo "gate 4 RED: tools/brandcheck/BrandCheck.hx compiled, but it MUST NOT." >&2
	echo "  An EntityId was accepted where a ClientOpId was required — the brands have collapsed." >&2
	exit 1
fi
echo "gate 4 green (proves EntityId/ClientOpId do not unify; not proven: the other brand pairs)"

echo "== gate 5: no encoder exists for server-derived state (D3) =="
# Clients push reviewEvents and pull fsrsCards. Pushing card state must be
# unrepresentable, not merely discouraged — so the set of modules owning an
# encoder is pinned. Adding one is a deliberate act that edits this list.
ACTUAL=$(grep -l "function encode" src/breakdex/schema/*.hx src/breakdex/domain/*.hx | xargs -n1 basename | sort | tr '\n' ' ')
EXPECTED="EnvelopeCodec.hx MoveCodec.hx ReviewEventCodec.hx "
if [ "$ACTUAL" != "$EXPECTED" ]; then
	echo "gate 5 RED: the set of encoders changed." >&2
	echo "  expected: $EXPECTED" >&2
	echo "  actual:   $ACTUAL" >&2
	echo "  If this is intentional, update EXPECTED in verify.sh — and if the new" >&2
	echo "  encoder is for fsrsCards, it violates D3 and must not exist." >&2
	exit 1
fi
echo "gate 5 green (now spans schema AND domain; not proven: that the three existing encoders only encode client-owned state — reviewed by hand)"

echo "== gate 6: spike frame byte parity across interp/js/cpp =="
# The frame the iOS host renders is a value, serialized through the same
# canonical emitter the wire schema is gated on. If it is not byte-stable
# across targets, "the same frame renders on iOS" is not a checkable claim.
haxe -cp src -main breakdex.ios.Spike --interp > bin/spike.interp.txt
node bin/spike.js > bin/spike.js.txt
./bin/cppspike/Spike > bin/spike.cpp.txt
if ! diff -u bin/spike.interp.txt bin/spike.js.txt; then
	echo "gate 6 RED: interp and JS spike frame outputs differ" >&2
	exit 1
fi
if ! diff -u bin/spike.interp.txt bin/spike.cpp.txt; then
	echo "gate 6 RED: interp and C++ spike frame outputs differ" >&2
	exit 1
fi
echo "gate 6 green (not proven: that anything DRAWS this frame — gate 7 builds the slice, verify_ios.sh runs it)"

echo "== gate 7: iOS simulator slice contains arm64 =="
# hxcpp 4.3.2's iphonesim toolchain emits only i386/x86_64 and has no
# HXCPP_ARM64 branch (D-V15). Every simulator on an Apple Silicon host is
# arm64, so without the @:buildXml in Spike.hx the archive cannot link into
# one. This gate is the regression guard on that one line.
if ! xcrun --sdk iphonesimulator --show-sdk-path >/dev/null 2>&1; then
	echo "gate 7 RED: no iPhoneSimulator SDK. Xcode is required to verify this repo." >&2
	echo "  This project targets iOS (M5/M6); the iOS gate is not optional." >&2
	exit 1
fi
haxe -cp src -main breakdex.ios.Spike -cpp bin/iossim \
	-D iphonesim -D HXCPP_M64 -D static_link -D NO_PRECOMPILED_HEADERS >/dev/null
IOS_LIB=bin/iossim/libSpike.iphonesim-64.a
if [ ! -f "$IOS_LIB" ]; then
	echo "gate 7 RED: expected archive '$IOS_LIB' was not produced." >&2
	exit 1
fi
if ! lipo -info "$IOS_LIB" | grep -q arm64; then
	echo "gate 7 RED: '$IOS_LIB' has no arm64 slice — it cannot link into a" >&2
	echo "  simulator on an Apple Silicon host. The @:buildXml arch flag in" >&2
	echo "  src/breakdex/ios/Spike.hx is missing or stopped taking effect." >&2
	lipo -info "$IOS_LIB" >&2
	exit 1
fi
echo "gate 7 green (proves the slice BUILDS; not proven: that it RUNS — see verify_ios.sh; not proven: Metal, device builds, signing)"

echo "== gate 8: FSRS oracle replay vs the fsrs 2.0.1 package, all three targets =="
haxe -cp src -main breakdex.FsrsConformance $FSRS_RES --interp > bin/fsrs.interp.txt
node bin/fsrsconf.js > bin/fsrs.js.txt
./bin/cppfsrs/FsrsConformance > bin/fsrs.cpp.txt
for t in interp js cpp; do
	if ! grep -q "^FSRS CONFORMANCE GREEN$" "bin/fsrs.$t.txt"; then
		echo "gate 8 RED: FSRS replay failed on $t" >&2
		grep -n "^FAIL" -A 1 "bin/fsrs.$t.txt" >&2 || true
		exit 1
	fi
done
if ! diff -u bin/fsrs.interp.txt bin/fsrs.js.txt; then
	echo "gate 8 RED: interp and JS FSRS outputs differ" >&2
	exit 1
fi
if ! diff -u bin/fsrs.interp.txt bin/fsrs.cpp.txt; then
	echo "gate 8 RED: interp and C++ FSRS outputs differ" >&2
	exit 1
fi
echo "gate 8 green (not proven: bit-exact agreement of stability/difficulty across targets — they are compared to a relative 1e-9, because Math.exp/Math.pow come from three different libm implementations; not proven: any FSRS parameter set other than the committed defaults, nor any step count other than Breakdex's one-and-one)"

echo "ALL GATES GREEN"
