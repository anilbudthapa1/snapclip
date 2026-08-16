#!/bin/sh
# Register snapclip's global hotkeys and autostart the clipboard daemon.
#
# Hotkeys are overridable, so swapping to a fallback key needs no edits:
#   SNAPCLIP_REGION_KEY='<Primary>Pause' ./install.sh

set -eu

APP=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
CFG="$HOME/.config/snapclip"
CHAN=xfce4-keyboard-shortcuts

FULL_KEY="${SNAPCLIP_FULL_KEY:-<Primary>Print}"
REGION_KEY="${SNAPCLIP_REGION_KEY:-<Primary>Menu}"

say() { printf '  %s\n' "$*"; }

# ---------------------------------------------------------------- dependencies
missing=
for c in xfconf-query python3 xclip; do
    command -v "$c" >/dev/null 2>&1 || missing="$missing $c"
done
[ -z "$missing" ] || {
    echo "snapclip: missing required commands:$missing" >&2
    echo "install them with: sudo apt install$missing" >&2
    exit 1
}
python3 -c 'import gi; gi.require_version("Gtk","3.0"); from gi.repository import Gtk' 2>/dev/null || {
    echo "snapclip: PyGObject GTK3 bindings are missing" >&2
    echo "install with: sudo apt install python3-gi gir1.2-gtk-3.0" >&2
    exit 1
}

[ "${XDG_SESSION_TYPE:-}" = "x11" ] || \
    say "warning: session type is '${XDG_SESSION_TYPE:-unknown}', snapclip targets X11"

echo "Installing snapclip from $APP"

chmod +x "$APP/bin/snapclip" "$APP/bin/snapclipd" "$APP/bin/snapclip-capture"
mkdir -p "$CFG" "${SNAPCLIP_DIR:-$HOME/Pictures/Screenshots}"

# ------------------------------------------------------------------- shortcuts
# Kali already binds <Primary>Print to its own screenshot wrapper, so back up
# whatever is there before overwriting; uninstall.sh restores it.
backup_shortcut() {
    _key=$1; _slot=$2
    printf '%s\n' "$_key" > "$CFG/key-$_slot.txt"

    # Re-running the installer must not clobber the original value with our own
    # command, or uninstall would "restore" snapclip over the top of itself.
    if [ -f "$CFG/backup-$_slot.txt" ]; then
        say "keeping earlier backup of '$_key'"
        return 0
    fi

    # Explicit `return 0`: a bare `return` would propagate the failed lookup and,
    # under `set -e`, abort the whole install the first time a key is unbound.
    xfconf-query -c "$CHAN" -p "/commands/custom/$_key" >/dev/null 2>&1 || return 0

    _cur=$(xfconf-query -c "$CHAN" -p "/commands/custom/$_key")
    case "$_cur" in
        "$APP"/*)
            say "'$_key' already points at snapclip, nothing to back up" ;;
        *)
            printf '%s\n' "$_cur" > "$CFG/backup-$_slot.txt"
            say "backed up existing '$_key' -> $CFG/backup-$_slot.txt" ;;
    esac
}

set_shortcut() {
    _key=$1; _cmd=$2
    if xfconf-query -c "$CHAN" -p "/commands/custom/$_key" >/dev/null 2>&1; then
        xfconf-query -c "$CHAN" -p "/commands/custom/$_key" -s "$_cmd"
    else
        xfconf-query -c "$CHAN" -p "/commands/custom/$_key" -n -t string -s "$_cmd"
    fi
    say "bound $_key -> $_cmd"
}

backup_shortcut "$FULL_KEY"   full
backup_shortcut "$REGION_KEY" region
set_shortcut "$FULL_KEY"   "$APP/bin/snapclip full"
set_shortcut "$REGION_KEY" "$APP/bin/snapclip region"

# ----------------------------------------------------------------- autostart
AUTOSTART="$HOME/.config/autostart/snapclipd.desktop"
mkdir -p "$(dirname "$AUTOSTART")"
cat > "$AUTOSTART" <<EOF
[Desktop Entry]
Type=Application
Name=snapclip clipboard daemon
Comment=Holds screenshot images on the X11 clipboard so they stay pasteable
Exec=$APP/bin/snapclipd
Terminal=false
NoDisplay=true
X-GNOME-Autostart-enabled=true
EOF
say "autostart entry written to $AUTOSTART"

# -------------------------------------------------------------- start daemon
if [ -S "${XDG_RUNTIME_DIR:-/tmp}/snapclip.sock" ] && \
   python3 -c "
import socket,sys
try:
    s=socket.socket(socket.AF_UNIX,socket.SOCK_STREAM); s.settimeout(1)
    s.connect('${XDG_RUNTIME_DIR:-/tmp}/snapclip.sock'); s.close()
except OSError: sys.exit(1)
" 2>/dev/null; then
    say "daemon already running"
else
    setsid "$APP/bin/snapclipd" >/dev/null 2>&1 &
    sleep 0.5
    say "daemon started"
fi

cat <<EOF

Done.

  $FULL_KEY    full screen  -> clipboard
  $REGION_KEY   region       -> drag, resize with handles, Enter accepts, Esc cancels

Shots are archived to ${SNAPCLIP_DIR:-$HOME/Pictures/Screenshots}

If $REGION_KEY does nothing, your keyboard may have no physical Menu key.
Check with:  xev -event keyboard | grep --line-buffered keycode
Then re-run: SNAPCLIP_REGION_KEY='<Primary>Pause' ./install.sh
EOF
