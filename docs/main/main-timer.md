# Main — timer

What this part of the scene is, and how it behaves.

Values marked *(prototype)* are defaults to build with. Revisit after using the prototype.

## Session phases

One session moves through these phases, in order. Only one session exists at a time.

| Phase       | What is on screen                                   | Leaves to                                   |
| ----------- | --------------------------------------------------- | ------------------------------------------- |
| **Idle**    | Clock with play. Scene pans.                        | Arming (tap play).                          |
| **Arming**  | Intention, tag, length over the sky.                | Running (start / skip), Idle (cancel).      |
| **Running** | Clock emptying, time left, intention + tag.         | Confirm (hold to stop, or clock at zero).   |
| **Confirm** | Did you finish it / something?                      | Note (earned), Idle (not yet).              |
| **Note**    | Optional note.                                      | Placing (save / skip).                      |
| **Placing** | Camera eases to the end of the trail, light comes on. | Idle, trail view.                         |

The phase is saved, with what it needs (start time, length, intention, tag, earned label). If the app is killed, it reopens in the same phase. Except arming: nothing has started yet, so it reopens idle. *(prototype)*

Placing is the scene's: once the note step is answered, the session is idle again and the scene walks to the new spot and lights it.

## What the next session starts from

- After **not yet**: the same intention and tag.
- After a light is earned: no intention, the same tag (the next piece of work is often for the same project; one tap to change). *(prototype)*
- The length: the last one started.

## Android back

- Arming: cancel.
- Confirm, while writing what got done: back to the question.
- Otherwise the app goes to the background. The session is saved and goes on.

## Keeping time

- The clock does not tick in the background. A session stores its **start time** and **length**. Time left = start + length − now, worked out whenever the clock is shown.
- Reopening the app with time left: still Running.
- Reopening the app after time ran out: Confirm.
- Changing the device clock mid-session is not handled. *(prototype)*

## Length

- Whole minutes, **1–180**. Default **25**. *(prototype)*
- Set while arming. Kept only once a session starts. Next session prefills it.
- Set with − and + either side of the clock: by 1 minute up to 10, by 5 up to an hour, by 15 above. Held, it keeps stepping. *(prototype)*

## Stop

- Press and hold the clock for **1 second**. *(prototype)* The ring fills while you hold. Release early: nothing happens.
- A plain tap while running does nothing.
- Android back while running: the app goes to the background, the session keeps running.

## Clock at zero

- App open: a vibration, then Confirm. Two long buzzes (450 ms each), as an alarm vibrates: also with touch haptics off. *(prototype)*
- Back in the app after it ran out meanwhile: Confirm, no vibration.
- App closed or in the background: a notification at the end time, heads-up, with the same two long buzzes. Title "Time is up", below it the intention, or "Did you finish something?" without one. Tapping it opens the app on Confirm. *(prototype)*
- The notification is set when the app goes to the background with a session running, and cleared when the app comes back, also one still showing. So a session that ends with the app open buzzes and leaves no notification. Stop happens only in the app, so it never leaves one behind. A phone restarted mid-session sets it again.
- Notification permission is asked the first time you tap play, not at first launch. Asked once; turned off later, the session still ends in the app, without a notification.
- Exact alarms, so it is not minutes late: Android 13 and later grant `USE_EXACT_ALARM` with the app (Google Play allows it only for apps whose core is an alarm, timer or calendar: check before release); Android 12 grants `SCHEDULE_EXACT_ALARM` without asking. If neither is had: inexact, which may be late by a few minutes. *(prototype)*

## Confirm and note

- An earned session becomes a receipt when the note step is saved or skipped. Its **finished time** is that moment. That is the date it is grouped under, also for a session that crossed midnight.
- No minimum session length. Stop after 10 seconds and say yes: you earn a light. Done is done.
