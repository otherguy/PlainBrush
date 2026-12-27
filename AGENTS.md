# Plain Brush agent instructions

## Release

- A push to `main` is a test release: the Xcode Cloud workflow "Main → TestFlight" archives the app and gives it to the
  TestFlight group "Internal Testing". Apple does not accept these builds for the App Store or for external testers.
- That workflow does not start when all files of a push are in `docs/`, `metadata/`, `probe/`, `Models3D/` or `.github/`,
  or are `README.md`, `DESIGN.md`, `AGENTS.md` or `LICENSE.md`. It looks at all commits of the push. `NOTICES.md` is a part
  of the app, so it starts a build. A new folder also does, until it is in the start condition of the workflow.
- App Store Connect never adds a build of Xcode Cloud to a group by itself, also when the group has access to all builds.
  The post-actions "TestFlight Internal Testing" and "TestFlight External Testing" of the workflows do it, and a run
  then has a step with this name. Without that step, run `asc builds add-groups --build-id <build> --group <group>`, with
  `--submit --confirm` for the external group. `READY_FOR_BETA_TESTING` means that testers do not get the build yet, and
  `IN_BETA_TESTING` means that they do.
- `asc xcode-cloud workflows` does not show post-actions and cannot change an archive that has one. Use
  `asc web xcode-cloud workflows describe` and `edit`, which need a web session (`asc web auth status`).
- A git tag is a release: the workflow "Tag → App Store" archives the tagged commit for the App Store and gives it to the
  TestFlight group "External Testing". The tag is the version without a prefix, for example `1.1.0`, or a release
  candidate, for example `1.1.0-rc.1`. It does not set the version: set `MARKETING_VERSION` in `project.yml`, without
  `-rc.1`, push `main`, then tag that commit and push the tag.
- Apple reviews the first external build of each `MARKETING_VERSION` (Beta App Review). Later builds of that version can
  need no full review. Only one build of a version can be in review, and Apple takes six builds in 24 hours. The texts
  for this review are in App Store Connect: `asc testflight review view` and `asc testflight app-localizations list`.
- Xcode Cloud only uploads the build. Attach it with `asc versions attach-build`, check it with `asc validate --deep`, and
  submit it with `asc review submit`.
- `project.yml` is the source of `PlainBrush.xcodeproj`. After a change, run `mise exec -- xcodegen generate` and commit
  the project, because Xcode Cloud does not run XcodeGen.
- Xcode Cloud signs the app, but it cannot register a bundle ID or turn on a capability. Do both with `asc bundle-ids`
  before the push that needs them, or the export fails.
- The App Store texts are in `metadata/`. Check them with `asc metadata validate --dir metadata`.
- The website is `docs/index.html`, with its pictures in `docs/site/`. GitHub Pages serves `docs/` from `main`, so a push
  publishes it. The pages have no scripts and load nothing from other hosts, and their last paragraph says so.
- `docs/privacy.md` is the only copy of the privacy policy. GitHub Pages renders it with `docs/_layouts/default.html` at
  `/PlainBrush/privacy`, the address in the app and in `metadata/`.

## Checks

- Run `mise install` and `lefthook install` once for each checkout. The hooks run the linters and tests of
  `.github/workflows/ci.yml`.
- GitHub Actions uses Linux runners only, because Mac runners are too expensive. It runs the linters and the BrushKit
  unit tests, so BrushKit must compile without CoreBluetooth. Build the app and the probe on this Mac before a push.
- BrushKit: `swift test --package-path Packages/BrushKit`. No test needs a toothbrush.
- App on a simulator: `xcode-runner xcode build --sim <task> -project PlainBrush.xcodeproj -scheme PlainBrush`.
- 3D models: change `Models3D/*.sculta`, then run `Models3D/build.sh`, which writes `App/Models/`. The number of `tufts`
  parts of a head must be the number of its colours in `App/HeadLook.swift`.
- `DESIGN.md` describes the design of the apps, the icon and the website. Read it before you change a view. After a change
  of the design, correct it and run `npx @google/design.md lint DESIGN.md`, which must show no warnings.
- The App Store page says that the app supports VoiceOver, Voice Control (iPhone), Larger Text, Differentiate Without Color
  Alone, Sufficient Contrast and Reduced Motion. Check a new or changed view against each of them.
- Real toothbrush: `probe/build.sh`, then `probe/run.sh dump`, `probe/run.sh monitor` or `probe/run.sh report`. The last
  two run the code of the app.

## Limits

- BrushKit writes only to the characteristics in `CharacteristicID.writable`. Others can start the motor or change the
  handle in a way that nobody has tested. `docs/PROTOCOL.md` lists what is known.
- An Oral-B gets no write at all. Its command channel can reset the handle, and `docs/PROTOCOL.md` says what else is there.
- The watch app and the probe work only with a Sonicare: they search for the service that a Sonicare advertises.
- This repository is public. Captures hold a serial number and a brushing history, so they stay in `captures/`, which
  git ignores. Replace the chip ID and the dates before a record becomes test data.
- No third-party packages, no network access and no analytics in the app.
- Texts of the app and the privacy text say "this device", not "iPhone".
- Czech and Slovak texts speak to the user in the informal form ("tvůj kartáček", "tvoja kefka"), as the German ones do
  with "du". This applies to the app, the watch app, `metadata/` and the App Store pictures.
- No logo or product picture of Philips or Oral-B. No name of a toothbrush brand in the app name, the subtitle, the
  keywords, the icon or the App Store pictures. The App Store description can name Philips Sonicare, but only to say
  which models work, and with the sentence that the app is independent.
- The App Store texts say "for Kids" only as a part of the model name "Sonicare for Kids" in the list of models. App Review
  guideline 5.1.4 forbids words that make children the main audience of an app outside the Kids category.
- `App/SupportedBrushesPage.swift`, `README.md` and `docs/index.html` have the same list of brushes, and
  `docs/PROTOCOL.md` has the reasons. `metadata/` has a shorter one, without brushes that do not work.
- Code from other projects must have a licence that lets the copyright holder publish the app in the App Store. Record
  it in `NOTICES.md`.
