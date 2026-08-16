# snapclip

Instant screenshots straight onto the clipboard, for Kali / XFCE on X11.

| Hotkey | Action |
|---|---|
| `Ctrl+Print` | Capture the whole screen |
| `Ctrl+Menu` | Select a region — drag, resize with the handles, `Enter` accepts, `Esc` cancels |

Every capture is copied to the clipboard **and** archived to `~/Pictures/Screenshots`
with a timestamp, so you can paste it now or dig it out later.

## Install

```sh
./install.sh
```

Then just press the keys. No logout needed — `xfsettingsd` picks up the bindings live.

```sh
./uninstall.sh     # restores Kali's original Ctrl+Print binding, keeps your screenshots
```

## Why there is a daemon

On X11 the clipboard is not a central store — it is *owned by a live process*. When an
ordinary screenshot tool copies an image and exits, whoever asks for the clipboard next
finds nobody home, and the paste silently stops working. There is no clipboard manager
running on this system to paper over that.

`snapclipd` is a small always-running process that holds the CLIPBOARD selection inside a
GTK main loop, so the image stays pasteable for as long as you like. It is autostarted
via `~/.config/autostart/snapclipd.desktop`.

It deliberately **never re-claims the clipboard** after another application takes it —
grabbing the clipboard back from under you would be hostile. Once you copy something
else, that wins; the screenshot is still on disk.

## Why not flameshot

The original plan wrapped `flameshot`, which ships the region UI for free. It turned out
that Debian's **flameshot 14.0.0-4 on Qt 6.10.2 hangs indefinitely** in every capture
mode on this machine (`full`, `screen`, `--raw`, `--clipboard`, with and without a
background instance, under both Qt platform plugins). So the region selector is
implemented directly against GDK in `bin/snapclip-capture`, which also removes the
dependency entirely.

## Layout

```
bin/snapclip           entrypoint: capture -> archive -> clipboard -> notify
bin/snapclip-capture   GDK capture; fullscreen grab and the region overlay
bin/snapclipd          clipboard-owning daemon (unix socket + GTK main loop)
install.sh             registers hotkeys, autostarts the daemon
uninstall.sh           restores prior bindings, stops the daemon
```

Run any piece by hand:

```sh
bin/snapclip full         # prints the saved path
bin/snapclip region
bin/snapclip daemon       # run the daemon in the foreground to watch its log
```

## Changing the hotkeys

Both keys are environment-overridable, so no file edits are needed:

```sh
SNAPCLIP_REGION_KEY='<Primary>Pause' ./install.sh
SNAPCLIP_FULL_KEY='<Primary>F9' SNAPCLIP_REGION_KEY='<Primary>F10' ./install.sh
```

Run `./uninstall.sh` before switching keys, otherwise the old binding is left behind.

**If `Ctrl+Menu` does nothing:** many ASUS VivoBook X515 keyboards have no physical Menu
key even though X maps `keycode 135`. Run the key tester and press the key you want:

```sh
bin/snapclip-keytest
```

It prints the keysym and the exact `SNAPCLIP_REGION_KEY=...` line to re-run. If the key
you press produces no output at all, that key does not physically exist — pick another.
Good conflict-free choices on this machine: `<Primary>Pause`, `<Primary>KP_Multiply`,
`<Primary>KP_Divide`.

## Configuration

| Variable | Default |
|---|---|
| `SNAPCLIP_DIR` | `~/Pictures/Screenshots` |
| `SNAPCLIP_FULL_KEY` | `<Primary>Print` |
| `SNAPCLIP_REGION_KEY` | `<Primary>Menu` |

## Requirements

X11 (not Wayland), XFCE for the hotkey registration, `python3-gi` with GTK 3, `xclip`
(fallback path only), `xfconf-query`. All were already present on this system.
