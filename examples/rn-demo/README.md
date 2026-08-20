# RN demo — React Native example

Drives the module in [`react-native/`](../../react-native) through its public JS API
(`send` / `hold` / `stop` / `getConstants`), so it exercises the native bridge
([`AxivuxBle.swift`](../../react-native/ios/AxivuxBle.swift) on iOS,
[`AxivuxBleModule.kt`](../../react-native/android/src/main/java/com/axivuxble/AxivuxBleModule.kt) on
Android) as well as the TypeScript layer.

The dependency is `"axivux-ble": "file:../../react-native"`, which npm installs as a symlink — you
are running the code in this repo, not a copy from the registry. Metro is pointed at that folder in
[`metro.config.js`](metro.config.js) so edits reload.

## Run it

```sh
cd examples/rn-demo
npm install
(cd ios && pod install)
npm start
```

Then open the workspace and run on your iPhone — advertising does not work in the Simulator:

```sh
open examples/rn-demo/ios/RnDemo.xcworkspace
```

Set **Team** under Signing & Capabilities first (the checked-in project has none), and change the
bundle identifier if `org.reactjs.native.example.RnDemo` is taken on your account.

`npx react-native run-ios --device` works too, once signing is configured.

Android:

```sh
npm run android
```

The module ships the `BLUETOOTH_ADVERTISE` manifest entry but not the runtime grant. On API 31+ the
app must request it before anything broadcasts — this example does not, so add
`PermissionsAndroid.request(PermissionsAndroid.PERMISSIONS.BLUETOOTH_ADVERTISE)` if you take it
further.

## What the UI does

- **Intensity slider** — ten notches, one per entry in `COMMANDS`. That table is sorted weakest to
  strongest, so the notch index is the level and the slider is just `send(index, 250)`. RN core
  dropped `Slider` in 0.60, so this is a ~40-line `PanResponder` in [`App.tsx`](App.tsx) rather
  than another pod.
- **Hold to send** — `hold(index, 200)` on press-in, `stop()` on press-out.
- **Keep sending** — latches the same repeat on until toggled off.
- The log records every call and what it returned.

Moving the slider while broadcasting retargets the repeat. Moving it while idle sends a single
250 ms advertisement, which is enough: the toy latches whatever it last heard.

**`stop()` does not stop the toy.** It takes the advertisement down and the toy keeps running the
last command it heard. Level 0 is the weakest command and is the likely off command, but that was
never confirmed — see [docs/protocol.md](../../docs/protocol.md#command-table-this-unit).

## Notes

- `isSupported()` reflects `CBPeripheralManager`'s state, which is not settled at launch and changes
  again when the user answers the permission prompt. [`App.tsx`](App.tsx) polls it every 500 ms until
  it turns true rather than checking once.
- `Info.plist` carries `NSBluetoothAlwaysUsageDescription`. Without it iOS kills the app as soon as
  the module constructs its `CBPeripheralManager`.
- The intensity ranking came from one physical unit and the command byte only corroborates the
  coarse banding, so levels 4–7 are the least certain. Re-rank yours with
  [`setConstants`](../../docs/reverse-engineering.md#ranking-and-labelling-the-commands) and a
  reordered command table.
