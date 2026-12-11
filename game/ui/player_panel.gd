class_name PlayerPanel
extends Control
## One player's HUD panel: HP, mana, level + XP, the four skill slots, dodge, gold, potions,
## Sponsor Bailouts, the hype meter (FINISHER prompt when full) and a LEVEL UP prompt while a pick is
## banked. Bow users get an extra quiver line.
## One per player (co-op ready).

const PANEL_SIZE := Vector2(132, 68)
const LEVEL_FLASH := 1.2
const AMMO_ROW := 11.0
## Height of the quick-action legend strip under the panel (d-pad arrows on a pad, keys otherwise).
const DPAD_ROW := 10.0
const DPAD_ARROWS: Array[String] = ["^", "v", "<", ">"]
## Height of the LEVEL UP strip (only while a pick or attribute points are banked). It has its own row
## because the pad label ("D-Right") is wider than the panel's left column and ran into the skill slots.
const LEVEL_ROW := 10.0
## Height of the timed-effects strip (War Cry, burn...: only while one is running; Steam Deck playtest).
const EFFECT_ROW := 10.0

var player: PlayerCharacter
var _flash := 0.0
## Rows the quiver line needed last frame (it wraps when many arrow kinds are held).
var _quiver_rows := 1
## Panels on the bottom edge grow upwards: their bottom stays here (-1 = top panel, grows down).
var bottom_edge := -1.0


func _ready() -> void:
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	EventBus.player_leveled.connect(func(p: Node, _level: int) -> void:
		if p == player:
			_flash = LEVEL_FLASH)


func _process(delta: float) -> void:
	_flash = maxf(0.0, _flash - delta)
	if is_instance_valid(player):
		size.y = PANEL_SIZE.y + _ammo_height() + (LEVEL_ROW if player.build.has_level_up() else 0.0) \
			+ _effects_height() + (DPAD_ROW if _shows_dpad() else 0.0)
		if bottom_edge >= 0.0:
			position.y = bottom_edge - size.y
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(player):
		return
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5))
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.4, 1.0, 0.7, 0.35 * _flash / LEVEL_FLASH))
	draw_rect(Rect2(Vector2.ZERO, Vector2(3, size.y)), player.color)
	draw_string(font, Vector2(6, 12), "P%d" % (player.player_index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, player.color)
	draw_string(font, Vector2(6, 23), "L%d" % player.experience.level, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.55, 1.0, 0.75))

	var hp := player.health
	var ratio := float(hp.current) / float(hp.max_health)
	var bar := Rect2(26, 4, 100, 9)
	draw_rect(bar, Color(0.25, 0.05, 0.05))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), Color(0.85, 0.15, 0.2))
	var hp_text := "%d/%d" % [hp.current, hp.max_health] if player.is_alive() else ("DOWN" if player.can_respawn() else "OUT")
	draw_string(font, bar.position + Vector2(3, 8), hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)

	var mp_bar := Rect2(26, 15, 100, 4)
	draw_rect(mp_bar, Color(0.05, 0.07, 0.2))
	draw_rect(Rect2(mp_bar.position, Vector2(mp_bar.size.x * player.mana.ratio(), mp_bar.size.y)), Color(0.3, 0.5, 1.0))

	var xp_bar := Rect2(26, 21, 100, 2)
	draw_rect(xp_bar, Color(0.05, 0.15, 0.1))
	draw_rect(Rect2(xp_bar.position, Vector2(xp_bar.size.x * player.experience.progress(), xp_bar.size.y)), Color(0.35, 0.95, 0.65))

	for i in PlayerInput.SKILL_SLOTS:
		_draw_slot(Rect2(26 + i * 25, 26, 23, 15), i, font)
	_draw_cooldown(Rect2(26, 43, 98, 2), 1.0 - player.dodge_cooldown / maxf(0.05, player.dodge_cooldown_total()), Color(0.4, 0.7, 1.0))
	draw_string(font, Vector2(26, 56), "$%d" % player.gold, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("f2c94c"))
	draw_string(font, Vector2(58, 56), "HP%d" % player.potions, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(1.0, 0.5, 0.55))
	draw_string(font, Vector2(78, 56), "MP%d" % player.mana_potions, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.5, 0.65, 1.0))
	if player.bailouts >= 0:
		draw_string(font, Vector2(98, 56), "BAIL%d" % player.bailouts, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color(0.75, 0.85, 1.0))
	if player.build.has_level_up():
		var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 150.0)
		var gold := Color(1.0, 0.85, 0.3, pulse)
		draw_rect(Rect2(Vector2.ZERO, size), gold, false, 1.0)
		var y := PANEL_SIZE.y + _ammo_height()
		draw_rect(Rect2(3, y, size.x - 3, 1), Color(1, 1, 1, 0.12))
		draw_string(font, Vector2(6, y + 8), "LEVEL UP  [%s]" % _prompt(&"level_up"), HORIZONTAL_ALIGNMENT_LEFT,
			size.x - 10, 7, gold)
	if player.uses_ammo():
		_draw_quiver(font)
	_draw_hype(font)
	_draw_light(font)
	_draw_effects(font)
	if _shows_dpad():
		_draw_dpad(font)
	if player.safe:
		draw_string(font, Vector2(4, 56), "SAFE", HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color(0.5, 1.0, 0.65))


