#!/bin/sh
# Regenerate golden fixtures from the breakdex-flutter codecs (the wire oracle).
#
# EXPLICIT ONLY. ./verify.sh never calls this — it replays the committed
# fixtures. Run this when the Flutter codecs change, then review the diff
# under fixtures/ before committing it.
set -e
cd "$(dirname "$0")"

ORACLE="../../../breakdex-flutter"

if [ ! -d "$ORACLE" ]; then
	echo "FATAL: wire oracle absent at $ORACLE" >&2
	echo "Fixtures are oracle output and are never fabricated. Nothing written." >&2
	exit 1
fi

if ! command -v flutter >/dev/null 2>&1; then
	echo "FATAL: flutter not on PATH; cannot drive the oracle codecs." >&2
	exit 1
fi

echo "== resolving deps against read-only oracle: $ORACLE =="
flutter pub get

echo "== driving the Flutter codecs =="
flutter test test/generate_fixtures_test.dart

echo "== driving the fsrs scheduler =="
flutter test test/generate_fsrs_test.dart

echo "fixtures regenerated — review 'git diff fixtures/' before committing"
