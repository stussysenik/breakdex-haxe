package breakdex.schema;

import haxe.ds.Option;

/** What a review event points at. Closed: the oracle writes only these two. **/
enum ReviewedEntity {
	MoveEntity;
	ComboEntity;
}

class ReviewedEntities {
	public static function toWire(e:ReviewedEntity):String {
		return switch e {
			case MoveEntity: "move";
			case ComboEntity: "combo";
		}
	}

	public static function fromWire(s:String):Option<ReviewedEntity> {
		return switch s {
			case "move": Some(MoveEntity);
			case "combo": Some(ComboEntity);
			case _: None;
		}
	}
}

/**
	An immutable review event (D3) — the append-only half of the contract.

	The wire shape is intentionally minimal: only what the server-side FSRS
	derive folds on. Everything the local Drift row also carries
	(`entityDisplayName`, `entityCategory`, `fsrsPre/PostState`) is an
	on-device convenience and is *not* part of the canonical log.

	There is no mutator and no `updatedAt`: the envelope's clock is the event
	time (`reviewedAt`), and the envelope's `clientOpId` is the event's own id,
	which is what makes a replay a server-side no-op.
**/
class ReviewEvent {
	public final entityId:EntityId;
	public final entityType:ReviewedEntity;
	public final rating:Rating;

	public function new(entityId:EntityId, entityType:ReviewedEntity, rating:Rating) {
		this.entityId = entityId;
		this.entityType = entityType;
		this.rating = rating;
	}
}
