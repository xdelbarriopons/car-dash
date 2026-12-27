"""Turns regions.txt into Geofabrik download links (from Geofabrik's own index), keeping any flags.

Prints one line per region: <id> <pbf url> <flags or ->
"""
import json
import sys

index = json.load(open(sys.argv[2]))
by_id = {f["properties"]["id"]: f["properties"] for f in index["features"]}
missing = False
for line in open(sys.argv[1]):
    parts = line.split("#")[0].split()
    if not parts:
        continue
    rid, flags = parts[0], parts[1:]
    props = by_id.get(rid)
    if not props or "pbf" not in props.get("urls", {}):
        close = [i for i in by_id if rid[:4] in i]
        print(f"Unknown region '{rid}'. Similar ids: {', '.join(sorted(close)[:15])}", file=sys.stderr)
        missing = True
        continue
    print(rid, props["urls"]["pbf"], ",".join(flags) or "-")
sys.exit(1 if missing else 0)
