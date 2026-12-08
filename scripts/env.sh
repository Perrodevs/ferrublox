# Sourced by the development commands.
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
if [[ "$(uname -s)/$(uname -m)" != Darwin/arm64 ]]; then
  echo "The macOS app requires an Apple Silicon Mac." >&2
  exit 1
fi
export CARGO_TARGET_DIR="$root/target"
# Match the Swift deployment minimum for the statically linked Rust library.
export MACOSX_DEPLOYMENT_TARGET=13.0
swift_args=(--package-path "$root/apps/macos" --arch arm64 -Xswiftc -I -Xswiftc "$root/crates/ferrublox-ffi/include")
