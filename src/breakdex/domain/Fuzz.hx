package breakdex.domain;

import haxe.Int64;
import haxe.ds.Option;

/**
	Interval jitter, ported from `fsrs` 2.0.1's `Scheduler._getFuzzedInterval`.

	FSRS nudges long intervals a few days either way so a day's reviews do not
	arrive in a clump. The oracle draws that nudge from a `math.Random` the
	scheduler owns, which makes `reviewCard` nondeterministic and is why the
	package ships a test-only `Scheduler.customRandom` back door.

	Here the two halves are separate and both pure: `window` says how far the
	interval may move, `apply` moves it by a roll the caller supplies (D8). A
	caller that wants no jitter simply never calls `apply`; a test or a
	cross-target gate passes a fixed roll.
**/
class Fuzz {
	/**
		The bounds an interval of `days` may be jittered within.

		`NoFuzz` under 2.5 days — the oracle's guard, comparing an integer day
		count against a fractional threshold, so it is really "under 3".
	**/
	public static function window(days:Int, maximumIntervalDays:Int):FuzzWindow {
		if (days < 2.5)
			return NoFuzz;

		var delta = 1.0;
		for (r in RANGES) {
			final capped = days < r.end ? days : r.end;
			final span = capped - r.start;
			if (span > 0)
				delta += r.factor * span;
		}

		var lo = Math.round(days - delta);
		var hi = Math.round(days + delta);

		if (lo < 2)
			lo = 2;
		if (hi > maximumIntervalDays)
			hi = maximumIntervalDays;
		if (lo > hi)
			lo = hi;

		return DayWindow(lo, hi);
	}

	/**
		Move the due date to a jittered day within the window.

		`roll` is the caller's draw from `[0, 1)`. With no window, or with no
		last review to measure the new interval from, the card comes back
		unchanged.
	**/
	public static function apply(cfg:SchedulerConfig, s:Scheduled, roll:Float):FsrsCard {
		return switch [s.fuzz, s.card.lastReviewMs] {
			case [DayWindow(lo, hi), Some(last)]:
				// Reproduces the oracle exactly, including its off-by-one: with
				// `roll` approaching 1, `round(roll * (hi - lo + 1) + lo)` lands
				// on `hi + 1`, so the reachable range is [lo, hi + 1] and the
				// only clamp upstream applies is the maximum interval. That is a
				// bug in `fsrs` 2.0.1 — it is reproduced rather than repaired
				// because the server derives cards with the same code and the
				// two clients must not disagree (D5).
				var days = Math.round(roll * (hi - lo + 1) + lo);
				if (days > cfg.maximumIntervalDays)
					days = cfg.maximumIntervalDays;
				final dueMs = last + Int64.ofInt(days) * Int64.ofInt(SchedulerConfig.DAY_MS);
				new FsrsCard(s.card.state, s.card.memory, dueMs, s.card.lastReviewMs);
			case _:
				s.card;
		}
	}

	static final RANGES:Array<{start:Float, end:Float, factor:Float}> = [
		{start: 2.5, end: 7.0, factor: 0.15},
		{start: 7.0, end: 20.0, factor: 0.1},
		{start: 20.0, end: Math.POSITIVE_INFINITY, factor: 0.05}
	];
}
