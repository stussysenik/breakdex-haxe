package breakdex.schema;

/** Branded idempotency key — see EntityId. Same key ⇒ at-most-once apply. **/
abstract ClientOpId(String) {
	public inline function new(s:String)
		this = s;

	public inline function toString():String
		return this;
}
