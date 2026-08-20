package breakdex.domain;

import breakdex.schema.Rating;
import breakdex.schema.Rating.Ratings;
import haxe.Int64;
import haxe.ds.Option;

/**
	FSRS 2.0 scheduling, ported branch for branch from `fsrs` 2.0.1's
	`Scheduler.reviewCard` (`~/.pub-cache/hosted/pub.dev/fsrs-2.0.1/lib/fsrs.dart`).

	Total and pure: it reads no clock, draws no random number, touches no
	global, and throws on no inhabited input. What the oracle does with a
	`math.Random` it owns, this returns as a `FuzzWindow` for the caller to
	resolve (D8) — see `Fuzz`.

	Three deliberate divergences from the oracle, all of them totality repairs
	rather than behavior changes:

	1. The oracle asserts `card.step!` in six places, valid only because a
	   Review card never reaches them. Here the step rides on `CardState`, so
	   those assertions have no code to live in.
	2. The oracle asserts `card.stability!` / `card.difficulty!` on the Review
	   and Relearning paths, which throws on a card that has state but no
	   memory. Here a `None` memory initializes in *every* state, not just
	   Learning — identical behavior wherever the oracle is defined, defined
	   behavior where the oracle throws.
	3. Interval arithmetic is integer ms rather than Dart `Duration`. The two
	   agree exactly for whole-second steps, which is what `FsrsSettings`
	   persists (`Scheduler.toMap` writes `inSeconds`); a sub-second step would
	   be the one place they could part.
**/
class Scheduler {
	/**
		Retrievability: the predicted probability of recall right now.

		`R(t) = (1 + factor * t / S) ^ decay`, with `t` a *whole* number of
		elapsed days — the oracle reads `Duration.inDays`, which truncates, so
		retrievability steps down once a day rather than continuously.
	**/
	public static function retrievability(cfg:SchedulerConfig, card:FsrsCard, atMs:Int64):Float {
		return switch [card.lastReviewMs, card.memory] {
			case [Some(last), Some(mem)]: retrievabilityOf(cfg, mem.stability, elapsedDays(last, atMs));
			case _: 0.0;
		}
	}

