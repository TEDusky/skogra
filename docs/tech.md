# Skogsra — tech

Kept as simple as possible. Add a library only when the plain way hurts.

## Look and feel come first

The app must be aesthetically pleasing and smooth. That is a requirement, not polish.

- Target: a steady 60 fps on a mid-range Android phone. Panning, the character walking, glows, and the clock pie all stay smooth.
- **Flame is the first choice, not a fixed one.** The first scene slice (woods, lights, character, camera) is also the test. If Flame cannot make it look and feel right, change the approach. For example: plain Flutter (`CustomPainter` + fragment shaders), Rive for the character and animated lights, or a different engine for the scene.
- Keep the scene behind one boundary (receipts in, taps out), so swapping how it is drawn does not touch the rest of the app.

## Platform

Android first. iOS later, so nothing Android-only in app logic; platform bits (notifications, exact alarms) stay behind one small service.

## Stack

- **Flutter + Flame.** Flame draws the scene (sky, clock, woods, lights). Flutter draws everything else (sheets, List, Detail, About).
- **State: cubits** (`flutter_bloc`). One cubit for the session phases (see `docs/main/main-timer.md`), one for receipts and the tag filter.
- **Storage: one JSON file**, `receipts.json` in the app's documents folder (`path_provider`): the receipts and the rare-light rule's state, saved together. Hundreds of receipts is still a small file. No database.
  - Written whole to a side file, then renamed over the old one: a write cut short (app killed, battery gone) leaves the old file as it was.
  - A file that cannot be read is set aside as `receipts.unreadable-<time>.json`, never written over, and the trail starts empty. One broken receipt in a good file is left out, not the file.
- **Small settings in `shared_preferences`:** session length, prefill (intention + tag), the current session (phase, start time, length, intention, tag, earned label), the tags used lately (eight, the last first), whether notification permission was asked, the night last shown (so the next opening picks another).
- **Notifications: `flutter_local_notifications`** (with `timezone`, which it needs). One scheduled notification for the end of a session. Behind one small service, `lib/platform/session_alarm.dart`; elsewhere it does nothing.

## Receipt

| Field         | Type            | Notes                                              |
| ------------- | --------------- | -------------------------------------------------- |
| `id`          | string          | Random (24 hex digits), made when the receipt is saved. Also seeds the light's offset. |
| `finishedAt`  | date-time       | When the note step was saved or skipped. Saved in UTC; its local date groups by day. |
| `label`       | string          | Not empty.                                         |
| `tag`         | string or null  |                                                    |
| `note`        | string or null  |                                                    |
| `lengthMin`   | int             | Session length it was earned in.                   |
| `lightKind`   | string          | Picked at random when placed, by rarity. Never changes. A kind a later version no longer knows draws as the lantern on a stake. |

Position is not stored. It comes from the order of receipts and the gaps between days (see `docs/main/main-trail.md`). The rare-light cooldown (how many more common / uncommon lights before the next rare, and the last rare kind) is kept in the receipts file, saved with the receipt that changed it.

The file:

```json
{
  "version": 1,
  "rare": { "cooldown": 3, "last": "tent" },
  "receipts": [
    { "id": "…", "finishedAt": "2026-12-28T20:15:00.000Z", "label": "Fixed the boiler",
      "tag": "flat", "note": null, "lengthMin": 35, "lightKind": "lantern" }
  ]
}
```

## Art sources

Budget: about **100 EUR**, for when code is not enough.

- **In code (free):** sky, clock, moon, mountains (moonlit faces, snow) and what stands on them (castle, ruin, chapel, homestead), spruces, fog, stones and stumps, the light objects, the board, the wanderer and its walk, glows, rim light. Asset packs were tried (trees, lights, props) and none matched the silhouette style.
- **Spruces:** drawn in code in the same language as the mountains: straight edges, a sharp tip, tiers cut as a drooping sawtooth. Realistic CC0 silhouettes (OpenClipart, freesvg.org #2399 and #7132) were tried and read as trees, but clashed with the geometric mountains; removed (the last commit that has them is 06d26c2).
- **Bought or commissioned:** only if code is not enough. Every pack must allow commercial use; bought files are never committed (art/assets/ is ignored).

## Later

- Export / import of the receipts file, before release.
- iOS.
