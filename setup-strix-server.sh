#!/usr/bin/env bash
# ============================================================================
# setup-strix-server.sh — one-command Strix server setup (Ubuntu/Debian VPS)
#
# Installs: Docker + Strix (AI pentest agent) + a localhost-only reports
# viewer, ready to be controlled securely from your phone over an SSH tunnel.
#
#   bash <(curl -sSL https://raw.githubusercontent.com/arani2020-lgtm/strix/main/setup-strix-server.sh)
#
# Flags:
#   --uninstall     remove everything this script created
#   --api-key KEY   store the LLM API key non-interactively (else prompted)
#
# Use Strix ONLY on systems you own or have written permission to test.
# ============================================================================
set -euo pipefail

INSTALL_ROOT="$HOME/strix-server"
WORKSPACE="$HOME/strix-workspace"
VENV_DIR="$INSTALL_ROOT/venv"
ENV_FILE="$INSTALL_ROOT/strix.env"
BIN_WRAPPER="/usr/local/bin/strix"
VIEWER_PORT=8899
RELEASE_BASE="https://github.com/arani2020-lgtm/strix/releases/download/v1.7.1"
FORKEE_RAW="https://raw.githubusercontent.com/arani2020-lgtm/strix/main"

API_KEY_ARG=""
UNINSTALL=0
for arg in "$@"; do
  case "$arg" in
    --uninstall) UNINSTALL=1 ;;
    --api-key) API_KEY_ARG="__next__" ;;
    __next__) API_KEY_ARG="" ;;
    *) if [ "$API_KEY_ARG" = "__next__" ]; then API_KEY_ARG="$arg"; fi ;;
  esac
done

log()  { printf '\033[1;32m[+]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[X]\033[0m %s\n' "$*" >&2; exit 1; }

# ---------------------------------------------------------------------------
# Privileges: allow root or sudo
# ---------------------------------------------------------------------------
if [ "$(id -u)" -eq 0 ]; then
  REAL_USER="${SUDO_USER:-root}"
  SUDO=""
else
  command -v sudo >/dev/null 2>&1 || die "Run as root or install sudo first."
  REAL_USER="$(id -un)"
  SUDO="sudo"
fi
REAL_HOME="$(getent passwd "$REAL_USER" | cut -d: -f6)"
[ "$REAL_USER" = "root" ] && REAL_HOME="/root"
# Re-point paths to the real (non-sudo) user's home.
if [ "$REAL_USER" != "$(id -un)" ] && [ -n "${SUDO_USER:-}" ]; then
  INSTALL_ROOT="$REAL_HOME/strix-server"
  WORKSPACE="$REAL_HOME/strix-workspace"
  VENV_DIR="$INSTALL_ROOT/venv"
  ENV_FILE="$INSTALL_ROOT/strix.env"
fi

uninstall() {
  log "Removing Strix server components..."
  $SUDO systemctl disable --now strix-reports.service 2>/dev/null || true
  $SUDO rm -f /etc/systemd/system/strix-reports.service
  $SUDO systemctl daemon-reload 2>/dev/null || true
  $SUDO rm -f "$BIN_WRAPPER"
  rm -rf "$INSTALL_ROOT"
  warn "Workspace $WORKSPACE kept (contains your scan reports). Remove manually if desired."
  log "Uninstall complete."
  exit 0
}
[ "$UNINSTALL" -eq 1 ] && uninstall

# ---------------------------------------------------------------------------
# 1. Base requirements
# ---------------------------------------------------------------------------
command -v apt-get >/dev/null 2>&1 || die "This installer supports Ubuntu/Debian (apt) only."
log "Installing base packages (docker, python3-venv, curl)..."
export DEBIAN_FRONTEND=noninteractive
$SUDO apt-get update -y -qq
$SUDO apt-get install -y -qq docker.io python3-venv python3-pip curl ca-certificates >/dev/null \
  || die "apt install failed — check your network/mirror."

log "Enabling Docker service..."
$SUDO systemctl enable --now docker >/dev/null 2>&1 || warn "systemctl unavailable — start docker manually."
if ! docker info >/dev/null 2>&1; then
  warn "Docker daemon not reachable yet; scans will need it running."
fi

# Strix talks to the docker daemon as the login user — group membership
# takes effect on next login (current shell may need re-login).
$SUDO usermod -aG docker "$REAL_USER" 2>/dev/null || warn "Could not add $REAL_USER to the docker group."
docker info >/dev/null 2>&1 || warn "If scans report 'permission denied' on Docker, log out and back in (or reboot) so the docker group applies."

