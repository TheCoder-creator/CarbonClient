"""Merge repository audio into the cached browser assets, leaving compiled code intact."""
import json
from pathlib import Path
import re
import struct
import sys
import zlib

MAX = 256 * 1024 * 1024
BASE = "assets/minecraft/"
MAP = BASE + "sounds.json"
CLIPS = BASE + "sounds/"
CODECS = {b"G": 31, b"Z": 15, b"0": None}


def check(condition, message):
    if not condition:
        raise ValueError(message)


def number(n):
    return struct.pack(">I", n)


def unpack(path):
    check(path.stat().st_size <= MAX, f"{path} exceeds 256 MiB")
    blob = path.read_bytes()
    check(not blob.startswith(b"version https://git-lfs"), f"{path} is an LFS pointer, not audio")
    check(blob.startswith(b"EAGPKG$$") and blob.endswith(b":::YEE:>"), f"Invalid EPK header or trailer in {path}")
    check(blob[9:14] == b"ver2.", "Expected EPK version 2")
    pos = 8
    for width in [1, 1, 2]:
        pos += width + int.from_bytes(blob[pos:pos+width], "big")
    pos += 8
    header = blob[:pos]
    count = int.from_bytes(blob[pos:pos+4], "big")
    mode = blob[pos+4:pos+5]
    check(mode in CODECS and 0 < count <= 200000, f"Unsupported EPK in {path}")
    data = blob[pos+5:-8]
    if mode != b"0":
        dec = zlib.decompressobj(CODECS[mode])
        data = dec.decompress(data, MAX + 1)
        check(dec.eof and not dec.unused_data and len(data) <= MAX, "Invalid or oversized compressed data")
    offset = 0

    def take(n):
        nonlocal offset
        check(0 <= n <= len(data) - offset, "Truncated EPK entry")
        offset += n
        return data[offset-n:offset]

    entries = []
    for _ in range(count):
        kind = take(4)
        name = take(take(1)[0]).decode("latin1")
        payload = take(int.from_bytes(take(4), "big"))
        if kind == b"FILE":
            check(len(payload) >= 5 and payload.endswith(b":"), "Malformed EPK file")
            check(number(zlib.crc32(payload[4:-1])) == payload[:4], f"Invalid CRC for {name}")
            payload = payload[4:-1]
        check(take(1) == b">", "Malformed EPK record")
        entries.append((kind, name, payload))
    check(data[offset:] == b"END$", "Missing EPK end marker")
    return header, mode, entries


def pack(header, mode, entries):
    parts = []
    for kind, name, data in entries:
        key = name.encode("latin1")
        if kind == b"FILE":
            data = number(zlib.crc32(data)) + data + b":"
        parts.extend((kind, bytes([len(key)]), key, number(len(data)), data, b">"))
    parts.append(b"END$")
    raw = b"".join(parts)
    check(len(raw) <= MAX, "Combined asset archive exceeds 256 MiB")
    if mode != b"0":
        encoder = zlib.compressobj(6, zlib.DEFLATED, CODECS[mode])
        raw = encoder.compress(raw) + encoder.flush()
    return header + number(len(entries)) + mode + raw + b":::YEE:>"


def merge(assets, sounds, mapping):
    header, mode, original = unpack(assets)
    fallback = json.loads(next(data for kind, name, data in original if kind == b"FILE" and name == MAP))
    clips = {}
    for kind, path, data in unpack(sounds)[2]:
        if kind != b"FILE":
            continue
        name = path.removeprefix("/").removeprefix(BASE).removeprefix("sounds/")
        if re.fullmatch(r"[a-z0-9_./-]+\.ogg", name) and ".." not in name and data.startswith(b"OggS"):
            clips[name[:-4]] = data
    check(clips, "No Ogg recordings found in sounds.epk")
    source = json.loads(mapping.read_bytes())
    events = dict(fallback)
    matched = {}
    for event, spec in source.items():
        direct = []
        for item in spec.get("sounds", []):
            if isinstance(item, dict) and item.get("type") == "event":
                continue
            key = (item if isinstance(item, str) else item["name"]).removeprefix("minecraft:")
            if key in clips:
                matched[key] = clips[key]
                direct.append(item)
        if direct:
            events[event] = {**spec, "sounds": direct}
    check(matched, "No recordings match the pinned 26.2 sound list")
    # Keep original aliases only when their target ultimately has supplied audio.
    changed = {k for k in events if events[k] is not fallback.get(k)}
    while True:
        previous = len(changed)
        for event, spec in source.items():
            if event in changed:
                continue
            aliases = [x for x in spec.get("sounds", []) if isinstance(x, dict) and x.get("type") == "event"
                       and x["name"].removeprefix("minecraft:") in changed]
            if aliases:
                events[event] = {**spec, "sounds": aliases}
                changed.add(event)
        if len(changed) == previous:
            break
    replacements = {CLIPS + k + ".ogg": data for k, data in matched.items()}
    replacements[MAP] = json.dumps(events, separators=(",", ":")).encode()
    entries = [row for row in original if row[0] != b"FILE" or row[1] not in replacements]
    entries.extend((b"FILE", k, v) for k, v in sorted(replacements.items()))
    output = assets.with_suffix(".tmp")
    output.write_bytes(pack(header, mode, entries))
    check(unpack(output)[2] == entries, "EPK verification failed")
    output.replace(assets)
    print(f"Included {len(matched)} of {len(clips)} recordings for {len(changed)} events. "
          f"Kept fallback for {len(events)-len(changed)} events.")


if __name__ == "__main__":
    merge(*map(Path, sys.argv[1:]))
