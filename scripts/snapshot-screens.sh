#!/bin/zsh
# Draws every screen (and the app icon) to PNGs: scripts/snapshot-screens.sh <out-dir>
# The test host is sandboxed, so the images come back as test attachments.
set -euo pipefail

out=${1:-build/screenshots}
root=${0:A:h:h}
derived=${SNAPSHOT_DERIVED_DATA:-$(mktemp -d)}
result=$(mktemp -d)/result.xcresult

TEST_RUNNER_SNAPSHOT_SET=1 \
xcodebuild test \
  -project "$root/lastcard.xcodeproj" \
  -scheme LastCard \
  -destination 'platform=macOS' \
  -derivedDataPath "$derived" \
  -resultBundlePath "$result" \
  -only-testing:LastCardTests/ScreenSnapshots \
  "${@:2}" \
  2>&1 | grep -E 'error:|\*\* TEST' || true

rm -rf "$out"
mkdir -p "$out"
raw=$(mktemp -d)
xcrun xcresulttool export attachments --path "$result" --output-path "$raw" >/dev/null
/usr/bin/python3 -I - "$raw" "$out" <<'PY'
import json, shutil, sys
from pathlib import Path
raw, out = Path(sys.argv[1]), Path(sys.argv[2])
for test in json.loads((raw / "manifest.json").read_text()):
    for item in test["attachments"]:
        name = Path(item["suggestedHumanReadableName"])
        shutil.copy(raw / item["exportedFileName"], out / (name.stem.split("_0_")[0] + name.suffix))
PY
ls "$out"
