/// FSRS golden-fixture generator (domain-fsrs change, task 3.1).
///
/// A *generator*, not a gate — `./verify.sh` never runs it, it replays the
/// committed `fixtures/fsrs_steps.json`. Run it explicitly via
/// `tools/fixtures/generate.sh`.
///
/// It drives the real `fsrs` 2.0.1 package (the same version and the same
/// `FsrsSettings.defaults` that `breakdex-flutter`'s `FsrsService` constructs
/// its scheduler with) so every expected value below is oracle output. Nothing
/// here is hand-computed.
///
/// Two runs are recorded per step:
///
///   * `expected` — the scheduler with `enableFuzzing: false`, giving the
///     unfuzzed card the Haxe `Scheduler.schedule` must reproduce.
///   * `fuzzedDueMs` — the same scheduler with fuzzing on and a stub `Random`
///     returning a fixed `nextDouble`, once per roll in [kRolls]. This pins the
///     fuzz window's bounds from the oracle rather than re-deriving them here.
///
/// Every input is a fixed constant, so a second run is byte-identical.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:breakdex/core/models/fsrs_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fsrs/fsrs.dart' as fsrs;

/// A `Random` that always returns the same draw, so a fuzzed schedule is
/// reproducible. Only `nextDouble` is reached by `_getFuzzedInterval`.
class _FixedRandom implements math.Random {
  final double value;

  const _FixedRandom(this.value);

  @override
  double nextDouble() => value;

  @override
  int nextInt(final int max) => 0;

  @override
  bool nextBool() => false;
}

/// Rolls chosen to pin both ends of the window: the low bound, the middle, and
/// — because the upstream rounds rather than floors — one day past the high
/// bound.
const List<double> kRolls = <double>[0.0, 0.5, 0.9999];

/// Reals are emitted as decimal *strings*, never as JSON numbers.
///
/// `breakdex.canonical` refuses floats (D7) — it has no deterministic real
/// form and this change deliberately does not add one, since nothing here
/// crosses the wire. Dart's `double.toString()` is shortest-round-trip and
/// `Std.parseFloat` is correctly rounded on all three Haxe targets, so the
/// string is lossless in both directions. It is the same device the oracle
/// already uses for `videoFileSize`.
String real(final double? v) => v == null ? '' : v.toString();

const int kMinuteMs = 60000;
const int kDayMs = 86400000;

/// A fixed instant with no relation to the wall clock.
const int kT0 = 1700000000000;

/// One review: the rating given and when.
class Step {
  final fsrs.Rating rating;
  final int atMs;
  final String covers;

  const Step(this.rating, this.atMs, this.covers);
}

/// The review script. Chosen to walk every transition the scheduler has, given
/// Breakdex's single 10-minute learning step and single 10-minute relearning
/// step.
final List<Step> kScript = <Step>[
  Step(fsrs.Rating.again, kT0, 'first review of a card with no memory'),
  Step(fsrs.Rating.hard, kT0 + 15 * kMinuteMs, 'same-day short-term stability, Learning step 0 stays'),
  Step(fsrs.Rating.good, kT0 + 2 * kDayMs, 'Learning -> Review graduation on the last step'),
  Step(fsrs.Rating.good, kT0 + 5 * kDayMs, 'Review long-term recall stability'),
  Step(fsrs.Rating.again, kT0 + 40 * kDayMs, 'Review -> Relearning lapse'),
  Step(fsrs.Rating.again, kT0 + 40 * kDayMs + 5 * kMinuteMs, 'same-day Relearning step reset'),
  Step(fsrs.Rating.good, kT0 + 42 * kDayMs, 'Relearning -> Review recovery'),
  Step(fsrs.Rating.easy, kT0 + 100 * kDayMs, 'Review easy bonus'),
  Step(fsrs.Rating.hard, kT0 + 100 * kDayMs + 3600000, 'same-day Review hard penalty'),
];

fsrs.Scheduler _scheduler({required final bool fuzzing, final math.Random? random}) {
  const s = FsrsSettings.defaults;
  final base = fsrs.Scheduler(
    desiredRetention: s.desiredRetention,
    learningSteps: s.learningSteps,
    relearningSteps: s.relearningSteps,
    maximumInterval: s.maximumInterval,
    enableFuzzing: fuzzing,
  );
  if (random == null) return base;
  return fsrs.Scheduler.customRandom(
    random,
    desiredRetention: s.desiredRetention,
    learningSteps: s.learningSteps,
    relearningSteps: s.relearningSteps,
    maximumInterval: s.maximumInterval,
    enableFuzzing: fuzzing,
  );
}

/// A never-reviewed card, exactly as `FsrsService._dbToFsrs` builds one from a
/// `fsrsState == 0` row: Learning, step 0, no stability, no difficulty.
fsrs.Card _freshCard() => fsrs.Card(
  cardId: 1,
  state: fsrs.State.learning,
  step: 0,
  due: DateTime.fromMillisecondsSinceEpoch(kT0, isUtc: true),
);

void main() {
  test('generate fsrs_steps.json', () {
    final unfuzzed = _scheduler(fuzzing: false);
    var card = _freshCard();

    final steps = <Map<String, Object?>>[];

    for (final step in kScript) {
      final at = DateTime.fromMillisecondsSinceEpoch(step.atMs, isUtc: true);

      // The card the Haxe port must reproduce.
      final result = unfuzzed.reviewCard(card, step.rating, reviewDateTime: at).card;

      // The same review, fuzzed, once per fixed roll. Run from the *same* input
      // card so the rolls are independent of each other.
      final fuzzedDueMs = <int>[
        for (final roll in kRolls)
          _scheduler(fuzzing: true, random: _FixedRandom(roll))
              .reviewCard(card, step.rating, reviewDateTime: at)
              .card
              .due
              .millisecondsSinceEpoch,
      ];

      steps.add(<String, Object?>{
        'covers': step.covers,
        'rating': step.rating.value - 1, // breakdex.schema.Rating's wire index
        'reviewAtMs': step.atMs,
        'state': result.state.value,
        'step': result.step,
        'stability': real(result.stability),
        'difficulty': real(result.difficulty),
        'dueMs': result.due.millisecondsSinceEpoch,
        'fuzzedDueMs': fuzzedDueMs,
      });

      card = result;
    }

    const settings = FsrsSettings.defaults;
    final doc = <String, Object?>{
      'note': 'Generated by tools/fixtures/test/generate_fsrs_test.dart from '
          'fsrs 2.0.1 with FsrsSettings.defaults. Do not hand-edit.',
      'config': <String, Object?>{
        'desiredRetention': real(settings.desiredRetention),
        'learningStepsMs': settings.learningSteps.map((final d) => d.inMilliseconds).toList(),
        'relearningStepsMs': settings.relearningSteps.map((final d) => d.inMilliseconds).toList(),
        'maximumIntervalDays': settings.maximumInterval,
        'parameters': fsrs.defaultParameters.map(real).toList(),
      },
      'rolls': kRolls.map(real).toList(),
      'startDueMs': kT0,
      'steps': steps,
    };

    File('../../fixtures/fsrs_steps.json')
        .writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(doc)}\n');
  });
}
