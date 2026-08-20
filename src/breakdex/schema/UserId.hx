package breakdex.schema;

/** Branded id — see EntityId. **/
abstract UserId(String) {
	public inline function new(s:String)
		this = s;

	public inline function toString():String
		return this;
}
