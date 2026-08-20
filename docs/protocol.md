# Protocol

## Summary

The toy has no GATT server you can usefully talk to. It is a **passive listener**: the phone
broadcasts BLE advertisements and the toy reacts to them. There is no connection, no pairing,
no encryption, and no acknowledgement.

The command packet is 14 bytes. It is sent two different ways depending on which platform the
vendor app is running on, because iOS forbids one of them:

| Platform | AD type | Field |
|---|---|---|
| Android | `0xFF` manufacturer-specific data | company ID `0xFFF0`, 14-byte body |
| iOS | `0x03` complete list of 16-bit service UUIDs | thirteen UUIDs, 26 bytes |

Both carry the same *structure*. The byte values differ between the two encodings — the two
tables are not interchangeable — but the layout matches exactly.

## Packet layout

### Android — manufacturer data, company `0xFFF0`

```
6D B6 43 5E 87 DB 4F F7 4C 1A | XX | B8 | YY YY
└──────── constant, 10 bytes ─┘  cmd  const  checksum
```

`6D B6 43` is the LoveSpouse family marker. The [pylovespouse][pls] library builds its packets
as `000000` + `6db643` + device-id + 3-byte command — same marker, same shape.

### iOS — 16-bit service UUID list

Sixteen-bit UUIDs go on air little-endian, so this advertisement:

```
000008f9  0000b349  0000eebe  00005acc  000093c7
00000aXX
0000YYYY
00000f0e  00001110  00001312  00001514  00001716  00001918
```

becomes this byte stream:

```
F9 08 49 B3 BE EE CC 5A C7 93 | XX | 0A | YY YY
└──────── constant, 10 bytes ─┘  cmd  const  checksum
```

The trailing `0f0e 1110 1312 1514 1716 1918` decodes to the byte run `0e 0f 10 11 … 19`, i.e.
constant filler that pads the advertisement to the length the firmware expects.

## The checksum is a pure function of the command

Across the whole capture, a given command byte was *always* followed by the same two checksum
bytes — `0AB7` always with `9479`, `0AB9` always with `0E69`. So you never need to reverse the
checksum algorithm: capture the pairs once and replay them.

## Command table (this unit)

Ten distinct commands were observed, matching the product listing's "9 vibration modes" plus off.

| # | iOS: command | iOS: checksum |
|---|---|---|
| 0 | `0AAC` | `E540` |
| 1 | `0AA8` | `8220` |
| 2 | `0AB2` | `EAC1` |
| 3 | `0AB7` | `9479` |
| 4 | `0AB9` | `0E69` |
| 5 | `0AAF` | `CF28` |
| 6 | `0A99` | `2D5A` |
| 7 | `0A8C` | `C673` |
| 8 | `0AAD` | `FC98` |
| 9 | `0ABD` | `6909` |

Fifteen manufacturer-data payloads were captured from the Android app:

```
6DB6435E87DB4FF74C1ADAB88EC4    6DB6435E87DB4FF74C1AF7B8C557
6DB6435E87DB4FF74C1AE3B834A5    6DB6435E87DB4FF74C1AF6B81D4E
6DB6435E87DB4FF74C1AE9B84458    6DB6435E87DB4FF74C1AF9B8D5CD
6DB6435E87DB4FF74C1AEEB84C15    6DB6435E87DB4FF74C1AF3B8A530
6DB6435E87DB4FF74C1AF0B8CD1A    6DB6435E87DB4FF74C1AFDB8B5AA
6DB6435E87DB4FF74C1AF2B87D29    6DB6435E87DB4FF74C1AFCB86DB3
6DB6435E87DB4FF74C1AF4B8AD7D    6DB6435E87DB4FF74C1AFFB80599
                                6DB6435E87DB4FF74C1DFEB8D80C
```

**Neither table is labelled** and they are not index-aligned with each other. See
[reverse-engineering.md](reverse-engineering.md) for how to label them.

## These constants are per-unit

The 10 constant bytes encode a device identity. Your unit will have different ones. When the iOS
app asks you to "manually add" a device and type a 6-digit code from the packaging, that code is
what the app turns into these bytes — there is nothing to discover over the air, so it has to be
typed in.

Capture your own with [`tools/sniff_ads.py`](../tools/sniff_ads.py).

## Known limits

- **Ten discrete commands, no continuous intensity.** The firmware exposes canned modes. There is
  no amplitude byte to ramp. This cannot be fixed in software.
- **iOS foreground only.** Backgrounded iOS apps move service UUIDs into the "overflow area",
  visible only to a device explicitly scanning for that exact UUID. The toy does an unfiltered
  scan, so it will not see them. The vendor app has the same limitation.
- **Fire and forget.** No acknowledgement exists. Re-send while a control is held; the vendor app
  re-advertises roughly 15×/second.
- **Size budget on iOS.** Thirteen 16-bit UUIDs plus the AD header is 28 bytes — exactly Apple's
  documented limit for the advertising dictionary. Adding a local name will push you over and iOS
  will silently drop or relocate UUIDs.

[pls]: https://github.com/RevenantFreddy/pylovespouse
