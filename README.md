# axivux-ble

Reverse-engineered BLE protocol and native drivers for the **AXIVUX Mini Bullet Vibrator**
([ASIN B0D5YDP6Y5][amz], $8.99) — and, most likely, the rest of the LoveSpouse-family toys that
flood the sub-$15 tier on Amazon under a rotating cast of brand names.

Ships a **React Native module** (iOS + Android), plus standalone **Swift** and **Kotlin** classes
if you'd rather not take the dependency.

```ts
import { send, hold, stop } from 'axivux-ble';

await send(3);              // fire one command
await hold(3);              // hold it (re-broadcasts on an interval)
await stop();               // release
```

---

## The interesting part

This toy does not work the way BLE toys normally work. There is **no GATT connection** — no
characteristic to write to, nothing to pair with. The phone shouts commands into the air as BLE
*advertisements* and the toy passively listens. That's why it never shows up under Android's
Bluetooth settings, and why the vendor app makes you type a 6-digit code from the packaging
instead of picking the device from a scan list: there's nothing to discover, so the device identity
has to be typed in.

The wrinkle: **iOS cannot advertise manufacturer-specific data.** `CBPeripheralManager` accepts
exactly two advertising keys, local name and service UUIDs, and errors on anything else. The
Android app broadcasts the command as manufacturer data with company ID `0xFFF0`; the iOS app
smuggles the identical 14 bytes through the *service UUID list* instead — thirteen 16-bit UUIDs,
little-endian, which is the one advertising field Apple allows you to fill with arbitrary bytes.

```
Android    6D B6 43 5E 87 DB 4F F7 4C 1A | XX | B8 | YY YY
iOS        F9 08 49 B3 BE EE CC 5A C7 93 | XX | 0A | YY YY
           └──────── constant, 10 bytes ─┘  cmd  const  checksum
```

Same structure, different encoding table. Full details in [docs/protocol.md](docs/protocol.md);
how it was worked out is in [docs/reverse-engineering.md](docs/reverse-engineering.md).

## Findings at a glance

| | |
|---|---|
| Device | AXIVUX Mini Bullet Vibrator, [B0D5YDP6Y5][amz], $8.99 |
| Vendor app package | `top.runduck.ny.flutter_kstert` (Flutter) |
| Transport | BLE advertisement broadcast — **no GATT, no connection, no pairing** |
| Android encoding | manufacturer data, company ID `0xFFF0`, 14-byte body |
| iOS encoding | 13 × 16-bit service UUIDs, same 14 bytes little-endian |
| Encryption | none |
| Commands | 10 discrete (9 vibration modes + off) |
| Continuous intensity | **no** — canned modes only |
| Checksum | last 2 bytes, a pure function of the command byte |
| Range control | none; fire-and-forget, re-send to hold |

## Limitations you should know before building on this

- **No continuous intensity.** The firmware exposes ten canned commands. There is no amplitude
  byte. If you need a smooth 0–100% ramp, this is the wrong hardware — get something with a real
  GATT interface (buttplug.io's [device config][bpcfg] is the place to look).
- **iOS foreground only.** Backgrounded iOS apps push service UUIDs into the "overflow area",
  which only a device explicitly scanning for that exact UUID can see. The toy scans unfiltered,
  so it won't. The vendor app has the same constraint.
- **Constants are per-unit.** The ten constant bytes encode a device identity. The values in this
  repo are from one physical toy. Capture your own with
  [`tools/sniff_ads.py`](tools/sniff_ads.py) and pass them to `setConstants()`.
- **Command labels unknown.** Indices 0–9 are the ten observed commands, but which index is which
  mode wasn't recorded. [Ten-minute fix documented here](docs/reverse-engineering.md#labelling-the-commands).

## Install

```sh
npm install axivux-ble
cd ios && pod install
```

Android autolinking picks up the module. Add the runtime permission request for
`android.permission.BLUETOOTH_ADVERTISE` on API 31+ — the manifest entry ships with the module but
the runtime grant is your app's job.

On iOS, add `NSBluetoothAlwaysUsageDescription` to `Info.plist`.

## API

| Function | Description |
|---|---|
| `isSupported()` | BLE advertising available and permitted |
| `send(index, durationMs = 250)` | Broadcast command `index` for `durationMs` |
| `sendRaw(command, checksum, durationMs = 250)` | Broadcast an arbitrary captured pair |
| `hold(index, intervalMs = 200)` | Re-broadcast on an interval until `stop()` |
| `stop()` | Stop broadcasting |
| `setConstants(head, tail, commands)` | Swap in constants captured from your own unit |
| `getConstants()` | Read back the active constants |

`COMMANDS` is exported as the built-in table of `[command, checksum]` pairs.

## Repo layout

```
native/ios/ToyBroadcaster.swift        standalone Swift class, no RN dependency
native/android/ToyBroadcaster.kt       standalone Kotlin class, no RN dependency
react-native/                          the RN module (TS + Swift bridge + Kotlin bridge)
tools/sniff_ads.py                     live BLE advertisement sniffer (macOS/Linux, bleak)
tools/parse_btsnoop.py                 extract advertising commands from an Android HCI snoop log
docs/protocol.md                       packet format, command tables, limits
docs/reverse-engineering.md            how it was worked out, and how to redo it for your unit
```

The Kotlin driver supports **both** encodings — service-UUID (byte-identical to iOS, so the command
table is shared) and manufacturer-data (what the stock Android app sends).

## Capturing your own device's constants

```sh
pip3 install bleak
python3 tools/sniff_ads.py
```

Put the phone next to the computer, open the vendor app, work the controls. Only advertisements
that *change* get printed. Full walkthrough in
[docs/reverse-engineering.md](docs/reverse-engineering.md).

## Credits

- [buttplug.io](https://github.com/buttplugio/buttplug) — the reference database of toy BLE
  protocols. This device isn't in it, but its device config and Rust protocol implementations were
  the map for everything else.
- [pylovespouse](https://github.com/RevenantFreddy/pylovespouse) — identified the `6db643` marker
  and the broadcast-not-connect design.
- [Bluetooth-LE-Spam](https://github.com/simondankelmann/Bluetooth-LE-Spam) — further
  LoveSpouse-family payloads.

## Disclaimer

Not affiliated with AXIVUX or the vendor app's authors. This is interoperability work on hardware I
own: observing what an app I installed broadcasts over the air, and re-emitting the same packets.
No DRM, encryption, or access control was circumvented, because there isn't any. Use on devices you
own.

## License

MIT

[amz]: https://www.amazon.com/dp/B0D5YDP6Y5
[bpcfg]: https://github.com/buttplugio/buttplug/blob/master/crates/buttplug_server_device_config/build-config/buttplug-device-config-v5.json
