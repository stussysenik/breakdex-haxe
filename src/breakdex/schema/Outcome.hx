package breakdex.schema;

/**
	The result of decoding. Total at the public boundary: a codec returns
	`Err` rather than throwing, so callers must match both cases.
**/
enum Outcome<T> {
	Ok(value:T);
	Err(reason:String);
}
