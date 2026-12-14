# Garden Merge — playable ad demo

> **Self-initiated portfolio demo.** This project is based on a fictional practice brief for Mosslight Games. It is not paid client work.

[Play the live demo](https://avsbf.github.io/playable-garden-merge/) · [Watch gameplay video](demo/garden-merge-gameplay.mp4)

[<img src="demo/garden-merge-gameplay.gif" width="270" alt="Garden Merge gameplay preview: three merges, sunlight swipe, garden cascade and End Card">](demo/garden-merge-gameplay.mp4)

## Brief

The exercise: create a portrait playable ad for a fictional merge-puzzle soft launch.

| Requirement | Delivery |
| --- | --- |
| Placement | AppLovin-style portrait playable, 1080×1920 |
| Package | One offline-ready `index.html`, no libraries or external assets |
| Weight limit | Under 5 MB |
| Core loop | Match two sprouts to grow a flower |
| Interaction | Three merge actions, plus one sunlight swipe that starts the garden cascade |
| Audio | Muted until the first game gesture, with a visible mute control |
| CTA | `mraid.open()` where available, with `window.open()` fallback |
| End card | Game icon, title, five stars, Install CTA and secondary button |

## Result

The playable opens directly into an animated garden tutorial. The player can tap or drag matching sprouts together, receives clear wrong-drop feedback, then fills a sunlight slider to bloom the rest of the garden.

- Three merge interactions with coin reward, flash, flower bounce and petal burst.
- One sunlight swipe to start a fast garden cascade.
- Animated background glows and particles.
- `+3` reward animation and a three-second completed-garden hold before the End Card.
- Responsive portrait layout with safe-area handling.
- MRAID-ready startup, pause handling and offline-safe inline Base64 assets.