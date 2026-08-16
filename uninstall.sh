#!/bin/sh
# Undo install.sh: restore whatever shortcuts were there before (notably Kali's
# own <Primary>Print binding), drop the autostart entry, and stop the daemon.

set -eu

CFG="$HOME/.config/snapclip"
CHAN=xfce4-keyboard-shortcuts
SOCK="${XDG_RUNTIME_DIR:-/tmp}/snapclip.sock"
PIDFILE="${XDG_RUNTIME_DIR:-/tmp}/snapclip.pid"

say() { printf '  %s\n' "$*"; }

restore_shortcut() {
    _slot=$1
    [ -f "$CFG/key-$_slot.txt" ] || { say "no record of a '$_slot' shortcut, skipping"; return; }
    _key=$(cat "$CFG/key-$_slot.txt")

    if [ -f "$CFG/backup-$_slot.txt" ]; then
        _old=$(cat "$CFG/backup-$_slot.txt")
        xfconf-query -c "$CHAN" -p "/commands/custom/$_key" -s "$_old"
        say "restored $_key -> $_old"
    else
        xfconf-query -c "$CHAN" -p "/commands/custom/$_key" -r 2>/dev/null || true
        say "removed $_key"
    fi
    rm -f "$CFG/key-$_slot.txt" "$CFG/backup-$_slot.txt"
}

echo "Uninstalling snapclip"

restore_shortcut full
restore_shortcut region

rm -f "$HOME/.config/autostart/snapclipd.desktop"
say "removed autostart entry"

# Stop via the pidfile rather than `pkill -f`, which would also match any shell
# whose own command line happens to mention the daemon path. Read the pid before
# killing: the daemon removes its own pidfile as it shuts down.
daemon_pid=$([ -f "$PIDFILE" ] && cat "$PIDFILE" || echo "")
if [ -n "$daemon_pid" ] && kill "$daemon_pid" 2>/dev/null; then
    say "stopped daemon (pid $daemon_pid)"
else
    say "daemon was not running"
fi
rm -f "$SOCK" "$PIDFILE"

cat <<EOF

Done. Screenshots in ${SNAPCLIP_DIR:-$HOME/Pictures/Screenshots} were left alone.
Remove the app itself with: rm -rf "$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
EOF
