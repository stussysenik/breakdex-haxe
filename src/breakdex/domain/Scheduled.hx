package breakdex.domain;

/**
	The result of a review: the post-review card, and whether its interval is
	still open to jitter.

	`card.dueMs` is already final and usable — it is the *unfuzzed* due time,
	which is what a caller that does not want jitter should keep. A caller that
	does passes this whole value to `Fuzz.apply` with a roll.
**/
class Scheduled {
	public final card:FsrsCard;
	public final fuzz:FuzzWindow;

	public function new(card:FsrsCard, fuzz:FuzzWindow) {
		this.card = card;
		this.fuzz = fuzz;
	}
}
