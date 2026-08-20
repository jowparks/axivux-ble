# AxivuxDemo — SwiftUI example

A plain Xcode app. No package manager, no dependencies: the project references
[`native/ios/ToyBroadcaster.swift`](../../native/ios/ToyBroadcaster.swift) **in place**, so editing
the driver and hitting Run picks up the change.

## Run it

```sh
open examples/ios-swiftui/AxivuxDemo.xcodeproj
```

1. Select the **AxivuxDemo** target → **Signing & Capabilities** → set **Team** to your Apple ID.
   (The checked-in project has no team, because team IDs are per-developer.)
2. Change the bundle identifier if `com.example.axivuxdemo` is taken on your account.
3. Pick your iPhone as the destination and Run. Advertising does not work in the Simulator —
   the app will say so.
4. Accept the Bluetooth prompt. The status pill turns green when `CBPeripheralManager` is powered on.

## What the UI does

- **Intensity slider** — ten notches, one per command. The command table is sorted weakest to
  strongest, so the notch index is the level and the slider is just `send(index:)`. It is not a
  continuous ramp; the firmware has no amplitude byte.
- **Hold to send** — re-broadcasts the selected level while your finger is down (`hold(index:)`),
  and calls `stop()` on release. A plain SwiftUI `Button` only fires on touch-up, so this is a
  `DragGesture(minimumDistance: 0)`.
- **Keep sending** — latches the same repeat on until you toggle it off. Verified against the
  hardware: it vibrates continuously while latched, and while the hold button is down.
- **Repeat interval** — the `interval:` argument to `hold`. The vendor app re-advertises ~15×/second.
- The log records every call and whether the driver accepted it.

Moving the slider while broadcasting retargets the repeat. Moving it while idle sends a single
250 ms advertisement — a preview buzz, since the toy stops as soon as the advertisement does.

**The toy runs only while it is hearing the command.** It does not latch, so `stop()` — and
letting go of the hold button — is the off switch, and there is no off command to send. See
[docs/protocol.md](../../docs/protocol.md#broadcast-is-on-silence-is-off).

The intensity ranking came from one physical unit, and the command byte only corroborates the
coarse banding — levels 4–7 are the least certain. This app is the fastest way to re-rank yours,
or to work out which command is which named mode:
[docs/reverse-engineering.md](../../docs/reverse-engineering.md#ranking-and-labelling-the-commands).

## Files

```
AxivuxDemo/AxivuxDemoApp.swift   entry point
AxivuxDemo/ToyController.swift   the glue: ToyBroadcaster -> ObservableObject
AxivuxDemo/ContentView.swift     the UI
generate_project.rb              regenerates the .xcodeproj (only needed if you add a file)
```

`generate_project.rb` uses the `xcodeproj` gem, which ships with CocoaPods:

```sh
ruby examples/ios-swiftui/generate_project.rb
```
