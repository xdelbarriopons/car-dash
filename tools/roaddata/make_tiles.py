"""Packs OpenStreetMap speed limits and speed cameras for one region into RoadData/<region>.cdr.

Usage: make_tiles.py <out.cdr> <in.geojsonseq> [flags]   (flags: "nocameras", or "-")
Input is a GeoJSON sequence from `osmium export`.

File format (little-endian):
  "CDR2", u32 tile count, then per tile: i32 row, i32 col, u32 offset, u32 length,
  then the tile blobs. A tile is 0.05 x 0.05 degrees (row = floor(lat / 0.05)).
  A tile blob is varints (zigzag for signed values):
    way count; per way: limit code, point count, then lat, lon as zigzag deltas (degrees x 1e5)
    camera count; per camera: lat, lon (zigzag, absolute, degrees x 1e5), limit code (0 = unknown)
  limit code = posted value * 2 + (1 if the value is in mph else 0)
Road shapes are simplified (Douglas-Peucker, 4 m), which keeps bends and drops straight-line points.
"""
import json
import math
import re
import struct
import sys
from collections import defaultdict

TILE = 0.05
TOLERANCE_M = 4.0
DRIVABLE = {
    "motorway", "trunk", "primary", "secondary", "tertiary", "unclassified", "residential",
    "living_street", "road", "motorway_link", "trunk_link", "primary_link",
    "secondary_link", "tertiary_link",
}
NAMED = {  # implicit limits: value, mph
    "es:urban": (50, 0), "es:rural": (90, 0), "es:motorway": (120, 0), "es:trunk": (100, 0),
    "es:zone30": (30, 0), "es:zone20": (20, 0), "es:living_street": (20, 0),
    "ad:urban": (50, 0), "ad:rural": (90, 0),
    "fr:urban": (50, 0), "fr:rural": (80, 0), "fr:motorway": (130, 0), "fr:zone30": (30, 0),
    "fr:zone20": (20, 0),
    "gb:nsl_single": (60, 1), "gb:nsl_dual": (70, 1), "gb:motorway": (70, 1),
    "gb:nsl_restricted": (30, 1), "gb:zone20": (20, 1), "gb:zone30": (30, 1),
}


def limit_code(value):
    if not value:
        return None
    v = str(value).strip().lower().split(";")[0].strip()
    if v in NAMED:
        n, mph = NAMED[v]
        return n * 2 + mph
    m = re.match(r"^(\d+(?:\.\d+)?)\s*(mph|km/h|kmh|kph)?$", v)
    if not m:
        return None
    n = int(round(float(m.group(1))))
    if not 5 <= n <= 150:
        return None
    return n * 2 + (1 if m.group(2) == "mph" else 0)


def varint(n, out):
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            return


def zigzag(n, out):
    varint((n << 1) ^ (n >> 63), out)


def cell(lat, lon):
    return (math.floor(lat / TILE), math.floor(lon / TILE))


def simplify(coords):
    """Douglas-Peucker on [lon, lat] points, in metres, keeping both ends."""
    n = len(coords)
    if n <= 2:
        return coords
    k = math.cos(math.radians(coords[0][1])) * 111_320
    xy = [(lon * k, lat * 111_320) for lon, lat in coords]
    keep = [False] * n
    keep[0] = keep[-1] = True
    stack = [(0, n - 1)]
    while stack:
        a, b = stack.pop()
        ax, ay = xy[a]
        bx, by = xy[b]
        dx, dy = bx - ax, by - ay
        length2 = dx * dx + dy * dy
        worst, worst_i = -1.0, -1
        for i in range(a + 1, b):
            px, py = xy[i]
            if length2 == 0:
                d = math.hypot(px - ax, py - ay)
            else:
                t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / length2))
                d = math.hypot(px - (ax + t * dx), py - (ay + t * dy))
            if d > worst:
                worst, worst_i = d, i
        if worst > TOLERANCE_M:
            keep[worst_i] = True
            stack.append((a, worst_i))
            stack.append((worst_i, b))
    return [c for c, kept in zip(coords, keep) if kept]


def main(out_path, src, flags):
    no_cameras = "nocameras" in flags
    ways = defaultdict(list)    # cell -> encoded ways
    cams = defaultdict(list)    # cell -> (lat, lon, code)
    n_ways = n_points = n_cams = 0
    with open(src, encoding="utf-8") as fh:
        for line in fh:
            line = line.strip().lstrip("\x1e")
            if not line:
                continue
            f = json.loads(line)
            geom, tags = f.get("geometry") or {}, f.get("properties") or {}
            kind = geom.get("type")
            if kind == "LineString":
                if tags.get("highway") not in DRIVABLE:
                    continue
                code = limit_code(tags.get("maxspeed"))
                if code is None:
                    continue
                pts = simplify(geom["coordinates"])
                blob = bytearray()
                varint(code, blob)
                varint(len(pts), blob)
                plat = plon = 0
                cells = set()
                for lon, lat in pts:
                    ilat, ilon = round(lat * 1e5), round(lon * 1e5)
                    zigzag(ilat - plat, blob)
                    zigzag(ilon - plon, blob)
                    plat, plon = ilat, ilon
                    cells.add(cell(lat, lon))
                data = bytes(blob)
                for c in cells:
                    ways[c].append(data)
                n_ways += 1
                n_points += len(pts)
            elif kind == "Point" and tags.get("highway") == "speed_camera" and not no_cameras:
                lon, lat = geom["coordinates"]
                cams[cell(lat, lon)].append(
                    (round(lat * 1e5), round(lon * 1e5), limit_code(tags.get("maxspeed")) or 0))
                n_cams += 1

    keys = sorted(set(ways) | set(cams))
    blobs = []
    for c in keys:
        b = bytearray()
        varint(len(ways.get(c, [])), b)
        for w in ways.get(c, []):
            b += w
        varint(len(cams.get(c, [])), b)
        for lat, lon, code in cams.get(c, []):
            zigzag(lat, b)
            zigzag(lon, b)
            varint(code, b)
        blobs.append(bytes(b))

    header = bytearray(b"CDR2") + struct.pack("<I", len(keys))
    offset = len(header) + 16 * len(keys)
    for (row, col), blob in zip(keys, blobs):
        header += struct.pack("<iiII", row, col, offset, len(blob))
        offset += len(blob)
    with open(out_path, "wb") as fh:
        fh.write(header)
        for blob in blobs:
            fh.write(blob)
    print(f"{out_path}: {n_ways} roads ({n_points} points), {n_cams} cameras, "
          f"{len(keys)} tiles, {offset / 1e6:.1f} MB")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3].split(",") if len(sys.argv) > 3 else [])
