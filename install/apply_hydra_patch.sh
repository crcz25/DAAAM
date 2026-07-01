#!/usr/bin/env bash
set -euo pipefail

HYDRA_DIR="${1:?Usage: apply_hydra_patch.sh PATH_TO_HYDRA}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PATCH_FILE="$SCRIPT_DIR/patches/hydra-python-symbol-visibility.patch"
MARKER='set_target_properties(_hydra_bindings PROPERTIES CXX_VISIBILITY_PRESET default)'

# The patch is safe to run repeatedly and also accepts a future upstream version
# containing the same fix.
if grep -Fq "$MARKER" "$HYDRA_DIR/python/CMakeLists.txt"; then
	echo "  Hydra Python symbol-visibility patch already applied"
elif git -C "$HYDRA_DIR" apply --check "$PATCH_FILE"; then
	git -C "$HYDRA_DIR" apply "$PATCH_FILE"
	echo "  applied Hydra Python symbol-visibility patch"
else
	echo "ERROR: Hydra Python symbol-visibility patch does not apply cleanly" >&2
	exit 1
fi