## Prompts name gamepad buttons when the setting says so, or (auto) while this player is on a pad.
func _pad_prompts() -> bool:
	match String(Settings.get_value("prompts")):
		"controller": return true
		"keyboard": return false
	return player.input != null and player.input.is_using_gamepad()


func _prompt(action: StringName) -> String:
	return Keybinds.prompt_label(action, _pad_prompts())


func _effects_height() -> float:
	return EFFECT_ROW if not player.timed_effects().is_empty() else 0.0


## Timed buffs and statuses: a chip each with the name, a bar that drains with the time left and the
## seconds. Buffs are boxed in their skill colour, debuffs are not.
func _draw_effects(font: Font) -> void:
	var effects := player.timed_effects()
	if effects.is_empty():
		return
	var y := PANEL_SIZE.y + _ammo_height() + (LEVEL_ROW if player.build.has_level_up() else 0.0)
	draw_rect(Rect2(3, y, size.x - 3, 1), Color(1, 1, 1, 0.12))
	var x := 6.0
	for e: Dictionary in effects:
		var text := "%s %ds" % [e.name, ceili(float(e.time))]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x + 4.0
		if x + w > size.x - 2.0:
			break
		var col: Color = e.color
		draw_rect(Rect2(x - 1.0, y + 1.0, w, 8.0), Color(col, 0.18))
		draw_rect(Rect2(x - 1.0, y + 8.0, w * float(e.ratio), 1.0), col)
		if bool(e.buff):
			draw_rect(Rect2(x - 1.0, y + 1.0, w, 8.0), col, false, 1.0)
		draw_string(font, Vector2(x + 1.0, y + 7.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, col.lightened(0.25))
		x += w + 3.0


func _ammo_height() -> float:
	return AMMO_ROW * _quiver_rows if player.uses_ammo() else 0.0


func _shows_dpad() -> bool:
	return bool(Settings.get_value("dpad_legend"))


## A strip under the panel naming the quick actions (potion, mana, ammo, level up): the same strip for
## every device, keyed by d-pad arrows on a pad and by the bound keys on keyboard and mouse.
func _draw_dpad(font: Font) -> void:
	var y := size.y - DPAD_ROW
	draw_rect(Rect2(3, y, size.x - 3, 1), Color(1, 1, 1, 0.12))
	var ids := Keybinds.dpad_action_ids()
	var names := Keybinds.dpad_actions()
	var pad := _pad_prompts()
	var x := 6.0
	for i in names.size():
		if names[i] == "":
			continue
		var key := DPAD_ARROWS[i] if pad else Keybinds.prompt_label(ids[i], false)
		var key_w := font.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x
		draw_string(font, Vector2(x, y + 8), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color(1.0, 0.85, 0.3))
		draw_string(font, Vector2(x + maxf(6.0, key_w + 2.0), y + 8), names[i], HORIZONTAL_ALIGNMENT_LEFT,
			30.0 - maxf(6.0, key_w + 2.0), 6, Color(0.8, 0.8, 0.85))
		x += 31.0


## Bow users: every arrow kind held with its count (plain arrows never run out). The loaded kind is
## boxed and named; the rest are a colour chip and a count, wrapping to a second row if need be.
func _draw_quiver(font: Font) -> void:
	var b := player.build
	var loaded := b.loaded_ammo()
	draw_string(font, Vector2(4, PANEL_SIZE.y + 8), "[%s]" % _prompt(&"ammo"), HORIZONTAL_ALIGNMENT_LEFT, 22, 5, Color(0.7, 0.7, 0.75))
	var entries: Array = [["Plain", "inf", Color(0.85, 0.8, 0.7), loaded == null]]
	for def: AmmoDefinition in GameContent.ammo_list():
		if b.ammo_count(def.id) > 0:
			entries.append([def.display_name.get_slice(" ", 0), str(b.ammo_count(def.id)), def.color, loaded == def])
	var x := 26.0
	var row := 0
	for e: Array in entries:
		var is_loaded: bool = e[3]
		var text: String = "%s %s" % [e[0], e[1]] if is_loaded else str(e[1])
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 6).x + (4.0 if is_loaded else 9.0)
		if x + w > PANEL_SIZE.x - 2.0 and x > 26.0:
			row += 1
			x = 26.0
		var y := PANEL_SIZE.y + 1.0 + row * AMMO_ROW
		var color: Color = e[2]
		if is_loaded:
			draw_rect(Rect2(x - 1.0, y, w, 9.0), Color(color, 0.25))
			draw_rect(Rect2(x - 1.0, y, w, 9.0), color, false, 1.0)
			draw_string(font, Vector2(x + 1.0, y + 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, color)
		else:
			draw_rect(Rect2(x, y + 2.0, 4.0, 5.0), color)
			draw_string(font, Vector2(x + 6.0, y + 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, color.darkened(0.15))
		x += w + 2.0
	_quiver_rows = row + 1


## Dark floors: how lit the contestant's spot is (dark = shorter sight, enemies notice later).
func _draw_light(font: Font) -> void:
	var light := LightMap.light_at_world(player.global_position)
	var label := LightMap.label_for(light)
	if label == "":
		return
	var color := Color(1.0, 0.85, 0.45) if label == "LIT" else (Color(0.65, 0.7, 1.0) if label == "DIM" else Color(0.45, 0.5, 1.0))
	draw_string(font, Vector2(4, 50), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, color)


## The hype bar in the current tier's colour; full = a pulsing FINISHER prompt (with a sponsor's contract).
func _draw_hype(font: Font) -> void:
	var hype := player.hype
	var tier := hype.tier()
	var color := HypeMeter.TIER_COLORS[tier]
	var bar := Rect2(26, 60, 54, 4)
	draw_rect(bar, Color(0.12, 0.08, 0.14))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * hype.ratio(), bar.size.y)), color)
	draw_string(font, Vector2(4, 65), "HYPE", HORIZONTAL_ALIGNMENT_LEFT, -1, 5, color)
	if hype.is_full() and player.finisher_contract() == null:
		# No live contract, no finisher: the full meter only says why.
		draw_rect(bar.grow(1), Color(color, 0.4), false, 1.0)
		var why := "NO SPONSOR" if player.patron == &"" else "CONTRACT: TIER %d" % (player.patron_def().finisher_tier if player.patron_def() else 1)
		draw_string(font, Vector2(84, 65), why, HORIZONTAL_ALIGNMENT_LEFT, 46, 5, Color(0.7, 0.7, 0.78))
	elif hype.is_full() and player.finisher_locked():
		draw_rect(bar.grow(1), Color(color, 0.4), false, 1.0)
		draw_string(font, Vector2(84, 65), "FINISHER: FLOOR %d" % HypeMeter.FINISHER_FLOOR, HORIZONTAL_ALIGNMENT_LEFT, 46, 5, Color(0.7, 0.7, 0.78))
	elif hype.is_full():
		var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 110.0)
		draw_rect(bar.grow(1), Color(color, pulse), false, 1.0)
		draw_string(font, Vector2(84, 65), "FINISHER [%s]" % _prompt(&"finisher"), HORIZONTAL_ALIGNMENT_LEFT, 46, 6, Color(color, pulse))
	else:
		draw_string(font, Vector2(84, 65), HypeMeter.TIER_NAMES[tier], HORIZONTAL_ALIGNMENT_LEFT, 46, 5, color)
	if player.patron != &"":
		var def := player.patron_def()
		if def:
			draw_circle(Vector2(129, 8), 2.0, def.color)


