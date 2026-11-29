#!/data/data/com.termux/files/usr/bin/bash
# ============================================================================
# Install-Strix-Termux.sh — Strix 1.7.1 on Android via Termux (NO ROOT needed)
#
# What works on the phone: CLI + TUI interface, config, report viewing.
# Real scans: need Docker (Android can't run Docker) → run them on a VPS and
# control that from this phone over SSH (see README-FA-Strix-Server.md).
#
# Usage:
#   bash Install-Strix-Termux.sh
#   bash Install-Strix-Termux.sh /path/to/strix_agent-1.7.1-py3-none-linux_aarch64.whl
# ============================================================================
set -e

RELEASE_WHEEL="https://github.com/arani2020-lgtm/strix/releases/download/v1.7.1/strix_agent-1.7.1-py3-none-linux_aarch64.whl"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
WHEEL_ARG="${1:-}"

log()  { printf '\033[1;32m[+]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[X]\033[0m %s\n' "$*" >&2; exit 1; }

command -v pkg >/dev/null 2>&1 || die "Run this inside Termux."
command -v uname >/dev/null 2>&1 && [ "$(uname -m)" = "aarch64" ] || \
  warn "This device is not aarch64 — the bundled wheel may not match."

# Keep the CPU awake during the long build phase.
command -v termux-wake-lock >/dev/null 2>&1 && termux-wake-lock || true
trap 'command -v termux-wake-unlock >/dev/null 2>&1 && termux-wake-unlock || true' EXIT

log "[1/5] Installing Termux prebuilt packages (python, rust, maturin, cryptography)..."
pkg update -y
# python-cryptography and maturin come PREBUILT from Termux — this avoids the
# two heaviest on-device Rust builds entirely.
pkg install -y python python-pip rust binutils libffi openssl pkg-config clang make maturin python-cryptography \
  || warn "Some packages failed; they may already be installed."

log "[2/5] Locating the Strix wheel..."
WHEEL=""
if [ -n "$WHEEL_ARG" ] && [ -f "$WHEEL_ARG" ]; then
  WHEEL="$WHEEL_ARG"
elif [ -f "$SCRIPT_DIR/strix_agent-1.7.1-py3-none-linux_aarch64.whl" ]; then
  WHEEL="$SCRIPT_DIR/strix_agent-1.7.1-py3-none-linux_aarch64.whl"
else
  log "Not found locally — downloading from your fork's release..."
  mkdir -p "$HOME/strix"
  curl -fsSL -o "$HOME/strix/strix_agent-1.7.1-py3-none-linux_aarch64.whl" "$RELEASE_WHEEL" \
    || die "Wheel download failed. Check internet and retry."
  WHEEL="$HOME/strix/strix_agent-1.7.1-py3-none-linux_aarch64.whl"
fi
log "Using: $WHEEL"

log "[3/5] Upgrading pip..."
python -m pip install --upgrade pip wheel -q

log "[4/5] Installing Strix (compiling remaining deps — 10-40 min, keep screen on)..."
BUILD_FLAGS=""
command -v maturin >/dev/null 2>&1 && BUILD_FLAGS="--no-build-isolation"
if ! python -m pip install $BUILD_FLAGS "$WHEEL"; then
  warn "Install failed with $BUILD_FLAGS — retrying with default isolation (slower)..."
  python -m pip install "$WHEEL" || die "pip install failed — see messages above."
fi

log "[5/5] Verifying..."
command -v strix >/dev/null 2>&1 || die "strix not found on PATH — reopen Termux and try again."
strix --version

cat <<'EOF'

==============================================
  Strix installed on this phone ✅ (no root)

  Configure once:
    export LLM_API_KEY="your-api-key"

  Works here:  strix --help
               strix configure / view / reports

  Real scans:  NOT on this phone (no Docker on Android).
               Run them on your VPS and control it from here:
     pkg install -y openssh
     ssh-keygen -t ed25519          (then copy the key to the VPS)
     ssh user@vps-ip                then:  strix -t <target> -m quick

  Reports from the phone browser:
     bash strix-connect-termux.sh user@vps-ip
     → open http://localhost:8899

  Use Strix ONLY on systems you own or are authorized to test.
==============================================
EOF
