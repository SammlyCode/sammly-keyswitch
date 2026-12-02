#!/bin/bash
# Verify the bundled owner-supplied assets; never fetch or redraw the logo.
set -euo pipefail
cd "$(dirname "$0")/../assets"
shasum -a 256 -c brand/SHA256SUMS
cmp brand/sammly-mark-original.png sammly-logo.png
echo 'Original Sammly assets verified; no files changed.'
