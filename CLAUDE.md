# Breakdex-Haxe — Repo Law

Read `DOCS/BREAKDEX-HAXE.md` (source of truth) before authoring anything.
`DOCS/DECISIONS.md` tracks decisions; only the user promotes to `agreed`.
`DOCS/VALORIC-DELTAS.md` is the Track-B ledger fed back to `~/Desktop/valoric`.

- Language: Haxe 4.3 everywhere. Closed algebra, option over sentinel,
  exhaustive matching, canonical byte-stable JSON, event-sourced mutation.
- Work flows through OpenSpec (`openspec/changes/<name>/`): proposal → specs
  (delta format, SHALL on the first requirement line) → tasks. Validate with
  `openspec validate <change> --strict`. One subsystem per change.
- Sibling repos: `~/Desktop/breakdex-flutter` (reference implementation, wire
  oracle — never modified by work here), `~/Desktop/valoric` (substrate —
  changes there go through its own openspec, not this repo's).
- Verification: `./verify.sh` is cumulative and additive-only; no success
  claim without a green run. Never commit or stage — the user reviews and
  commits manually.
