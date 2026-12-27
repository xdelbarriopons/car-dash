#!/usr/bin/env bash
# Downloads the regions in regions.txt from Geofabrik (OpenStreetMap), keeps only speed limits
# and speed cameras, and writes RoadData/<region>.cdr for the app. Runs on GitHub (Ubuntu) weekly.
# Each region is processed and its big files deleted before the next, so France fits on the disk.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
work="$root/.osm"
out="$root/RoadData"
mkdir -p "$work"
rm -rf "${out:?}"
mkdir -p "$out"

curl -sSfL -o "$work/index.json" https://download.geofabrik.de/index-v1-nogeom.json
python3 "$here/regions.py" "$here/regions.txt" "$work/index.json" > "$work/urls.txt"

while read -r id url flags; do
  echo "== $id ($flags): $url"
  curl -sSfL -o "$work/$id.osm.pbf" "$url"
  osmium tags-filter "$work/$id.osm.pbf" w/maxspeed n/highway=speed_camera -o "$work/$id.f.pbf" --overwrite
  rm -f "${work:?}/${id:?}.osm.pbf"
  osmium export "$work/$id.f.pbf" -f geojsonseq --format-option print_record_separator=false \
    --geometry-types point,linestring -o "$work/$id.geojsonseq" --overwrite
  rm -f "${work:?}/${id:?}.f.pbf"
  python3 "$here/make_tiles.py" "$out/$id.cdr" "$work/$id.geojsonseq" "$flags"
  rm -f "${work:?}/${id:?}.geojsonseq"
done < "$work/urls.txt"

echo "Speed limits and speed cameras: (c) OpenStreetMap contributors, ODbL 1.0. https://www.openstreetmap.org/copyright" \
  > "$out/ATTRIBUTION.txt"
ls -lh "$out"
du -sh "$out"