	/**
		Review `card` with `rating` at `reviewAtMs`, returning the post-review
		card and its fuzz window.
	**/
	public static function schedule(cfg:SchedulerConfig, card:FsrsCard, rating:Rating, reviewAtMs:Int64):Scheduled {
		final decay = -cfg.parameters[20];
		final factor = Math.pow(0.9, 1 / decay) - 1;

		// `null` in the oracle: no previous review, so no same-day shortcut.
		final sameDay = switch card.lastReviewMs {
			case Some(last): elapsedDaysSigned(last, reviewAtMs) < 1;
			case None: false;
		};

		final mem = switch card.memory {
			case None: new Memory(initialStability(cfg, rating), initialDifficulty(cfg, rating));
			case Some(m):
				if (sameDay) {
					// Same-day re-review: stability moves by the short-term
					// formula, which needs no retrievability.
					new Memory(shortTermStability(cfg, m.stability, rating), nextDifficulty(cfg, m.difficulty, rating));
				} else {
					final r = switch card.lastReviewMs {
						case Some(last): retrievabilityOf(cfg, m.stability, elapsedDays(last, reviewAtMs));
						case None: 0.0;
					};
					new Memory(nextStability(cfg, m.difficulty, m.stability, r, rating), nextDifficulty(cfg, m.difficulty, rating));
				}
		}

		// The oracle's Review path updates difficulty for every rating but only
		// takes the short-term stability branch — it never skips the difficulty
		// update the way the Learning path's "first review" branch does. The
		// `mem` above already matches that: initialization only happens when
		// there was no memory at all.

		final steps = switch card.state {
			case Relearning(_): cfg.relearningStepsMs;
			case _: cfg.learningStepsMs;
		};

		// Interval, in one of the two shapes the algorithm produces: a whole
		// number of days (always paired with the Review state, always fuzzable)
		// or a step in ms (never fuzzable).
		var nextState:CardState = Review;
		var intervalMs:Int64 = Int64.ofInt(0);
		var days = -1;

		function graduate() {
			nextState = Review;
			days = nextInterval(cfg, mem.stability, decay, factor);
		}

		switch card.state {
			case Review:
				switch rating {
					case Again if (cfg.relearningStepsMs.length > 0):
						nextState = Relearning(0);
						intervalMs = cfg.relearningStepsMs[0];
					case _:
						graduate();
				}

			case Learning(step) | Relearning(step):
				final relearning = switch card.state {
					case Relearning(_): true;
					case _: false;
				};
				function stepState(n:Int):CardState
					return relearning ? Relearning(n) : Learning(n);

				// Guards the case where the card was scheduled by a config with
				// more steps than the current one has.
				final overrun = step >= steps.length && rating != Again;

				if (steps.length == 0 || overrun) {
					graduate();
				} else {
					switch rating {
						case Again:
							nextState = stepState(0);
							intervalMs = steps[0];

						case Hard:
							nextState = stepState(step);
							intervalMs = if (step == 0 && steps.length == 1) {
								// Dart's `Duration * 1.5`, exact for whole-second steps.
								Int64.div(steps[0] * 3 + 1, 2);
							} else if (step == 0) {
								// Dart's `~/ 2`: truncating integer division.
								Int64.div(steps[0] + steps[1], 2);
							} else {
								steps[step];
							}

						case Good:
							if (step + 1 == steps.length) {
								graduate();
							} else {
								nextState = stepState(step + 1);
								intervalMs = steps[step + 1];
							}

						case Easy:
							graduate();
					}
				}
		}

		if (days >= 0)
			intervalMs = Int64.ofInt(days) * Int64.ofInt(SchedulerConfig.DAY_MS);

		final fuzz:FuzzWindow = days >= 0 ? Fuzz.window(days, cfg.maximumIntervalDays) : NoFuzz;

		return new Scheduled(new FsrsCard(nextState, Some(mem), reviewAtMs + intervalMs, Some(reviewAtMs)), fuzz);
	}

	// -------------------------------------------------------------------------
	// The formulas. Each is one oracle private method; the names match.
	// -------------------------------------------------------------------------

	static function retrievabilityOf(cfg:SchedulerConfig, stability:Float, elapsed:Float):Float {
		final decay = -cfg.parameters[20];
		final factor = Math.pow(0.9, 1 / decay) - 1;
		return Math.pow(1 + factor * elapsed / stability, decay);
	}

	static inline function clampStability(s:Float):Float {
		return s > STABILITY_MIN ? s : STABILITY_MIN;
	}

	static inline function clampDifficulty(d:Float):Float {
		return d < MIN_DIFFICULTY ? MIN_DIFFICULTY : (d > MAX_DIFFICULTY ? MAX_DIFFICULTY : d);
	}

	static function initialStability(cfg:SchedulerConfig, rating:Rating):Float {
		return clampStability(cfg.parameters[Ratings.toWire(rating)]);
	}

	static function initialDifficulty(cfg:SchedulerConfig, rating:Rating):Float {
		return clampDifficulty(cfg.parameters[4] - Math.exp(cfg.parameters[5] * Ratings.toWire(rating)) + 1);
	}

	/**
		Days until the card is due, from stability. Whole days, at least one,
		never past the configured maximum.

		The `>= maximumIntervalDays` early return is not in the oracle, which
		rounds first and clamps after: on a 32-bit `Int` target that rounding
		can overflow before the clamp ever runs.
	**/
	static function nextInterval(cfg:SchedulerConfig, stability:Float, decay:Float, factor:Float):Int {
		final x = (stability / factor) * (Math.pow(cfg.desiredRetention, 1 / decay) - 1);
		if (!(x > 1.0))
			return 1; // also catches NaN
		if (x >= cfg.maximumIntervalDays)
			return cfg.maximumIntervalDays;
		return Math.round(x);
	}

