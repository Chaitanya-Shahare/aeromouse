# AeroMouse

**Switch [AeroSpace](https://github.com/nikitabobko/AeroSpace) workspaces with your mouse or trackpad.**

A small native macOS menu bar app. There is nothing to configure.

| Do this | Where | Goes to |
| --- | --- | --- |
| Hold left and right, move **left** | anywhere | next workspace |
| Hold left and right, move **right** | anywhere | previous workspace |
| Swipe **left** with three fingers | trackpad | next workspace |
| Swipe **right** with three fingers | trackpad | previous workspace |
| **Forward** button | menu bar, wallpaper, gaps between windows | next workspace |
| **Back** button | menu bar, wallpaper, gaps between windows | previous workspace |

- **It stays on one monitor.** Only the workspaces of the monitor under the pointer are used, wrapping around at the ends and including empty ones.
- **Over an app window, back and forward work as usual**, in every app.
- **It stays out of the way.** If AeroSpace isn't running or the permission is missing, every click goes through to the app.

### The drag gesture

Press both buttons together, then move sideways. Each gesture switches once; release both buttons before the next one.

Apps never see the two presses, so nothing under the pointer is clicked, selected or dragged. To make that possible, AeroMouse holds back every press for up to 80 ms, or until you release or move, whichever comes first. Buttons and links act on release, so clicking them feels the same. If the second button comes later than that, both count as ordinary clicks.

### The trackpad swipe

Each swipe switches once; lift all fingers before the next one. Scrolling, pinches, vertical swipes and other finger counts are ignored.

macOS uses the same swipe to move between full-screen apps, and AeroMouse can't block that. If you use full-screen apps or several Spaces, both can react. To avoid it, open **System Settings → Trackpad → More Gestures** and set **Swipe between full-screen applications** to four fingers or off.

Touches are read with public AppKit API; no private frameworks are used. After some wakes from sleep, macOS stops sending touches to apps that are already running. AeroMouse notices when you next use the trackpad and restarts itself, so one swipe may be lost.

## Build

Requires macOS 13+, AeroSpace, and Xcode or its Command Line Tools.

```bash
./scripts/build-app.sh
```

This creates `build/AeroMouse.app`. Run the tests with `swift test` (needs Xcode).

## Install

1. Quit AeroMouse if it is running, then drag `build/AeroMouse.app` to `/Applications` and open it.
2. In **System Settings → Privacy & Security → Accessibility**, turn on **AeroMouse**. The menu bar icon changes from a warning triangle to a mouse within a few seconds.
3. Optional: turn on **Launch at Login** in the menu.

### Rebuilding and the Accessibility permission

macOS ties the permission to the app's signature. The build script signs with your "Apple Development" certificate if you have one, so the permission should survive rebuilds. Set `SIGN_IDENTITY` to use another certificate.

Without a certificate, the app is signed ad hoc and you must grant the permission again after each rebuild: select AeroMouse in the Accessibility list, remove it with **−**, then open the app again and turn it on.

## How switching stays on the monitor

If an app has windows on two monitors, macOS can focus the wrong one when AeroSpace switches workspaces, and the focus ends up on the other monitor. AeroMouse checks for this for half a second after a switch and moves the focus back.

During a switch it also keeps the pointer where it is, even if your AeroSpace config moves the mouse on focus changes. That way you can press a side button repeatedly on the menu bar.

## Troubleshooting

- **Nothing happens:** open the menu. The first line shows the current state, and the last failed switch if there was one.
- **The menu says it's ready, but the buttons do nothing:** mouse software such as Logi Options+ may be remapping them. Set them to the standard back and forward buttons there.
- **Logs:** `log stream --predicate 'subsystem == "com.chaitanya.aeromouse"'`

## License

[MIT](LICENSE)
