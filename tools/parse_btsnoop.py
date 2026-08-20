#!/usr/bin/env python3
"""
Pull BLE advertising commands out of an Android HCI snoop log.

    adb bugreport bug.zip
    unzip bug.zip -d bug
    python3 parse_btsnoop.py bug/FS/data/misc/bluetooth/logs/btsnoop_hci.log

Prints every distinct advertising payload the phone emitted, in order — both
manufacturer-specific data and service-UUID lists. For a LoveSpouse-family toy the
command channel is whichever one changes as you move the app's controls.

Works even when the snoop log contains no ACL traffic, because these toys never
open a GATT connection: the commands live in HCI *commands*, not in ATT writes.
"""
import struct
import sys
from collections import Counter

# LE Set Extended Advertising Data / LE Set Advertising Data
OP_EXT_ADV_DATA = 0x2037
OP_LEGACY_ADV_DATA = 0x2008


def records(path):
    blob = open(path, "rb").read()
    if blob[:8] != b"btsnoop\x00":
        sys.exit("not a btsnoop file")
    off = 16
    while off + 24 <= len(blob):
        _olen, ilen, flags, _drops, ts = struct.unpack(">IIIIq", blob[off:off + 24])
        off += 24
        yield flags, ts, blob[off:off + ilen]
        off += ilen


def parse_ad(buf):
    """Split an advertising payload into (AD type, value) pairs."""
    out, i = [], 0
    while i < len(buf):
        length = buf[i]
        if length == 0 or i + 1 + length > len(buf):
            break
        out.append((buf[i + 1], buf[i + 2:i + 1 + length]))
        i += 1 + length
    return out


def describe(data):
    """Render one advertising payload as human-readable lines."""
    lines = []
    for ad_type, value in parse_ad(data):
        if ad_type == 0xFF and len(value) >= 2:
            company = struct.unpack("<H", value[0:2])[0]
            lines.append(f"mfg:{company:04x} {value[2:].hex()}")
        elif ad_type in (0x02, 0x03):        # incomplete / complete 16-bit UUIDs
            uuids = [
                struct.unpack("<H", value[i:i + 2])[0]
                for i in range(0, len(value) - 1, 2)
            ]
            lines.append("svc16 " + " ".join(f"{u:04x}" for u in uuids))
        elif ad_type in (0x06, 0x07):        # 128-bit UUIDs
            for i in range(0, len(value), 16):
                lines.append("svc128 " + value[i:i + 16][::-1].hex())
        elif ad_type in (0x08, 0x09):
            lines.append("name " + value.decode("utf-8", "replace"))
    return lines


def main(path):
    seen, last, opcodes = [], None, Counter()

    for _flags, _ts, pkt in records(path):
        if not pkt or pkt[0] != 0x01:        # HCI command packets only
            continue
        opcode = struct.unpack("<H", pkt[1:3])[0]
        opcodes[opcode] += 1
        plen = pkt[3]
        params = pkt[4:4 + plen]

        if opcode == OP_EXT_ADV_DATA and len(params) >= 4:
            data = params[4:4 + params[3]]
        elif opcode == OP_LEGACY_ADV_DATA and len(params) >= 1:
            data = params[1:1 + params[0]]
        else:
            continue

        rendered = describe(data)
        if rendered and rendered != last:
            last = rendered
            seen.append(rendered)

    print(f"advertising payload changes: {len(seen)}\n")
    for i, lines in enumerate(seen):
        print(f"--- #{i}")
        for line in lines:
            print("   ", line)

    if not seen:
        print("No advertising data found. Top HCI opcodes seen:")
        for op, n in opcodes.most_common(10):
            print(f"    0x{op:04x}  {n}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
