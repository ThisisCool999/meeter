#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

SRC="${1:-}"
if [ -z "$SRC" ]; then
  SRC=$(ls -t icon-source/*.png icon-source/*.PNG icon-source/*.svg icon-source/*.SVG 2>/dev/null | head -1 || true)
fi
if [ -z "$SRC" ] || [ ! -f "$SRC" ]; then
  echo "No image found. Drop a square PNG or SVG (ideally 1024x1024) into icon-source/, or pass a path:" >&2
  echo "  scripts/set_icon.sh path/to/icon.png" >&2
  exit 1
fi
echo "Source: $SRC"

WORK="$SRC"
ext=$(printf '%s' "${SRC##*.}" | tr '[:upper:]' '[:lower:]')
if [ "$ext" = "svg" ]; then
  echo "Rasterizing SVG at 1024..."
  swiftc scripts/rasterize_svg.swift -o /tmp/meeter_rasterize_svg
  /tmp/meeter_rasterize_svg "$SRC" /tmp/meeter_svg_raster.png 1024
  WORK=/tmp/meeter_svg_raster.png
fi

swiftc scripts/prepare_icon.swift -o /tmp/meeter_prepare_icon
set +e
/tmp/meeter_prepare_icon "$WORK" scripts/appicon-master.png
code=$?
set -e
if [ "$code" -eq 3 ]; then
  echo "(transparent background — using as-is)"
  cp "$WORK" scripts/appicon-master.png
elif [ "$code" -ne 0 ]; then
  echo "prepare_icon failed (exit $code)" >&2
  exit "$code"
fi

./scripts/make_appicon.sh scripts/appicon-master.png
echo ""
echo "Icon updated. Next:"
echo "  1. Build:  xcodebuild -project Meeter.xcodeproj -scheme Meeter -destination 'platform=macOS' build"
echo "  2. Copy the built Meeter.app to /Applications (and 'killall Dock' if the old icon is cached)."
