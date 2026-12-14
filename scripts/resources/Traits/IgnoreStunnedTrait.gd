class_name IgnoreStunnedTrait
extends TraitData

func filter_target_candidates(_hunter: Hunter, candidates: Array[Node2D]) -> Array[Node2D]:
	var unstunned: Array[Node2D] = []
	for c in candidates:
		if c is Monster and c.current_state != Monster.State.STUNNED:
			unstunned.append(c)
	# Only filter out stunned monsters if at least one active monster remains!
	return unstunned if not unstunned.is_empty() else candidates