	static function shortTermStability(cfg:SchedulerConfig, stability:Float, rating:Rating):Float {
		var increase = Math.exp(cfg.parameters[17] * (Ratings.toWire(rating) - 2 + cfg.parameters[18])) * Math.pow(stability, -cfg.parameters[19]);
		switch rating {
			case Good | Easy:
				if (increase < 1.0)
					increase = 1.0;
			case _:
		}
		return clampStability(stability * increase);
	}

	static function nextDifficulty(cfg:SchedulerConfig, difficulty:Float, rating:Rating):Float {
		final arg1 = initialDifficulty(cfg, Easy);
		final deltaDifficulty = -(cfg.parameters[6] * (Ratings.toWire(rating) - 2));
		final arg2 = difficulty + (10.0 - difficulty) * deltaDifficulty / 9.0; // linear damping
		final reverted = cfg.parameters[7] * arg1 + (1 - cfg.parameters[7]) * arg2; // mean reversion
		return clampDifficulty(reverted);
	}

	static function nextStability(cfg:SchedulerConfig, difficulty:Float, stability:Float, r:Float, rating:Rating):Float {
		final next = switch rating {
			case Again: nextForgetStability(cfg, difficulty, stability, r);
			case _: nextRecallStability(cfg, difficulty, stability, r, rating);
		};
		return clampStability(next);
	}

	static function nextForgetStability(cfg:SchedulerConfig, difficulty:Float, stability:Float, r:Float):Float {
		final longTerm = cfg.parameters[11] * Math.pow(difficulty, -cfg.parameters[12]) * (Math.pow(stability + 1, cfg.parameters[13]) - 1) * Math.exp((1 - r) * cfg.parameters[14]);
		final shortTerm = stability / Math.exp(cfg.parameters[17] * cfg.parameters[18]);
		return longTerm < shortTerm ? longTerm : shortTerm;
	}

	static function nextRecallStability(cfg:SchedulerConfig, difficulty:Float, stability:Float, r:Float, rating:Rating):Float {
		final hardPenalty = rating == Hard ? cfg.parameters[15] : 1.0;
		final easyBonus = rating == Easy ? cfg.parameters[16] : 1.0;
		return stability * (1
			+ Math.exp(cfg.parameters[8]) * (11 - difficulty) * Math.pow(stability, -cfg.parameters[9]) * (Math.exp((1 - r) * cfg.parameters[10]) - 1) * hardPenalty
			* easyBonus);
	}

	// -------------------------------------------------------------------------
	// Time
	// -------------------------------------------------------------------------

	/** Elapsed whole days, floored at zero — the oracle's `max(0, .inDays)`. */
	static function elapsedDays(fromMs:Int64, toMs:Int64):Float {
		final d = elapsedDaysSigned(fromMs, toMs);
		return d < 0 ? 0.0 : d;
	}

	/**
		Elapsed whole days, signed, truncated toward zero — matching Dart's
		`Duration.inDays`. `Int64.div` truncates toward zero too, so a negative
		span behaves identically.
	**/
	static function elapsedDaysSigned(fromMs:Int64, toMs:Int64):Float {
		return int64ToFloat(Int64.div(toMs - fromMs, Int64.ofInt(SchedulerConfig.DAY_MS)));
	}

	/**
		`Int64` has no float conversion in the standard library. Day counts are
		far inside the exactly-representable range, so the reassembly is exact
		for every input this sees.
	**/
	static function int64ToFloat(v:Int64):Float {
		final low:Float = v.low < 0 ? v.low + 4294967296.0 : v.low;
		return v.high * 4294967296.0 + low;
	}

	static inline final STABILITY_MIN = 0.001;
	static inline final MIN_DIFFICULTY = 1.0;
	static inline final MAX_DIFFICULTY = 10.0;
}
