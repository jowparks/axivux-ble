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

Ten distinct commands were observed. The product listing claims nine vibration modes plus off,
but off here is just the absence of a broadcast (see below), so the mapping is not obvious.

**The table is sorted weakest to strongest**, ranked by hand against the physical toy, so the index
is the intensity level. The capture order was arbitrary and is not preserved — the last column maps
back to it in case you have notes written against the old numbering.

| # | iOS: command | iOS: checksum | cmd byte | band | was # |
|---|---|---|---|---|---|
| 0 | `0ABD` | `6909` | `BD` | `B` | 9 |
| 1 | `0AB9` | `0E69` | `B9` | `B` | 4 |
| 2 | `0AB7` | `9479` | `B7` | `B` | 3 |
| 3 | `0AB2` | `EAC1` | `B2` | `B` | 2 |
| 4 | `0AA8` | `8220` | `A8` | `A` | 1 |
| 5 | `0AAC` | `E540` | `AC` | `A` | 0 |
| 6 | `0AAF` | `CF28` | `AF` | `A` | 5 |
| 7 | `0AAD` | `FC98` | `AD` | `A` | 8 |
| 8 | `0A99` | `2D5A` | `99` | `9` | 6 |
| 9 | `0A8C` | `C673` | `8C` | `8` | 7 |

## The command byte's high nibble is a power band

The ranking above was measured by feel, not derived. But it is not arbitrary either — sort the ten
commands by measured intensity and the **high nibble of the command byte falls monotonically**:

```
level    0    1    2    3    4    5    6    7    8    9
byte    BD   B9   B7   B2   A8   AC   AF   AD   99   8C
band     B    B    B    B    A    A    A    A    9    8
```

Four `0xB*` commands, then four `0xA*`, then `0x99`, then `0x8C`, with no interleaving. Under a
random ranking the odds of a split that clean are 4!·4!/10! ≈ **1 in 6300**, so the high nibble is
almost certainly a coarse power band the firmware selects on — the low nibble picking a pattern
within it.

The byte does **not** give a total order, though:

- Inside the `0xB` band the ranking is exactly byte-descending: `BD` > `B9` > `B7` > `B2`.
- Inside the `0xA` band it is not: measured order is `A8`, `AC`, `AF`, `AD`. Byte-descending would
  be `AF`, `AD`, `AC`, `A8` — near enough the reverse.

Both bands cannot be monotone in the same direction, so nothing in the packet arbitrates levels 4–7.
Those four are the soft spot in the ranking: they are one band apart from each other, close in
perceived strength, and the bytes disagree with the measurement. If you re-rank one thing, re-rank
those.

## Broadcast is on, silence is off

The toy runs **only while it is hearing the command**. It does not latch: stop advertising and it
stops within a beat. That is why the vendor app re-advertises ~15×/second the whole time a mode is
running, and it is why the API has both `send` (a buzz that lasts as long as you keep the
advertisement up) and `hold` (re-broadcast on an interval until told otherwise).

So there is no off command to find — `stop()` is off. The product listing's "9 vibration modes plus
off" does not obviously map onto the ten commands captured here; whether one of the ten is a
dedicated stop is unknown, and does not matter in practice.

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

The manufacturer-data table is **still unlabelled** and is not index-aligned with the iOS table —
the two captures were taken separately. Only the iOS table has been ranked. See
[reverse-engineering.md](reverse-engineering.md) for how to rank and label them.

## These constants are per-unit

The 10 constant bytes encode a device identity. Your unit will have different ones. When the iOS
app asks you to "manually add" a device and type a 6-digit code from the packaging, that code is
what the app turns into these bytes — there is nothing to discover over the air, so it has to be
typed in.

Capture your own with [`tools/sniff_ads.py`](../tools/sniff_ads.py).

## Known limits

- **Ten discrete commands, no continuous intensity.** The firmware exposes canned modes. There is
  no amplitude byte to ramp. Sorting the modes by strength (above) gives you a ten-notch control,
  which is the closest thing to a ramp available; it cannot be made smooth in software.
- **iOS foreground only.** Backgrounded iOS apps move service UUIDs into the "overflow area",
  visible only to a device explicitly scanning for that exact UUID. The toy does an unfiltered
  scan, so it will not see them. The vendor app has the same limitation.
- **The toy only runs while it hears you.** No latch, no acknowledgement. Re-advertise continuously
  for as long as you want it running — the vendor app does roughly 15×/second — and stop
  advertising to turn it off.
- **Size budget on iOS.** Thirteen 16-bit UUIDs plus the AD header is 28 bytes — exactly Apple's
  documented limit for the advertising dictionary. Adding a local name will push you over and iOS
  will silently drop or relocate UUIDs.

[pls]: https://github.com/RevenantFreddy/pylovespouse
