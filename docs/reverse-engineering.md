# How this was worked out

Roughly two hours, no special hardware — an Android phone, a Mac, and the vendor app.

## 1. Rule out GATT

The obvious first assumption for a BLE toy is a GATT peripheral with a writable characteristic —
that's how most of them work, and it's what [buttplug.io][bp] documents for a hundred-odd devices.
This one isn't that.

Enable **Developer options → Enable Bluetooth HCI snoop log**, toggle Bluetooth off and on (the
log only starts when the stack restarts), drive the vendor app, then:

```bash
adb bugreport bug.zip
unzip bug.zip -d bug
```

Two things in the report settled it immediately. From the `bluetooth_manager` dump:

```
GATT Client Map
  Entries: 0
GATT Server Map
  Entries: 0
```

Zero client entries — the app never connects to anything. And in the same dump the vendor app
appears in the **advertiser** map instead:

```
GATT Advertiser Map
  last 5 advertising:
    top.runduck.ny.flutter_kstert
```

## 2. Read the commands out of the HCI log

The snoop log contained **no ACL packets at all** — no data connections of any kind — but plenty of
HCI commands: 113 × `LE Set Extended Advertising Parameters`, 113 × `LE Set Extended Advertising
Data`, 224 × `LE Set Extended Advertising Enable`. The app was rewriting its own advertising
payload about fifteen times a second.

[`tools/parse_btsnoop.py`](../tools/parse_btsnoop.py) pulls the payloads out. The body was
manufacturer-specific data, company ID `0xFFF0`, 14 bytes, starting `6D B6 43` — the marker used by
[pylovespouse][pls].

**Lesson:** when a toy turns out to be advertisement-driven, the usual `btatt.opcode == 0x52`
Wireshark filter finds nothing and it looks like the capture failed. Look at HCI *commands*, not
ATT writes.

## 3. Work out what iOS does

Manufacturer data is not advertisable from iOS — `CBPeripheralManager.startAdvertising` accepts
only `CBAdvertisementDataLocalNameKey` and `CBAdvertisementDataServiceUUIDsKey`, and [Apple's
docs][apple] say you get an error for anything else. So on the face of it the iOS app should be
impossible. It works anyway, which meant it had to be using the one field that *is* allowed.

[`tools/sniff_ads.py`](../tools/sniff_ads.py) confirmed it. Run it on a Mac, put the iPhone next to
it, and work the app's controls — it prints only advertisements whose contents *change*, so the
background chatter filters itself out:

```
[CHANGED] A970E4F4-…  rssi=-33  name='JOW16'
          mfg:004c: 0100000000000000000000000080000000
          svc: 000008f9   b349   eebe   5acc   93c7
          svc: 00000ab7          <- command
          svc: 00009479          <- checksum
          svc: 00000f0e   1110   1312   1514   1716   1918
```

Decoded little-endian, that is byte-for-byte the same packet shape as the Android capture. The
`mfg:004c` blob alongside it is Apple's own continuity payload, injected by iOS — not from the app,
and the toy ignores it.

## 4. Confirm the checksum is derived

Watching which pairs recur is enough. `0AB7` appeared with `9479` every time; `0AB9` with `0E69`
every time. Across the Android capture, byte 10 likewise determined bytes 12–13. So the last two
bytes are a function of the command byte, and replaying captured pairs is sufficient — no need to
reverse the algorithm.

## Ranking and labelling the commands

The captures record *what* was sent but not *which button* produced it.

**Ranking** (which command is strongest) is done: the iOS table in
[protocol.md](protocol.md#command-table-this-unit) is sorted weakest to strongest, measured by hand
against the toy, and the index is now the intensity level. It was done the crude way — hold the toy,
walk the ten commands with the example app in `examples/`, sort by feel. Note that the command byte
corroborates the coarse banding but not the order within a band, so levels 4–7 are the least certain;
[protocol.md](protocol.md#the-command-bytes-high-nibble-is-a-power-band) has the analysis.

**Labelling** (which command is "wave" vs "pulse" vs "off") is not. Ten minutes fixes that:

1. Run `tools/sniff_ads.py > labelled.txt`.
2. In the vendor app, press **off** first. Wait 3 seconds.
3. Press each mode in turn, 3 seconds apart, writing down the order as you go.
4. The `[CHANGED]` blocks appear in that same order — walk the two lists together.

Do **off** first and verify it. That's the command you want on app backgrounding, on a panic
button, and in `deinit` — and `stop()` will not do it for you, since dropping the advertisement
leaves the toy running whatever it last heard.

## Capturing constants for a different unit

Same procedure. The ten constant bytes differ per device, so `head` and the command table both
need recapturing — and re-ranking, since the intensity order is a property of the unit too. Both the Swift and Kotlin classes take overrides:

```ts
import { setConstants } from 'axivux-ble';

await setConstants(
  ['08F9', 'B349', 'EEBE', '5ACC', '93C7'],
  ['0F0E', '1110', '1312', '1514', '1716', '1918'],
  [['0AAC', 'E540'], ['0AA8', '8220']],
);
```

## Prior art

- [buttplug.io][bp] — by far the best free database of reverse-engineered toy BLE protocols.
  Its device config JSON and Rust protocol implementations give exact UUIDs and command bytes for
  well over a hundred devices. This toy is not among them.
- [pylovespouse][pls] — the `6db643` marker and the broadcast-not-connect design.
- [Bluetooth-LE-Spam][spam] — other LoveSpouse-family payloads.

[bp]: https://github.com/buttplugio/buttplug
[pls]: https://github.com/RevenantFreddy/pylovespouse
[spam]: https://github.com/simondankelmann/Bluetooth-LE-Spam
[apple]: https://developer.apple.com/library/archive/documentation/NetworkingInternetWeb/Conceptual/CoreBluetooth_concepts/BestPracticesForSettingUpYourIOSDeviceAsAPeripheral/BestPracticesForSettingUpYourIOSDeviceAsAPeripheral.html
