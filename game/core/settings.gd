class_name Settings
extends RefCounted
## Player settings that aren't key bindings: sound volumes and video options, saved to
## user://settings.cfg (Keybinds has its own file). Static like Keybinds, so the title screen and the
## pause menu edit the same values. apply() pushes them to the audio buses, the window and GameFeel.

const DEFAULT_PATH := "user://settings.cfg"
const BUSES: Array[String] = ["Master", "Music", "SFX"]
const WINDOW_MODES: Array[String] = ["fullscreen", "borderless", "windowed"]
## How rude the commentary may get (bark spice 0..2).
const COMMENTARY: Array[String] = ["mild", "snarky", "uncensored"]
## Which buttons on-screen prompts name: whatever was used last, always keyboard / mouse, or always gamepad.
const PROMPT_STYLES: Array[String] = ["auto", "keyboard", "controller"]
const DEFAULTS := {
	"master_volume": 0.8, "music_volume": 0.7, "sfx_volume": 1.0, "mute": false, "commentary": "snarky",
	"window_mode": "fullscreen", "vsync": true, "pixel_perfect": true, "screen_shake": 1.0, "hitstop": true,
	"prompts": "auto", "dpad_legend": true, "text_size": 1.0, "resolution": "1280x720", "dev_tools": false,
	"tips": true, "difficulty": 1.0, "aim_assist": "light",
}
## Damage the contestants take, as a multiplier (Settings "difficulty"); labels in DIFFICULTY_LABELS.
const DIFFICULTIES: Array[float] = [0.5, 0.7, 0.85, 1.0, 1.2, 1.4]
const DIFFICULTY_LABELS: Array[String] = ["Story", "Relaxed", "Easier", "Standard", "Harder", "Brutal"]
## Gamepad aim assist strength (AimAssist.LEVELS).
const AIM_ASSIST: Array[String] = ["off", "light", "strong"]
const VOLUME_STEP := 0.1
const SHAKE_STEP := 0.25
## Menu text size multiplier (menus, shop, notebook, notifications; the drawn HUD keeps its layout).
const TEXT_SIZES: Array[float] = [0.8, 0.9, 1.0, 1.15, 1.3, 1.5]
## Window size in windowed mode (fullscreen always uses the desktop's resolution).
const RESOLUTIONS: Array[String] = ["1280x720", "1600x900", "1920x1080", "2560x1440", "3840x2160"]

## "" = don't touch the disk (unit tests).
static var path := DEFAULT_PATH
static var _values := {}
static var _loaded := false
## Only force the window mode once the player has chosen one (keeps --windowed dev runs windowed).
static var _window_chosen := false
## Gameplay settings (difficulty, aim assist) only count in a game a person plays: main.gd turns this on
## unless the run is automated, so bots, smoke seeds and unit tests stay frame-exact whatever is saved.
static var gameplay_live := false


static func get_value(key: String) -> Variant:
	if not _loaded:
		load_settings()
	return _values.get(key, DEFAULTS.get(key))


## Stores a value (clamped / validated), saves and applies. Unknown keys are ignored.
static func set_value(key: String, value: Variant) -> void:
	if not DEFAULTS.has(key):
		return
	if not _loaded:
		load_settings()
	_values[key] = _sanitize(key, value)
	_window_chosen = _window_chosen or key == "window_mode" or key == "resolution"
	save()
	apply()


## Sets a value for this session only (not saved): dev flags such as --prompts.
static func override(key: String, value: Variant) -> void:
	if not DEFAULTS.has(key):
		return
	if not _loaded:
		load_settings()
	_values[key] = _sanitize(key, value)


static func _sanitize(key: String, value: Variant) -> Variant:
	var fallback: Variant = DEFAULTS[key]
	if key == "window_mode":
		return value if WINDOW_MODES.has(String(value)) else fallback
	if key == "commentary":
		return value if COMMENTARY.has(String(value)) else fallback
	if key == "prompts":
		return value if PROMPT_STYLES.has(String(value)) else fallback
	if key == "resolution":
		return value if RESOLUTIONS.has(String(value)) else fallback
	if key == "aim_assist":
		return value if AIM_ASSIST.has(String(value)) else fallback
	if key == "difficulty":
		return _nearest(DIFFICULTIES, float(value))
	if key == "text_size":
		var best := 1.0
		for size: float in TEXT_SIZES:
			if absf(size - float(value)) < absf(best - float(value)):
				best = size
		return best
	if fallback is bool:
		return bool(value)
	if key.ends_with("_volume"):
		return clampf(snappedf(float(value), 0.01), 0.0, 1.0)
	if key == "screen_shake":
		return clampf(snappedf(float(value), 0.01), 0.0, 1.5)
	return value


