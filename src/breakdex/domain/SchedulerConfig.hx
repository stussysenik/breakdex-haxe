package breakdex.domain;

import haxe.Int64;

/**
	The scheduler's tuning: FSRS-5's 21 model weights plus the four knobs
	Breakdex exposes to the user.

	`enableFuzzing` is deliberately *not* here. The oracle keeps it on the
	scheduler, which is what drags a random source into the algorithm; here
	fuzzing is a decision the caller makes when it applies the window (D8), so
	the config carries only values the pure math reads.

	Steps are ms rather than a duration type: they are compared against and
	added to ms timestamps, and `Int64` is the only integer that holds them on
	every target.
**/
class SchedulerConfig {
	public final parameters:Array<Float>;
	public final desiredRetention:Float;
	public final learningStepsMs:Array<Int64>;
	public final relearningStepsMs:Array<Int64>;
	public final maximumIntervalDays:Int;

	public function new(parameters:Array<Float>, desiredRetention:Float, learningStepsMs:Array<Int64>, relearningStepsMs:Array<Int64>,
			maximumIntervalDays:Int) {
		this.parameters = parameters;
		this.desiredRetention = desiredRetention;
		this.learningStepsMs = learningStepsMs;
		this.relearningStepsMs = relearningStepsMs;
		this.maximumIntervalDays = maximumIntervalDays;
	}

	/** One minute, in ms — the unit the step defaults are written in. */
	public static inline final MINUTE_MS = 60000;

	/** One day, in ms. Intervals in the Review state are whole days. */
	public static inline final DAY_MS = 86400000;

	/**
		`fsrs` 2.0.1's `defaultParameters`, verbatim.
	**/
	public static function defaultParameters():Array<Float> {
		return [
			0.2172, 1.1771, 3.2602, 16.1507, 7.0114, 0.57, 2.0966, 0.0069, 1.5261, 0.112, 1.0178,
			1.849, 0.1133, 0.3127, 2.2934, 0.2191, 3.0004, 0.7536, 0.3332, 0.1437, 0.2
		];
	}

	/**
		`FsrsSettings.defaults` from
		`breakdex-flutter/lib/core/models/fsrs_settings.dart`.

		Retention is 0.85 rather than the FSRS default 0.9 on purpose: a
		breakdancing move is a motor skill and decays slower than a vocabulary
		word, so reviews are spaced further apart to cut review fatigue.
	**/
	public static function breakdexDefaults():SchedulerConfig {
		return new SchedulerConfig(defaultParameters(), 0.85, [Int64.ofInt(10 * MINUTE_MS)], [Int64.ofInt(10 * MINUTE_MS)], 36500);
	}
}
