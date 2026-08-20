package breakdex.schema;

import breakdex.canonical.JsonObject;
import breakdex.canonical.JsonValue;
import breakdex.schema.Rating.Ratings;
import breakdex.schema.ReviewEvent.ReviewedEntities;
import haxe.Int64;

/**
	Review-event payload codec, against
	`breakdex-flutter/lib/core/sync/codecs/review_codec.dart`.

	Note what is absent and must stay absent: there is no `FsrsCardCodec.encode`
	anywhere in `breakdex.schema`. An FSRS card is a pure reduction of an
	entity's review log, derived server-side; the client only ever pulls it
	(D3). Pushing card state is not "discouraged" here, it is unrepresentable —
	there is no function that would build one. `verify.sh` asserts this
	mechanically rather than trusting the comment.
**/
class ReviewEventCodec {
	public static function encode(r:ReviewEvent):JsonValue {
		final map = new Map<String, JsonValue>();
		map.set("entityId", JsonValue.stringV(r.entityId.toString()));
		map.set("entityType", JsonValue.stringV(ReviewedEntities.toWire(r.entityType)));
		// The backend keys FSRS on the rating's declaration index, not its label.
		map.set("rating", JsonValue.intV(Int64.ofInt(Ratings.toWire(r.rating))));
		return JsonValue.objectV(map);
	}

	public static function decode(v:JsonValue):Outcome<ReviewEvent> {
		try {
			final o:JsonObject = Decode.object(v, "reviewEvent");
			final rawType = Decode.str(o, "entityType");
			final entityType = switch ReviewedEntities.fromWire(rawType) {
				case Some(t): t;
				case None: throw new DecodeFail('entityType: unknown value "$rawType"');
			};
			final rawRating = Decode.intOr(o, "rating", -1);
			final rating = switch Ratings.fromWire(rawRating) {
				case Some(r): r;
				case None: throw new DecodeFail('rating: $rawRating is not a rating index (0..3)');
			};
			return Ok(new ReviewEvent(new EntityId(Decode.str(o, "entityId")), entityType, rating));
		} catch (e:DecodeFail) {
			return Err(e.reason);
		}
	}
}
