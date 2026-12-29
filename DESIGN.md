---
version: alpha
name: Plain Brush
description: One calm page for one toothbrush. The brush floats in 3D, and its data is a ring of bristles.
---

# Plain Brush design

This file describes the design of the iPhone app, the Apple Watch app, the website, the icon and the App Store pictures.
It follows the [DESIGN.md format](https://github.com/google-labs-code/design.md). When this file and the code differ,
the code is right: correct this file.

In the app, 1 px in a token is 1 pt.

## Overview

A toothbrush stands in clear water, below a bright morning sky. In Dark Mode it is night: the sky is dark blue, and the
water is deep. Everything comes from this picture: the page, the brush that floats, the ring of bristles, and the
waterline of the icon.

The app is for people who own a Sonicare toothbrush and want its data without an account and without ads. The main page
answers the usual questions without a scroll: how long the brush head lasts, how full the battery is, and whether the
streak goes on.

- **One object.** The 3D brush is the only decoration. It is also data: it has the color, the head, the mode lights and
  the battery light of the real brush.
- **Data has a physical shape.** One bristle is one session. A used bristle bends, as on a real brush head.
- **Calm.** The page has one accent color, teal. Green is only for a complete day, and orange only for something that
  needs attention.
- **Plain.** No account, no ads, no logo, no tips and no praise. The app shows values and stops there.

## Colors

`@Shared/Palette.swift` is the source of the app colors. The website repeats the ones that it needs as CSS variables in
`@docs/index.html`.

```yaml
colors:
  primary: "#00675F"
  on-primary: "#FFFFFF"
  phone:
    sky: "#B0DFFA"
    mint: "#CDF7DE"
    card: "rgb(255 255 255 / 0.65)"
    ink: "#16262C"
    secondary-ink: "#44575F"
    fresh: "#00675F"
    warning: "#9A3C0C"
    pressure: "#BC6100"
    used: "#627D86"
    complete: "#178A42"
    destructive: "#C8102E"
  phone-dark:
    night: "#0A1B2E"
    deep-water: "#06332F"
    card: "rgb(255 255 255 / 0.09)"
    ink: "#F2F8F9"
    secondary-ink: "#A9BDC4"
    fresh: "#4FD8CB"
    fresh-fill: "#008479"
    warning: "#FFB27A"
    pressure: "#FF8A1F"
    used: "#8FA6AE"
    complete: "#4FD87A"
    on-mark: "#042938"
    destructive: "#FF6B6B"
  watch:
    page: "#000000"
    ink: "#F2F8F9"
    secondary-ink: "#A9BDC4"
    fresh: "#4FD8CB"
    warning: "#FFB27A"
    pressure: "#FF8A1F"
    used: "#8FA6AE"
  website:
    fresh-pressed: "#005750"
    water: "#0A6E80"
    deep: "#042938"
    on-water: "#D3F0F2"
    bent-text: "#FFC979"
```

The page is a vertical gradient from **sky** to **mint**, and in Dark Mode from **night** to **deep water**. It fills the
screen and does not scroll. The launch screen is the middle of this gradient: `#BEEBEC`, and `#08272F` in Dark Mode.

Each color has one meaning:

| Color | Meaning | Use |
| --- | --- | --- |
| Ink | Values and titles | Text |
| Secondary ink | Names of values, captions, footers | Text |
| Fresh | Good, unused, or a control | Text, symbols, marks, buttons |
| Warning | Something needs attention | Text and symbols |
| Pressure | A session with too much pressure | Marks only |
| Used | A used bristle, or an empty track | Marks only |
| Complete | A day with a morning and an evening brushing | Marks only |
| Destructive | A button that deletes data | Text on a form row |
| Fresh fill, destructive fill | The same as fresh and destructive | An area behind white text |
| On mark | A sign or a text on a mark | The check mark of a complete day, today, the stripes of a bar |

The split between text and marks comes from the contrast:

- **Text colors** have a contrast of at least 4.5 on each part of the page. The lowest is fresh on sky, with 4.8.
- **Mark colors** have only about 3 on sky. Use them for bristles, arcs, bars and badges. Never set text in them.
- **Orange** thus has two values. An orange text is `warning`, and an orange mark is `pressure`.
- **Destructive** has 4.1 on sky, so it stays on a form row, where it has 5.9. The red of iOS has only 3.6 on white.
- **In Dark Mode**, text has at least 5.4 on the page and on a card, and marks have at least 4.1. Destructive has 5.0 on
  a form row.
- **Fills** are darker than `fresh` in Dark Mode, because white text on `fresh` has only 1.7 there. On the fill, it has
  4.6. The buttons "Add Your Brush" and "Done" and the switch in the settings use it.

The colors have opacity in a few places: 0.3 for the track of the timer, 0.25 for an open half of a day, and 0.18 and
0.45 for the band and the holes of the empty ring. A day in the future has an opacity of 0.6. The thin edges have 0.4
around a color button, and 0.5 around a black badge in Dark Mode.

**Modes.** The iPhone app follows the appearance of iOS and has no setting of its own. The website is always light. The
watch app has a black page, as the system apps of the watch do. Dark Mode and the watch have the same brighter values of
the colors. `Palette.swift` selects the value, so a view names only the role.

**Product colors.** The colors of the brush are the colors of the real products and not part of the palette. They are in
`@App/HandleLook.swift` and `@App/HeadLook.swift`. Never use them for the interface.

## Typography

The app uses only the system font, in two designs. **SF Pro Rounded** is for the large numbers, the app name, the
letters of a brush head and the text in an empty ring. **SF Pro** is for all other text. The watch replaces them with SF
Compact.

```yaml
typography:
  app:
    number-lg:
      fontFamily: SF Pro Rounded
      fontSize: 34px
      fontWeight: 600
      lineHeight: 41px
    number-md:
      fontFamily: SF Pro Rounded
      fontSize: 28px
      fontWeight: 600
      lineHeight: 34px
    card-title:
      fontFamily: SF Pro
      fontSize: 22px
      fontWeight: 600
      lineHeight: 28px
    question:
      fontFamily: SF Pro
      fontSize: 20px
      fontWeight: 600
      lineHeight: 25px
    headline:
      fontFamily: SF Pro
      fontSize: 17px
      fontWeight: 600
      lineHeight: 22px
    body:
      fontFamily: SF Pro
      fontSize: 17px
      fontWeight: 400
      lineHeight: 22px
    value:
      fontFamily: SF Pro
      fontSize: 15px
      fontWeight: 600
      lineHeight: 20px
    subheadline:
      fontFamily: SF Pro
      fontSize: 15px
      fontWeight: 400
      lineHeight: 20px
    footnote:
      fontFamily: SF Pro
      fontSize: 13px
      fontWeight: 400
      lineHeight: 18px
    caption:
      fontFamily: SF Pro
      fontSize: 12px
      fontWeight: 400
      lineHeight: 16px
  website:
    h1:
      fontFamily: ui-rounded, SF Pro Rounded, system-ui, sans-serif
      fontSize: 5.2rem
      fontWeight: 700
      lineHeight: 1.02
      letterSpacing: -0.035em
    h2:
      fontFamily: ui-rounded, SF Pro Rounded, system-ui, sans-serif
      fontSize: 3.2rem
      fontWeight: 700
      lineHeight: 1.08
      letterSpacing: -0.02em
    h3:
      fontFamily: ui-rounded, SF Pro Rounded, system-ui, sans-serif
      fontSize: 1.4rem
      fontWeight: 700
      lineHeight: 1.25
      letterSpacing: -0.005em
    button:
      fontFamily: ui-rounded, SF Pro Rounded, system-ui, sans-serif
      fontSize: 1.0625rem
      fontWeight: 600
      lineHeight: 1.3
    body:
      fontFamily: system-ui, sans-serif
      fontSize: 1.125rem
      fontWeight: 400
      lineHeight: 1.6
```

**The app has no fixed text sizes.** The tokens show the default size of a text style on iPhone. In code, always use the
style, so that the text follows Dynamic Type:

| Token | Text style | Example |
| --- | --- | --- |
| `number-lg` | `.largeTitle`, rounded, semibold | "153", "0:47", the app name on the start page |
| `number-md` | `.title`, rounded, semibold | "5 days" |
| `card-title` | `.title2`, semibold | "Brushing Streak", "History" |
| `question` | `.title3`, semibold | "Which Color Is Your Brush?" |
| `headline` | `.headline` | "Pressure is good", "13 sessions in 7 days" |
| `body` | `.body` | The text of the start page, buttons |
| `value` | `.subheadline`, semibold | "82%", "White+, high", "Optimal White" |
| `subheadline` | `.subheadline`; medium for the connection and the date of a session | "Every morning and evening" |
| `footnote` | `.footnote` | "sessions left", "Part 4 of 8", "15% worn" |
| `caption` | `.caption`; semibold for weekdays | "Battery", the legend of the chart |

- **Digits that change** use `monospacedDigit()`, so that the number does not move.
- **Hierarchy** comes from size, weight and the two ink colors. There is no italic text and no text in capital letters.
- **Website sizes** in the tokens are the largest ones. `h1` follows the width of its column, and `h2` becomes smaller with
  `clamp()` on a narrow screen.

## Layout

```yaml
spacing:
  page-gap: 24px
  page-margin: 16px
  start-margin: 24px
  card-padding: 20px
  card-gap: 16px
  ring-gap: 12px
  row-padding: 10px
  symbol-gap: 10px
  text-gap: 2px
  touch-target: 44px
```

**One page per brush.** The app has no tab bar and no menu. The only other places are sheets: the settings, the
supported brushes, the color of a new brush, and all sessions. With several brushes, the pages are side by side, with dots
at the bottom.

**The first screen** is a composition and not the start of a list:

1. The state of the connection, centered at the top.
2. On the left, the brush, with 40% of the width and nearly the full height.
3. On the right, the ring with the head below it, and the battery, the mode and the last brushing at the bottom.
4. The streak card, which ends at the lower edge of the screen. The history starts below that edge.

**During a brushing**, the timer replaces the bristle ring in the same place, and the last brushing goes away. The
brush, the battery and the mode stay. After a complete brushing, the star stands there for 3.5 seconds, and then the
bristle ring comes back.

**iPhone Duo, open.** Two columns, side by side or one above the other: the brush and its values in the first one, the
streak and the history in the second one. They keep their distance from the fold.

**Large text.** From the first accessibility size on, the values go below the brush, and the seven days of the streak
become a list. The section on accessibility has the details.

**Apple Watch.** One view at a time: the timer during a brushing, the star after a complete one, the list of values at
other times, or how to connect the brush.

**Website.** The content is up to 1120 px wide, with a side margin of 20 to 56 px. A text line has at most 58
characters. The space above a section is 120 px, or 80 px on a phone. The bar with the name and the download button stays
at the top.

## Elevation & Depth

The app is flat. It has three layers and no shadow of its own:

1. The page gradient, which stands still.
2. Cards of white with an opacity of 0.65, or 0.09 in Dark Mode. The gradient shines through, so a card is cooler at the
   top of the screen and greener at the bottom.
3. System controls. The settings button is Liquid Glass, as iOS draws it, and "Add Your Brush" has the prominent glass
   style.

The brush has real depth from its own light, and it stands directly on the page. The ring and the values also have no
card. A card is only for content that is wider than one column: the streak and the history.

The icon and the website have one more layer: frosted water. What is below the waterline is blurred. The app does not
use this effect.

## Shapes

```yaml
rounded:
  badge: 10px
  card: 28px
  full: 9999px
```

- **Circles and round ends** are the main shape. The bristle ring, the timer, the days and the color buttons are
  circles. Each line has a round end.
- **Rings start at the top** and go clockwise.
- **Cards** have a radius of 28 px, and the badge of a brush head has 10 px.
- **Capsules** are for the main button and for the mark of today.
- **The wave** is one line that rises to the right. It belongs to the icon and to the two waterlines of the website. The
  water of the website ends in round lower corners, as in a glass.

## Motion & Micro-interaction

```yaml
motion:
  state-change:
    duration: 450ms
    delay: 0ms
    timingFunction: ease-in-out
  timer-second:
    duration: 1000ms
    delay: 0ms
    timingFunction: linear
  brush-appear:
    duration: 400ms
    delay: 0ms
    timingFunction: ease-out
  brush-float:
    duration: 1500ms
    delay: 0ms
    timingFunction: ease-in-out
  battery-pulse:
    duration: 1200ms
    delay: 0ms
    timingFunction: ease-in-out
  star-shape:
    duration: 600ms
    delay: 300ms
    timingFunction: ease-out
  star-check:
    duration: 300ms
    delay: 600ms
    timingFunction: ease-out
  star-bristles:
    duration: 1300ms
    delay: 700ms
    timingFunction: ease-out
```

The page is still, and only the brush floats.

- **Float.** The brush moves 2 mm up and 2 mm down in its own scale, and turns a little. One way takes `brush-float`,
  and then it goes back. The website does the same with 4 px.
- **Drag.** A drag turns the brush by at most 16 degrees and resists more and more. After the drag it springs back (500
  ms, bounce 0.3). Its back never shows. The page still scrolls when the drag starts on the brush.
- **Charger.** The battery light of the brush fades to 10% in `battery-pulse`, and then it comes back.
- **New state.** The ring, the timer and the label of the connection change with `state-change`. A brush head comes off
  upwards, and the next one comes down onto the handle, in the same time.
- **Timer.** The arc moves for the whole second, and the digits fade into the next ones for the same time.
- **Star.** The arcs of the timer close to a circle, which springs into the star in `star-shape` (bounce 0.4). The
  check mark draws itself in `star-check`. In `star-bristles`, seven loose bristles fly away from the star like
  confetti. They turn, fall a little and disappear.
- **Numbers** of the streak and of the sessions left roll to their new value.
- **Timer on the website.** The scroll moves the timer through a White+ brushing, from 0:00 to 2:40. The pressure is too
  high for a part of it. On a wide screen, this is next to the text about the pressure. Only CSS does this. A browser
  without scroll animations shows 0:47.
- **Bristle ring on the website.** The scroll wears a new brush head from 180 sessions left to 9. One bristle after the
  other bends, and the number, the time and the color follow the rules of the app. A browser without scroll animations
  shows 153.

**Touch.** The iPhone gives a warning vibration when the pressure becomes too high, and the watch taps the wrist. The
app has no other haptic feedback.

**Reduce Motion.** The brush stands still, does not follow a drag, and changes its head without an animation. Its
battery light is steady on the charger. The star is complete from the start and has no loose bristles. The brush on the
website stands still too, its timer shows 0:47, and its ring shows 153. When the wrist is down, the timer and the star
on the watch do not animate.

## Voice & Content Strategy

- **Tone:** plain, exact and calm. Say what is, and what the user can do. No exclamation marks, no jokes, no praise and
  no medical advice.
- **Privacy claims** are facts that a reader can check: "No account, no ads, and all data stays on this device." Do not
  write that something is "secure" or "trusted".
- **Capital letters:** title case for titles, buttons and alert titles ("Show All Sessions"). Sentence case for states,
  names of values and explanations ("Last brushing"). The website uses sentence case for its headings.
- **Buttons** name the result: "Add Your Brush", "Try a Demo Brush", "Remove Brush". A sheet closes with "Done".
- **Instructions** start with the action: "Pick up your brush to connect", "Press less".

Terms:

| Write | For | Do not write |
| --- | --- | --- |
| brush | The toothbrush | handle, which is only a word of the code |
| brush head, head | The part that wears out | |
| brushing, session | One use, and its record | |
| part | One step of the timer | segment, which is only a word of the code |
| excessive pressure | The name of the value | |
| this device | The iPhone or the watch | iPhone |

States and values:

- **Empty and unknown:** say it, and never guess. "No brush head attached", "Unknown brush head", "Date unknown", "Not
  loaded yet".
- **Errors:** the title says what did not work, and the text says what to do. "The Brush Was Not Added": "Pick up your
  brush or turn it on, hold it near this device and try again."
- **Not connected:** show the last known values, and when they were read: "Last connected 3 hours ago".
- **Time:** the length of a session is minutes and seconds, "2:05". An estimate has "≈" and one unit, "≈ 2 months".
- **Percent:** "86%", without a space in each language.
- **Demo:** the demo page always has a label and a way out. On the iPhone these are "Demo brush" and the button "Add Your
  Brush", on the watch "Demo" and the back button. The website says that its pictures show invented sessions.

The app and the watch app have seven languages: English, German, French, Spanish, Slovak, Czech and Italian. German,
Czech and Slovak use the informal form. The names of the brushing modes stay in English, because the brush has them
printed that way. A new text must fit in the longest language.

## Components

```yaml
components:
  page-top:
    backgroundColor: "{colors.phone.sky}"
    textColor: "{colors.phone.ink}"
    padding: "{spacing.page-margin}"
  page-bottom:
    backgroundColor: "{colors.phone.mint}"
    textColor: "{colors.phone.secondary-ink}"
    padding: "{spacing.page-margin}"
  card:
    backgroundColor: "{colors.phone.card}"
    textColor: "{colors.phone.ink}"
    rounded: "{rounded.card}"
    padding: "{spacing.card-padding}"
  button-main:
    backgroundColor: "{colors.primary}"
    textColor: "{colors.on-primary}"
    typography: "{typography.app.body}"
    rounded: "{rounded.full}"
  button-plain:
    textColor: "{colors.phone.fresh}"
    typography: "{typography.app.body}"
    height: "{spacing.touch-target}"
  button-remove:
    backgroundColor: "#FFFFFF"
    textColor: "{colors.phone.destructive}"
    typography: "{typography.app.body}"
  bristle-fresh:
    backgroundColor: "{colors.phone.fresh}"
  bristle-used:
    backgroundColor: "{colors.phone.used}"
  bristle-pressure:
    backgroundColor: "{colors.phone.pressure}"
  ring-number:
    textColor: "{colors.phone.ink}"
    typography: "{typography.app.number-lg}"
  ring-number-worn:
    textColor: "{colors.phone.warning}"
    typography: "{typography.app.number-lg}"
  timer-arc:
    backgroundColor: "{colors.phone.fresh}"
    rounded: "{rounded.full}"
    width: 14px
  timer-arc-pressure:
    backgroundColor: "{colors.phone.pressure}"
    rounded: "{rounded.full}"
    width: 14px
  head-badge:
    backgroundColor: "#FFFFFF"
    textColor: "#000000"
    typography: "{typography.app.headline}"
    rounded: "{rounded.badge}"
    padding: 6px
  head-badge-black:
    backgroundColor: "#000000"
    textColor: "#FFFFFF"
    typography: "{typography.app.headline}"
    rounded: "{rounded.badge}"
    padding: 6px
  value-name:
    textColor: "{colors.phone.secondary-ink}"
    typography: "{typography.app.caption}"
  value-text:
    textColor: "{colors.phone.ink}"
    typography: "{typography.app.value}"
  day-badge-complete:
    backgroundColor: "{colors.phone.complete}"
    rounded: "{rounded.full}"
    size: 40px
  day-today:
    backgroundColor: "{colors.phone.fresh}"
    textColor: "{colors.on-primary}"
    typography: "{typography.app.caption}"
    rounded: "{rounded.full}"
  dark-page-top:
    backgroundColor: "{colors.phone-dark.night}"
    textColor: "{colors.phone-dark.ink}"
    padding: "{spacing.page-margin}"
  dark-page-bottom:
    backgroundColor: "{colors.phone-dark.deep-water}"
    textColor: "{colors.phone-dark.secondary-ink}"
    padding: "{spacing.page-margin}"
  dark-card:
    backgroundColor: "{colors.phone-dark.card}"
    rounded: "{rounded.card}"
    padding: "{spacing.card-padding}"
  dark-button-main:
    backgroundColor: "{colors.phone-dark.fresh-fill}"
    textColor: "{colors.on-primary}"
    typography: "{typography.app.body}"
    rounded: "{rounded.full}"
  dark-button-plain:
    backgroundColor: "{colors.phone-dark.night}"
    textColor: "{colors.phone-dark.fresh}"
    typography: "{typography.app.body}"
    height: "{spacing.touch-target}"
  dark-button-remove:
    backgroundColor: "#2C2C2E"
    textColor: "{colors.phone-dark.destructive}"
    typography: "{typography.app.body}"
  dark-ring-number-worn:
    backgroundColor: "{colors.phone-dark.night}"
    textColor: "{colors.phone-dark.warning}"
    typography: "{typography.app.number-lg}"
  dark-bristle-used:
    backgroundColor: "{colors.phone-dark.used}"
  dark-bar-pressure:
    backgroundColor: "{colors.phone-dark.pressure}"
    textColor: "{colors.phone-dark.on-mark}"
  dark-day-today:
    backgroundColor: "{colors.phone-dark.fresh}"
    textColor: "{colors.phone-dark.on-mark}"
    typography: "{typography.app.caption}"
    rounded: "{rounded.full}"
  dark-day-badge-complete:
    backgroundColor: "{colors.phone-dark.complete}"
    textColor: "{colors.phone-dark.on-mark}"
    rounded: "{rounded.full}"
    size: 40px
  watch-page:
    backgroundColor: "{colors.watch.page}"
    textColor: "{colors.watch.ink}"
  watch-value-name:
    backgroundColor: "{colors.watch.page}"
    textColor: "{colors.watch.secondary-ink}"
  watch-warning:
    backgroundColor: "{colors.watch.page}"
    textColor: "{colors.watch.warning}"
  watch-timer-arc:
    backgroundColor: "{colors.watch.fresh}"
    width: 9px
  watch-timer-arc-pressure:
    backgroundColor: "{colors.watch.pressure}"
    width: 9px
  watch-timer-track:
    backgroundColor: "{colors.watch.used}"
    width: 9px
  website-button:
    backgroundColor: "{colors.primary}"
    textColor: "{colors.on-primary}"
    typography: "{typography.website.button}"
    rounded: "{rounded.full}"
    padding: 8px
    height: "{spacing.touch-target}"
  website-button-hover:
    backgroundColor: "{colors.website.fresh-pressed}"
    textColor: "{colors.on-primary}"
  website-water:
    backgroundColor: "{colors.website.water}"
    textColor: "{colors.website.on-water}"
  website-water-deep:
    backgroundColor: "{colors.website.deep}"
    textColor: "{colors.website.bent-text}"
  website-timer-arc:
    backgroundColor: "{colors.watch.fresh}"
    width: 22px
  website-timer-arc-pressure:
    backgroundColor: "{colors.watch.pressure}"
    width: 22px
  website-footer:
    backgroundColor: "{colors.phone.ink}"
    textColor: "{colors.phone.mint}"
```

Most views have a `#Preview` with their states. Look at it before you change a view.

### Bristle ring

`@App/BristleRing.swift`. This is the sign of Plain Brush. It shows the wear of the brush head.

- One bristle is one session. A new head has 180 bristles.
- A fresh bristle is straight and teal. All of them become `warning` when 30 sessions or less are left.
- A used bristle is bent and grey, and as long as its session. It is orange when that session had too much pressure.
- The oldest session is at the top, and the use goes clockwise.
- The middle has the number of sessions left, and the time that is left.

Never replace the ring with a percent bar or with a filled arc. Without a head, the ring is a grey band with the holes
of the bristles (`EmptyRing`). The middle says "No brush head attached". Below it is a button with `info.circle`. It
opens a small text, because the brush can miss a head that is on: "If a head is on, take it off, wait a few seconds and
push it on again." An Oral-B iO with its reminder off has the same grey band with "The brush does not count the use of
its head".

### Timer

`@Shared/RoutineRing.swift`, on the iPhone and on the watch. One arc for each part of the mouth, with a gap of 3 px
between the round ends. The filled arcs are teal, and all of them become orange while the pressure is too high. The
words below the ring say the same: "Pressure is good" with a check mark, or "Press less" with a triangle. An Oral-B iO
tells only of too much pressure, so it never has "Pressure is good". The ring always keeps its size and its place.

### Star

`@Shared/BrushingStage.swift`, on the iPhone and on the watch. The sign that a brushing is complete, in the place of
the timer. A star with ten round tips has a check mark in it. It is teal, because green is only for a complete day, and
its line is as wide as the line of the timer. The text below it is "Brushing complete".

The handle decides what is complete. After an early stop, the bristle ring comes back without a star.

### Values

`@Shared/HandleValues.swift`. A symbol in teal, the name of the value in a small text, and the value below it. The
symbols stand in a column of 36 px (26 px on the watch), so that all texts start at one edge. The symbol of a battery
below 20% is in `warning`, but not on the charger. There, the symbol has a bolt and the text says "82%, charging". On the
watch, the list also has the brush head.

### Brush head label

`@App/HeadLabel.swift`. A badge with the letters of the real head, white or black like the head itself. In Dark Mode, a
black badge has a thin edge. Next to it are the name and the wear in percent. An unknown head has a question mark and an
info button.

### Streak card

`@App/StreakCard.swift`. The length on the right, and the seven days of this week below it. Each day is a ring of two
halves: the left one is the morning, and the right one is the evening.

| Day | Badge |
| --- | --- |
| Morning and evening | Two green halves, and a check mark on a green disc, white or in Dark Mode dark |
| Only one of them | One teal half, and a sun or a moon |
| No brushing | Two pale halves |
| Not loaded yet | A grey question mark |
| Today | The weekday is on a teal capsule, white or in Dark Mode dark |

A broken streak has no red color and no message.

### History

`@App/History.swift`. A switch for week or month, a summary in words, a bar chart and the list of sessions. A bar is one
day with its sessions on top of each other, in teal, or in orange for too much pressure. The chart is 175 px high and
has about four grid lines. Below it is a legend. A row has the date and the length, and below them the mode and the
warning. A session without a date has a row at its place in the order, but no part in the chart and in the summary.

### Review request

`@App/ReviewRequest.swift`. Only the system window of iOS, without a question or a button of the app before it. It
comes at least 3 seconds after the star has gone, so the user can look at the new session first. When a sheet, an alert
or a popover is open, it waits for the next brushing. The first one comes after the third brushing, the second one after
14 more, and the next ones after 90 more. Only a brushing that the app gets within 5 minutes counts. iOS shows at most
three requests in a year.

### Buttons and forms

- **Main button:** full width, prominent glass, large, tinted with `fresh-fill`. At most one on a page.
- **Plain button:** teal text without a frame, at least 44 px high.
- **Settings:** a system form with the rows of iOS on the page gradient. Headers and footers use secondary ink.
- **Supported brushes:** the same form, opened from the start page and the settings, with one section for each state:
  "Tested", "Should work" and "Not supported yet". The page to report a brush has the same form. It has the
  button "Find a Brush" first, then the section "Your Paired Brushes" with a button for each of them. The text of a report
  is monospaced and can be selected.
- **Reports:** "Write Email" and "Copy and Open GitHub" always stand together, and the text next to them says that an
  issue on GitHub is public. When the brush gave its last brushing, the switch "Include Last Brushing" stands above them.
  It is on at first, and the text of the report changes with it. A brush that the app can only report has no page:
  "Remove Brush" is a swipe action in the list of the report page, and a button below the finished report.
- **Color buttons:** circles of 32 px in the color of the brush, and half in gold for white and gold. The chosen one has
  a teal ring of 2.5 px. Colors that do not fit in one row stand in two rows, with five in the first one.

## Symbols

All symbols are SF Symbols, except for the GitHub mark in the settings. A symbol always stands next to a text, or its
button has a label for VoiceOver.

| Meaning | Symbol |
| --- | --- |
| Good, connected | `checkmark.circle.fill` |
| Needs attention | `exclamationmark.triangle.fill` |
| Searching for the brush | `antenna.radiowaves.left.and.right` |
| Demo | `sparkles` |
| More about the brush head | `info.circle` |
| Battery, mode, last brushing | `battery.75percent` and its other steps, `battery.100percent.bolt` on the charger, `dial.medium`, `clock` |
| Brush head on the watch | `circle.dotted` |
| Morning, evening | `sun.max.fill`, `moon.fill` |

## 3D brush

`@App/FloatingBrush.swift` and `@App/BrushEntity.swift`. The models are our own work. Their sources are in `Models3D/`.

- **Pose:** upright, with the head at the top and tilted to the right by about 7 degrees. The camera has a narrow angle
  of 18 degrees, so the shape has almost no distortion.
- **Light:** a bright studio with two tall panels, which give long highlights. The brush casts no shadow on the page.
- **Materials:** a satin handle with a vertical gradient, a glossy neck, a metal ring, and matte bristles that are
  visible one by one.
- **State:** the lights of the mode, the intensity and the battery are the ones of the real brush. They are white, light
  blue on a blue DiamondClean 9000, green on a Sonicare for Kids, and dark on any other pink, white or champagne handle.
  The battery light is yellow below 20% and amber below 10%. On the charger, only the battery light is on, and it pulses.
- **Front:** an HX960X has three names of modes on its panel, and the other ExpertClean handles have four. A Sonicare for
  Kids has a white front without a sticker, because the stickers show drawings of Philips.
- **Oral-B iO:** one shape for the iO 9 and the iO 10, with a black glass panel, a tilted light ring and a round head. The
  body has speckles only on the white and the black iO 10. The app does not know which head is on, so it always shows the
  usual one: black on a black, blue or aqua handle, else white. The panel has the two signs of the buttons and no logo.
- **Unknown model:** before the first connection, a handle has the shape of the DiamondClean 9000. Aqua and green have the
  shape of the Sonicare for Kids, and white and gold has the shape of the ExpertClean, because only they have these colors.
- **Default:** the purple DiamondClean 9000 stands for the app on the start page, on the website and in the store. The
  pairing sheet of iOS shows it too, as a flat picture without a background.

The real proportions, colors and letters of a product are wanted. Logos and brand names are not.

## App icon

`@App/AppIcon.icon/icon.json`, for Icon Composer. The icon is the bristle ring, half in frosted water. It has no text
and no toothbrush.

- **Ring:** 28 bristles, so that they stay visible at a small size. 23 are straight and white (`#FFFFFF` to `#D3FAF2`).
  Five are bent and orange (`#FFC94D` to `#FF8A1F`), at the top right. In the icon, orange means used. In the app, it
  means pressure.
- **Background:** a vertical gradient in teal, `#14CDB6` to `#007A70`.
- **Water:** `#12B9BE` to `#067A98` in the lower half, below a white waterline that rises to the right.
- **Frosted glass:** a clear layer in front of the ring (`#C4FFF8` to `#4FE0EE`, with an opacity of 0.26) blurs the
  bristles below the waterline.
- **Appearances:** default, dark (`#0C4C48` to `#031C1C`, with a deep blue water) and tinted (grey). The watch uses the
  same layers in a circle.

The website uses pictures of the default icon. Make them from the `.icon` file, and convert them to sRGB.

## Website

`@docs/index.html`, and `@docs/_layouts/default.html` for the privacy policy.

The page has one job: a person who owns a Sonicare toothbrush sees what the app does, checks the model, and gets the app.
The order follows this: first the app, then the toothbrushes and the price, then the privacy.

- **First screen:** the brush and the main page of the app stand in the frosted water of the icon. On the left are the
  title, the App Store badge, the price and a link to the list of toothbrushes. All of this fits on the first screen.
- **App Store badge:** the black artwork of Apple, without a change. It is on the page once, on the first screen, at least
  40 px high, with a free space of a quarter of its height. It has no hover effect. The bar and the end of the page have
  our own teal button with the same link.
- **Below the waterline:** the water becomes darker, from `water` to `deep`. The live timer of the app stands there in
  the colors of the watch, which are made for a dark page.
- **Then** the page returns to mint, with the bristle ring, three screens of the app, the toothbrushes and the facts.
  Sections have a title, text and simple tables with thin lines, and no cards.
- **Toothbrushes:** the five models that work or should work, from our own 3D models and never from a product picture.
  Each one stands above its name, its model numbers and its state. On a phone, the names are a list below the picture.
  Brushes that do not work are a list without a picture.
- **Second water:** one week as bristles at their time of day. White bristles are a routine, and bent orange ones break
  it. Orange text has enough contrast only in the lower part.
- **Pictures** of the app are real screens with invented sessions, with round corners and a thin line, and without a
  phone frame. They stand upright, because Apple allows no tilted or drawn devices.
- **Footer:** mint text on ink, with the links, the sources and the trademarks of Philips and Apple.

## App Store pictures

Their sources are not in this repository.

- **One scene:** all pictures share one background from sky to mint, and objects can cross from one picture to the next.
- **Objects:** real screens of the app on devices that tilt to different sides, soft shadows, and the purple brush once
  in large.
- **Text:** a short title in ink, in a very heavy system font and in title case ("Your Toothbrush. No Ads."). Below it
  are one or two lines of facts with a middle dot between them ("Battery · Mode · Brush head").
- **Languages:** each picture exists in all seven languages, with the app in the same language.

## Accessibility

The App Store page names six features. Each new view must support them:

| Feature | How the app does it |
| --- | --- |
| VoiceOver | A ring, a row or a day is one element with a full sentence. Changes of the brush are announced. The 3D brush is hidden |
| Voice Control | The visible text of a button is its name. A button without text has a label |
| Larger Text | At accessibility sizes, columns become rows and buttons scroll with the page. Only the rings, the days of the streak and the chart limit the size |
| Differentiate Without Color | A bristle with too much pressure has a dot at its tip, and its bar in the chart has stripes |
| Sufficient Contrast | Text has at least 4.5, and marks have about 3 |
| Reduced Motion | See the section on motion |

- **Color is never the only sign.** Next to it is always a symbol, a shape or a word.
- **Durations** are spoken as "2 minutes, 5 seconds", because "2:05" can also be a time of day. A percent value is spoken
  with the word and not the sign, because the word has several forms in Slovak and Czech.
- **English names** of the modes, the brush heads and the handles are spoken in English in each language.
- **Smart Invert** does not change the brush, the color buttons and the badge of the head, because their colors are
  data.
- **Touch areas** are at least 44 by 44 px.

## Do's and Don'ts

- **Do** use the names in `Palette.swift`. A new color needs a new meaning, a light value and a dark one.
- **Do** keep the first screen as it is: the brush, the ring, the values and the streak. New content goes below the
  streak.
- **Do** check a new view with the largest text, in each language, and with Differentiate Without Color.
- **Do** say "this device" in the app, and never "iPhone".
- **Don't** add a setting for Dark Mode, a second accent color, a shadow or another gradient to the interface.
- **Don't** set text in `pressure`, `used` or `complete`.
- **Don't** use orange for decoration, or red for a bad result.
- **Don't** add points, awards or notifications. The streak is a count and not a game, and the star is the same after each
  complete brushing.
- **Don't** use a logo of Philips or Oral-B or a product picture, or a brand name in the app name, the icon, the
  subtitle or the App Store pictures. The App Store description can name Philips Sonicare to say which models work.
- **Don't** load a font, a script or a picture from another host. The website says that it does not, and the app has no
  network access.