static func load_settings() -> void:
	_values = DEFAULTS.duplicate()
	var cfg := ConfigFile.new()
	if path != "" and cfg.load(path) == OK:
		for key: String in DEFAULTS:
			if cfg.has_section_key("settings", key):
				_values[key] = _sanitize(key, cfg.get_value("settings", key))
				_window_chosen = _window_chosen or key == "window_mode"
	_loaded = true


static func save() -> void:
	if path == "":
		return
	var cfg := ConfigFile.new()
	for key: String in _values:
		cfg.set_value("settings", key, _values[key])
	cfg.save(path)


static func reset_to_defaults() -> void:
	_values = DEFAULTS.duplicate()
	_loaded = true
	save()
	apply()


## Pushes everything live. Safe headless (the window is left alone there).
static func apply() -> void:
	if not _loaded:
		load_settings()
	_ensure_buses()
	var mute := bool(get_value("mute"))
	for bus: String in BUSES:
		var index := AudioServer.get_bus_index(bus)
		var linear := float(get_value(bus.to_lower() + "_volume"))
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.0001)))
		AudioServer.set_bus_mute(index, linear <= 0.0 or (mute and bus == "Master"))
	var tree := Engine.get_main_loop() as SceneTree
	var feel := tree.root.get_node_or_null("GameFeel") if tree else null
	if feel:
		feel.set("shake_scale", float(get_value("screen_shake")))
		feel.set("hitstop_enabled", bool(get_value("hitstop")))
	if DisplayServer.get_name() == "headless" or tree == null:
		return
	tree.root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER if bool(get_value("pixel_perfect")) \
		else Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(get_value("vsync")) else DisplayServer.VSYNC_DISABLED)
	var wanted: DisplayServer.WindowMode = {
		"fullscreen": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN,
		"borderless": DisplayServer.WINDOW_MODE_FULLSCREEN,
		"windowed": DisplayServer.WINDOW_MODE_WINDOWED,
	}[String(get_value("window_mode"))]
	if _window_chosen and DisplayServer.window_get_mode() != wanted:
		DisplayServer.window_set_mode(wanted)
	if _window_chosen and wanted == DisplayServer.WINDOW_MODE_WINDOWED:
		var size := resolution_size()
		var screen := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		size = Vector2i(mini(size.x, screen.size.x), mini(size.y, screen.size.y))
		if DisplayServer.window_get_size() != size:
			DisplayServer.window_set_size(size)
			DisplayServer.window_set_position(screen.position + (screen.size - size) / 2)


## Music and SFX buses (sent to Master) for the sounds still to come; created at runtime if the
## project's bus layout doesn't have them.
static func _ensure_buses() -> void:
	for bus: String in BUSES:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var index := AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus)
			AudioServer.set_bus_send(index, "Master")


static func resolution_size() -> Vector2i:
	var parts := String(get_value("resolution")).split("x")
	return Vector2i(int(parts[0]), int(parts[1]))


static func text_scale() -> float:
	return float(get_value("text_size"))


## Highest bark spice the player allows (0 mild, 1 snarky, 2 uncensored).
static func max_spice() -> int:
	return maxi(0, COMMENTARY.find(String(get_value("commentary"))))


## "80%" style text for a 0..1 value.
static func _nearest(options: Array[float], value: float) -> float:
	var best := options[0]
	for option: float in options:
		if absf(option - value) < absf(best - value):
			best = option
	return best


## Multiplier on damage the contestants take (1.0 outside a game a person plays).
static func damage_taken_scale() -> float:
	return float(get_value("difficulty")) if gameplay_live else 1.0


## Gamepad aim assist strength ("off" outside a game a person plays).
static func aim_assist() -> String:
	return String(get_value("aim_assist")) if gameplay_live else "off"


static func difficulty_label(value: float) -> String:
	var i := DIFFICULTIES.find(_nearest(DIFFICULTIES, value))
	return "%s (%s damage taken)" % [DIFFICULTY_LABELS[i], percent(DIFFICULTIES[i])]


static func percent(value: float) -> String:
	return "%d%%" % roundi(value * 100.0)
