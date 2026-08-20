# Examples

Two runnable apps, both driving the same protocol.

| | What it exercises | Toolchain |
|---|---|---|
| [`ios-swiftui/`](ios-swiftui) | [`native/ios/ToyBroadcaster.swift`](../native/ios/ToyBroadcaster.swift) directly | Xcode only |
| [`rn-demo/`](rn-demo) | the React Native module in [`react-native/`](../react-native), JS API and native bridge | Xcode + node + CocoaPods |

Both apps have the same three controls: an **intensity slider** over the ten commands (sorted
weakest to strongest, so the index is the level), a **hold-to-send** button that re-broadcasts
while your finger is down, and a **keep sending** latch that re-broadcasts until you toggle it off.
Moving the slider mid-broadcast retargets it; moving it while idle fires a short preview buzz.

Worth knowing: the toy runs **only while it is hearing the command**. It does not latch — stop
broadcasting and it stops. That is why holding and latching are the two controls, and why there is
no off command to send. See
[docs/protocol.md](../docs/protocol.md#broadcast-is-on-silence-is-off).

**Neither works in the Simulator.** `CBPeripheralManager` reports `.unsupported` there, so
`isSupported()` stays false and every send is a no-op. Both apps say so on screen. You need a real
iPhone, which means a signing team — free Apple ID works.

The constants baked into both apps came from one physical toy, and so did the intensity ranking. If
yours does not respond, capture your own with [`tools/sniff_ads.py`](../tools/sniff_ads.py) — see
[docs/reverse-engineering.md](../docs/reverse-engineering.md).
