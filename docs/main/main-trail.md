# Main — trail

What a light is, and the general logic of the path.

Values marked *(prototype)* are defaults to build with. Revisit after using the prototype.

## The path

Horizontal. A character walks along it and lights a light for every finished thing. The woods are dark silhouettes. A light colours the world within its radius. Between lights, it stays dark.

## The character

- Idle: stands just past the last light and its board, at the end of the path.
- Placing: walks from where it stands to the new spot and lights it.
- Not controlled by the player. Tapping it does nothing. *(prototype)*
- Who it is: a pilgrim. A dark silhouette in a hooded cloak, only the eyes showing; a staff in the front hand with a small lantern hanging from its crook. The fire it carries is the fire it leaves: every light on the trail is lit from it. Its lantern gives a faint warm light that walks along. No name, no story, no customization. *(drawn in code)*

## A light

One receipt, drawn on the trail. Every receipt has exactly one light; no receipt, no light.

## Which kind of light

Picked at random when the light is placed, then stored with the receipt. It never changes after that, also when the receipt is edited.

The pilgrim's marks: every light is something the wanderer made or left on the way. One family of materials (wood, iron, stone, glass, canvas) and one light, warm fire. Drawn as dark silhouettes; only the fire glows. Sized against the character: a lantern post nearly twice as tall, a tent a little taller. Rarer marks took more work. *(prototype)*

| Light               | What it is                                                          | Rarity           | Weight *(prototype)* |
| ------------------- | ------------------------------------------------------------------- | ---------------- | -------------------- |
| Lantern on a stake  | A split stake with a lashed crossarm, a hurricane lantern on a hook. | Extremely common | 45                   |
| Candle in a jar     | A jar with a burning candle, set on a cut stump.                    | Uncommon         | 10                   |
| Lantern on a branch | A dead tree reaching over the path, a lantern on a rope from its arm. | Extremely common | 40                   |
| Tent                | A ridge tent lit from inside through the canvas, door tied open.    | Rare             | 5                    |

Earlier sets are no longer picked; lights already placed with them still draw. The rest of the first set (lamp, torch, shrine, stone), and "the forest wakes up" (fireflies, mushrooms, moss, bellflowers, will-o'-the-wisp, hollow tree). The forest lights may come back later as very rare surprises among the pilgrim's marks.

Weights add up to 100, so they read as percent.

**Rules for rare and extremely rare:**

- After a rare or extremely rare light, the next **5–10** lights (random, picked when it is placed) are common or uncommon only.
- The next rare or extremely rare after that cannot be the same kind as the last one (when there is more than one rare kind to choose from).
- The rules apply when a light is placed. Deleting a receipt can bring two rares closer; that is fine.

## Order and position

- Lights are ordered by finished time, oldest first. Newest is at the end of the path.
- Position comes from the order and the gaps, not stored.
- A small offset (± 20 % of spacing, along the path) comes from the receipt id, so a light always lands in the same spot. *(prototype)*
- Deleting a receipt removes its light. The lights after it move back. Editing changes nothing.

## Spacing and gaps

- Spacing between lights on the same day: about two screen widths, so only one light is ever in view and each new light is a short journey, not a step. *(prototype)*
- Days without a light make the gap longer: + 0.5 × spacing per empty day. *(prototype)*
- **The gap is capped at 3 × spacing**, however long you were away. A month off is a longer stretch of dark path, not a walk to the horizon. *(prototype)*
- Radius: under half the spacing, so dark gaps stay between lights. Each kind has its own radius within that. *(prototype)*
- Only lights near the screen are drawn.

## Placing a new light

After the note step (saved or skipped):

1. The tag filter clears.
2. Camera eases down to the character at the end of the trail (~1 s). *(prototype)*
3. The character walks to the new spot; the camera follows. The character walks at an unhurried pace; over a long gap it speeds up, so the walk never takes more than ~4.5 s. *(prototype)*
4. The character lights it. Colour spreads to its radius (~1 s). *(prototype)*
5. Main, idle, trail view.

## Camera on the trail

- Vertical: two stops, timer view and trail view, about 4 screens apart: the way down is a journey through empty sky, past clouds, with the layers arriving one by one. Pull or flick and it glides to the stop you pulled towards (a soft glide, no bounce: ~1.2 s down to the woods, ~0.45 s back up to the clock). *(prototype)*
- Horizontal: trail view only, from the start of the path to just past the character.
- Panning down from the timer: the trail view is where you last left it. First time: the end of the trail.
- Locked while a session runs.

## Tag filter

- Shared with List. **All** by default.
- Matching lights look as usual. Others dim: no colour, no glow, just a faint shape.
- Dimmed lights can still be tapped and open Detail.

## The board

- Every light has a small wooden board past it (on the right; the character, idle at the last light, stands just past that board). It only marks that something got finished here: no text (labels can be long; Detail shows them). *(prototype)*
- Dark wood. Its own light warms it a little, towards the light; in the dark it is a silhouette like the rest.
- Appears with its light, when the light is lit. Dims with the light under the tag filter.
- Tapping the board works like tapping its light.

## Tapping a light

- Opens Detail for that receipt. Idle only.
- The tap area is at least 48 dp around the light, even when the light is smaller.

## Empty trail

First launch: dark woods, the character at the start of the path, no lights.

## Rendering *(prototype)*

Dark silhouette layers. One language throughout: straight edges and flat facets. Far back, big mountains: each its own shape, its right flank lit by the cold blue moon, the tall ones with snow above a ragged line. In front of them lower mountains, then a band of small spruces at their foot and the forest by the trail: tall stylized spruces (a sharp tip, tiers cut as a drooping sawtooth) whose trunks stand in dense fog, and in front of it a few big spruces closer to the trail, far apart, their bare trunks rising out of the fog. Then the path the wanderer walks on, with now and then a big spruce (about one every two to three screens, never by a light) and stones and stumps between. Light falls on what is near it and fades with depth: the path and what stands on it take most of it, the near spruces and the forest by the trail less, the rest none. The fog lies between the forest and the path: the trunks sink into it, and a light glows in it. Inside a light's reach, the edges of silhouettes that face it catch a thin line of light (rim light): the character, the light object, its board, the trees and stones on the path and the top of the path. That is what ties the wanderer, the light and the scene together.

Big trees grow right by the path, about one every two screens, never next to a light or its board, so the wanderer walks among trees, not in front of a backdrop. Small stones and stumps lie along the path.

One level of detail for everything: silhouettes with few, firm lines; no hairline detail.
