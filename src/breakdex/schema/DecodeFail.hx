package breakdex.schema;

/**
	Raised only *inside* a codec and caught at its boundary, where it becomes
	`Outcome.Err`. Keeping the internals throwing is what lets a 17-field
	decode read as 17 lines instead of 17 nested matches; keeping it caught is
	what makes the public API total.
**/
class DecodeFail {
	public final reason:String;

	public function new(reason:String) {
		this.reason = reason;
	}
}
