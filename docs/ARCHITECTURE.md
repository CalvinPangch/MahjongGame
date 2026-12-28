# Architecture

The rules never touch a node. `TurnManager` decides everything; the scene only plays
back what it reports.

```
touch ──> Hud ──> GameManager ──submit()──> TurnManager ──event──> queue of (event, snapshot)
                      │                        │                          │
                      │                 view_for(seat)              AnimationManager, Hud
                      └── worker thread: AIPlayer.decide(view)
```

| Component | File | Responsibility |
|---|---|---|
| GameManager | `scripts/game/game_manager.gd` | Conducts a match; states MENU, BUSY, HUMAN, RESULT, MATCH_END |
| MahjongRulesEngine | `scripts/core/mahjong_rules_engine.gd` | Winning shapes, decompositions, waits, shanten |
| TileManager | `scripts/core/tile_manager.gd` | Tile identity, names, sorting |
| WallManager | `scripts/core/wall_manager.gd` | Shuffle, draws, kong supplements, dead wall |
| TurnManager | `scripts/core/turn_manager.gd` | Match state machine, claims, settlement, save data |
| ScoringEngine | `scripts/core/scoring_engine.gd` | The 44 Zung Jung patterns |
| RuleSet, ZungJungRules | `scripts/core/` | Everything that differs between variants |
| AIPlayer | `scripts/ai/ai_player.gd` | Chooses from a redacted view |
| TableView | `scripts/table/table_view.gd` | 3D scene, and where each tile belongs |
| AnimationManager | `scripts/table/animation_manager.gd` | Moves tiles to where they belong |
| AudioManager, SaveManager, SettingsManager | `scripts/game/` | Autoloads |
| UIManager, Hud, panels | `scripts/ui/` | Screens and input |

## Two rules worth keeping

**Animation cannot desync.** `TableView.layout(snapshot)` is a pure function from match
state to 136 transforms. Every animation ends on that layout, and the tests check it.

**The AI cannot cheat.** `AIPlayer` receives only `TurnManager.view_for(seat)`. A test swaps
every hidden tile and confirms the view does not change by one byte.

## Zung Jung decisions

Scoring, payment, same-turn immunity, interception (one winner per discard), the 14-tile
dead wall and passing the deal every hand follow zj-mahjong.info. Where that source is
silent, this game decides:

- The final discard can only be claimed to win.
- No kong when no replacement tile remains.
- No kong or win immediately after a Chi or Pong; the player must discard.
- Scores start at 0 and may go negative.

## Adding Singapore or Malaysian rules

Neither variant is implemented. The interface is ready for them:

1. Subclass `RuleSet`; override `evaluate`, `settle`, `minimum_points`, `dealer_repeats_on_win`.
2. Register it in `RuleSet.create` so saves restore the right rules.
3. Both variants use flowers and animals (148 tiles or more). `tile_count` is already a rule,
   but `TurnManager._begin_turn` needs a "set aside and redraw" step, `TileManager` needs the
   extra types, and the atlas has 14 free cells for the faces.

`TwentyPointRules` in `tests/test_core.gd` is a working example.

## Multiplayer later

`TurnManager` takes a seat and an action, validates both, and needs no clock or scene, so it
can run on a server unchanged. Send `submit()` actions up, and per-seat `view_for()` plus
filtered events down. Still to write: transport, claim-window timers, reconnection, and event
filtering (a `draw` event names the tile and must be hidden from other seats).
