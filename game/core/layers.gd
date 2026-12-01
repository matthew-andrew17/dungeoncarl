class_name Layers
## Physics layer bitmasks; names match [layer_names] in project.godot.

const WORLD := 1
const PLAYERS := 1 << 1
const ENEMIES := 1 << 2
const PLAYER_HITBOX := 1 << 3
const ENEMY_HITBOX := 1 << 4
const PICKUPS := 1 << 5
const PROJECTILES := 1 << 6
## Pits block walking but not projectiles or line of sight.
const PITS := 1 << 7
