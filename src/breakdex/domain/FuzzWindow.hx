package breakdex.domain;

/**
	Whether a scheduled interval may be jittered, and within what bounds.

	FSRS spreads review load by nudging long intervals a few days either way.
	The oracle does this *inside* `reviewCard`, from a `math.Random` the
	scheduler owns — which makes the whole function nondeterministic and forces
	a test-only `Scheduler.customRandom` back door.

	Here the scheduler reports the window and stops (D8). The draw is the
	caller's, and `Fuzz.apply` is pure in it.

	`NoFuzz` covers both cases the oracle skips: every step interval (fuzz is
	applied only when the post-review state is Review) and every day interval
	under 2.5 days.
**/
enum FuzzWindow {
	NoFuzz;
	DayWindow(minDays:Int, maxDays:Int);
}
