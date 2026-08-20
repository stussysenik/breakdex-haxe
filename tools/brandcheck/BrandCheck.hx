package;

import breakdex.schema.ClientOpId;
import breakdex.schema.EntityId;

/**
	Expected-error harness (schema change, task 2.1). This file MUST NOT
	compile: `verify.sh` fails if it does.

	The branded id abstracts have no `@:from String` and no cast between each
	other, so handing an `EntityId` to something expecting a `ClientOpId` is a
	type error. That distinction is load-bearing — `clientOpId` is the
	idempotency key, and conflating it with the row id would make a replayed
	push apply twice for every entity whose two ids differ (moves:
	`"backfill:move:<id>"` vs `<id>`).
**/
class BrandCheck {
	static function takesClientOpId(_:ClientOpId):Void {}

	static function main() {
		takesClientOpId(new EntityId("not-an-op-id"));
	}
}
