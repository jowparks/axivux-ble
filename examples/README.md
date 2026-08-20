# Examples

Two runnable apps, both driving the same protocol.

| | What it exercises | Toolchain |
|---|---|---|
| [`ios-swiftui/`](ios-swiftui) | [`native/ios/ToyBroadcaster.swift`](../native/ios/ToyBroadcaster.swift) directly | Xcode only |
| [`rn-demo/`](rn-demo) | the React Native module in [`react-native/`](../react-native), JS API and native bridge | Xcode + node + CocoaPods |

Both apps have the same three controls: an **intensity slider** over the ten commands (sorted
weakest to strongest, so the index is the level), a **hold-to-send** button that re-broadcasts
while your finger is down, and a **keep sending** latch that re-broadcasts until you toggle it off.
Moving the slider mid-broadcast retargets it.

Worth knowing before you press anything: stopping the broadcast does **not** stop the toy. It
latches whatever command it last heard and keeps running it. Level 0 is the weakest command and is
probably the off command, but that was never confirmed — see
[docs/protocol.md](../docs/protocol.md#command-table-this-unit).

**Neither works in the Simulator.** `CBPeripheralManager` reports `.unsupported` there, so
`isSupported()` stays false and every send is a no-op. Both apps say so on screen. You need a real
iPhone, which means a signing team — free Apple ID works.

The constants baked into both apps came from one physical toy, and so did the intensity ranking. If
yours does not respond, capture your own with [`tools/sniff_ads.py`](../tools/sniff_ads.py) — see
[docs/reverse-engineering.md](../docs/reverse-engineering.md).
