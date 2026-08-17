#!/bin/bash
set -euo pipefail

MASTER="${1:-scripts/appicon-master.png}"
ICON_DIR="Meeter/Assets.xcassets/AppIcon.appiconset"

if [ ! -f "$MASTER" ]; then
  echo "master not found: $MASTER" >&2
  echo "usage: scripts/make_appicon.sh [path-to-square-png]" >&2
  exit 1
fi

gen() { sips -z "$2" "$2" "$MASTER" --out "$ICON_DIR/$1" >/dev/null; }

gen icon_16.png 16
gen icon_16@2x.png 32
gen icon_32.png 32
gen icon_32@2x.png 64
gen icon_128.png 128
gen icon_128@2x.png 256
gen icon_256.png 256
gen icon_256@2x.png 512
gen icon_512.png 512
gen icon_512@2x.png 1024

echo "wrote 10 sizes to $ICON_DIR from $MASTER"
