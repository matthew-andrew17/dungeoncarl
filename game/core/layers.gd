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
## Breakable props (crates, chests): block movement but are not cover, so they can be hit.
const PROPS := 1 << 8
## Green Room doors: a solid barrier for enemies only (players walk through).
const DOORS := 1 << 9
## Blocks enemy sight but not movement (a closed door).
const SIGHT := 1 << 10
