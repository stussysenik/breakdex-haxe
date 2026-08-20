package breakdex.schema;

/**
	Branded id. No `@:from String` and no cast to a sibling brand, so
	`EntityId`, `UserId` and `ClientOpId` do not unify — passing one where
	another is expected is a compile error, not a runtime mix-up.

	They really are distinct on the wire: for a move, `clientOpId` is
	`"backfill:move:<id>"`; for a review event it happens to equal the row id.
	Nothing may rely on that coincidence.
**/
abstract EntityId(String) {
	public inline function new(s:String)
		this = s;

	public inline function toString():String
		return this;
}
