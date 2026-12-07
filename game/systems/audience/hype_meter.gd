class_name HypeMeter
extends RefCounted
## A contestant's hype (GAME_DESIGN §6): 0..100, earned by style (kill streaks, low-health kills,
## crits, ambushes, trap kills, leaders, cowards, multi-kills, and a trickle for every hit landed), decaying toward a floor after a short grace.
## Full hype holds (no decay) until the finisher spends it. Pure; unit tested.

const MAX := 100.0
## Hype never decays below this (the audience never fully forgets you).
const BASELINE := 10.0
## Points per second lost above the baseline, after GRACE seconds without a gain.
const DECAY := 2.0
const GRACE := 5.0
## Kills within this window keep a streak going; each streak kill past the first adds STREAK_BONUS
## (capped at STREAK_CAP extra kills).
const STREAK_WINDOW := 3.0
const STREAK_BONUS := 1.5
const STREAK_CAP := 8
## Two kills this close together are a multi-kill: MULTI_BONUS extra for the second and every one after.
const MULTI_WINDOW := 0.4
const MULTI_BONUS := 3.0
## Points by event. A kill can stack several (a crit ambush kill on a leader...).
const GAINS := {
	&"kill": 3.0, &"low_hp_kill": 5.0, &"crit_kill": 2.0, &"ambush": 5.0, &"trap_kill": 5.0, &"sneak_kill": 3.0,
	&"leader_kill": 8.0, &"flee_kill": 2.0, &"ghoul_kill": 0.5, &"close_dodge": 2.0, &"boss_hit": 0.5,
	&"hit": 0.3, &"super_effective": 1.0, &"secret": 6.0, &"story": 8.0, &"boss_kill": 40.0,
}
## Finishers air from this floor of a season on (the pilot doesn't get one): a full meter on floor 1
## holds until then. Runs without floors (the arena) have no gate. Playtest 2026-12-07.
const FINISHER_FLOOR := 2
## Contestant health share under which a kill counts as low_hp_kill.
const LOW_HP := 0.3
const TIER_NAMES: Array[String] = ["Background Noise", "Mildly Trending", "Water-Cooler Talk", "Must-See TV", "VIRAL"]
const TIER_AT: Array[float] = [0.0, 25.0, 50.0, 75.0, 100.0]
const TIER_COLORS: Array[Color] = [Color(0.55, 0.55, 0.6), Color(0.55, 0.8, 1.0), Color(0.6, 1.0, 0.6),
	Color(1.0, 0.75, 0.3), Color(1.0, 0.35, 0.8)]

var value: float = 0.0
var streak: int = 0
var _streak_left: float = 0.0
var _since_gain: float = 999.0


## Adds hype for an event (scaled by mult); returns the points gained.
func add(event: StringName, mult: float = 1.0) -> float:
	var gain := float(GAINS.get(event, 0.0)) * mult
	if event == &"kill":
		if streak > 0 and _streak_left >= STREAK_WINDOW - MULTI_WINDOW:
			gain += MULTI_BONUS * mult
		streak = streak + 1 if _streak_left > 0.0 else 1
		_streak_left = STREAK_WINDOW
		gain += STREAK_BONUS * mini(streak - 1, STREAK_CAP) * mult
	return add_points(gain)


func add_points(gain: float) -> float:
	if gain <= 0.0:
		return 0.0
	var before := value
	value = minf(MAX, value + gain)
	_since_gain = 0.0
	return value - before


func tick(delta: float) -> void:
	_streak_left = maxf(0.0, _streak_left - delta)
	if _streak_left <= 0.0:
		streak = 0
	_since_gain += delta
	if is_full() or _since_gain < GRACE or value <= BASELINE:
		return
	value = maxf(BASELINE, value - DECAY * delta)


func is_full() -> bool:
	return value >= MAX


func ratio() -> float:
	return value / MAX


func tier() -> int:
	return tier_of(value)


static func tier_of(v: float) -> int:
	var t := 0
	for i in TIER_AT.size():
		if v >= TIER_AT[i]:
			t = i
	return t


func tier_name() -> String:
	return TIER_NAMES[tier()]


## Spends full hype on a finisher; back to the baseline. False (nothing spent) unless full.
func spend() -> bool:
	if not is_full():
		return false
	value = BASELINE
	_since_gain = 0.0
	return true
