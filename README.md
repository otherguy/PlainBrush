<!-- markdownlint-disable-next-line MD033 MD041 -->
<img src="docs/site/icon.webp" width="120" alt="">

# Plain Brush

An iPhone and Apple Watch app for Philips Sonicare toothbrushes with Bluetooth. It shows the live timer and the pressure,
the wear of the brush head, the battery and the stored sessions. Your brushing data stays on your device: no account, no
server, no ads and no tracking.

<!-- markdownlint-disable MD033 -->
<a href="https://apps.apple.com/app/id6851986469">
  <img src="docs/site/app-store.svg" height="60" alt="Download on the App Store">
</a>
<!-- markdownlint-enable MD033 -->

US$1.99, paid once, without a subscription. The [website](https://otherguy.github.io/PlainBrush/) shows the app, and
the reason for it.

[![The website: a purple toothbrush and the main page of the app stand in clear water](docs/site/og.jpg)](https://otherguy.github.io/PlainBrush/)

## What it shows

- **Brush head:** a ring with one bristle for each session. It shows how many of the 180 sessions are left, and about how
  much time that is.
- **Live timer:** the parts of the routine, and a warning when you press too hard. The Apple Watch app does the same, and
  connects to the toothbrush without the iPhone.
- **Streak and history:** each session with its length, its mode and the time with excessive pressure.
- **Several toothbrushes:** a page for each one, in 3D, with its name, its color and the head that is on it.
- **Your choice:** Apple Health and an export as a CSV file, if you want them. A demo brush shows the app without a
  toothbrush.

The app needs iOS 26 or later, and watchOS 26 or later for the watch. It has seven languages: English, German, French,
Spanish, Italian, Czech and Slovak. It supports VoiceOver, Voice Control on the iPhone, Larger Text, Differentiate Without
Color Alone, Sufficient Contrast and Reduced Motion.

## Why

A Sonicare toothbrush with Bluetooth can keep a log of your brushings: date, time, length, mode and pressure. The log is
useful to you. It also shows when you get up, when you go to bed and when you are not at home.

- **The times tell where you were.** Two British tabloids reported that a smart toothbrush exposed an affair: it recorded
  a brushing at home when the person should have been at work. Bruce Schneier lists it as
  [surveillance](https://www.schneier.com/blog/archives/2025/05/surveillance-via-smart-toothbrush.html).
- **Others want health data.** Some insurers already give discounts for the data of fitness trackers. An
  [article about a toothbrush with a camera](https://www.fashiontimes.co.uk/dyson-camera-jet-toothbrush-privacy-concerns-1763414)
  reports that sceptics see dental data as a plausible next step, not a confirmed plan.
- **A promise can change.** The maker of that toothbrush says that it stores no pictures. The article answers that new
  terms, a new partner or a new owner can change this.
- **A toothbrush does not need the internet.** A
  [TechRadar author](https://www.techradar.com/news/internet-enabled-toothbrushes-seemed-like-total-overkill-until-i-tried-one)
  had this doubt, and then liked the help of a brush that uses only Bluetooth. Many
  [readers on Reddit](https://www.reddit.com/r/gadgets/comments/1eh2cz2/ai_toothbrushes_are_coming_for_your_teethand_your/)
  do not want an AI toothbrush, and some see no need for an app.

The help is useful, and it works without an account and without a server. The developer gets no data from the app, so the
developer cannot leak or sell it.

## Compared with the official app

From the [App Store label](https://apps.apple.com/us/app/philips-sonicare/id1047099766) and the
[privacy notice](https://www.philips.com/a-w/sonicare-app.html) of the Philips Sonicare app, read on 25 December 2026:

| | Philips Sonicare app | Plain Brush |
| --- | --- | --- |
| Account | Necessary, says the privacy notice | None |
| Name and email address | Collected, also for advertising or marketing | Not asked for |
| Sessions with time stamps and serial numbers | Stored in the cloud of Philips, if you agree | On your device, and in its backups |
| Use of the app, advertising identifier | Collected for analytics, if you agree | Not collected |
| Your insurer or dentist | Can get data in some countries, if you join a program | No such function |

## Supported toothbrushes

The app is made for Philips Sonicare toothbrushes with Bluetooth, but it does not work with all models yet. We plan to
support more toothbrushes, also of other brands. The model number is on the bottom of the handle.

| Toothbrush | Model numbers | Status | What you see |
| --- | --- | --- | --- |
| DiamondClean 9000 | HX991X | Tested | Everything |
| DiamondClean Smart | HX992X, HX993X | Should work | Everything |
| ExpertClean | HX960X, HX961X, HX962X, HX969X, HX97XX | Should work | Everything |
| Prestige 9900 | HX999X | Should work | Everything |
| Sonicare for Kids | HX63XX | Should work | Battery and timer |
| Sonicare 6500, 7100 | HX74XX | Not supported yet | |
| Sonicare for Kids | HX66XX | Not supported yet | |
| Next-Generation Prestige | HX98XX | Not supported yet | |
| Oral-B, Oclean, Laifen | With Bluetooth | Not supported yet | |

- **Tested:** we use the app with this toothbrush.
- **Should work:** public notes about these models say or suggest that they send the same data, but nobody has tested them
  with this app.
- **Not supported yet:** the app cannot show these toothbrushes, but it can make a report about them.

**You can help.** Open Settings > Supported Brushes > Report a Brush in the app. The app reads what your toothbrush sends
and changes nothing on it. You read the report, then you send it as an email or as an
[issue](https://github.com/otherguy/PlainBrush/issues/new/choose). A report about a model that "should work" helps too.

The [protocol notes](docs/PROTOCOL.md) have the details of each model.

## Folders

| Folder | Content |
| --- | --- |
| `App/` | iPhone app |
| `Watch/` | Apple Watch app |
| `Shared/` | Colors, texts and views that both apps use |
| `Packages/BrushKit/` | Bluetooth protocol, shared by the apps and the Mac probe |
| `probe/` | Mac command-line tool that tests BrushKit with a real brush |
| `docs/PROTOCOL.md` | What we know about the Bluetooth protocol |
| `docs/index.html`, `docs/site/` | The website, which GitHub Pages serves |
| `docs/privacy.md` | The privacy policy, which is also a page of the website |

## Build

You need Xcode 27.2 or later and [mise](https://mise.jdx.dev), which installs the tools in `.tool-versions`.

1. Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and enter your team ID.
2. Run `mise install` and `lefthook install`.
3. Open `PlainBrush.xcodeproj`.

`project.yml` is the source of the Xcode project. Run `mise exec -- xcodegen generate` after you change it, or after you
add or remove files.

## Privacy

The app collects no data. The [privacy policy](docs/privacy.md) tells what it stores on the device.

## Licence

[GPL-3.0](LICENSE.md). The app in the App Store is published by the copyright holder.
Notices for the sources that this project uses are in [NOTICES.md](NOTICES.md).

## Trademarks

Plain Brush is an independent project. It is not affiliated with Philips. Philips and Sonicare are trademarks of
Koninklijke Philips N.V. The names of the other brands belong to their owners. They only say which toothbrushes we mean.

Apple, the Apple logo, Apple Watch and iPhone are trademarks of Apple Inc., registered in the U.S. and other countries
and regions. App Store is a service mark of Apple Inc.