## A skill slot: colour swatch, short name, key, cooldown sweep; dimmed without the mana for it.
func _draw_slot(rect: Rect2, slot: int, font: Font) -> void:
	var def := player.slot_def(slot)
	draw_rect(rect, Color(0.1, 0.1, 0.12))
	if def == null:
		draw_rect(rect, Color(0.3, 0.3, 0.3), false, 1.0)
		return
	var ready := 1.0
	if def.cooldown > 0.0:
		ready = 1.0 - player.cooldown_left(def.id) / maxf(0.01, player.cooldown_total(def))
	var castable := player.can_cast(def) or player.has_charge_out(def.id)
	var col := def.color if castable else def.color.darkened(0.6)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(ready, 0.0, 1.0), rect.size.y)), Color(col, 0.55))
	draw_rect(rect, col, false, 1.0)
	if player.has_charge_out(def.id):
		draw_rect(rect.grow(-2), Color(1, 0.3, 0.2, 0.5 + 0.5 * sin(Time.get_ticks_msec() / 90.0)), false, 1.0)
	var short := def.display_name.substr(0, 4).to_upper()
	draw_string(font, rect.position + Vector2(2, 8), short, HORIZONTAL_ALIGNMENT_LEFT, -1, 6, Color.WHITE)
	draw_string(font, rect.position + Vector2(2, 14), _prompt(StringName("skill_%d" % (slot + 1))),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 5, Color(0.8, 0.8, 0.8))

func _draw_cooldown(rect: Rect2, ready_ratio: float, color: Color) -> void:
	draw_rect(rect, Color(0.1, 0.1, 0.12))
	var r := clampf(ready_ratio, 0.0, 1.0)
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * r, rect.size.y)), color if r >= 1.0 else color.darkened(0.5))
