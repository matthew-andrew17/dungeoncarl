class_name Faction
## Combat factions and the physics layers they use.

const PLAYER := 0
const ENEMY := 1


static func hurtbox_layer(faction: int) -> int:
	return Layers.PLAYERS if faction == PLAYER else Layers.ENEMIES


static func hitbox_layer(faction: int) -> int:
	return Layers.PLAYER_HITBOX if faction == PLAYER else Layers.ENEMY_HITBOX


## Layers a hitbox of this faction can hit.
static func target_mask(faction: int) -> int:
	return Layers.ENEMIES if faction == PLAYER else Layers.PLAYERS
