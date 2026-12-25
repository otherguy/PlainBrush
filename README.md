# Plain Brush

An iPhone and Apple Watch app for Philips Sonicare toothbrushes with Bluetooth. It shows the battery, the wear of the
brush head, the live timer and the stored sessions. It has no account, no ads and no tracking, and it uses no network.

Plain Brush is an independent project. It is not affiliated with Philips. Philips and Sonicare are trademarks of
Koninklijke Philips N.V.

## Status

In development. The Bluetooth code is confirmed on a DiamondClean 9000 (HX991X).

## Folders

| Folder | Content |
| --- | --- |
| `App/` | iPhone app |
| `Watch/` | Apple Watch app |
| `Packages/BrushKit/` | Bluetooth protocol, shared by the apps and the Mac probe |
| `Models3D/` | Source scripts of the 3D brushes |
| `probe/` | Mac command-line tool that tests BrushKit with a real brush |
| `docs/PROTOCOL.md` | What we know about the Bluetooth protocol |

## Build

You need Xcode 27 and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

1. Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` and enter your team ID.
2. Run `xcodegen`.
3. Open `PlainBrush.xcodeproj`.

## Licence

[GPL-3.0](LICENSE). The app in the App Store is published by the copyright holder.
Notices for the sources that this project uses are in [NOTICES.md](NOTICES.md).
