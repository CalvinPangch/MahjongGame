class_name RuleSet
extends RefCounted
## Everything that differs between Mahjong variants. The turn engine and AI only
## talk to this interface, so a Singapore or Malaysian table is a new subclass
## (see docs/ARCHITECTURE.md), not a change to the game flow.

func id() -> String: return "base"
func display_name() -> String: return "Base"
func tile_count() -> int: return TileManager.TILE_COUNT
func dead_wall() -> int: return 14
func allows_chi() -> bool: return true
## Lowest score that may win. Zung Jung has no minimum.
func minimum_points() -> int: return 0
func dealer_repeats_on_win() -> bool: return false


## Best score for a complete hand, or {} if it cannot win. See ScoringEngine.
func evaluate(_ctx: Dictionary) -> Dictionary: return {}


## Point change per seat. `responsible` is the paying discarder or -1.
func settle(_value: int, _winner: int, _responsible: int) -> Array[int]: return [0, 0, 0, 0]


## Who pays for a win on a discard, or -1 if nobody is singled out.
func responsible_for(_winner: int, discarder: int, _type: int, _log: Array) -> int: return discarder


static func create(rule_id: String) -> RuleSet:
	match rule_id:
		"singapore":
			return SingaporeRules.new()
		_:
			return ZungJungRules.new()
