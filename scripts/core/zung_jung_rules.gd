class_name ZungJungRules
extends RuleSet
## Zung Jung v3.3 (scoring system by Alan Kwan, zj-mahjong.info).

const SHARED_LIMIT := 25


func id() -> String: return "zung_jung"
func display_name() -> String: return "Zung Jung"


func evaluate(ctx: Dictionary) -> Dictionary:
	return ScoringEngine.evaluate(ctx)


## Self-draw: everyone pays the value. Discard: the first 25 is shared equally and
## the responsible player pays the rest, so the winner always collects 3x.
func settle(value: int, winner: int, responsible: int) -> Array[int]:
	var delta: Array[int] = [0, 0, 0, 0]
	for s in 4:
		if s == winner:
			delta[s] = value * 3
		elif responsible < 0 or value <= SHARED_LIMIT:
			delta[s] = -value
		elif s == responsible:
			delta[s] = -(value * 3 - SHARED_LIMIT * 2)
		else:
			delta[s] = -SHARED_LIMIT
	return delta


## Same-turn immunity. Look back to the winner's own latest discard:
## if that was the winning tile nobody is responsible; otherwise whoever first
## released the tile since then is.
func responsible_for(winner: int, discarder: int, type: int, discard_log: Array) -> int:
	var start := 0
	for i in range(discard_log.size() - 1, -1, -1):
		if discard_log[i]["seat"] == winner:
			if discard_log[i]["tile"] >> 2 == type:
				return -1
			start = i + 1
			break
	for i in range(start, discard_log.size()):
		if discard_log[i]["tile"] >> 2 == type:
			return discard_log[i]["seat"]
	return discarder
