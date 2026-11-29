#!/data/data/com.termux/files/usr/bin/bash
# ============================================================================
# strix-connect-termux.sh — secure Strix access from your phone (Termux)
#
# Opens an encrypted SSH tunnel to your VPS and bridges the Strix reports
# viewer (127.0.0.1:8899 on the server) to your phone's browser.
# Nothing is exposed on the internet — everything rides inside SSH.
#
# Usage:
#   bash strix-connect-termux.sh user@server-ip [ssh-port]
# ============================================================================
set -e

DEST="${1:-}"
PORT="${2:-22}"
LOCAL_PORT=8899

[ -n "$DEST" ] || { echo "Usage: bash strix-connect-termux.sh user@server-ip [ssh-port]"; exit 1; }
command -v ssh >/dev/null 2>&1 || { echo "[X] Run: pkg install openssh"; exit 1; }

echo "=============================================="
echo "  Strix secure tunnel → $DEST"
echo "=============================================="
echo "  1) Keep this window open."
echo "  2) Open your phone browser at:"
echo "       http://localhost:$LOCAL_PORT"
echo "     → browse strix_runs/ and open penetration_test_report.md"
echo "  3) For a terminal scan, open a NEW Termux session and run:"
echo "       ssh -p $PORT $DEST   →   strix -t <target> -m quick"
echo "=============================================="
echo ""

exec ssh -p "$PORT" \
  -o ServerAliveInterval=30 \
  -o ExitOnForwardFailure=yes \
  -L "$LOCAL_PORT:127.0.0.1:$LOCAL_PORT" \
  "$DEST" "echo 'Tunnel ready — open http://localhost:$LOCAL_PORT on this phone.'; sleep 31536000"
