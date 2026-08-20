#!/usr/bin/env python3
"""
Watch what the iPhone broadcasts while the vendor app drives the toy.

    pip3 install bleak
    python3 sniff_ios_ads.py

Put the phone next to the Mac, open the vendor app, and work the controls.
Anything whose advertisement changes while you do that is the control channel.
"""
import asyncio, sys
from bleak import BleakScanner

MARKER = bytes.fromhex("6db643")          # LoveSpouse protocol marker
last = {}                                  # address -> last seen blob

def blob(adv):
    parts = []
    for cid, data in (adv.manufacturer_data or {}).items():
        parts.append(("mfg:%04x" % cid, data.hex()))
    for u in (adv.service_uuids or []):
        parts.append(("svc", u))
    for u, data in (adv.service_data or {}).items():
        parts.append(("svcdata:" + str(u), data.hex()))
    return parts

def raw_bytes(adv):
    out = b""
    for cid, data in (adv.manufacturer_data or {}).items():
        out += cid.to_bytes(2, "little") + data
    for u in (adv.service_uuids or []):
        try: out += bytes.fromhex(u.replace("-", ""))
        except Exception: pass
    for u, data in (adv.service_data or {}).items():
        out += data
    return out

def cb(dev, adv):
    parts = blob(adv)
    if not parts:
        return
    key = dev.address
    sig = repr(parts)
    if last.get(key) == sig:
        return                              # unchanged, ignore
    changed = key in last
    last[key] = sig

    hit = MARKER in raw_bytes(adv)
    flag = "  <<< 6DB643 MARKER" if hit else ""
    tag  = "CHANGED" if changed else "new    "
    name = adv.local_name or dev.name or "?"
    print(f"[{tag}] {key}  rssi={adv.rssi}  name={name!r}{flag}")
    for k, v in parts:
        print(f"          {k}: {v}")
    sys.stdout.flush()

async def main():
    print("scanning — drive the toy from the app now; Ctrl-C to stop\n")
    scanner = BleakScanner(detection_callback=cb)
    await scanner.start()
    try:
        while True:
            await asyncio.sleep(1)
    except KeyboardInterrupt:
        pass
    finally:
        await scanner.stop()

asyncio.run(main())
