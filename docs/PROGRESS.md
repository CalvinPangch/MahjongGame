# Progress

Version 0.1.0, 28 December 2026.

| Phase | State | Evidence |
|---|---|---|
| 1 Environment and skills | Done | 14 reviewed skills in `.claude/skills` |
| 2 Rules engine | Done | 292 checks; all 44 patterns and the published 70-point payment example |
| 3 Playable prototype | Done | Complete matches played through the interface |
| 4 Blender assets | Done | Tile, die, table, tea bowl, vase |
| 5 ComfyUI artwork | Done | 13 images with workflows, prompts and seeds |
| 6 Mobile UI | Done | Layout checked at 5 screen sizes, plus screenshots at 3 |
| 7 AI opponents | Done | Strength measured, see below |
| 8 Animation and sound | Done | 17 synthesised effects and a music loop |
| 9 Testing | Done on desktop | 168 end-to-end checks |
| 10 iOS preparation | Xcode project exports | **Not built, signed or run on an iPhone** |

## AI strength

One challenger against three opponents, 16-hand matches, unseen seeds:

| Challenger | Against | Hands | Points per hand | Hands won |
|---|---|---|---|---|
| Normal | Easy | 1,600 | +9.2 (± 0.8) | 49% |
| Expert | Easy | 960 | +15.5 (± 1.4) | 55% |
| Expert | Normal | 2,240 | +2.9 (± 0.7) | 25% |

Expert wins no more often than Normal does; it wins bigger hands. (± is one standard error.)

## Performance

On an RTX 4070 SUPER: the display's full 100 Hz through shuffle and deal, about 2 ms GPU time,
about 220 MB video memory. That says little about an iPhone; 60 FPS there is unmeasured.

## Known limits

- Nothing has been tested on a physical iPhone: frame rate, heat, haptics, real safe areas.
- Engraving is a normal map rather than carved geometry, which is right for phones but flat
  in extreme close-up.
- Singapore and Malaysian rules are not implemented, only the interface for them.
- `landscape_scroll` and `ornament_corner` are finished but unused, and left out of builds.
- VoiceOver labels exist on buttons, but the hand itself is one element, so the game is not
  yet playable with VoiceOver.
