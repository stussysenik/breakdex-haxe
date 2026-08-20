package breakdex.schema;

import breakdex.canonical.JsonObject;
import breakdex.canonical.JsonValue;

/**
	Envelope codec — entity-agnostic, because `payload` stays an opaque
	`JsonValue` here. Whichever entity codec owns the payload decodes it
	separately; the envelope never inspects it.
**/
class EnvelopeCodec {
	public static function encode(e:Envelope):JsonValue {
		final map = new Map<String, JsonValue>();
		map.set("id", JsonValue.stringV(e.id.toString()));
		map.set("userId", JsonValue.stringV(e.userId.toString()));
		map.set("updatedAt", JsonValue.intV(e.updatedAt));
		map.set("clientOpId", JsonValue.stringV(e.clientOpId.toString()));
		map.set("payload", e.payload);
		return JsonValue.objectV(map);
	}

	public static function decode(v:JsonValue):Outcome<Envelope> {
		try {
			final o:JsonObject = Decode.object(v, "envelope");
			final payload = o.get("payload");
			if (payload == null)
				throw new DecodeFail("payload: required, was absent");
			return Ok(new Envelope(new EntityId(Decode.str(o, "id")), new UserId(Decode.str(o, "userId")), Decode.i64(o, "updatedAt"),
				new ClientOpId(Decode.str(o, "clientOpId")), payload));
		} catch (e:DecodeFail) {
			return Err(e.reason);
		}
	}
}
