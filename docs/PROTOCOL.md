# Sonicare HX991X Bluetooth protocol

Result: a private app can read the sessions, the timer, the pressure and the brush head use of this brush, and set its
clock. Mode and intensity cannot be set. Motion gave no data. The open points are at the end.

- **Brush:** DiamondClean 9000 HX991A. It reports model `HX991X`, firmware 1.7.3.
- **Test date:** 2026-12-25, from a Mac with CoreBluetooth and [the probe](../probe/).
- **App facts:** second-hand, mostly from public notes whose authors read the official Android app 10.21.1. The
  cross-check below compares them with other sources.
- **Oral-B iO:** another protocol, which has [its own section](#oral-b-io).

## What the official app reads

| Data | Characteristic | Result on this brush |
| --- | --- | --- |
| Battery | `2A19` | Works, with live updates. Accuracy not checked: 27, 37 and 36 % within 6 minutes |
| Model, serial, firmware | `2A24`, `2A25`, `2A26` | Works |
| State, timer, mode, intensity, target time | `4010`, `4082`, `4090`, `4080`, `40B0`, `4091` | Reads work. All six change live |
| Quadrant pacer | `40A0` | Works: a new segment every 20 s in Clean mode, counted from 0 |
| Live pressure | `4130` | Works, 10 values per second |
| Handle temperature | `4130` | Works, 1 value per second |
| Live motion | `4130` | No data with mask 4 or mask 7 |
| Stored sessions | `40D0` to `4110` | Works |
| Too much pressure, per session | record type 5 | Works |
| Brush head ID and use, per session | record type 4 | Works |
| Attached brush head | `4210` to `42C0` | Works with a head that has a chip: ID, kind, use and limit. All zeros without a head |

## What the official app sets

| Setting | Characteristic | Result on this brush |
| --- | --- | --- |
| Clock | `4050` | Works. The value was still correct after a new connection |
| Live sensors on and off | `4120` | Works |
| Session to read | `40D5`, `40E0`, `4110` | Works |
| Mode | `4022` | Not possible: read-only |
| Intensity | `40B0` | Not possible: read and notify only |
| Handle settings | `4420` | Has the write property. Not tested. Value is `00000000` |

Philips describes intensity changes in the app [only for the Prestige 9900][intensity].
This agrees with the read-only properties here.

## Cross-check with the official app

Sources: the [App Store text][store] of app 11.0.0, the [DiamondClean 9000 manual][manual], Philips support, notes on
the Android app 10.21.1, and [python-sonicare](https://github.com/joushx/python-sonicare) (decompiled app, tested on an
HX991X with firmware 1.7.3). We did not inspect the app itself.

### Agrees with our captures

| Philips or app code | Our captures |
| --- | --- |
| Manual: the app shows sessions, brushing time, pressure and brush head use | All four are in the stored records |
| App Store: "DiamondClean 9000" is in the lowest group, without a mouth map | No motion data |
| App code: mode list Clean, White, Gum Care, Deep Clean, with IDs 0, 1, 2, 4 | `4022` is `00 01 02 04` |
| Manual: Clean 2:00, White+ 2:40, Deep Clean+ 3:00, Clean segments of 20 s | Same targets, new segment every 20 s, but every 30 s in a Deep Clean+ of 3:00 |
| Manual: after a pause of 30 s the timer resets | Agrees: the session was listed 36 s after the stop, not after 6.8 s |
| Support: intensity change in the app is "Prestige only" | `40B0` is read-only |
| App code: fetches records with `40D5`, `40E0`, `4110` | Works for one session at a time (`00`). `01` (all) not tested |

The App Store text also names a "Next-Generation DiamondClean 9000" in the highest group. This brush is the older one:
it has the four modes and the mode button of the manual, and it sends no motion data.

### Deep Clean+ is shorter with an app

The manual gives 3 minutes without the app and 2 minutes with it. The brush does this by itself, also when the app only
reads:

| Connection of the Mac | Session | Length | Stored target | Parts (`40A0`) |
| --- | --- | --- | --- | --- |
| Before the start | 8 | 48 s, ended early | 120 s | 20 s |
| 0.4 s before the start | 18 | 120 s | 120 s | Not recorded |
| At the start, lost after 24 s | 30 | 120 s | 120 s | Not recorded |
| 8 s after the start | 29 | 120 s | 120 s | Not recorded |
| 10 s after the start | 19 | 120 s | 120 s | Not recorded |
| 17 s after the start | 31 | 180 s | 180 s | Not recorded |
| 133 s after the start | 24 | 180 s | 180 s | 30 s |
| Not known | 13 | 180 s | 180 s | Not known |
| None | 3 and 4 | 94 s and 13 s, ended early | 180 s | Not known |

- **`4091` does not show the length.** In session 24 it was 120 until the end, and the brush stopped at 180 s. Then
  `4082` changed to 3, as after each full routine.
- **`40A0` shows it.** It counts the parts from 0. At 133 s it was 4, which is right for parts of 30 s and not for
  parts of 20 s. So the app takes 180 s when the part is behind a routine of 120 s, and 120 s when the part is ahead of
  a routine of 180 s.
- **The clock is not the cause.** Both lengths exist with a clock that was set (sessions 13 and 18).
- **An early connection is enough.** Session 30 stayed at 120 s, although the connection was lost after 24 s.
- **Not known:** the exact limit. It is between 10 s and 17 s after the start.

### Disagrees between sources, settled here

- **Mode and intensity:** the app code writes `4022` and `40B0` on classic models. This brush offers no write property
  for them. The Android notes do not say for which models the app shows these settings.
- **Session clock:** python-sonicare calls it the end time, the Android notes the start time. It is the start.
- **Sensor mask:** python-sonicare gives pressure as 4 and motion as 1, the Android notes the opposite. Pressure is 1,
  and 4 sends nothing. The app writes 5 (pressure and motion). We tested 4 and 7, not 5.
- **Record type 5:** the official app calls it "brush head replacement" (python-sonicare and the Android notes), but it
  holds the pressure times. python-sonicare says that the official app multiplies the first counter by 0.33. The unit
  here is 0.01 s: 0.20 s stored against 0.21 s live.
- **`40D2`:** it is a count, as both app studies say, and not the next ID. Public captures of an HX960X and an HX962X
  have a count far below the newest ID. See [Number of sessions](#number-of-sessions).

### Not explained yet

- **`4420` bits:** the manual says pressure feedback is on by default, but the value is `00000000`. The Prestige
  meaning of bit `0200` is therefore not confirmed for this model.
- **Clock:** the Android notes say that the app sets the clock on every connection. This clock did not hold a date, so
  the app probably never connected to this brush.

### App functions outside Bluetooth

- **Can be built from the session records:** streaks, reports, diary, Apple Health.
- **Not replicated:** firmware updates, and the reorder service for brush heads.
- **Not needed in an app:** EasyStart, the head reminder and pressure feedback. The manual sets them on the charger
  with the power button: 3, 5 or 7 seconds.

## Connection

- The brush advertises as `Philips Sonicare` when it is awake. A movement of the handle wakes it, and so does the power
  button, which also starts the motor. philips_sonicare_ble says the same about other models: pick the brush up from the
  charger or turn it on. It also says that a brush on its charging stand is not reachable. Here, a brush that was moved
  on its charger was reachable and connected. Without a movement it goes to sleep soon.
- No pairing prompt was needed. The Mac then listed the brush as a known device, so it probably paired silently.
  This agrees with philips_sonicare_ble: ExpertClean, HX991X and HX999X need a pairing, HX992X and HX6340 do not.
- Subscribe to a characteristic immediately after the connection. Other projects report a disconnect after about 6 s
  without this.
- macOS gives Bluetooth access per app. The app needs `NSBluetoothAlwaysUsageDescription`.

## Data formats

All numbers are little-endian. Philips characteristics use the base `477ea600-a260-11e4-ae37-0002a5d5xxxx`.

### Values

- **Handle state `4010`:** 0 off, 1 standby, 2 running, 3 charging, 4 shutdown, 6 validating, 7 background. Seen: 1, 2,
  3, 7.
  While someone moved the handle on its charger, it changed between 1 and 3 within seconds. The battery value was 2 or 3
  points higher in state 3.
- **Routine state `4082`:** 0 idle, 1 running, 2 paused, 3 complete, 4 ended early. Seen: all. The Android notes also
  give 5 for a routine that failed. Plain Brush does not know this value, and then it does not set the clock.
- **Mode `4080`:** 0 Clean (120 s), 1 White+ (160 s), 2 Gum Health (200 s), 3 Deep Clean+ (180 s, or 120 s with an
  app). Seen live and in sessions: all. The numbers depend on the model. The official app has shorter lists for HX960X,
  HX961X and HX9120. For all other models with this protocol, except the Prestige, it uses this one, with 4 Tongue Care
  and 5 Sensitive ([Android notes][modes]).
- **Modes `4022`:** 0 Clean, 1 White+, 2 Gum Health, 3 Tongue Care, 4 Deep Clean+, 5 Sensitive. It is `00 01 02 04` here
  and in an HX992X, and `00 02 04` in an HX960X. A Prestige gives only the ID of the selected mode, and its `4080` was 0
  in all public captures.
- **Intensity `40B0`:** 0 low, 1 medium, 2 high. Seen live: all. It changes while the motor runs.
- **Chip of the head `4230`:** the brush reports a removed head as zeros, and an attached head with its chip ID. It also
  repeats the chip ID at the end of a routine. In a test with quick changes of the head it sent 46 reports, and one read
  per second found no change without a report. philips_sonicare_ble says that a brush does not report each head, for
  example one that was attached while it slept, so the app reads the head every 5 s.
- **An attached head can read as zeros:** this happened here with the original head on, and all other head values were
  zeros too. Reads for two minutes, a wake-up and a run of the motor did not correct it. The chip ID came when the head
  was taken off, and pushed on again after a few seconds. It seems that the brush misses a head that is pushed on too
  soon. This does not happen each time: the test with quick changes has reports of a new head after only 0.24 s. The
  head values do not tell this state from a removed head, so the app shows "No brush head attached", with a button that
  says what to do.
- **Reads do not keep the brush awake:** with one read of all head values per second, the state `4010` still changed to
  7 after 30 s.
- **Mode after a change of the head:** the brush changes the mode within 60 ms of the chip report. In the test with
  quick changes it went to White+ for each White head, to Gum Health for each Gums head, and to Deep Clean+ without a
  head. In an earlier test it went to Clean for the same White head, and to White+ without a head, so the mode is not a
  fixed value of the head. The handle probably keeps the last mode for each kind of head, and one for no head.
  [Animated-Teeth][pairing] describes this for some models. Where the value is stored is not proven.

### Sensor stream

Write a 16-bit mask to `4120`, then read notifications on `4130`. Write `0000` to stop.

| Mask bit | Frame type | Content |
| --- | --- | --- |
| 1 | 1 | Bytes 4-5 pressure (signed), byte 6 state: 2 is too much pressure |
| 2 | 2 | Bytes 4-5 temperature in °C, divided by 256 (signed) |
| 4, 64 | none | No frames on this brush |

Frames came only while the motor ran. Bytes 0-1 hold the frame type and bytes 2-3 a counter. State 2 occurred at the
values 300 and 310. The highest value without it was 263. Other projects give the unit as grams. This is not verified.

### Stored sessions

1. Subscribe to `40E0`, `4100` and `4110`.
2. Write the session ID to `40E0` (2 bytes), then the record type to `40D5` (1 byte), then `00` to `4110`.
3. The brush sends a header on `40E0`, then the data on `4100`, then a status on `4110`. Status 0 is complete.
4. Compare the data with the header. When you are done, write `00` to `40D5`.

The official app writes `02` to `4110` to cancel (Android notes). philips_sonicare_ble does the same after a transfer
without an answer. It says that the handle otherwise answers no later request, also after a new connection. We never
sent `02`: all 143 transfers that we recorded ended with a status.

The header has 8 bytes: 0-1 session ID, 2-3 data length, 4-5 always 0, 6-7 checksum. The checksum is CRC-16 with
polynomial 0x1021 and start value 0xFFFF. Length and checksum leave out byte 0 of the data. They match in all 101
transfers that were recorded with their header, and in four public ones of an HX999X.

The newest ID is in `40D0`, and the oldest ID seen is 1. ID 0 gives status 1 without data, so the probe stops at ID 1.
During a transfer the brush repeats the newest ID.

**An ID can have no record.** IDs 25 and 27 give status 1 without data, but all IDs before and after them have a record.
The use time of the head shows that no brushing is missing. In both cases the [clock](#clock) had started again from 0
before the next session. This does not always skip an ID: it also happened before sessions 20 and 24. So an app must not
stop at the first ID without a record.

When the brush lists a new session depends on the end of the routine:

- **Full routine (sessions 9 and 10):** `4082` changed to 3 and then, within 30 ms, to 0. The brush reported the new ID
  by itself 60 ms after that. So `4082` is already idle for a moment while the new session is still missing.
- **Pause (sessions 7, 8 and 16):** the session was not listed 6.8 s after the motor stopped, but was after 36 s. After
  30 s, `4082` changed to 4 and then to 0, and the brush reported the new ID by itself. A start within the 30 s continues
  the session: about 1 minute, a short stop and 15 s more gave session 32 with 68 s.
- **Change of the mode in a pause:** 8 s of Deep Clean+ and then a change to Clean gave no stored session. The head
  still counted the 8 s.

| Record | Layout (byte 0 was always 0, probably a chunk number) |
| --- | --- |
| Type 0, 13 bytes: session | 1-4 start clock, 5-6 ID, 7-8 duration s, 9-10 target s, 11 mode, 12 intensity |
| Type 4, 17 bytes: brush head | 1 head type, 2-8 chip ID, 9-10 use in s, 11-12 ring ID. All zeros: no chip read |
| Type 5, 10 bytes: pressure | 2-3 too much, 4-5 and 6-7 lower levels, 8-9 total. Unit 0.01 s |

Evidence for these layouts:

- The clock value is the session start: for session 7 it is within 1 s of the motor start that we saw live.
- Session 7 has 0.20 s of too much pressure. The live stream showed state 2 for 0.21 s.
- Session 9 has 5.70 s of too much pressure. The live stream showed state 2 for 5.76 s, in four parts.
- The three pressure levels add up to the total in all records that were read. In three public records of an HX999X they
  add up to the duration, but bytes 8-9 hold another value. Plain Brush does not use these bytes.
- The motor counter `4040` rose by 61 s during the 61 s session.
- Session 8, the first after the clock was set, has the Unix time of the motor start, also within 1 s.
- The brush ended the paused routine and stored session 8 30.4 s after the motor stopped.
- Record type 8 (session summary) held only zeros for sessions 7 and 8.

The Android notes name the other types: 1 pressure, 2 temperature, 3 motion, 6 gyro compensation, 7 diagnostics, 9 ML
estimates and 10 summary of the mouth map. We did not read them.

### Number of sessions

`40D2` counts the IDs from the oldest stored session to the newest. Until the memory is full it is `40D0` + 1, although
ID 0 has no record. It was also 32 at the newest ID 31, when IDs 25 and 27 had no record. A full memory drops its oldest
sessions and does not use their IDs again:

| Handle | Newest ID `40D0` | Count `40D2` | Oldest ID, calculated |
| --- | --- | --- | --- |
| This brush | 6, 7, 23, 31 | 7, 8, 24, 32 | 0 |
| HX992X, two HX999X (public) | 484, 245, 50 | 485, 246, 51 | 0 |
| HX962X (public) | 1353, later 1372 | 458, later 477 | 896 |
| HX960X (public) | 3773 | 446 | 3328 |

- **The memory probably drops 128 sessions at a time:** 896 and 3328 are multiples of 128, and the count of the HX962X
  still rose.
- **`40D0` and `40D2` belong to the record type in `40D5`** (philips_sonicare_ble). A connection that is lost during a
  load leaves another type selected, so Plain Brush writes `00` to `40D5` at the start of each load and then reads both.
  On this brush the values are the same for the types 0, 4 and 5.
- **Not known:** what a write to `40D5` does while the motor runs. In all captures the brush was in state 1, 3 or 7, so
  Plain Brush starts no load during a brushing. A brushing that starts during a load ends it with one such write.
- **Plain Brush uses the count only for the progress of a load.** The load ends after ten IDs in a row with status 1 and
  no data, as ID 0 gives here. philips_sonicare_ble reads this answer in the same way: the handle keeps no such record.
  Nobody has confirmed it for a dropped session. Without an answer, Plain Brush would save nothing of this load.
- **Time:** a record takes 0.2 s here, so the three records of 446 sessions would take about 4.5 minutes.

### Brush head wear (BrushSync)

The brush reads a chip in the head. The chip ID and the use come with each stored session (record type 4), so an app
can show the wear of each head, also when the head is not on the brush.

- **Remaining life:** limit - use, both in seconds. The limit is in `4280` and the use in `4290` while a head is on.
- **Limit:** 21 600 s (6 hours). philips_sonicare_ble reports the same value for every head seen so far. This is 180
  sessions of 2 minutes, or 3 months with two sessions per day. The manual also says 3 months.
- **Result here:** 1803 s of use after session 10. This is 8 % worn, with 164 sessions of 2 minutes left.
- **Update:** the use rose from 1478 s to 1527 s when the motor stopped, for a session of 48 s.
- **The count is probably in the head, not in the handle:** it was 1051 s after session 2, but this handle had stored
  only 29 s of brushing by then.
- **Pressure adds wear:** the manual says that wear depends on time and pressure, and the count agrees. Two full Clean
  sessions of 120 s ran one after the other with the same head. The one with 5.7 s of too much pressure (session 9)
  raised the count by 147 s, the one without (session 10) by 120 s. The rule is not known: 1.2 s of too much pressure in
  session 5 added at most 1 s, and the count rose by 107 s between the ends of sessions 2 and 3, for 94 s of brushing
  with 0.2 s of it. A start that is too short to store also raises the count.
- **Kind of head:** type 1 and ring ID 10, which is a black Optimal White (W).
- **Sessions 5 and 7 have no chip ID.** Both stopped early. philips_sonicare_ble says that the brush stores such a
  session after about 30 s, and without the head if it was removed before. The head still counted session 5.

The ring ID in `42C0` names the product. Only 10 is tested here.

| Ring ID | Product | Letters on the neck | Sources |
| --- | --- | --- | --- |
| 1, 2 | Premium Plaque Control, white and black | C3 | 1, 2 |
| 3, 4 | Premium Gum Care, white and black | G3 | 1, 2 |
| 5, 6 | Premium White, white and black | W3 | 1, 2 |
| 7 | Optimal Plaque Control | C2 | 1, 2 |
| 8 | Optimal Gum Care | G2 | 1, 2 |
| 9, 10 | Optimal White, white and black | W | 1, 2 |
| 11 | Optimal White, compact | Wc, newer packages say W2c | 1, 2 |
| 12, 13 | InterCare, standard and compact | i, not confirmed for 13 | 1, 2 |
| 14, 15 | TongueCare+, white and black | T1 | 1, 2 |
| 16, 17 | Premium All-in-One, white and black | A3 | 2, 3 |
| 18 | SimplyClean | C1 | 2 |
| 19 | ProResults | C1 | 2 |
| 20, 21 | Sensitive, white and black | S2 | 2 |
| 22 | Gentle Clean | not known | 2 |

The sources are python-sonicare (1), [flipper-sonicare][flipper] (2) and [sonicare-reset][reset] (3). The letters and
the patterns of the bristles come from the product pages of Philips. The last two projects have no licence, so the app
uses only these facts.

### Clock

The brush clock counts seconds. Before this test it did not hold a date. Sessions 1 to 7 use that old count,
also session 7, which started before the clock was set and was listed after it.

The clock can start again from 0. It did so 2 s, 110 s, 4 s and 13 s before sessions 20, 24, 26 and 28. The cause is not
known. A short press on the power button does not do it: it only pauses the brush. The stored sessions stay. So a new
session can also have a small stamp, and the stamps are not in the order of the IDs. An older session with a small stamp
then looks like a new one. Plain Brush finds this when a session ends after the start of the next session or after now.
For this session and all before it, only a stamp in Unix time gives a date. Without such an overlap, an older session can
get a wrong date.

- Stamp below 1 500 000 000: Unix time = stamp + offset. The offset is different for each brush: it is the Unix time
  minus the brush clock, read at the same moment before the clock is set.
- All other stamps: the value is Unix time. Session 8 confirms this.

An app must read `4050` before it sets the clock. After that, the old offset is lost.

### Color of the handle

There is no known way to read it, so the user selects it in the app.

- **No characteristic is known to hold it.** None of the projects below names one, and neither do the Android notes. The
  color in `42C0` is the color of the brush head.
- **The model number hides the variant.** The last letter on the handle probably stands for the color, but the handle
  sends an X in its place: philips_sonicare_ble has reports of HX991A, HX991B, HX991R and HX991W, and all of them send
  `HX991X`.
- **The advertisement has only the name and the service.** This brush sends no manufacturer data.
- **`4340` is probably the memory chip.** Its last three bytes match the ID of a flash chip in the lists of
  [Linux][linux] and [flashrom][flashrom]: `c22015` from Macronix (here and in an HX999X) and `ef4015` from Winbond (in
  an HX960X and in another HX999X).
- **Not excluded:** the meaning of `4030`, `4330`, `4350`, `4360`, `4410`, `2A50` and `a6510005` is not known. Nothing
  points to a color: `4030` and `2A50` are the same here and in an HX960X, `4410` is 0 in all public captures, and
  `4330` is empty here. The unknown values from `4250` to `42A6` are in the service of the brush head.
- **Serial number:** its first part could name the variant. Only handles of the same model in other colors can show
  this.
- **Colors to choose from:** `Family.colors` in BrushKit has the ones on the product pages of Philips for each family.
  There is no such page for an HX97XX, so it has the colors of the other ExpertClean handles.
- **Reports can show more.** They have the unknown values, and they ask for the full model number and the color of the
  handle. They do not have the serial number.

## Other models

Only the HX991X was tested with this app. The rest comes from the Android notes and from the code and the captures of
philips_sonicare_ble, [BrushAR][brushar] and [sonicare_ble][irakhlin]. A model works only if it advertises the service
`…0001`, because the app searches for it.

| Models | Expected result |
| --- | --- |
| HX991X (DiamondClean 9000) | Works, tested |
| HX992X, HX993X (DiamondClean Smart) | Should work: same services and same records |
| HX960X, HX962X (ExpertClean) | Should work, after a pairing. Not confirmed: the end of the load when the memory is full |
| HX999X, HX9996 (Prestige 9900) | Should work, after a pairing. The mode comes from `4022`, and a change of it is not reported |
| HX961X, HX969X, HX97XX (ExpertClean), other HX99XX (DiamondClean Smart), HX9120 | Probably work: they belong to the same families, but there is no report from a user |
| HX63XX (Sonicare for Kids) | Should work: battery, state, timer and 4 parts. No sessions, see below |
| HX74XX (6500, 7100), HX66XX (Kids), HX98XX (Next-Generation Prestige) | Not found: another protocol |

- **Modes of the HX961X:** not confirmed. philips_sonicare_ble lists Clean, White+ and Deep Clean+, but its captures are
  from an HX960X, an HX992X and an HX999X. The pictures of the boxes HX9610 and HX9611 show Clean, Gum Health and Deep
  Clean+, as on the HX960X, but the number of a box can be different from the one that the handle sends. Until a report
  shows it, the 3D handle of an HX961X has all four names.
- **Sonicare for Kids:** Plain Brush shows no mode and no intensity. Philips gives the brush [2 modes][kids], but nobody
  has confirmed their values: a public capture has `4080` = 0 and `40B0` = 1, which can also be the higher of two. The
  brush sends no brush head and no state of the routine, so the ring of bristles stays empty and no star comes after a
  brushing.
- **Sessions of Sonicare for Kids:** they are in service `…0003`: write the ID to `40E0`, then read `4100`. Plain Brush
  does not read them. There is no `40D5`, `4110`, `4082`, sensor or head service.
- **Another protocol:** the newer models advertise the service `e50ba3c0-af04-4564-92ad-fef019489de6` and exchange JSON
  over a transport with frames. philips_sonicare_ble calls it Condor.

## Oral-B iO

The iPhone app follows an iO with version 8 or later of its protocol, and writes nothing to it. Nobody has tested this
with a real handle and this app. The layouts come from [oralb-ble][oralb], [oralb-ha][oralbha], the notes of
[ha-oralb-ble][straf] about the Android app, and [Bürstli][buerstlioralb]. The tests use real broadcasts from
[toothbrush-card][card]. The watch app and the probe do not know the iO.

### Broadcast

A handle that is awake and not connected broadcasts its live values about once a second. While something is connected to
it, it broadcasts nothing, and it accepts only one connection. So the app listens, and connects only for a short moment
when nobody brushes. The data has the company `00DC` and 11 bytes:

| Byte | Meaning |
| --- | --- |
| 0 | Version of the protocol. An older one than 8 does not send bytes 9 and 10, and gives a session only after a write |
| 1 | Model: `30` to `3F` and `A4` to `A7` are an iO. `A2` is the charger iO Sense |
| 2 | Version of the software |
| 3 | State: 2 idle, 3 brushing, 4 charging, 8 menu, 9 paused, 10 result |
| 4 | Flags. The highest bit is too much pressure |
| 5, 6 | Minutes and seconds of the brushing. An idle handle keeps the last ones |
| 7 | Mode, see `BrushModel.swift` |
| 8 | Part of the mouth in the lowest 3 bits |
| 9 | Series: 1 iO 9, 2 iO 8, 3 iO 7, 4 iO 6, 5 iO 5, 6 iO 4, 16 iO 10 |
| 10 | Number of parts |

- **Pressure:** the broadcast says only that the pressure is too high. Without the bit, it can also be too low, so the
  app never says that it is good.
- **iO 10:** the number 16 comes from a table and not from a broadcast. The pairing does not depend on it. An iO of an
  unknown series gets the name "iO" and works in the same way.
- **Gaps:** in a recording, 27 seconds of broadcasts are missing during a brushing. The timer of the app goes on for
  30 seconds without one.

### Values of a connection

All of them have the base `A0F0xxxx-5047-4D53-8208-4F72616C2D42`.

| Characteristic | Meaning | Layout |
| --- | --- | --- |
| `FF01` | Bluetooth address, backwards | 6 bytes. It stands for the serial number |
| `FF05` | Battery | Percent in the lowest 7 bits of the first byte |
| `FF22` | Clock | Seconds since 1 January 2000, 4 bytes |
| `FF26` | Seconds of each part | 8 numbers with 1 or 2 bytes each. An unused one is 0 or has only ones |
| `FF29` | Last session | See below |
| `FF2D` | Reminder for a new head | State, days left in 2 bytes, seconds of brushing left in 2 bytes. State 255 is off, 254 an interval |

The app counts the wear of the head from the seconds that are left. The whole use is 6 hours, as for a Sonicare, or more
if the handle gives more. The handle does not know which head is on it.

### Last session

`FF29` has 21 bytes, and 23 from version 9 of the protocol:

| Bytes | Meaning |
| --- | --- |
| 0 to 3 | Start, in seconds since 1 January 2000 |
| 4, 5 | Number of the session in the lowest 13 bits, and the user in the app of the brand |
| 6, 7 | Target time in the lowest 13 bits, and the number of parts |
| 8, 9 | Length in seconds |
| 10, 11 | Time with too much pressure, in tenths of a second |
| 19 | Mode |
| 20 | Battery |

- **Only one session:** an older session needs a write to `FF21`, so the app misses each brushing that a later one
  replaces before the app connects.
- **Date:** if no app has set the clock of the handle, the session has no usable date. Then the app takes the time when
  it saw a brushing of this length end. Without that, the session has no date.

### Never write to an iO without a decision

- **`FF21`:** the channel for commands. It selects a session, but it can also reset the handle.
- **`FF10`:** unlocks the settings. The notes say that a handle with version 8 needs it before some writes.
- **`FF22`:** the clock. A write needs a command to `FF21` before it.
- **`FF81` to `FF83`:** the channel for firmware updates.

## Reports about other brushes

The app can make a report about a brush that it cannot show. `BrushRecording` waits up to 8 seconds for a broadcast,
connects, subscribes, reads each readable value and listens for 15 seconds. It connects as soon as it hears the brush,
because a Sonicare that nobody moved did not answer any more 8 seconds after the app had disconnected. If the brush does
not connect or ends the connection, it collects the broadcasts for the rest of the 15 seconds. It writes nothing. Each
new broadcast and each value that the brush sends by itself has the seconds since the start, so that a report shows what
changes when the motor starts. The pairing sheet finds only brushes that the app describes in advance, each with a
service or a company and one more value:

| Brush | Service or company | Other value | Source |
| --- | --- | --- | --- |
| Newer Sonicare | Service `e50ba3c0-af04-4564-92ad-fef019489de6` | Name with "Sonicare" | philips_sonicare_ble |
| Oral-B | Company `00DC` | The first byte of its data is 0 to 15, for the version of the protocol | [oralb-ble][oralb] |
| Oclean | Service `8082caa8-41a6-4021-91c6-56f9b954cc18` | Name with "Oclean" | [ha-oclean-integration][oclean] |
| Laifen | Service `ff01` | Name with "LFTB" | [Laifen notes of Bürstli][laifen] |

A report is also the way for an iO with an older protocol. None of these four was tested with a real brush. Xiaomi is
left out, because most of its brushes encrypt their data with a key from the account of the user. A [report about a
Xiaomi brush][xiaomi] shows what this means: without the key, it had no useful data.

A report hides the serial number, the system ID, the chip ID, the clock and the sessions of the brands in this table, and
each value that contains one of them. It also hides the data in a broadcast, except for Oral-B, because Oclean sends its
Bluetooth address there. A personal value that the notes of these projects do not describe can still be in a report.

The last session of an Oral-B (`FF29`) and its clock (`FF22`, `FF23`) show why the app has no session or a wrong date.
So the email has them, until the user turns "Include Last Brushing" off. The text for GitHub never has them, but the
broadcast in it can still show the timer and the mode of the last brushing. A Sonicare gives a session only after a
write, so its report has none.

## Do not write without a decision

- **`4010`, `4082`:** writable, and they hold the running state. A write could start the motor.
- **`4420`:** the known bits come from the Prestige HX999X: `0200` pressure feedback, `0800` scrubbing feedback,
  `1000` adaptive intensity.
- **`4410`, `42A6`, `4140`:** writable, meaning unknown.
- **`a651fff1-…` service:** other projects describe it as the channel for firmware updates.

The probe refuses to write to all of these.

## Open points

- Whether the brush sends motion data at all.
- What the record types 1, 2, 3, 6, 7, 9 and 10 hold on this brush.
- What the official app shows as settings for this model. A screenshot of its settings page answers this.
- Whether `4420` changes a function on this model.
- Whether other ring IDs exist. The app asks the user to report an unknown one by email or on GitHub.
- Whether a real iO sends what the section about it says, above all an iO 10, and how often iOS delivers its broadcasts.

## Probe

Build once, then run a command. Each run writes a capture to `captures/`, which holds the serial number.

```bash
./probe/build.sh
```

```bash
./probe/run.sh dump --wait 120
```

Other commands: `scan`, `report`, which prints the report of the app, and `monitor`, which follows the brush with the
code of the app. `monitor` also sets the clock of
the brush.

## Other sources

- [philips_sonicare_ble](https://github.com/mtheli/philips_sonicare_ble) (MIT), which lists HX991A as tested

[brushar]: https://github.com/flarb/BrushAR
[oralb]: https://github.com/Bluetooth-Devices/oralb-ble
[oralbha]: https://github.com/thomasgregg/oralb-ha/blob/main/docs/protocol.md
[straf]: https://github.com/straficchio/ha-oralb-ble/blob/main/docs/PROTOCOL.md
[buerstlioralb]: https://github.com/damnms/buerstli/blob/main/docs/ORAL-B.md
[card]: https://github.com/mtheli/toothbrush-card
[oclean]: https://github.com/deniskie/ha-oclean-integration
[xiaomi]: https://github.com/damnms/buerstli/issues/17
[laifen]: https://github.com/damnms/buerstli/blob/main/docs/LAIFEN.md
[irakhlin]: https://github.com/irakhlin/sonicare_ble
[kids]: https://www.philips.com.au/c-m-pe/sonicare-for-kids
[modes]: https://github.com/damnms/buerstli/blob/main/docs/SONICARE.md
[linux]: https://github.com/torvalds/linux/blob/master/drivers/mtd/spi-nor/macronix.c
[flashrom]: https://github.com/flashrom/flashrom/blob/main/include/flashchips.h
[flipper]: https://github.com/cristyanul/flipper-sonicare
[reset]: https://github.com/Majklzbastlirny/sonicare-reset
[store]: https://apps.apple.com/us/app/philips-sonicare/id1047099766
[manual]: https://www.documents.philips.com/assets/20250114/ae19712c24954c2090e1b265002e7294.pdf
[intensity]: https://www.usa.philips.com/c-f/XC000019727/how-do-i-change-the-intensity-settings-on-my-sonicare-toothbrush
[pairing]: https://animated-teeth.com/electric_toothbrushes/sonicare-brushsync-explained.htm
