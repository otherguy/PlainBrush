# Plain Brush

An iPhone app for Philips Sonicare toothbrushes with Bluetooth, with an Apple Watch app planned. It shows the battery,
the wear of the brush head, the live timer and the stored sessions. It has no account, no ads and no tracking, and it
uses no network.

Plain Brush is an independent project. It is not affiliated with Philips. Philips and Sonicare are trademarks of
Koninklijke Philips N.V.

## Status

In development. The Bluetooth code is confirmed on a DiamondClean 9000 (HX991X).

## Folders

| Folder | Content |
| --- | --- |
| `App/` | iPhone app |
| `Packages/BrushKit/` | Bluetooth protocol, shared by the apps and the Mac probe |
| `probe/` | Mac command-line tool that tests BrushKit with a real brush |
| `docs/PROTOCOL.md` | What we know about the Bluetooth protocol |

## Build

You need Xcode 27.2 or later and [mise](https://mise.jdx.dev), which installs the tools in `.tool-versions`.

1. Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and enter your team ID.
2. Run `mise install` and `lefthook install`.
3. Open `PlainBrush.xcodeproj`.

`project.yml` is the source of the Xcode project. Run `mise exec -- xcodegen generate` after you change it, or after you
add or remove files.

## Privacy

The app collects no data. [PRIVACY.md](PRIVACY.md) tells what it stores on the device.

## Licence

[GPL-3.0](LICENSE.md). The app in the App Store is published by the copyright holder.
Notices for the sources that this project uses are in [NOTICES.md](NOTICES.md).
