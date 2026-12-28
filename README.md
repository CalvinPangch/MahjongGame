# Mahjong

Four-player Mahjong for iPhone: one person against three AI opponents, scored with
Zung Jung v3.3. Godot 4.8, GDScript, Mobile renderer.

Press **F5** in Godot to play. The game window opens at iPhone 14 Pro Max proportions.

| To do this | Run |
|---|---|
| Rules, scoring and AI tests | `godot --headless --path . --script res://tests/test_core.gd` |
| Full game through touch input | `godot --headless --fixed-fps 60 --path . res://tests/test_game.tscn -- --points=932x430 --safe=59,0,59,21` |
| Screenshots at a device size | `godot --fixed-fps 60 --path . --resolution 2796x1290 res://tests/shots.tscn -- --points=932x430 --safe=59,0,59,21 --out=shots` |
| Compare AI levels | `godot --headless --path . --script res://tests/ai_tournament.gd -- 2 1 60` |

On a fresh checkout, run `godot --headless --path . --import` first.

- [Architecture, and adding a rule set](docs/ARCHITECTURE.md)
- [Publishing to TestFlight and the App Store](docs/IOS_DEPLOYMENT.md)
- [Regenerating art, models and sound](docs/ASSETS.md)
- [Progress and known limits](docs/PROGRESS.md)