# ---------------------------------------------------------------------------
# 2. Strix venv + wheel (auto arch) from your fork's release
# ---------------------------------------------------------------------------
ARCH="$(uname -m)"
case "$ARCH" in
  x86_64)  WHEEL="strix_agent-1.7.1-py3-none-linux_x86_64.whl" ;;
  aarch64) WHEEL="strix_agent-1.7.1-py3-none-linux_aarch64.whl" ;;
  *) die "Unsupported architecture: $ARCH" ;;
esac

mkdir -p "$INSTALL_ROOT" "$WORKSPACE/strix_runs"
WHEEL_PATH="$INSTALL_ROOT/$WHEEL"
if [ ! -f "$WHEEL_PATH" ]; then
  log "Downloading Strix 1.7.1 ($ARCH) from arani2020-lgtm/strix release..."
  curl -fsSL -o "$WHEEL_PATH" "$RELEASE_BASE/$WHEEL" \
    || die "Wheel download failed: $RELEASE_BASE/$WHEEL"
fi

if [ ! -x "$VENV_DIR/bin/python" ]; then
  log "Creating Python venv and installing Strix (downloads deps from PyPI)..."
  python3 -m venv "$VENV_DIR"
fi
"$VENV_DIR/bin/pip" install --upgrade pip -q
"$VENV_DIR/bin/pip" install "$WHEEL_PATH" -q
"$VENV_DIR/bin/strix" --version || die "Strix failed to run after install."

# ---------------------------------------------------------------------------
# 3. LLM key + provider config
# ---------------------------------------------------------------------------
if [ -n "$API_KEY_ARG" ] && [ "$API_KEY_ARG" != "__next__" ]; then
  printf 'LLM_API_KEY=%s\n' "$API_KEY_ARG" > "$ENV_FILE"
elif [ ! -f "$ENV_FILE" ]; then
  printf 'LLM_API_KEY=\nSTRIX_LLM=openai/gpt-4.1\n' > "$ENV_FILE"
  warn "No API key given. Edit $ENV_FILE and set LLM_API_KEY before scanning."
fi

# ---------------------------------------------------------------------------
# 4. `strix` wrapper: runs inside workspace so reports land in strix_runs/
# ---------------------------------------------------------------------------
log "Creating strix command wrapper..."
$SUDO tee "$BIN_WRAPPER" >/dev/null <<EOF
#!/usr/bin/env bash
# Strix CLI wrapper (installed by setup-strix-server.sh)
set -a
[ -f "$ENV_FILE" ] && . "$ENV_FILE"
set +a
cd "$WORKSPACE"
exec "$VENV_DIR/bin/strix" "\$@"
EOF
$SUDO chmod +x "$BIN_WRAPPER"

# ---------------------------------------------------------------------------
# 5. Reports viewer — localhost-only HTTP service (SSH-tunnel friendly)
# ---------------------------------------------------------------------------
if command -v systemctl >/dev/null 2>&1 && [ -n "$SUDO" -o "$(id -u)" -eq 0 ]; then
  log "Installing reports viewer on http://127.0.0.1:$VIEWER_PORT (localhost only)..."
  $SUDO tee /etc/systemd/system/strix-reports.service >/dev/null <<EOF
[Unit]
Description=Strix Reports Viewer (localhost only)
After=network.target

[Service]
User=$REAL_USER
ExecStart=/usr/bin/python3 -m http.server $VIEWER_PORT --bind 127.0.0.1 --directory $WORKSPACE/strix_runs
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF
  $SUDO systemctl daemon-reload
  $SUDO systemctl enable --now strix-reports.service >/dev/null 2>&1 \
    && log "Reports viewer service is running." \
    || warn "Could not start viewer service — run: python3 -m http.server $VIEWER_PORT --bind 127.0.0.1 --directory $WORKSPACE/strix_runs"
else
  warn "No systemd — start the viewer manually when needed:"
  warn "  python3 -m http.server $VIEWER_PORT --bind 127.0.0.1 --directory $WORKSPACE/strix_runs"
fi

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
REAL_USER="$REAL_USER" REAL_HOME="$REAL_HOME" WORKSPACE="$WORKSPACE" ENV_FILE="$ENV_FILE" bash <<'SUMMARY'
cat <<EOF

==============================================
  Strix server is ready ✅
==============================================
  Workspace : $WORKSPACE            (scans + strix_runs/ reports)
  CLI       : strix -t <target> -m quick
  API key   : $ENV_FILE             (LLM_API_KEY=...)
  Reports   : http://127.0.0.1:8899 (localhost only — SSH tunnel)

  From your phone (Termux):
    ssh -L 8899:127.0.0.1:8899 $REAL_USER@<server-ip>
    then open  http://localhost:8899

  Security notes:
    - Nothing is exposed publicly; everything rides on SSH.
    - Restrict SSH keys / disable password auth on the VPS.
    - Use Strix ONLY on systems you own or are authorized to test.
==============================================
EOF
SUMMARY
