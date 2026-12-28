# Detail

One receipt: date + tag + label + optional note. Opened from List (tap a receipt row) or from the trail (tap a light to read it, then tap it or its words again). Back returns to where you came from.

## Edit

Label, tag, and note can be edited. The date cannot. The label cannot be empty.

Editing does not change the trail. The light stays where it is and looks the same.

If you change the tag so it no longer matches the active filter, the receipt drops out of the filtered List when you go back.

## Delete

Asks first: **“Delete this receipt? Its light goes out.”**

On yes, the receipt and its light are gone. The trail closes up: the lights after it move back by one. Back to where you came from: List, or the trail at the spot where the light was.

## Elements

| Element        | Why it is here                                            | Tap                                                                 | Next                    |
| -------------- | --------------------------------------------------------- | ------------------------------------------------------------------- | ----------------------- |
| Back           | Return to where you came from.                            | From List: List, same scroll and filter. From trail: Main, trail view, at this light. | List or Main. |
| Date           | When it was finished.                                     | Display only.                                                       | —                       |
| Label          | What got finished.                                        | Edit.                                                               | Stays on Detail.        |
| Tag            | Which project.                                            | Edit. Pick a previous tag, type a new one, or clear.                | Stays on Detail.        |
| Note           | How it went. Optional.                                    | Edit. Empty if there was none.                                      | Stays on Detail.        |
| Show on trail  | Connects the written log to the forest. Only when opened from List; from the trail, Back does this. | Main, trail view, camera eases to this light.                       | Main.                   |
| Delete         | Mistakes happen.                                          | Confirm, then remove the receipt and its light.                     | List or Main (where you came from). |

## How it looks *(prototype)*

A side page, as List. Opened from the trail, it covers the trail; back shows the trail at that light again.

- A small warm dot (its light), then the date, time and session length in small capitals ("Monday 28 December 2026 · 16:00 · 25 min").
- The label on a line to write on, as in arming. The tags under it, as in arming (the ones used lately, then the rest on the receipts; **+ tag** to write a new one; tapping the picked one clears it). The note on a line under them: "A note, or nothing".
- What is changed is kept as it is typed (half a second after typing stops, and on leaving). A label left empty is not kept: "A receipt needs a line." shows, and the receipt keeps the label it had.
- **Show on trail** (from List only): a white button. **Delete**: quiet, under it. The question comes over the page; **Delete** or **Keep it**.
